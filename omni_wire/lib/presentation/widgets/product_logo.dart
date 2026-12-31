import 'dart:math' as math;

import 'package:state_shell/material.dart';

/// OmniWire's mark: a wire closing an "O" on two terminals.
class ProductLogo extends StatelessWidget {
  const ProductLogo({super.key, this.size = 36});

  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'OmniWire logo',
    child: CustomPaint(size: Size.square(size), painter: _LoopPainter()),
  );
}

class _LoopPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Offset.zero & size,
        Radius.circular(size.width * 0.28),
      ),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1D6FD0), Color(0xFF082F5E)],
        ).createShader(Offset.zero & size),
    );
    canvas.scale(size.width / 48);
    // Open between the terminals at 30 and 60 degrees.
    canvas.drawArc(
      Rect.fromCircle(center: const Offset(23.2, 23.2), radius: 13.4),
      math.pi / 3,
      math.pi * 11 / 6,
      false,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.6
        ..strokeCap = StrokeCap.round,
    );
    final white = Paint()..color = Colors.white;
    canvas.drawCircle(
      const Offset(30.4, 34.5),
      3.4,
      Paint()..color = const Color(0xFF5FE0F2),
    );
    canvas.drawCircle(const Offset(34.5, 30.4), 3.4, white);
    canvas.drawCircle(const Offset(24, 23), 4, white);
  }

  @override
  bool shouldRepaint(_LoopPainter oldDelegate) => false;
}
