import 'dart:ui';

import 'package:omni_wire/core/themeing/themes.dart';
import 'package:omni_wire/presentation/viewmodels/notifications_viewmodel.dart';
import 'package:state_shell/material.dart';

class NotificationHost extends StatelessWidget {
  const NotificationHost({super.key, required this.vm});

  final NotificationsViewmodel vm;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: vm,
      builder: (context, _) => Visibility(
        visible: vm.notices.isNotEmpty,
        child: SizedBox(
          width: 360,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 8,
            children: [
              for (final notice in vm.notices)
                _card(context, notice, key: ValueKey(notice.id)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _card(BuildContext context, Notice notice, {required Key key}) {
    Theme.of(context); // repaint when the theme changes
    final (icon, color) = switch (notice.type) {
      NoticeType.success => (
        Icons.check_circle_outline,
        EnterpriseColors.green,
      ),
      NoticeType.error => (Icons.error_outline, EnterpriseColors.danger),
      NoticeType.info => (Icons.info_outline, EnterpriseColors.selected),
    };
    return TweenAnimationBuilder<double>(
      key: key,
      tween: Tween(begin: 0, end: 1),
      duration: NotificationsViewmodel.fade,
      builder: (context, shown, child) => Transform.translate(
        offset: Offset(0, -16 * (1 - shown)),
        child: child,
      ),
      child: AnimatedOpacity(
        opacity: notice.closing ? 0 : 1,
        duration: NotificationsViewmodel.fade,
        child: Semantics(
          liveRegion: true,
          child: Material(
            color: EnterpriseColors.surface.withValues(alpha: 0.92),
            elevation: 6,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(EnterpriseColors.radius),
              side: BorderSide(color: EnterpriseColors.border),
            ),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
                child: Row(
                  children: [
                    Icon(icon, color: color),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        notice.message,
                        maxLines: 6,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: EnterpriseColors.textPrimary),
                      ),
                    ),
                    if (notice.action case final action?)
                      TextButton(
                        onPressed: () {
                          vm.dismiss(notice);
                          notice.onAction!();
                        },
                        child: Text(action),
                      ),
                    IconButton(
                      tooltip: 'Dismiss',
                      iconSize: 18,
                      color: EnterpriseColors.textMuted,
                      onPressed: () => vm.dismiss(notice),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
