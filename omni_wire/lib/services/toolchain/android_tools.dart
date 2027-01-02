import 'dart:io';

import 'package:omni_wire/services/toolchain/host.dart';

/// Where Google and Adoptium publish what an Android build needs.
const _googleRepository = 'https://dl.google.com/android/repository/';
const googleRepositoryIndex = '${_googleRepository}repository2-3.xml';
String jdkIndex(Host host) =>
    'https://api.adoptium.net/v3/assets/latest/17/hotspot'
    '?architecture=${host.jdkArch}&os=${host.jdkOs}'
    '&image_type=jdk&vendor=eclipse';

/// A download of part of the Android tools, with the checksum its publisher
/// gives for it.
typedef AndroidRelease = ({
  String version,
  Uri url,
  String checksum,
  bool sha256,
});

AndroidRelease jdkRelease(Object? json) {
  final asset = (json as List).first as Map<String, dynamic>;
  final package = (asset['binary'] as Map)['package'] as Map;
  return (
    version: asset['release_name'] as String,
    url: Uri.parse(package['link'] as String),
    checksum: package['checksum'] as String,
    sha256: true,
  );
}

/// The newest stable command-line tools for [host] in Google's list.
AndroidRelease commandLineToolsRelease(String xml, Host host) {
  final package = RegExp(
    r'<remotePackage path="cmdline-tools;latest">.*?</remotePackage>',
    dotAll: true,
  ).firstMatch(xml)![0]!;
  final archive = RegExp(r'<archive>.*?</archive>', dotAll: true)
      .allMatches(package)
      .map((match) => match[0]!)
      // A Mac has one for each processor; the others name none.
      .firstWhere(
        (a) =>
            a.contains('<host-os>${host.google}</host-os>') &&
            (!a.contains('<host-arch>') ||
                a.contains('<host-arch>${host.jdkArch}</host-arch>')),
      );
  String value(String tag, String from) =>
      RegExp('<$tag[^>]*>([^<]+)</$tag>').firstMatch(from)![1]!;
  final revision = RegExp(
    r'<revision>.*?</revision>',
    dotAll: true,
  ).firstMatch(package)![0]!;
  return (
    version: '${value('major', revision)}.${value('minor', revision)}',
    url: Uri.parse('$_googleRepository${value('url', archive)}'),
    checksum: value('checksum', archive),
    sha256: false,
  );
}

/// The folders of the Android tools inside the toolchain.
class AndroidPaths {
  AndroidPaths(this.root, this.host)
    : sdk = '$root/android/sdk',
      jdk = '$root/android/jdk',
      ready = File('$root/android/.omniwire-ready${host.mark}');

  final String root;
  final Host host;
  final String sdk;

  /// Where Java is unpacked.
  final String jdk;

  /// Written last, so a half-installed set does not count.
  final File ready;

  /// Java itself: inside a bundle on a Mac.
  String get javaHome => host.isMac ? '$jdk/Contents/Home' : jdk;

  String get sdkManager => host.isWindows
      // It runs through the shell, which needs backslashes.
      ? '$sdk/cmdline-tools/latest/bin/sdkmanager.bat'.replaceAll('/', r'\')
      : '$sdk/cmdline-tools/latest/bin/sdkmanager';

  String get keytool =>
      host.isWindows ? '$javaHome/bin/keytool.exe' : '$javaHome/bin/keytool';
}
