import 'package:omni_wire/domain/entities/component.dart';
import 'package:omni_wire/domain/entities/component_draft.dart';
import 'package:omni_wire/domain/entities/result.dart';

abstract interface class ComponentsService {
  Result<List<Component>> getComponents();

  /// Whether the component came with the IDE, and so is only looked at.
  bool builtIn(String name);

  /// Makes [name] as a copy of [base], or as an empty one.
  Result<String> create(String name, {String? base});

  Result<ComponentDraft> load(String name);

  Result<bool> save(ComponentDraft draft);

  /// Compiles the saved component for each board it supports. The data is
  /// what is wrong, empty when nothing is.
  Future<Result<List<String>>> check(String name);
}
