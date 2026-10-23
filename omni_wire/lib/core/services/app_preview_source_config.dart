class AppPreviewSourceConfig {
  AppPreviewSourceConfig({
    this.sourceDirectory = 'lib/core/app_builder',
    this.packageName = 'omni_wire',
    this.entryFile = 'app.dart',
    this.entryFunction = 'buildPreview',
    this.packageConfigPath = '.dart_tool/package_config.json',
    this.includeTransitivePackageImports = true,
    this.interpretedPackages = const [],
  });

  String sourceDirectory;
  String packageName;
  String entryFile;
  String entryFunction;
  String packageConfigPath;
  bool includeTransitivePackageImports;
  List<String> interpretedPackages;
}
