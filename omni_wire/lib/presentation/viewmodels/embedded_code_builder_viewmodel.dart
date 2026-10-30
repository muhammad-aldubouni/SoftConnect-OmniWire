import 'package:omni_wire/domain/entities/component.dart';
import 'package:omni_wire/domain/entities/condition_group.dart';
import 'package:omni_wire/domain/entities/workflow.dart';
import 'package:omni_wire/services/components/component_service.dart';
import 'package:state_shell/state_shell.dart';

class EmbeddedCodeBuilderViewmodel {
  Notifier<List<Component>> components = Notifier([]);
  Notifier<List<Component>> addedComponents = Notifier([]);
  Notifier<List<Workflow>> workflows = Notifier([
    Workflow(actions: [], conditions: ConditionGroup(), name: "workflow"),
    Workflow(actions: [], conditions: ConditionGroup(), name: "workflow"),
    Workflow(actions: [], conditions: ConditionGroup(), name: "workflow"),
  ]);

  var isReady = false.toNotifier<bool>();
  final ComponentsService service;
  EmbeddedCodeBuilderViewmodel(this.service) {
    init();
  }

  void addComponent(Component comp) =>
      addedComponents.update((value) => [...value, comp.getCopy("")]);

  Future<void> init() async {
    await Future.delayed(.5.seconds); // for making things clear for user
    var res = service.getComponents();
    if (!res.error) {
      components.update((_) => res.data ?? []);
    } else {
      showError();
    }
    isReady.update((data) => true);
  }

  void showError() {}
}
