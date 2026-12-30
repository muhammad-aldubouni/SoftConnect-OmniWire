import 'dart:convert';
import 'dart:io';

import 'package:omni_wire/domain/entities/component.dart';
import 'package:omni_wire/domain/entities/result.dart';
import 'package:omni_wire/domain/models/component_model.dart';
import 'package:omni_wire/services/components/component_service.dart';

class ComponentsServiceImp implements ComponentsService {
  String componentPath =
      "/home/muhammad/Documents/SoftConnect-OmniWire/components/";

  @override
  Result<List<Component>> getComponents() {
    var reading = componentPath;
    try {
      final files =
          Directory(componentPath)
              .listSync()
              .whereType<File>()
              .where((file) => file.path.endsWith('.json'))
              .toList()
            ..sort((a, b) => a.path.compareTo(b.path));
      final components = <Component>[];
      for (final file in files) {
        reading = file.path;
        final json =
            jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
        final component = ComponentModel.fromJson(json).toEntity();
        // Without it, two instances would share variable names.
        if (!component.componentName.endsWith('_<id>')) {
          throw const FormatException('component_name must end with _<id>');
        }
        components.add(component);
      }
      return Result(components, false, "");
    } catch (e) {
      return Result(null, true, 'Could not load $reading: $e');
    }
  }
}
