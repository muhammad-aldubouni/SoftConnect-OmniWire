import 'package:flutter/foundation.dart';
import 'package:omni_wire/domain/entities/board.dart';
import 'package:omni_wire/services/boards/boards_service.dart';
import 'package:omni_wire/domain/entities/component_draft.dart';
import 'package:omni_wire/services/components/component_updates.dart';
import 'package:omni_wire/services/components/component_service.dart';

/// The component editor: every component, and one of them open.
class ComponentsViewmodel extends ChangeNotifier {
  ComponentsViewmodel(this.service, this.boardFiles, {this.onChanged});

  final BoardsService boardFiles;

  /// What a component can be ticked for.
  List<Board> get boards => boardFiles.all;

  final ComponentsService service;

  /// Called when a file changes, so the workflow screen reads them again.
  final void Function()? onChanged;

  List<String> names = [];
  ComponentDraft? draft;

  /// Edited and not saved. Kept, so that looking elsewhere loses nothing.
  final unsaved = <String, ComponentDraft>{};

  String working = '';
  bool get busy => working.isNotEmpty;
  List<String> problems = [];
  String note = '';

  bool get locked => draft == null || service.builtIn(draft!.name);

  void open() {
    _refresh();
    final name = draft?.name ?? names.firstOrNull;
    if (name != null && !busy) _show(name);
    notifyListeners();
  }

  void select(String name) {
    if (busy) return;
    problems = [];
    note = '';
    _show(name);
    notifyListeners();
  }

  void create(String name, String? base) {
    if (busy) return;
    final made = service.create(name, base: base);
    problems = [];
    note = '';
    if (made.error) {
      problems = [made.errorMessage];
    } else {
      _refresh();
      _show(made.data!);
      onChanged?.call();
    }
    notifyListeners();
  }

  /// A field was typed in, or something added or removed.
  void edited({bool redraw = false}) {
    final first = !unsaved.containsKey(draft!.name);
    unsaved[draft!.name] = draft!;
    note = '';
    if (redraw || first) notifyListeners();
  }

  void tick(String board, bool on) {
    if (on) {
      draft!.boards[board] = BoardDraft();
    } else {
      draft!.boards.remove(board);
    }
    edited(redraw: true);
  }

  bool save() {
    problems = [];
    note = '';
    // Nothing typed: an edit made in the file stays.
    if (!unsaved.containsKey(draft!.name)) return true;
    final saved = service.save(draft!);
    if (saved.error) {
      problems = [saved.errorMessage];
    } else {
      unsaved.remove(draft!.name);
      note = 'Saved.';
      onChanged?.call();
    }
    notifyListeners();
    return !saved.error;
  }

  Future<void> check() async {
    if (busy || (!locked && !save())) return;
    working = 'Compiling for each board…';
    problems = [];
    note = '';
    notifyListeners();
    try {
      final found = await service.check(draft!.name);
      problems = found.data ?? [found.errorMessage];
      if (problems.isEmpty) note = 'It compiles for every ticked board.';
    } finally {
      working = '';
      notifyListeners();
    }
  }

  /// Saves everything edited. False when something could not be.
  bool saveAll() {
    var all = true;
    for (final edited in unsaved.values.toList()) {
      if (service.save(edited).error) {
        all = false;
      } else {
        unsaved.remove(edited.name);
      }
    }
    return all;
  }

  void _refresh() {
    final all = service.getComponents();
    if (all.error) problems = [all.errorMessage];
    names = [
      for (final component in all.data ?? [])
        componentKind(component.componentName),
    ];
  }

  void _show(String name) {
    final kept = unsaved[name];
    if (kept != null) {
      draft = kept;
      return;
    }
    final loaded = service.load(name);
    draft = loaded.data;
    if (loaded.error) problems = [loaded.errorMessage];
  }
}
