import 'package:flutter/material.dart';

class StudentLabLogoTile extends StatelessWidget {
  final double size;
  final bool showTile;

  const StudentLabLogoTile({
    super.key,
    this.size = 56,
    this.showTile = true,
  });

  @override
  Widget build(BuildContext context) {
    final Widget logo = CustomPaint(
      size: Size.square(size),
      painter: _StudentLabLogoPainter(),
    );

    if (!showTile) {
      return SizedBox(
        width: size,
        height: size,
        child: logo,
      );
    }

    final double borderWidth = size * 0.035;
    final double radius = size * 0.23;

    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(borderWidth),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF00E5FF),
            Color(0xFF168CFF),
            Color(0xFF3548FF),
            Color(0xFF8542FF),
            Color(0xFFE13CFF),
          ],
          stops: [
            0.0,
            0.26,
            0.48,
            0.72,
            1.0,
          ],
        ),
      ),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(
            radius - borderWidth,
          ),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFF0F1C3F),
              Color(0xFF0E1220),
              Color(0xFF070911),
            ],
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF050818)
                  .withValues(alpha: 0.75),
              blurRadius: size * 0.06,
              offset: Offset(
                0,
                size * 0.025,
              ),
            ),
          ],
        ),
        child: Padding(
          padding: EdgeInsets.all(
            size * 0.13,
          ),
          child: CustomPaint(
            painter: _StudentLabLogoPainter(),
          ),
        ),
      ),
    );
  }
}

class _StudentLabLogoPainter extends CustomPainter {
  @override
  void paint(
    Canvas canvas,
    Size size,
  ) {
    _drawRibbon(
      canvas,
      size,
      top: 0.16,
      centerY: 0.48,
      thickness: 0.145,
      leftX: 0.05,
      rightX: 0.95,
    );

    _drawRibbon(
      canvas,
      size,
      top: 0.40,
      centerY: 0.68,
      thickness: 0.13,
      leftX: 0.07,
      rightX: 0.93,
    );

    _drawRibbon(
      canvas,
      size,
      top: 0.64,
      centerY: 0.88,
      thickness: 0.125,
      leftX: 0.08,
      rightX: 0.92,
    );
  }

  void _drawRibbon(
    Canvas canvas,
    Size size, {
    required double top,
    required double centerY,
    required double thickness,
    required double leftX,
    required double rightX,
  }) {
    final double w = size.width;
    final double h = size.height;

    final Offset start = Offset(
      w * leftX,
      h * top,
    );

    final Offset center = Offset(
      w * 0.50,
      h * centerY,
    );

    final Offset end = Offset(
      w * rightX,
      h * top,
    );

    final Path shadowPath = Path()
      ..moveTo(
        start.dx,
        start.dy + h * 0.025,
      )
      ..quadraticBezierTo(
        w * 0.30,
        h * (top + 0.025),
        center.dx,
        center.dy + h * 0.025,
      )
      ..quadraticBezierTo(
        w * 0.70,
        h * (top + 0.025),
        end.dx,
        end.dy + h * 0.025,
      );

    final Paint shadowPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = h * thickness
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = const Color(
        0xFF02040D,
      ).withValues(
        alpha: 0.85,
      )
      ..maskFilter = MaskFilter.blur(
        BlurStyle.normal,
        h * 0.018,
      );

    canvas.drawPath(
      shadowPath,
      shadowPaint,
    );

    final Path path = Path()
      ..moveTo(
        start.dx,
        start.dy,
      )
      ..quadraticBezierTo(
        w * 0.30,
        h * top,
        center.dx,
        center.dy,
      )
      ..quadraticBezierTo(
        w * 0.70,
        h * top,
        end.dx,
        end.dy,
      );

    final Rect bounds = Rect.fromLTWH(
      0,
      0,
      w,
      h,
    );

    final Paint paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = h * thickness
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..shader = const LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [
          Color(0xFF00E5FF),
          Color(0xFF06B9FF),
          Color(0xFF174FFF),
          Color(0xFF453BFF),
          Color(0xFF9C37FF),
          Color(0xFFFF32E8),
        ],
        stops: [
          0.0,
          0.18,
          0.40,
          0.55,
          0.76,
          1.0,
        ],
      ).createShader(
        bounds,
      );

    canvas.drawPath(
      path,
      paint,
    );

    final Paint highlight = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = h * 0.018
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = Colors.white.withValues(
        alpha: 0.28,
      );

    final Path highlightPath = Path()
      ..moveTo(
        start.dx + w * 0.018,
        start.dy - h * thickness * 0.18,
      )
      ..quadraticBezierTo(
        w * 0.31,
        h * (top - 0.015),
        center.dx,
        center.dy - h * thickness * 0.15,
      )
      ..quadraticBezierTo(
        w * 0.69,
        h * (top - 0.015),
        end.dx - w * 0.018,
        end.dy - h * thickness * 0.18,
      );

    canvas.drawPath(
      highlightPath,
      highlight,
    );
  }

  @override
  bool shouldRepaint(
    covariant _StudentLabLogoPainter oldDelegate,
  ) {
    return false;
  }
}