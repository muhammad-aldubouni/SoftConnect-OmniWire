/// What a project's app can be built for.
enum AppTarget {
  web('Web'),
  linux('Linux desktop'),
  android('Android'),
  windows('Windows desktop'),
  mac('macOS desktop'),
  ios('iOS');

  const AppTarget(this.label);

  final String label;
}

/// How an exported app introduces itself.
class AppExportSettings {
  const AppExportSettings({
    this.name = '',
    this.appId = '',
    this.version = '1.0.0',
    this.build = '1',
    this.iconPath = '',
  });

  final String name;

  /// Tells this app apart from others on a phone or computer.
  final String appId;
  final String version;

  /// Must grow with every version a phone is to accept as an update.
  final String build;

  /// A square PNG, or empty to keep Flutter's.
  final String iconPath;

  /// What stops an export with these settings, or null.
  String? get problem {
    // Written into XML, HTML, JSON and C++ as it is.
    if (name.trim().isEmpty ||
        name.length > 50 ||
        RegExp(r'["\\$<>&\x00-\x1f]|^[@?]').hasMatch(name)) {
      return 'Enter an app name of up to 50 characters, without " \\ \$ < > &.';
    }
    if (!RegExp(r'^[a-z][a-z0-9_]*(\.[a-z][a-z0-9_]*)+$').hasMatch(appId)) {
      return 'Enter an app ID like com.yourname.home, in small letters.';
    }
    if (!RegExp(r'^\d{1,4}\.\d{1,4}\.\d{1,4}$').hasMatch(version)) {
      return 'Enter the version as three numbers, like 1.0.0.';
    }
    if (!RegExp(r'^[1-9]\d{0,8}$').hasMatch(build)) {
      return 'Enter the build number as a whole number from 1.';
    }
    return null;
  }
}
