import 'package:flutter/foundation.dart';
import 'package:omni_wire/domain/entities/wifi_family.dart';
import 'package:omni_wire/services/wifi/wifi_service.dart';

/// A Wi-Fi family as its form holds it.
class WifiForm {
  WifiForm(WifiFamily family)
    : name = family.name,
      label = family.label,
      includes = family.includes.join('\n'),
      secureClient = family.secureClient.join('\n'),
      plainClient = family.plainClient.join('\n'),
      start = family.start.join('\n'),
      secureSetup = family.secureSetup.join('\n'),
      boardId = family.boardId,
      beforeConnect = family.beforeConnect.join('\n');

  final String name;
  String label, includes, secureClient, plainClient, start, secureSetup;
  String boardId, beforeConnect;

  static List<String> _lines(String text) =>
      text.trimRight().isEmpty ? [] : text.trimRight().split('\n');

  WifiFamily get family => WifiFamily(
    name: name,
    label: label.trim(),
    includes: _lines(includes),
    secureClient: _lines(secureClient),
    plainClient: _lines(plainClient),
    start: _lines(start),
    secureSetup: _lines(secureSetup),
    boardId: boardId.trim(),
    beforeConnect: _lines(beforeConnect),
  );
}

/// The Wi-Fi editor: every family, and one of them open.
class WifiViewmodel extends ChangeNotifier {
  WifiViewmodel(this.service);

  final WifiService service;

  List<WifiFamily> families = [];
  WifiForm? form;
  final unsaved = <String, WifiForm>{};

  String working = '';
  bool get busy => working.isNotEmpty;
  List<String> problems = [];
  String note = '';

  bool get locked => form == null || service.builtIn(form!.name);

  void open() {
    // A file may have been added or edited by hand.
    service.reload();
    problems = [];
    _refresh();
    final name = form?.name ?? families.firstOrNull?.name;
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

  /// Makes [name] as a copy of [base].
  void create(String name, String base) {
    if (busy) return;
    problems = [];
    note = '';
    final id = name.trim();
    if (families.any((f) => f.name.toLowerCase() == id.toLowerCase()) ||
        service.broken.containsKey(id)) {
      problems = ['There is already a file for "$id".'];
      return notifyListeners();
    }
    final form = WifiForm(service.byName(base));
    final saved = service.save(
      WifiFamily(
        name: id,
        label: id,
        includes: form.family.includes,
        secureClient: form.family.secureClient,
        plainClient: form.family.plainClient,
        start: form.family.start,
        secureSetup: form.family.secureSetup,
        boardId: form.boardId,
        beforeConnect: form.family.beforeConnect,
      ),
    );
    if (saved.error) {
      problems = [saved.errorMessage];
    } else {
      _refresh();
      _show(id);
    }
    notifyListeners();
  }

  void edited() {
    final first = !unsaved.containsKey(form!.name);
    unsaved[form!.name] = form!;
    note = '';
    if (first) notifyListeners();
  }

  bool save() {
    problems = [];
    note = '';
    if (!unsaved.containsKey(form!.name)) return true;
    final saved = service.save(form!.family);
    if (saved.error) {
      problems = [saved.errorMessage];
    } else {
      unsaved.remove(form!.name);
      note = 'Saved.';
      _refresh();
    }
    notifyListeners();
    return !saved.error;
  }

  Future<void> check() async {
    if (busy || (!locked && !save())) return;
    working = 'Compiling, encrypted and not…';
    problems = [];
    note = '';
    notifyListeners();
    try {
      final found = await service.check(form!.name);
      problems = found.data ?? [found.errorMessage];
      if (problems.isEmpty) {
        note = 'It compiles. Only a real board shows whether it connects.';
      }
    } finally {
      working = '';
      notifyListeners();
    }
  }

  /// Saves everything edited. False when something could not be.
  bool saveAll() {
    var all = true;
    for (final edited in unsaved.values.toList()) {
      if (service.save(edited.family).error) {
        all = false;
      } else {
        unsaved.remove(edited.name);
      }
    }
    return all;
  }

  void _refresh() {
    families = service.all;
    problems = [...problems, ...service.broken.values];
  }

  void _show(String name) =>
      form = unsaved[name] ?? WifiForm(service.byName(name));
}
