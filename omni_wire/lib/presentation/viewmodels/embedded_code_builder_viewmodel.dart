import 'package:flutter/foundation.dart';
import 'package:omni_wire/core/enums/logical_operation.dart';
import 'package:omni_wire/domain/entities/code_block.dart';
import 'package:omni_wire/domain/entities/component.dart';
import 'package:omni_wire/services/components/component_updates.dart';
import 'package:omni_wire/domain/entities/condition_group.dart';
import 'package:omni_wire/domain/entities/project.dart';
import 'package:omni_wire/domain/entities/selection.dart';
import 'package:omni_wire/domain/entities/workflow.dart';
import 'package:omni_wire/presentation/viewmodels/ide_shell_viewmodel.dart';
import 'package:omni_wire/presentation/viewmodels/notifications_viewmodel.dart';
import 'package:omni_wire/domain/entities/app_controls.dart';
import 'package:omni_wire/services/app_project/app_project_service.dart';
import 'package:omni_wire/services/components/component_service.dart';

/// Edits the open project. Every change is saved at once.
class EmbeddedCodeBuilderViewmodel extends ChangeNotifier {
  EmbeddedCodeBuilderViewmodel(
    this.service,
    this.shell,
    this.notices,
    this.apps,
  ) {
    shell.addListener(notifyListeners);
    reload();
  }

  final ComponentsService service;
  final AppProjectService apps;
  final IdeShellViewmodel shell;

  /// Component templates that can be added to a project.
  List<Component> library = [];

  final NotificationsViewmodel notices;

  /// Why the components could not be loaded, empty when they could.
  String loadError = '';

  Project? get project => shell.currentProject;

  /// What the app's controls can start a workflow with.
  List<CodeBlock> get appTriggers {
    final directory = shell.projectService.projectDirectory;
    final app = directory == null ? null : apps.findApp(directory);
    if (app == null) return [];
    // Read each time, so an edit to the file shows without a restart.
    final result = apps.controlTriggers(app);
    if (result.error) {
      // Later: this is asked for while the screen is being built.
      Future.microtask(() => notices.error(result.errorMessage));
      return [];
    }
    return controlTriggers(project!, result.data!);
  }

  List<Component> get available => [
    for (final component in library)
      if (component.boards.containsKey(project?.board.name)) component,
  ];

  /// Reads the library again, after it was changed.
  void reload() {
    final result = service.getComponents();
    library = result.data ?? [];
    loadError = result.errorMessage;
    notifyListeners();
  }

  /// The project's components the library has another version of.
  List<ComponentUpdate> get updates =>
      project == null ? [] : componentUpdates(project!, library);

  void updateComponent(ComponentUpdate update) {
    applyComponentUpdate(project!, update);
    _changed();
  }

  void addComponent(Component template) {
    // One past the highest number in use, so variable names never repeat.
    var highest = 0;
    for (final component in project!.components) {
      final number = int.tryParse(component.componentName.split('_').last) ?? 0;
      if (number > highest) highest = number;
    }
    project!.components.add(template.getCopy('${highest + 1}'));
    _changed();
  }

  void removeComponent(Component component) {
    final names = {
      for (final block in [...component.triggers, ...component.actions])
        block.name,
    };
    bool uses(Object? node) => switch (node) {
      CodeBlock block => names.contains(block.name),
      ConditionGroup group => group.conditions.any(uses),
      _ => false,
    };
    final inUse = project!.workflows.any(
      (workflow) => uses(workflow.conditions) || workflow.actions.any(uses),
    );
    if (inUse) {
      notices.error(
        '${component.componentName} is used in a workflow. Remove it there first.',
      );
      return;
    }
    project!.components.remove(component);
    _changed();
  }

  void addWorkflow() {
    project!.workflows.add(
      Workflow(
        actions: [],
        conditions: ConditionGroup(),
        name: 'workflow ${project!.workflows.length + 1}',
      ),
    );
    _changed();
  }

  void removeWorkflow(Workflow workflow) {
    project!.workflows.remove(workflow);
    _changed();
  }

  // Each use gets its own copy, so its values can differ.
  void addCondition(ConditionGroup group, CodeBlock trigger) {
    group.conditions.add(trigger.getCopy(''));
    _changed();
  }

  void addAction(Workflow workflow, CodeBlock action) {
    workflow.actions.add(action.getCopy(''));
    _changed();
  }

  void addGroup(ConditionGroup parent) {
    parent.conditions.add(ConditionGroup());
    _changed();
  }

  void removeCondition(ConditionGroup parent, Object? child) {
    parent.conditions.remove(child);
    _changed();
  }

  void removeAction(Workflow workflow, CodeBlock action) {
    workflow.actions.remove(action);
    _changed();
  }

  void toggleOperation(ConditionGroup group) {
    group.operation = group.operation == LogicalOperation.and
        ? LogicalOperation.or
        : LogicalOperation.and;
    _changed();
  }

  void setValue(Selection selection, String value) {
    selection.value = value;
    _changed();
  }

  void _changed() {
    final result = shell.saveProject();
    if (result.error) notices.error(result.errorMessage);
    notifyListeners();
  }

  @override
  void dispose() {
    shell.removeListener(notifyListeners);
    super.dispose();
  }
}
