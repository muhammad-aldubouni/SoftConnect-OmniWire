import 'package:omni_wire/domain/entities/code_block.dart';
import 'package:omni_wire/domain/entities/result.dart';
import 'package:omni_wire/domain/entities/room.dart';

abstract interface class AppProjectService {
  /// The folder of the project's own Flutter app, made from the template the
  /// first time it is asked for. An existing app is never changed.
  Future<Result<String>> ensureApp(String projectDirectory);

  /// The app's folder, or null when it has not been made yet.
  String? findApp(String projectDirectory);

  /// The name the project's app publishes under.
  Result<String> deviceName(String projectDirectory);

  /// The kinds of control the app can draw, each as a code block.
  Result<List<CodeBlock>> controlTypes(String appDirectory);

  /// Gives the app a login to use when its user has not typed one; none when
  /// [address] is null.
  Result<bool> writeLogin(
    String appDirectory,
    String? address,
    String username,
    String password,
  );

  /// Gives the app its rooms, controls and settings, in `assets/screen.json`.
  Result<bool> writeScreen(
    String appDirectory,
    List<Room> rooms, [
    CodeBlock? appearance,
  ]);
}
