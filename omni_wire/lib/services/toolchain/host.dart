import 'dart:ffi';
import 'dart:io';

/// The computers the IDE runs on, and what each publisher calls them.
enum Host {
  linux('linux', 'linux', 'amd64', 'Linux_64bit.tar.gz', 'linux', 'x64'),
  windows('windows', 'windows', 'amd64', 'Windows_64bit.zip', 'windows', 'x64'),
  mac('macos', 'darwin', 'amd64', 'macOS_64bit.tar.gz', 'macosx', 'x64'),
  macArm('macos', 'darwin', 'arm64', 'macOS_ARM64.tar.gz', 'macosx', 'arm64');

  const Host(
    this.flutter,
    this.goOs,
    this.goArch,
    this.arduino,
    this.google,
    this.dartArch,
  );

  /// Also the desktop target `flutter precache` takes.
  final String flutter;
  final String goOs;
  final String goArch;

  /// How the name of arduino-cli's download ends.
  final String arduino;
  final String google;
  final String dartArch;

  String get jdkOs => isMac ? 'mac' : flutter;
  String get jdkArch => this == macArm ? 'aarch64' : 'x64';

  bool get isWindows => this == windows;
  bool get isMac => this == mac || this == macArm;

  /// Added to the files that mark a tool installed, so a folder brought from
  /// another system does not count as ready. Linux had them first.
  String get mark => this == linux ? '' : '-$name';

  // shortcut: ARM Linux and ARM Windows get the x64 tools, Flutter publishes
  // no others for them.
  static Host get current => Platform.isWindows
      ? windows
      : !Platform.isMacOS
      ? linux
      : Abi.current() == Abi.macosArm64
      ? macArm
      : mac;
}
