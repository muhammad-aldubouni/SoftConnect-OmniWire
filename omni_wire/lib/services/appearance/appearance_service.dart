import 'package:omni_wire/domain/entities/appearance_settings.dart';
import 'package:omni_wire/domain/entities/result.dart';

abstract class AppearanceService {
  Result<AppearanceSettings> load();

  Result<bool> save(AppearanceSettings settings);
}
