import 'dart:async';
import 'dart:io';

import 'package:omni_wire/services/toolchain/toolchain.dart';

/// Tests build with the repository's tools, whatever folder the user chose in
/// the IDE. OMNIWIRE_TOOLCHAIN still wins.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  Toolchain.instance.root =
      Platform.environment['OMNIWIRE_TOOLCHAIN'] ??
      '${Directory.current.parent.path}/toolchain';
  await testMain();
}
