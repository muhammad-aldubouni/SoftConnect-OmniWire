import 'package:omni_wire/presentation/viewmodels/controls_viewmodel.dart';
import 'package:omni_wire/presentation/viewmodels/boards_viewmodel.dart';
import 'package:omni_wire/presentation/viewmodels/components_viewmodel.dart';
import 'package:omni_wire/services/boards/boards_service.dart';
import 'package:omni_wire/presentation/viewmodels/wifi_viewmodel.dart';
import 'package:omni_wire/services/wifi/wifi_service.dart';
import 'package:omni_wire/services/wifi/wifi_service_imp.dart';
import 'package:omni_wire/services/boards/boards_service_imp.dart';
import 'package:omni_wire/services/controls/control_service.dart';
import 'package:omni_wire/services/controls/control_service_imp.dart';
import 'package:state_shell/material.dart' show ThemeMode;
import 'package:omni_wire/presentation/viewmodels/appearance_viewmodel.dart';
import 'package:omni_wire/services/appearance/appearance_service.dart';
import 'package:omni_wire/services/appearance/appearance_service_imp.dart';
import 'package:omni_wire/services/provision/provision_service.dart';
import 'package:omni_wire/services/provision/provision_service_imp.dart';
import 'package:omni_wire/presentation/viewmodels/broker_viewmodel.dart';
import 'package:omni_wire/services/broker/broker_service.dart';
import 'package:omni_wire/services/broker/broker_service_imp.dart';
import 'package:omni_wire/services/app_previewer/app_preview_project_config.dart';
import 'package:omni_wire/services/app_previewer/app_preview_runner_service.dart';
import 'package:omni_wire/presentation/viewmodels/embedded_code_builder_viewmodel.dart';
import 'package:get_it/get_it.dart';
import 'package:omni_wire/presentation/viewmodels/connection_viewmodel.dart';
import 'package:omni_wire/services/connection/connection_service.dart';
import 'package:omni_wire/services/connection/connection_service_imp.dart';
import 'package:omni_wire/presentation/viewmodels/designer_viewmodel.dart';
import 'package:omni_wire/services/app_project/app_project_service.dart';
import 'package:omni_wire/services/app_project/app_project_service_imp.dart';
import 'package:omni_wire/presentation/viewmodels/notifications_viewmodel.dart';
import 'package:omni_wire/presentation/viewmodels/firmware_viewmodel.dart';
import 'package:omni_wire/services/firmware/firmware_service.dart';
import 'package:omni_wire/services/firmware/firmware_service_imp.dart';
import 'package:omni_wire/presentation/viewmodels/ide_shell_viewmodel.dart';
import 'package:omni_wire/presentation/viewmodels/app_builder_viewmodel.dart';
import 'package:omni_wire/services/code_generator/code_generator_service.dart';
import 'package:omni_wire/services/code_generator/code_generator_service_imp.dart';
import 'package:omni_wire/services/components/component_service.dart';
import 'package:omni_wire/services/components/components_service_imp.dart';
import 'package:omni_wire/services/project/project_servcie.dart';
import 'package:omni_wire/services/project/project_service_imp.dart';
import 'package:state_shell/app_shell.dart';

import 'package:omni_wire/presentation/viewmodels/export_viewmodel.dart';
import 'package:omni_wire/services/export/export_service.dart';
import 'package:omni_wire/services/export/export_service_imp.dart';

import 'package:omni_wire/presentation/viewmodels/live_deploy_viewmodel.dart';
import 'package:omni_wire/services/deploy/deploy_service.dart';
import 'package:omni_wire/services/deploy/deploy_service_imp.dart';
import 'package:omni_wire/presentation/viewmodels/toolchain_viewmodel.dart';
import 'package:omni_wire/services/toolchain/toolchain_service.dart';
import 'package:omni_wire/services/toolchain/toolchain_service_imp.dart';

