import 'package:omni_wire/services/app_previewer/app_preview_project_config.dart';
import 'package:omni_wire/services/app_previewer/app_preview_runner_service.dart';
import 'package:omni_wire/presentation/viewmodels/embedded_code_builder_viewmodel.dart';
import 'package:get_it/get_it.dart';
import 'package:omni_wire/presentation/viewmodels/ide_shell_viewmodel.dart';
import 'package:omni_wire/presentation/viewmodels/app_builder_viewmodel.dart';
import 'package:omni_wire/services/code_generator/code_generator_service.dart';
import 'package:omni_wire/services/code_generator/code_generator_service_imp.dart';
import 'package:omni_wire/services/components/component_service.dart';
import 'package:omni_wire/services/components/components_service_imp.dart';
import 'package:omni_wire/services/project/project_servcie.dart';
import 'package:omni_wire/services/project/project_service_imp.dart';
import 'package:state_shell/app_shell.dart';

final GetIt serviceContainer = GetIt.instance;

void registerServices() async {
  serviceContainer.registerLazySingleton(() => const App());
  serviceContainer.registerLazySingleton(AppPreviewRunnerService.new);
  serviceContainer.registerLazySingleton(AppPreviewProjectConfig.new);
  serviceContainer.registerLazySingleton<ComponentsService>(
    () => ComponentsServiceImp(),
  );
  serviceContainer.registerLazySingleton<CodeGeneratorService>(
    () => CodeGeneratorServiceImp(),
  );
  serviceContainer.registerLazySingleton<ProjectServcie>(
    () => ProjectServiceLinux(),
  );
  serviceContainer.registerLazySingleton(
    () => AppBuilderViewModel(
      runner: serviceContainer.get(),
      projectConfig: serviceContainer.get(),
    ),
  );

  serviceContainer.registerLazySingleton<IdeShellViewmodel>(
    () => IdeShellViewmodel(serviceContainer.get()),
  );

  serviceContainer.registerLazySingleton<EmbeddedCodeBuilderViewmodel>(
    () => EmbeddedCodeBuilderViewmodel(serviceContainer.get()),
  );
}
