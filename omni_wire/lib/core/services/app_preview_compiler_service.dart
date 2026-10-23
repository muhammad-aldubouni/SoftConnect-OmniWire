import 'dart:convert';
import 'dart:io';

import 'package:dart_eval/dart_eval.dart';
import 'package:dart_eval/dart_eval_bridge.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_eval/flutter_eval.dart';
import 'package:omni_wire/core/services/app_preview_bridge.dart';
import 'package:omni_wire/core/services/app_preview_source_config.dart';

class AppPreviewCompilerService {
  Stream<FileSystemEvent> watchSource(AppPreviewSourceConfig config) =>
      Directory(config.sourceDirectory).watch(recursive: true);

  Widget compile(AppPreviewSourceConfig config) {
    final directory = Directory(config.sourceDirectory).absolute;
    if (!directory.existsSync()) {
      throw FileSystemException(
        'App preview source directory does not exist',
        directory.path,
      );
    }

    final sourceFiles = <String, String>{};
    for (final entity in directory.listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) {
        continue;
      }
      final relativePath = entity.path
          .substring(directory.path.length + 1)
          .replaceAll(r'\', '/');
      final packagePath = _packagePath(config.sourceDirectory, relativePath);
      sourceFiles[packagePath] = entity.readAsStringSync();
    }

    final entryPath = _packagePath(config.sourceDirectory, config.entryFile);
    if (!sourceFiles.containsKey(entryPath)) {
      throw FileSystemException(
        'App preview entry file was not found',
        '${directory.path}/${config.entryFile}',
      );
    }

    final entryLibrary = 'package:${config.packageName}/$entryPath';
    final compiler = Compiler()
      ..addPlugin(flutterEvalPlugin)
      ..addPlugin(AppPreviewBridgePlugin());
    compiler.addSource(
      DartSource('dart:developer', '''
library dart.developer;

class Flow {
  const Flow(this.id);

  final int id;

  static Flow begin({int? id}) => Flow(id ?? 0);
  static Flow step(int id) => Flow(id);
  static Flow end(int id) => Flow(id);
}

class Timeline {
  static T timeSync<T>(
    String name,
    T Function() function, {
    Flow? flow,
  }) => function();
}
'''),
    );
    compiler.addSource(
      DartSource('package:flutter/semantics.dart', 'library semantics;'),
    );
    compiler.addSource(
      DartSource('package:flutter/physics.dart', '''
library physics;

import 'dart:math' as math;

class Tolerance {
  const Tolerance({
    this.distance = 0.001,
    this.time = 0.001,
    this.velocity = 0.001,
  });

  static const Tolerance defaultTolerance = Tolerance();

  final double distance;
  final double time;
  final double velocity;
}

class Simulation {
  const Simulation({this.tolerance = Tolerance.defaultTolerance});

  final Tolerance tolerance;
}

class SpringDescription {
  const SpringDescription({
    required this.mass,
    required this.stiffness,
    required this.damping,
  });

  factory SpringDescription.withDurationAndBounce({
    Duration duration = const Duration(milliseconds: 500),
    double bounce = 0,
  }) {
    final seconds = duration.inMilliseconds / 1000;
    final stiffness =
        (4 * math.pi * math.pi) / (seconds * seconds);
    final dampingRatio = bounce > 0 ? 1 - bounce : 1 / (bounce + 1);
    return SpringDescription(
      mass: 1,
      stiffness: stiffness,
      damping: dampingRatio * 2 * math.sqrt(stiffness),
    );
  }

  final double mass;
  final double stiffness;
  final double damping;
}

class SpringSimulation extends Simulation {
  const SpringSimulation(
    this.spring,
    this.start,
    this.end,
    this.velocity, {
    this.snapToEnd = false,
    super.tolerance,
  });

  final SpringDescription spring;
  final double start;
  final double end;
  final double velocity;
  final bool snapToEnd;
}

class ClampedSimulation extends Simulation {
  const ClampedSimulation(
    this.simulation, {
    this.xMin = double.negativeInfinity,
    this.xMax = double.infinity,
    this.dxMin = double.negativeInfinity,
    this.dxMax = double.infinity,
  });

  final Simulation simulation;
  final double xMin;
  final double xMax;
  final double dxMin;
  final double dxMax;
}
'''),
    );
    compiler.entrypoints.addAll(
      sourceFiles.keys.map((path) => 'package:${config.packageName}/$path'),
    );
    final packages = <String, Map<String, String>>{
      config.packageName: sourceFiles,
      ...loadInterpretedPackageSources(config, sourceFiles: sourceFiles.values),
    };
    final program = compiler.compile(packages);
    final runtime = Runtime.ofProgram(program)
      ..addPlugin(flutterEvalPlugin)
      ..addPlugin(AppPreviewBridgePlugin());
    final result = runtime.executeLib(entryLibrary, config.entryFunction);

    if (result is! $Value || result.$value is! Widget) {
      throw StateError(
        '${config.entryFunction} in ${config.entryFile} must return a Flutter Widget.',
      );
    }

    return result.$value as Widget;
  }

