import 'dart:convert';
import 'dart:io';

import 'package:omni_wire/domain/entities/board.dart';
import 'package:omni_wire/domain/entities/code_block.dart';
import 'package:omni_wire/domain/entities/condition_group.dart';
import 'package:omni_wire/domain/entities/connection_settings.dart';
import 'package:omni_wire/domain/entities/project.dart';
import 'package:omni_wire/domain/entities/result.dart';
import 'package:omni_wire/domain/entities/room.dart';
import 'package:omni_wire/domain/entities/wifi_family.dart';
import 'package:omni_wire/domain/entities/workflow.dart';
import 'package:omni_wire/domain/models/wifi_family_model.dart';
import 'package:omni_wire/services/boards/boards_service_imp.dart';
import 'package:omni_wire/services/code_generator/code_generator_service.dart';
import 'package:omni_wire/services/firmware/firmware_service.dart';
import 'package:omni_wire/services/wifi/wifi_service.dart';

class WifiServiceImp implements WifiService {
  WifiServiceImp({this.folder = '../connections'});

  /// The generator needs the families, so this is shared like the boards.
  static final instance = WifiServiceImp();

  static const _builtIn = ['esp32'];

  /// Relative to where the IDE runs, as the app template is.
  String folder;

  /// Only [check] needs these.
  FirmwareService? firmware;
  CodeGeneratorService? generator;

  List<WifiFamily>? _cache;
  String? _read;
  final _broken = <String, String>{};

  @override
  List<WifiFamily> get all {
    if (_cache != null && _read == folder) return _cache!;
    final families = <WifiFamily>[];
    _broken.clear();
    final directory = Directory(folder);
    if (directory.existsSync()) {
      for (final file in directory.listSync().whereType<File>()) {
        if (!file.path.endsWith('.json')) continue;
        final name = file.uri.pathSegments.last.replaceFirst('.json', '');
        try {
          families.add(
            WifiFamilyModel.fromJson(
              name,
              jsonDecode(file.readAsStringSync()) as Map<String, dynamic>,
            ),
          );
        } catch (error) {
          _broken[name] = 'Could not load ${file.path}: $error';
        }
      }
    }
    families.sort((a, b) => a.name.compareTo(b.name));
    _read = folder;
    return _cache = families;
  }

  @override
  Map<String, String> get broken {
    all; // reads them
    return _broken;
  }

  @override
  void reload() => _cache = null;

  @override
  WifiFamily byName(String name) => all.firstWhere(
    (family) => family.name == name,
    orElse: () => throw FormatException(
      _broken[name] ?? 'There is no Wi-Fi file for "$name" in $folder.',
    ),
  );

  @override
  bool builtIn(String name) => _builtIn.contains(name);

  @override
  Result<bool> save(WifiFamily family) {
    try {
      // A file name, and what a board refers to.
      if (!RegExp(r'^[a-zA-Z][a-zA-Z0-9]*$').hasMatch(family.name)) {
        return const Result(
          false,
          true,
          'The name takes letters and digits only, starting with a letter.',
        );
      }
      if (builtIn(family.name)) {
        return Result(false, true, '${family.name} is built in.');
      }
      if (family.label.trim().isEmpty || family.boardId.trim().isEmpty) {
        return const Result(false, true, 'Give it a name and a board ID.');
      }
      Directory(folder).createSync(recursive: true);
      File('$folder/${family.name}.json').writeAsStringSync(
        '${const JsonEncoder.withIndent('\t').convert(WifiFamilyModel.toJson(family))}\n',
      );
      _cache = null;
      return const Result(true, false, '');
    } catch (error) {
      return Result(false, true, 'Could not save it: $error');
    }
  }

  /// A project that waits for a switch, so that the whole connection is used.
  static Project everything(Board board) {
    final control = CodeBlock(name: 'switch_1', code: [], selections: []);
    return Project(
      name: 'check',
      path: '/check',
      board: board,
      components: [],
      controls: [],
      sections: [
        Room('check', [control]),
      ],
      workflows: [
        Workflow(
          name: 'check',
          conditions: ConditionGroup(
            conditions: [
              CodeBlock(
                name: 'switch_1 changes',
                code: ['if (app_switch_1_changed) {', '<code_block>', '}'],
                selections: [],
              ),
            ],
          ),
          actions: [
            CodeBlock(name: 'none', code: [';'], selections: []),
          ],
        ),
      ],
    );
  }

  @override
  Future<Result<List<String>>> check(String name) async {
    try {
      byName(name);
      final boards = BoardsServiceImp.instance.all
          .where((board) => board.wifi == name)
          .toList();
      if (boards.isEmpty) {
        return Result(
          ['No board uses it yet. Choose it as a board\'s Wi-Fi first.'],
          false,
          '',
        );
      }
      final problems = <String>[];
      for (final board in boards) {
        // Encrypted and not are different code, so both are compiled.
        for (final secure in [true, false]) {
          final header = generator!.connectionHeader(
            ConnectionSettings(
              wifiName: 'check',
              host: '192.168.1.10',
              username: 'check',
              password: 'check',
              secure: secure,
              caCertificate: secure ? '-----BEGIN CERTIFICATE-----' : '',
            ),
            'check',
          );
          if (header.error) return Result(null, true, header.errorMessage);
          final work = Directory.systemTemp.createTempSync('omni-check-');
          try {
            final log = <String>[];
            final built = await firmware!.build(
              everything(board),
              work.path,
              connectionHeader: header.data,
              onLog: log.add,
            );
            if (!built.error) continue;
            problems.addAll([
              '${board.label}, ${secure ? 'encrypted' : 'not encrypted'}:',
              ...log.where((line) => line.contains('error')).take(6),
              built.errorMessage,
              if (log.any((line) => line.contains('not installed')))
                'Install its compiler under Boards.',
            ]);
          } finally {
            work.deleteSync(recursive: true);
          }
        }
      }
      return Result(problems, false, '');
    } on FormatException catch (e) {
      return Result(null, true, e.message);
    } catch (e) {
      return Result(null, true, 'Could not check it: $e');
    }
  }
}
