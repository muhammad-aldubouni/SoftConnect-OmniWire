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
          const ProductLogo(size: 96),
          Text(
            'OmniWire',
            style: TextStyle(
              color: EnterpriseColors.textBright,
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),
          formNote('Build the board logic and its app in one place.'),
          formNote('Version $version'),
        ]),
        card([
          formNote('A product of'),
          // The logo has a white background of its own.
          ClipRRect(
            borderRadius: BorderRadius.circular(EnterpriseColors.cardRadius),
            child: Image.asset(
              'assets/softconnect.png',
              width: 340,
              semanticLabel: 'SoftConnect Integrated Solutions',
            ),
          ),
        ]),
      ],
    );
  }
}
