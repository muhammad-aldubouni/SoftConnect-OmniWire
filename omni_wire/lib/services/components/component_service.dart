import 'package:omni_wire/domain/entities/component.dart';
import 'package:omni_wire/domain/entities/result.dart';

abstract interface class ComponentsService {
  Result<List<Component>> getComponents();
}