  @visibleForTesting
  Map<String, Map<String, String>> loadInterpretedPackageSources(
    AppPreviewSourceConfig config, {
    Iterable<String> sourceFiles = const [],
  }) {
    if (config.interpretedPackages.contains(config.packageName)) {
      throw ArgumentError.value(
        config.packageName,
        'interpretedPackages',
        'Cannot interpret the host application as an external package.',
      );
    }
    if (config.interpretedPackages.isEmpty &&
        (!config.includeTransitivePackageImports || sourceFiles.isEmpty)) {
      return {};
    }

    final packageConfigFile = File(config.packageConfigPath).absolute;
    if (!packageConfigFile.existsSync()) {
      throw FileSystemException(
        'Dart package configuration was not found',
        packageConfigFile.path,
      );
    }

    final packageConfig =
        jsonDecode(packageConfigFile.readAsStringSync())
            as Map<String, dynamic>;
    final entries = packageConfig['packages'] as List<dynamic>;
    final packageEntries = {
      for (final entry in entries)
        (entry as Map<String, dynamic>)['name'] as String: entry,
    };

    final packageNames = <String>[
      ...config.interpretedPackages,
      if (config.includeTransitivePackageImports)
        ..._packageImports(sourceFiles),
    ];
    final packages = <String, Map<String, String>>{};
    final pendingPackages = List<String>.of(packageNames);
    while (pendingPackages.isNotEmpty) {
      final packageName = pendingPackages.removeAt(0);
      if (packages.containsKey(packageName) ||
          packageName == 'flutter' ||
          packageName == config.packageName) {
        continue;
      }

      final entry = packageEntries[packageName];
      if (entry == null) {
        throw StateError(
          'Package "$packageName" is missing from '
          '${packageConfigFile.path}. Run "flutter pub get" and verify '
          'interpretedPackages in AppPreviewSourceConfig.',
        );
      }

      final packageRootUri = packageConfigFile.uri.resolve(
        entry['rootUri'] as String,
      );
      final rootUri = packageRootUri.replace(
        path: packageRootUri.path.endsWith('/')
            ? packageRootUri.path
            : '${packageRootUri.path}/',
      );
      final packageUri = rootUri.resolve(entry['packageUri'] as String);
      final packageDirectory = Directory.fromUri(packageUri);
      if (!packageDirectory.existsSync()) {
        throw FileSystemException(
          'Package source directory was not found for "$packageName"',
          packageDirectory.path,
        );
      }

      final packageSources = <String, String>{};
      for (final entity in packageDirectory.listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) {
          continue;
        }
        final normalizedDirectory = packageDirectory.path
            .replaceAll(r'\', '/')
            .replaceAll(RegExp(r'/+$'), '');
        final relativePath = entity.path
            .replaceAll(r'\', '/')
            .substring(normalizedDirectory.length + 1);
        packageSources[relativePath] = entity.readAsStringSync();
      }
      if (packageSources.isEmpty) {
        throw StateError(
          'No Dart source files were found for package "$packageName" at '
          '${packageDirectory.path}.',
        );
      }
      packages[packageName] = packageSources;
      if (config.includeTransitivePackageImports) {
        pendingPackages.addAll(_packageImports(packageSources.values));
      }
    }

    return packages;
  }

  Set<String> _packageImports(Iterable<String> sources) {
    final packageImportPattern = RegExp(
      r'''^\s*(?:import|export|part)\s+['"]package:([^/\'"]+)/''',
      multiLine: true,
    );
    return {
      for (final source in sources)
        for (final match in packageImportPattern.allMatches(source))
          match.group(1)!,
    };
  }

  String _packagePath(String sourceDirectory, String relativePath) {
    final normalizedDirectory = sourceDirectory
        .replaceAll(r'\', '/')
        .replaceAll(RegExp(r'^/+|/+$'), '');
    final packageDirectory = normalizedDirectory.startsWith('lib/')
        ? normalizedDirectory.substring(4)
        : normalizedDirectory;
    return '$packageDirectory/$relativePath';
  }
}
