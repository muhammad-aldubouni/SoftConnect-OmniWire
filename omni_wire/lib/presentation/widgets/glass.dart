import 'package:omni_wire/core/themeing/themes.dart';
import 'package:state_shell/material.dart';

/// The window's background: soft glows the glass panels sit on.
class Backdrop extends StatelessWidget {
  const Backdrop({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    Theme.of(context); // repaint when the theme changes
    final [top, middle, bottom] = EnterpriseColors.glows;
    Widget glow(Alignment center, Color color, Widget child) => DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: center,
          radius: 0.9,
          colors: [color, color.withValues(alpha: 0)],
        ),
      ),
      child: child,
    );
    return ColoredBox(
      color: EnterpriseColors.bg,
      child: glow(
        Alignment.topLeft,
        top,
        glow(
          const Alignment(0.2, 0.1),
          middle,
          glow(Alignment.bottomRight, bottom, child),
        ),
      ),
    );
  }
}

/// A rounded, translucent panel of the layout.
///
/// No blur behind it: over the smooth background it would look the same and
/// cost a repaint every frame.
class GlassPanel extends StatelessWidget {
  const GlassPanel({super.key, required this.child, this.padding});

  final Widget child;
  final EdgeInsets? padding;

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final radius = BorderRadius.circular(EnterpriseColors.panelRadius);
    // Material, so that ink on list tiles and buttons shows.
    return Material(
      color: EnterpriseColors.glass,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: EnterpriseColors.border),
      ),
      child: Padding(padding: padding ?? EdgeInsets.zero, child: child),
    );
  }
}

/// The box of a card inside a panel.
BoxDecoration cardBox() => BoxDecoration(
  color: EnterpriseColors.panel,
  borderRadius: BorderRadius.circular(EnterpriseColors.cardRadius),
  border: Border.all(color: EnterpriseColors.border),
);
