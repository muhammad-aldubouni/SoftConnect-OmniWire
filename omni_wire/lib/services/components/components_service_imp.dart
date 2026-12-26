import 'dart:convert';
import 'dart:io';

import 'package:omni_wire/domain/entities/component.dart';
import 'package:omni_wire/domain/entities/result.dart';
import 'package:omni_wire/domain/models/component_model.dart';
import 'package:omni_wire/services/components/component_service.dart';

class ComponentsServiceImp implements ComponentsService {
  String componentPath =
      "/home/muhammad/Documents/SoftConnect-OmniWire/components/";

  List<Map<String, dynamic>> _fetchComponents() {
    List<Map<String, dynamic>> components = [];
    var componentFiles = Directory(componentPath);
    componentFiles.listSync().forEach((file) {
      if (file is File) {
        components.add(
          jsonDecode(file.readAsStringSync()) as Map<String, dynamic>,
        );
      }
    });
    return components;
  }

  @override
  Result<List<Component>> getComponents() {
    List<Component> components = [];

    try {
      _fetchComponents().forEach((e) {
        components.add(ComponentModel.fromJson(e).toEntity());
      });
      return Result(components, false, "");
    } catch (e) {
      return Result(null, true, e.toString());
    }
  }
}
