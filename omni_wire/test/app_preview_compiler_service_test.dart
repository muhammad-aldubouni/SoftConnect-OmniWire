import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:omni_wire/core/services/app_preview_compiler_service.dart';
import 'package:omni_wire/core/services/app_preview_source_config.dart';
import 'package:omni_wire/presentation/viewmodels/app_builder_viewmodel.dart';

void main() {
  test('compiles the configured app builder preview', () {
    expect(
      () => AppPreviewCompilerService().compile(AppPreviewSourceConfig()),
      returnsNormally,
    );
  });

  test(
    'resolves helper widgets referenced by other source libraries',
    () async {
      final sourceDirectory = await Directory.systemTemp.createTemp(
        'omni_wire_preview_helpers_',
      );
      await File('${sourceDirectory.path}/app.dart').writeAsString('''
import 'package:flutter/material.dart';
import 'preview_controls.dart';

Widget buildPreview() => MaterialApp(home: PreviewHome());
''');
      await File('${sourceDirectory.path}/preview_controls.dart').writeAsString(
        '''
import 'package:flutter/material.dart';

class GradientHomeCard extends StatelessWidget {
  const GradientHomeCard({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Container(child: child);
}

class PreviewHome extends StatelessWidget {
  const PreviewHome({super.key});

  @override
  Widget build(BuildContext context) =>
      const GradientHomeCard(child: Text('preview'));
}
''',
      );
      addTearDown(() => sourceDirectory.delete(recursive: true));

      expect(
        () => AppPreviewCompilerService().compile(
          AppPreviewSourceConfig(
            sourceDirectory: sourceDirectory.path,
            interpretedPackages: const [],
          ),
        ),
        returnsNormally,
      );
    },
  );

  testWidgets('compiles the configured entry file and sibling Dart files', (
    tester,
  ) async {
    final preview = AppPreviewCompilerService().compile(
      AppPreviewSourceConfig(
        sourceDirectory: 'test/fixtures/app_preview',
        entryFile: 'app.dart',
        interpretedPackages: const [],
      ),
    );

    await tester.pumpWidget(preview);

    expect(find.text('Compiled from app.dart'), findsOneWidget);
    expect(find.text('Loaded a sibling source file'), findsOneWidget);
  });

  test('does not interpret external packages by default', () {
    expect(AppPreviewSourceConfig().interpretedPackages, isEmpty);
  });

  test('reports an absent preview source directory', () {
    expect(
      () => AppPreviewCompilerService().compile(
        AppPreviewSourceConfig(sourceDirectory: 'test/missing_preview'),
      ),
      throwsA(isA<FileSystemException>()),
    );
  });

  test('loads package libraries using paths from package config', () async {
    final packageRoot = await Directory.systemTemp.createTemp(
      'omni_wire_preview_package_',
    );
    final configDirectory = await Directory.systemTemp.createTemp(
      'omni_wire_package_config_',
    );
    addTearDown(() async {
      await packageRoot.delete(recursive: true);
      await configDirectory.delete(recursive: true);
    });

    final libraryDirectory = Directory('${packageRoot.path}/lib');
    final dependencyLibraryDirectory = Directory(
      '${packageRoot.path}/dependency/lib',
    );
    await libraryDirectory.create(recursive: true);
    await dependencyLibraryDirectory.create(recursive: true);
    await File('${libraryDirectory.path}/preview_label.dart').writeAsString('''
import 'package:transitive_dependency/value.dart';

String label() => transitiveValue();
''');
    await File(
      '${dependencyLibraryDirectory.path}/value.dart',
    ).writeAsString('String transitiveValue() => "preview";');
    final packageConfigFile = File(
      '${configDirectory.path}/package_config.json',
    );
    await packageConfigFile.writeAsString(
      jsonEncode({
        'configVersion': 2,
        'packages': [
          {
            'name': 'preview_dependency',
            'rootUri': packageRoot.uri.toString(),
            'packageUri': 'lib/',
          },
          {
            'name': 'transitive_dependency',
            'rootUri': packageRoot.uri.resolve('dependency/').toString(),
            'packageUri': 'lib/',
          },
        ],
      }),
    );

    final sources = AppPreviewCompilerService().loadInterpretedPackageSources(
      AppPreviewSourceConfig(
        packageConfigPath: packageConfigFile.path,
        interpretedPackages: const ['preview_dependency'],
      ),
    );

    expect(sources['preview_dependency']!.keys, contains('preview_label.dart'));
    expect(sources['transitive_dependency']!.keys, contains('value.dart'));
  });

  test(
    'loads package dependencies imported by the preview entry source',
    () async {
      final packageRoot = await Directory.systemTemp.createTemp(
        'omni_wire_preview_package_',
      );
      final configDirectory = await Directory.systemTemp.createTemp(
        'omni_wire_package_config_',
      );
      addTearDown(() async {
        await packageRoot.delete(recursive: true);
        await configDirectory.delete(recursive: true);
      });

      final libraryDirectory = Directory('${packageRoot.path}/lib');
      await libraryDirectory.create();
      await File(
        '${libraryDirectory.path}/preview_label.dart',
      ).writeAsString('String label() => "preview";');
      final packageConfigFile = File(
        '${configDirectory.path}/package_config.json',
      );
      await packageConfigFile.writeAsString(
        jsonEncode({
          'configVersion': 2,
          'packages': [
            {
              'name': 'preview_dependency',
              'rootUri': packageRoot.uri.toString(),
              'packageUri': 'lib/',
            },
          ],
        }),
      );

      final sources = AppPreviewCompilerService().loadInterpretedPackageSources(
        AppPreviewSourceConfig(
          packageConfigPath: packageConfigFile.path,
          interpretedPackages: const [],
        ),
        sourceFiles: const [
          "/// Example only: import 'package:some_legacy_package/example.dart';",
          "import 'package:preview_dependency/preview_label.dart';",
        ],
      );

      expect(sources.keys, contains('preview_dependency'));
    },
  );

  test('recompiles when a Dart file in the source folder changes', () async {
    final sourceDirectory = await Directory.systemTemp.createTemp(
      'omni_wire_preview_',
    );
    final entryFile = File('${sourceDirectory.path}/app.dart');
    await entryFile.writeAsString(_previewSource('Before edit'));

    final viewModel = AppBuilderViewModel(
      compiler: AppPreviewCompilerService(),
      sourceConfig: AppPreviewSourceConfig(
        sourceDirectory: sourceDirectory.path,
        interpretedPackages: const [],
      ),
    );
    addTearDown(() async {
      viewModel.dispose();
      await sourceDirectory.delete(recursive: true);
    });

    viewModel.start();
    final initialPreview = viewModel.preview;
    expect(initialPreview, isNotNull);

    await entryFile.writeAsString(_previewSource('After edit'));
    await Future<void>.delayed(const Duration(milliseconds: 800));

    expect(viewModel.compilationError, isNull);
    expect(viewModel.preview, isNot(same(initialPreview)));
  });
}

String _previewSource(String label) =>
    '''
import 'package:flutter/material.dart';

Widget buildPreview() {
  return MaterialApp(
    home: Scaffold(body: Text('$label')),
  );
}
''';
