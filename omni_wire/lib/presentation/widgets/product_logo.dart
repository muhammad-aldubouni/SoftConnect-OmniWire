import 'dart:math' as math;

import 'package:omni_wire/core/themeing/themes.dart';
import 'package:state_shell/material.dart';

/// OmniWire's wordmark: a wire joining the two i's.
class ProductLogo extends StatelessWidget {
  const ProductLogo({super.key, this.width = 150});

  final double width;

  static const _drawing = Size(580, 160);

  @override
  Widget build(BuildContext context) {
    Theme.of(context); // repaint when the theme changes
    return Semantics(
      label: 'OmniWire',
      child: CustomPaint(
        size: _drawing * (width / _drawing.width),
        painter: _WordmarkPainter(EnterpriseColors.textBright),
      ),
    );
  }
}

class _WordmarkPainter extends CustomPainter {
  _WordmarkPainter(this.ink);

  final Color ink;

  static const _wire = Color(0xFF00A99D);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / ProductLogo._drawing.width);
    canvas.translate(-3, -153);
    Paint stroke(Color color, double width) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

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
    canvas.drawPath(letters, stroke(ink, 16));

    canvas.drawPath(
      Path()
        ..moveTo(292, 209)
        ..cubicTo(296, 151, 427, 151, 431, 209),
      stroke(_wire, 8),
    );
    for (final end in const [Offset(292, 209), Offset(431, 209)]) {
      canvas.drawCircle(end, 11.5, Paint()..color = _wire);
    }
  }

  @override
  bool shouldRepaint(_WordmarkPainter oldDelegate) => oldDelegate.ink != ink;
}
