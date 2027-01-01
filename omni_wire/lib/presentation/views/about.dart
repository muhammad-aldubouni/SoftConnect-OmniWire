import 'package:omni_wire/core/themeing/themes.dart';
import 'package:omni_wire/presentation/views/connection.dart';
import 'package:omni_wire/presentation/widgets/form_card.dart';
import 'package:omni_wire/presentation/widgets/glass.dart';
import 'package:omni_wire/presentation/widgets/product_logo.dart';
import 'package:state_shell/material.dart';

class About extends StatelessWidget {
  const About({super.key});

  /// Keep in step with pubspec.yaml.
  static const version = '0.1.0';

  @override
  Widget build(BuildContext context) {
    Theme.of(context); // repaint when the theme changes
    Widget card(List<Widget> children) => Container(
      decoration: cardBox(),
      padding: const EdgeInsets.all(24),
      child: Column(spacing: 10, children: children),
    );
    return SettingsPage(
      children: [
        card([
          const Center(child: ProductLogo(large: true)),
          formNote('Build the board logic and its app in one place.'),
          formNote('Version $version'),
        ]),
        card([
          formNote('A product of'),
          Semantics(
            label: 'SoftConnect Integrated Solutions',
            child: Center(
              child: Stack(
                children: [
                  Image.asset(
                    'assets/softconnect_ink.png',
                    width: 324,
                    color: EnterpriseColors.textBright,
                    filterQuality: FilterQuality.medium,
                  ),
                  Image.asset(
                    'assets/softconnect_blue.png',
                    width: 324,
                    // Lighter on dark, where the brand blue is hard to read.
                    color: Theme.of(context).brightness == Brightness.dark
                        ? const Color(0xFF4C8FD6)
                        : null,
                    filterQuality: FilterQuality.medium,
                  ),
                ],
              ),
            ),
          ),
        ]),
      ],
    );
  }
}
