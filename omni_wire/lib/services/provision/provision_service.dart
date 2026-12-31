import 'package:omni_wire/domain/entities/connection_settings.dart';
import 'package:omni_wire/domain/entities/result.dart';

/// Sets up a project's broker so that only the Wi-Fi has to be typed.
abstract interface class ProvisionService {
  /// Makes the logins that are missing, starts the broker and gives the app its
  /// login. The data is how the board connects, without the Wi-Fi; it can come
  /// with an error when only the broker did not start.
  Future<Result<ConnectionSettings>> ensureReady(String projectDirectory);

  /// The user stopped the broker: leave it stopped until they start it.
  void pause(String projectDirectory);
  void resume(String projectDirectory);

  /// Told when a broker started here stops by itself.
  set onExit(void Function(String output) listener);
}
