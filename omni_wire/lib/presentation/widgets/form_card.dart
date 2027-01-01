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
      // So that ink on a row inside shows over the card's colour.
      child: Material(
        type: MaterialType.transparency,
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

/// A field that edits a draft as it is typed. Give it a key that changes with
/// the draft, or it keeps showing the old one.
Widget draftField(
  String label,
  String value,
  ValueChanged<String> changed, {
  Key? key,
  int? lines = 1,
  bool enabled = true,
  String? hint,
}) => TextFormField(
  key: key,
  initialValue: value,
  enabled: enabled,
  autocorrect: false,
  minLines: 1,
  maxLines: lines,
  style: GoogleFonts.jetBrainsMono(
    color: EnterpriseColors.textBright,
    fontSize: 12,
  ),
  decoration: InputDecoration(
    labelText: label,
    hintText: hint,
    isDense: true,
    border: const OutlineInputBorder(),
  ),
  onChanged: changed,
);

/// What an action found or did. It stays put while the form under it scrolls.
List<Widget> formResults({
  required String working,
  required List<String> problems,
  required String note,
}) => [
  if (working.isNotEmpty) ...[
    formNote(working),
    const LinearProgressIndicator(),
  ],
  if (problems.isNotEmpty)
    // A long compiler message must not push the form away.
    ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 120),
      child: SingleChildScrollView(
        child: SelectableText(
          problems.join('\n'),
          style: TextStyle(color: EnterpriseColors.danger),
        ),
      ),
    ),
  if (note.isNotEmpty) SelectableText(note),
];
