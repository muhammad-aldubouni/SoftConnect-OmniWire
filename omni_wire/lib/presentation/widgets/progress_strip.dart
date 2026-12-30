import 'package:omni_wire/core/themeing/themes.dart';
import 'package:omni_wire/presentation/viewmodels/app_builder_viewmodel.dart';
import 'package:omni_wire/presentation/viewmodels/firmware_viewmodel.dart';
import 'package:state_shell/material.dart';

/// Long-running work, shown under the header on every tab.
class ProgressStrip extends StatelessWidget {
  const ProgressStrip({
    super.key,
    required this.firmware,
    required this.preview,
  });

  final FirmwareViewmodel firmware;
  final AppBuilderViewModel preview;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([firmware, preview]),
      builder: (context, _) {
        Theme.of(context); // repaint when the theme changes
        final value = firmware.busy ? firmware.progress : null;
        final label = firmware.busy ? firmware.stage : 'Starting app preview';
        return Visibility(
          visible: firmware.busy || preview.isStarting,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: [
                Text(
                  value == null ? label : '$label ${(value * 100).round()}%',
                  style: TextStyle(
                    color: EnterpriseColors.textMuted,
                    fontSize: 12,
                  ),
                ),
                LinearProgressIndicator(
                  value: value,
                  minHeight: 4,
                  borderRadius: BorderRadius.circular(2),
                  semanticsLabel: label,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
