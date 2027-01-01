import 'package:omni_wire/domain/entities/result.dart';
import 'package:omni_wire/domain/entities/wifi_family.dart';

abstract interface class WifiService {
  /// Every family that can be read.
  List<WifiFamily> get all;

  /// The files that could not be read, and why, by the family's name.
  Map<String, String> get broken;

  /// Reads the folder again.
  void reload();

  /// Throws when no readable file describes [name].
  WifiFamily byName(String name);

  /// Whether the family came with the IDE, and so is only looked at.
  bool builtIn(String name);

  Result<bool> save(WifiFamily family);

  /// Compiles the saved family on each board that uses it, encrypted and not.
  /// The data is what is wrong, empty when nothing is.
  Future<Result<List<String>>> check(String name);
}
