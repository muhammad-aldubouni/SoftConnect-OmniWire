import "package:omni_wire/core/services_registeration.dart";
import "package:omni_wire/core/themeing/themes.dart";
import "package:omni_wire/presentation/views/ide_shell.dart";
import "package:flutter_localizations/flutter_localizations.dart"
    as flutter_localizations;
import "package:state_shell/app_shell.dart";
import "package:state_shell/material.dart";

void startApp() async {
  WidgetsFlutterBinding.ensureInitialized();
  registerServices();
  App app = serviceContainer.get();

  app.lightTheme = ideTheme(Brightness.light);
  app.darkTheme = ideTheme(Brightness.dark);
  // Before run, so the first frame already has a theme.
  app.useSystemTheme();
  app.run(appRoot: buildApp);
}

Widget buildApp() {
  final ThemeData theme = appTheme();
  EnterpriseColors.isDark = theme.brightness == Brightness.dark;
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: theme,
    // The custom colours switch at once, so Material must too.
    themeAnimationDuration: Duration.zero,
    localizationsDelegates:
        flutter_localizations.GlobalMaterialLocalizations.delegates,
    supportedLocales: const [Locale('en', 'US')],
    home: Scaffold(body: IDEShell()),
  );
}
