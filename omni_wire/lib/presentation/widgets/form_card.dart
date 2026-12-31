import 'package:google_fonts/google_fonts.dart';
import 'package:omni_wire/core/themeing/themes.dart';
import 'package:omni_wire/presentation/widgets/glass.dart';
import 'package:state_shell/material.dart';

/// A titled box of settings.
class FormCard extends StatelessWidget {
  const FormCard(this.title, this.children, {super.key, this.icon});

  final String title;
  final IconData? icon;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: cardBox(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 14,
        children: [
          Row(
            spacing: 8,
            children: [
              if (icon != null)
                Icon(icon, size: 16, color: EnterpriseColors.textBright),
              Expanded(
                child: Text(
                  title,
                  style: GoogleFonts.jetBrainsMono(
                    color: EnterpriseColors.textBright,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          ...children,
        ],
      ),
    );
  }
}

Widget formField(
  String label,
  TextEditingController controller, {
  String? hint,
  bool hidden = false,
  int lines = 1,
}) => TextField(
  controller: controller,
  obscureText: hidden,
  autocorrect: false,
  maxLines: lines,
  style: TextStyle(color: EnterpriseColors.textBright),
  decoration: InputDecoration(
    labelText: label,
    hintText: hint,
    border: const OutlineInputBorder(),
  ),
);

Widget formNote(String text) =>
    Text(text, style: TextStyle(color: EnterpriseColors.textMuted));