import 'package:omni_wire/presentation/viewmodels/app_export_viewmodel.dart';
import 'package:omni_wire/services/app_export/app_export_service.dart';
import 'package:omni_wire/services/app_export/app_export_service_imp.dart';

final GetIt serviceContainer = GetIt.instance;

void registerServices() async {
  serviceContainer.registerLazySingleton<ControlService>(
    () => ControlServiceImp(
      serviceContainer.get(),
      serviceContainer.get(),
      serviceContainer.get(),
      serviceContainer.get(),
    ),
  );
  serviceContainer.registerLazySingleton(
    () => ControlsViewmodel(
      serviceContainer.get(),
      AppPreviewRunnerService(),
      serviceContainer.get(),
    ),
  );
  serviceContainer.registerLazySingleton<AppearanceService>(
    AppearanceServiceImp.new,
  );
  serviceContainer.registerLazySingleton(
    () => AppearanceViewmodel(
      serviceContainer.get(),
      useTheme: (theme) {
        final app = serviceContainer.get<App>();
        switch (theme) {
          case ThemeMode.system:
            app.useSystemTheme();
          case ThemeMode.light:
            app.useLightTheme();
          case ThemeMode.dark:
            app.useDarkTheme();
        }
      },
    ),
  );
  serviceContainer.registerLazySingleton<ToolchainService>(
    ToolchainServiceImp.new,
  );
  serviceContainer.registerLazySingleton(
    () => ToolchainViewmodel(
      serviceContainer.get(),
      inUse: () =>
          serviceContainer.get<AppPreviewRunnerService>().isRunning ||
          serviceContainer.get<FirmwareViewmodel>().busy ||
          serviceContainer.get<AppExportViewmodel>().busy ||
          serviceContainer.get<BoardsViewmodel>().busy ||
          serviceContainer.get<ComponentsViewmodel>().busy ||
          serviceContainer.get<WifiViewmodel>().busy ||
          serviceContainer.get<ControlsViewmodel>().busy ||
          serviceContainer.get<ControlsViewmodel>().runner.isRunning,
    ),
  );
  serviceContainer.registerLazySingleton<AppExportService>(
    () => AppExportServiceImp(serviceContainer.get()),
  );
  serviceContainer.registerLazySingleton(
    () => AppExportViewmodel(
      serviceContainer.get(),
      serviceContainer.get(),
      serviceContainer.get(),
      serviceContainer.get(),
    ),
  );
  serviceContainer.registerLazySingleton<ExportService>(ExportServiceImp.new);
  serviceContainer.registerLazySingleton(
    () => ExportViewmodel(
      serviceContainer.get(),
      serviceContainer.get(),
      serviceContainer.get(),
      serviceContainer.get(),
    ),
  );
  serviceContainer.registerLazySingleton<DeployService>(
    () => DeployServiceImp(serviceContainer.get()),
  );
  serviceContainer.registerLazySingleton(
    () => LiveDeployViewmodel(
      serviceContainer.get(),
      serviceContainer.get(),
      serviceContainer.get(),
      serviceContainer.get(),
    ),
  );
  serviceContainer.registerLazySingleton(() => const App());
  serviceContainer.registerLazySingleton(NotificationsViewmodel.new);
  serviceContainer.registerLazySingleton(AppPreviewRunnerService.new);
  serviceContainer.registerLazySingleton(AppPreviewProjectConfig.new);
  serviceContainer.registerLazySingleton<AppProjectService>(
    () => AppProjectServiceImp(serviceContainer.get()),
  );
  serviceContainer.registerLazySingleton<ComponentsService>(
    () => ComponentsServiceImp(serviceContainer.get()),
  );
  serviceContainer.registerLazySingleton<WifiService>(
    () => WifiServiceImp.instance
      ..firmware = serviceContainer.get()
      ..generator = serviceContainer.get(),
  );
  serviceContainer.registerLazySingleton(
    () => WifiViewmodel(serviceContainer.get()),
  );
  serviceContainer.registerLazySingleton<BoardsService>(
    () => BoardsServiceImp.instance,
  );
  serviceContainer.registerLazySingleton(
    () => BoardsViewmodel(
      serviceContainer.get(),
      serviceContainer.get(),
      toolsBusy: () =>
          serviceContainer.get<ToolchainViewmodel>().busy ||
          serviceContainer.get<FirmwareViewmodel>().busy ||
          serviceContainer.get<ComponentsViewmodel>().busy ||
          serviceContainer.get<WifiViewmodel>().busy ||
          serviceContainer.get<ControlsViewmodel>().busy,
      onChanged: serviceContainer.get<IdeShellViewmodel>().boardChanged,
      wifiFamilies: () => serviceContainer.get<WifiService>().all,
    ),
  );
  serviceContainer.registerLazySingleton(
    () => ComponentsViewmodel(
      serviceContainer.get(),
      serviceContainer.get(),
      onChanged: () =>
          serviceContainer.get<EmbeddedCodeBuilderViewmodel>().reload(),
    ),
  );
  serviceContainer.registerLazySingleton<CodeGeneratorService>(
    () => CodeGeneratorServiceImp(),
  );
  serviceContainer.registerLazySingleton<FirmwareService>(
    () => FirmwareServiceImp(serviceContainer.get()),
  );
  serviceContainer.registerLazySingleton(
    () => FirmwareViewmodel(
      serviceContainer.get(),
      serviceContainer.get(),
      serviceContainer.get(),
      serviceContainer.get(),
      serviceContainer.get(),
      serviceContainer.get(),
      serviceContainer.get(),
      provision: serviceContainer.get(),
    ),
  );
  serviceContainer.registerLazySingleton<ConnectionService>(
    ConnectionServiceImp.new,
  );
  serviceContainer.registerLazySingleton(
    () => ConnectionViewmodel(
      serviceContainer.get(),
      serviceContainer.get(),
      serviceContainer.get(),
      serviceContainer.get(),
      onSaved: serviceContainer.get<BrokerViewmodel>().prepare,
    ),
  );
  serviceContainer.registerLazySingleton<BrokerService>(BrokerServiceImp.new);
  serviceContainer.registerLazySingleton<ProvisionService>(
    () => ProvisionServiceImp(
      serviceContainer.get(),
      serviceContainer.get(),
      addresses: localAddresses,
    ),
  );
  serviceContainer.registerLazySingleton(
    () => BrokerViewmodel(
      serviceContainer.get(),
      serviceContainer.get(),
      serviceContainer.get(),
      serviceContainer.get(),
      serviceContainer.get(),
      serviceContainer.get(),
      serviceContainer.get(),
    ),
  );
  serviceContainer.registerLazySingleton<ProjectServcie>(
    () => ProjectServiceLinux(),
  );
  serviceContainer.registerLazySingleton(
    () => AppBuilderViewModel(
      runner: serviceContainer.get(),
      projectConfig: serviceContainer.get(),
      projectService: serviceContainer.get(),
      appProjects: serviceContainer.get(),
      prepare: (folder) =>
          serviceContainer.get<BrokerViewmodel>().prepare(folder),
      shell: serviceContainer.get(),
    ),
  );

  serviceContainer.registerLazySingleton(
    () => DesignerViewmodel(
      serviceContainer.get(),
      serviceContainer.get(),
      serviceContainer.get(),
    ),
  );

  serviceContainer.registerLazySingleton<IdeShellViewmodel>(
    () => IdeShellViewmodel(serviceContainer.get()),
  );

  serviceContainer.registerLazySingleton<EmbeddedCodeBuilderViewmodel>(
    () => EmbeddedCodeBuilderViewmodel(
      serviceContainer.get(),
      serviceContainer.get(),
      serviceContainer.get(),
      serviceContainer.get(),
    ),
  );
}
