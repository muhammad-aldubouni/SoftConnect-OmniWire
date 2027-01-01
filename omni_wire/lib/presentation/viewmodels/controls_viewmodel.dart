import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:omni_wire/domain/entities/control_definition.dart';
import 'package:omni_wire/services/app_previewer/app_preview_project_config.dart';
import 'package:omni_wire/services/app_previewer/app_preview_runner_service.dart';
import 'package:omni_wire/services/controls/control_service.dart';
import 'package:omni_wire/services/controls/control_service_imp.dart';

/// The control editor: the kinds of control, one of them open, and its preview.
class ControlsViewmodel extends ChangeNotifier {
  ControlsViewmodel(this.service, this.runner, this.config);

  final ControlService service;

  /// Its own: App Builder's preview runs on another.
  final AppPreviewRunnerService runner;
  final AppPreviewProjectConfig config;

  List<ControlInfo> controls = [];
  ControlInfo? selected;
  ControlDefinition? definition;

  /// What is being done now, empty when nothing is.
  String working = '';
  bool get busy => working.isNotEmpty;

  /// What the last action found or did.
  List<String> problems = [];
  String note = '';

  String? previewUrl;
  String? previewError;
  bool starting = false;

  String? _workshop;
  StreamSubscription<AppPreviewRunnerEvent>? _events;

  /// Changed in the form and not saved. Otherwise the file is the truth.
  bool _dirty = false;
  bool _open = false;
  Future<void> _preview = Future.value();

  /// Called when the editor comes on screen.
  Future<void> open() {
    // Set outside the job: one may still be running from before.
    _open = true;
    _events ??= runner.events.listen(_onPreviewEvent);
    if (busy) return Future.value();
    return _work('Opening…', () async {
      final made = await service.prepare();
      if (made.error) return _fail(made.errorMessage);
      _workshop = made.data;
      _refresh();
      final first = selected ?? controls.firstOrNull;
      if (first != null) _show(first.name);
    });
  }

  /// Called when it leaves, or the IDE closes: nothing is drawn any more.
  Future<void> leave() {
    _open = false;
    _keep();
    previewUrl = null;
    starting = false;
    // At once, not after a start that may take minutes: it ends that too.
    return runner.stop();
  }

  void select(ControlInfo control) {
    if (busy) return;
    final changed = control.name != selected?.name;
    problems = [];
    note = '';
    _show(control.name);
    // A restart, as a reload does not always take up another control's code.
    if (changed) {
      _preview = _preview.then((_) async {
        if (runner.isRunning) await runner.hotRestart();
      });
    }
    notifyListeners();
  }

  void create(String title, String base) {
    final made = service.create(title, base);
    problems = [];
    note = '';
    if (made.error) return _fail(made.errorMessage);
    _refresh();
    _show(made.data!);
    notifyListeners();
  }

  /// A field was typed in, or a setting or trigger added or removed.
  void edited({bool redraw = false}) {
    _dirty = true;
    note = '';
    if (redraw) notifyListeners();
  }

  void save() {
    if (!_save()) return;
    note = 'Saved.';
    notifyListeners();
  }

  Future<void> check() =>
      _work('Checking the settings, code and triggers…', () async {
        if (!_save()) return;
        final found = await service.check(selected!.name);
        if (found.error) return _fail(found.errorMessage);
        problems = found.data!;
        if (problems.isEmpty) note = 'No problems found.';
      });

  Future<void> publish() => _work('Checking, then publishing…', () async {
    if (!_save()) return;
    final done = await service.publish(selected!.name);
    if (done.error) return _fail(done.errorMessage);
    problems = done.data!;
    if (problems.isEmpty) {
      note =
          'Published. In a project, press Update Controls under Project updates to '
          'use it.';
    }
    _refresh();
  });

  Future<void> openCode() async {
    final file = service.codeFile(selected!.name);
    try {
      final opened = await Process.run('code', [_workshop!, file]);
      if (opened.exitCode == 0) return;
    } on ProcessException {
      // No VS Code: show where the file is.
    }
    note = 'Edit this file: ${File(file).absolute.path}';
    notifyListeners();
  }

  /// Reloads the preview, or starts it again after it failed.
  Future<void> reload() {
    if (selected case final control?) {
      if (previewUrl == null) {
        _show(control.name);
        notifyListeners();
        return _preview;
      }
    }
    return _preview = _preview.then((_) async {
      if (runner.isRunning) await runner.hotReload();
    });
  }

  bool _save() {
    final control = definition;
    // A built-in is only looked at.
    if (control == null || selected!.builtIn) return true;
    problems = [];
    note = '';
    // Saving an untouched form would undo an edit made in the file.
    if (!_dirty) {
      definition = service.load(control.name).data ?? control;
      service.preview(control.name);
      return true;
    }
    final saved = service.save(control);
    if (saved.error) {
      _fail(saved.errorMessage);
      return false;
    }
    _dirty = false;
    // New defaults reach the preview.
    service.preview(control.name);
    _refresh();
    return true;
  }

  /// Saves what was typed before it is replaced: nothing is thrown away.
  void _keep() {
    final control = definition;
    if (!_dirty || control == null) return;
    _dirty = false;
    final saved = service.save(control);
    if (saved.error) problems = [saved.errorMessage];
  }

  void _refresh() {
    final listed = service.list();
    if (listed.error) return _fail(listed.errorMessage);
    controls = listed.data!;
    selected = controls.where((c) => c.name == selected?.name).firstOrNull;
  }

  void _show(String name) {
    _keep();
    selected = controls.where((c) => c.name == name).firstOrNull;
    final loaded = service.load(name);
    definition = loaded.data;
    if (loaded.error) return _fail(loaded.errorMessage);
    final shown = service.preview(name);
    if (shown.error) return _fail(shown.errorMessage);
    _startPreview();
  }

  /// A running preview reloads by itself when its file changes.
  void _startPreview() {
    _preview = _preview.then((_) async {
      final app = _workshop;
      if (!_open || runner.isRunning || app == null) return;
      starting = true;
      previewUrl = null;
      previewError = null;
      notifyListeners();
      try {
        await runner.stopLeftover(app);
        final port = await config.portFor(app);
        if (!_open) return;
        final url = await runner.start(
          config.forDirectory(
            app,
            port: port,
            target: ControlServiceImp.previewTarget,
          ),
        );
        // Left while it started.
        if (!_open) return await runner.stop();
        previewUrl = '$url';
      } catch (error) {
        await runner.stop();
        previewError = '$error';
      }
      starting = false;
      if (_open) notifyListeners();
    });
  }

  void _onPreviewEvent(AppPreviewRunnerEvent event) {
    switch (event) {
      case AppPreviewProcessExited(:final exitCode, :final output):
        previewUrl = null;
        previewError = 'The preview stopped with code $exitCode.\n$output';
      case AppPreviewRunnerFailure(:final message):
        previewError = message;
        problems = [message];
    }
    if (_open) notifyListeners();
  }

  void _fail(String message) {
    problems = [message];
    notifyListeners();
  }

  Future<void> _work(String what, Future<void> Function() action) async {
    if (busy) return;
    working = what;
    notifyListeners();
    try {
      await action();
    } finally {
      working = '';
      // The editor may have been left and reopened during the job.
      if (_open && selected != null) _startPreview();
      notifyListeners();
    }
  }
}
