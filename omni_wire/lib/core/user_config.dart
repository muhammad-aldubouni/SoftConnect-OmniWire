import 'dart:io';

/// A file of this user's IDE settings, apart from any project.
File userConfigFile(String name) {
  final config =
      Platform.environment['XDG_CONFIG_HOME'] ??
      '${Platform.environment['HOME']}/.config';
  return File('$config/omniwire/$name');
}
