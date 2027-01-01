import 'package:flutter/foundation.dart';
import 'package:omni_wire/domain/entities/board.dart';
import 'package:omni_wire/domain/entities/wifi_family.dart';
import 'package:omni_wire/services/boards/boards_service.dart';
import 'package:omni_wire/services/toolchain/toolchain_service.dart';

/// A board as its form holds it.
class BoardForm {
  BoardForm(Board board)
    : name = board.name,
      order = board.order,
      label = board.label,
      fqbn = board.fqbn,
      indexUrl = board.indexUrl ?? '',
      wifi = board.wifi,
      analogPins = board.noAnalogWithWifi.join(', '),
      analogHint = board.analogHint,
      groups = [
        for (final MapEntry(:key, :value) in board.pins.entries)
          PinGroup(
            key,
            [for (final (pin, note) in value) '$pin: $note'].join('\n'),
          ),
      ];

  final String name;
  final int order;
  String label, fqbn, indexUrl, analogPins, analogHint;
  String? wifi;
  final List<PinGroup> groups;

  Board get board => Board(
    name: name,
    order: order,
    label: label.trim(),
    fqbn: fqbn.trim(),
    indexUrl: indexUrl.trim().isEmpty ? null : indexUrl.trim(),
    wifi: wifi,
    noAnalogWithWifi: [
      for (final pin in analogPins.split(','))
        if (pin.trim().isNotEmpty) pin.trim(),
    ],
    analogHint: analogHint.trim(),
    pins: {
      for (final group in groups)
        if (group.name.trim().isNotEmpty)
          group.name.trim(): [
            for (final line in group.pins.split('\n'))
              if (line.trim().isNotEmpty)
                (
                  line.split(':').first.trim(),
                  line.contains(':')
                      ? line.substring(line.indexOf(':') + 1).trim()
                      : '',
                ),
          ],
    },
  );
}

class PinGroup {
  PinGroup(this.name, this.pins);

  String name, pins;
}

/// The board editor: every board, and one of them open.
class BoardsViewmodel extends ChangeNotifier {
  BoardsViewmodel(
    this.service,
    this.tools, {
    required this.toolsBusy,
    this.onChanged,
    this.wifiFamilies,
  });

  final BoardsService service;
  final ToolchainService tools;

  /// Whether the tools are being updated from their own page.
  final bool Function() toolsBusy;

  /// The Wi-Fi a board can have.
  final List<WifiFamily> Function()? wifiFamilies;

  List<WifiFamily> get families => wifiFamilies?.call() ?? const [];

  /// Called when a board's file changes.
  final void Function(Board board)? onChanged;

  List<Board> boards = [];
  BoardForm? form;
  final unsaved = <String, BoardForm>{};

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
    final name = form?.name ?? boards.firstOrNull?.name;
    if (name != null) _show(name);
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
    if (boards.any((b) => b.name.toLowerCase() == id.toLowerCase())) {
      problems = ['There is already a board "$id".'];
      return notifyListeners();
    }
    final from = service.byName(base);
    final saved = service.save(
      Board(
        name: id,
        order: boards.last.order + 1,
        label: id,
        fqbn: from.fqbn,
        indexUrl: from.indexUrl,
        wifi: from.wifi,
        pins: from.pins,
        noAnalogWithWifi: from.noAnalogWithWifi,
        analogHint: from.analogHint,
      ),
    );
    if (saved.error) {
      problems = [saved.errorMessage];
    } else {
      _refresh();
      _show(id);
      note =
          'Its pins were copied from ${from.label}. Check them against the '
          'new board: Check only proves that the code compiles.';
    }
    notifyListeners();
  }

  void edited({bool redraw = false}) {
    final first = !unsaved.containsKey(form!.name);
    unsaved[form!.name] = form!;
    note = '';
    if (redraw || first) notifyListeners();
  }

  bool save() {
    problems = [];
    note = '';
    if (!unsaved.containsKey(form!.name)) return true;
    final saved = service.save(form!.board);
    if (saved.error) {
      problems = [saved.errorMessage];
    } else {
      unsaved.remove(form!.name);
      note = 'Saved.';
      _refresh();
      onChanged?.call(service.byName(form!.name));
    }
    notifyListeners();
    return !saved.error;
  }

  /// Downloads what the open board is compiled with.
  Future<void> installCompiler() async {
    if (busy || (!locked && !save())) return;
    problems = [];
    note = '';
    if (toolsBusy()) {
      problems = ['The tools are in use. Try again after it.'];
      return notifyListeners();
    }
    working = 'Downloading the compiler…';
    notifyListeners();
    try {
      final done = await tools.installCore(
        service.byName(form!.name),
        onLog: (line) {
          working = line;
          notifyListeners();
        },
      );
      if (done.error) {
        problems = [done.errorMessage];
      } else {
        note = 'The compiler is installed.';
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
      if (service.save(edited.board).error) {
        all = false;
      } else {
        unsaved.remove(edited.name);
      }
    }
    return all;
  }

  void _refresh() {
    try {
      boards = service.all;
      problems = [...problems, ...service.broken.values];
    } catch (error) {
      problems = ['$error'];
    }
  }

  void _show(String name) =>
      form = unsaved[name] ?? BoardForm(service.byName(name));
}
