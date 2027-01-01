import 'dart:math' as math;

import 'package:omni_wire/core/themeing/themes.dart';
import 'package:state_shell/material.dart';

/// OmniWire's wordmark: a wire joining the two i's.
class ProductLogo extends StatelessWidget {
  const ProductLogo({super.key, this.large = false});

  final bool large;

  @override
  Widget build(BuildContext context) {
    Theme.of(context); // repaint when the theme changes
    // Each size has images made for it: shrinking one on screen looks jagged.
    final width = large ? 290 : 145;
    Widget layer(String name, [Color? tint]) => Image.asset(
      'assets/omniwire_${name}_$width.png',
      width: width.toDouble(),
      color: tint,
      filterQuality: FilterQuality.medium,
      excludeFromSemantics: true,
    );
    return Semantics(
      label: 'OmniWire',
      child: Stack(
        children: [
          layer('letters', EnterpriseColors.textBright),
          // SoftConnect's blue, lighter on dark as on the About page.
          layer(
            'wire',
            Theme.of(context).brightness == Brightness.dark
                ? const Color(0xFF4C8FD6)
                : const Color(0xFF0C559C),
          ),
        ],
      ),
    );
  }
}

enum LogoLayer { letters, wire }

/// Draws one layer of the wordmark. The app shows it as an image, because its
/// renderer leaves the edges of drawn shapes jagged, and of shrunk images too.
/// After changing this, make the images in assets/ again, at each size shown
/// and at twice that for 2.0x/.
void paintWordmark(Canvas canvas, double scale, LogoLayer layer) {
  canvas.scale(scale);
  canvas.translate(-3, -153);
  Paint stroke(Color color, double width) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  if (layer == LogoLayer.letters) {
    final letters = Path()
      // o
      ..addOval(Rect.fromCircle(center: const Offset(47, 268), radius: 30))
      // m
      ..moveTo(104, 298)
      ..lineTo(104, 238)
      ..moveTo(104, 259)
      ..arcToPoint(const Offset(146, 259), radius: const Radius.circular(21))
      ..lineTo(146, 298)
      ..moveTo(146, 259)
      ..arcToPoint(const Offset(189, 259), radius: const Radius.circular(21.5))
      ..lineTo(189, 298)
      // n
      ..moveTo(218, 298)
      ..lineTo(218, 238)
      ..moveTo(218, 261)
      ..arcToPoint(const Offset(264, 261), radius: const Radius.circular(23))
      ..lineTo(264, 298)
      // i
      ..moveTo(292, 238)
      ..lineTo(292, 298)
      // w
      ..moveTo(320, 238)
      ..lineTo(320, 277)
      ..arcToPoint(
        const Offset(362, 277),
        radius: const Radius.circular(21),
        clockwise: false,
      )
      ..lineTo(362, 246)
      ..moveTo(362, 277)
      ..arcToPoint(
        const Offset(404, 277),
        radius: const Radius.circular(21),
        clockwise: false,
      )
      ..lineTo(404, 238)
      // i
      ..moveTo(431, 238)
      ..lineTo(431, 298)
      // r
      ..moveTo(459, 298)
      ..lineTo(459, 238)
      ..moveTo(459, 263)
      ..cubicTo(459, 246, 472, 238, 489, 238)
      // e: the bar, then round from its right end
      ..moveTo(509, 268)
      ..lineTo(569, 268)
      ..arcTo(
        Rect.fromCircle(center: const Offset(539, 268), radius: 30),
        0,
        -math.pi * 1.76,
        false,
      );
    // White, to be tinted by the theme.
    canvas.drawPath(letters, stroke(const Color(0xFFFFFFFF), 16));
    return;
  }
  // White, to be tinted too.
  const white = Color(0xFFFFFFFF);
  canvas.drawPath(
    Path()
      ..moveTo(292, 209)
      ..lineTo(292, 187)
      ..quadraticBezierTo(292, 171, 308, 171)
      ..lineTo(415, 171)
      ..quadraticBezierTo(431, 171, 431, 187)
      ..lineTo(431, 209),
    stroke(white, 8),
  );
  for (final end in const [Offset(292, 209), Offset(431, 209)]) {
    canvas.drawCircle(end, 11.5, Paint()..color = white);
  }
}
