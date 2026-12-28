import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'otp_animation_controller.dart';

/// Recreates the metallic L-stand mechanical pendulum with 3D sphere shading
/// and synchronized strike/recoil motion from the reference video.
class AnimatedPendulum extends StatelessWidget {
  final OtpMechanismController controller;
  final double width;
  final double height;

  const AnimatedPendulum({
    super.key,
    required this.controller,
    this.width = 76,
    this.height = 175,
  });

  double _computeSwingAngle() {
    switch (controller.phase) {
      case OtpVisualPhase.idle:
        // Gentle continuous swing: -0.14 rad to +0.14 rad
        final t = Curves.easeInOutSine.transform(
          controller.pendulumController.value,
        );
        return -0.14 + (t * 0.28);

      case OtpVisualPhase.checking:
        // Continuous energetic wind-up & strike oscillation while Clerk verifies
        final t = Curves.easeInOutSine.transform(
          controller.strikeController.value,
        );
        return -0.36 + (t * 0.62);

      case OtpVisualPhase.error:
        // Recoil back left after hitting blocked red card, then settle
        final t = controller.errorController.value;
        if (t < 0.35) {
          final k = Curves.easeOut.transform(t / 0.35);
          return 0.24 - (k * 0.52);
        }
        final k = Curves.easeInOut.transform((t - 0.35) / 0.65);
        return -0.28 + (k * 0.28);

      case OtpVisualPhase.success:
      case OtpVisualPhase.verified:
        // Follows through after knocking Card 1 down, then settles
        final t = Curves.easeOutCubic.transform(
          controller.cascadeController.value.clamp(0.0, 0.4) / 0.4,
        );
        return 0.26 - (t * 0.22);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([
        controller.pendulumController,
        controller.strikeController,
        controller.errorController,
        controller.cascadeController,
        controller.morphController,
      ]),
      builder: (context, _) {
        final fadeOut =
            controller.phase == OtpVisualPhase.success ||
                controller.phase == OtpVisualPhase.verified
            ? (1.0 - Curves.easeIn.transform(controller.morphController.value))
            : 1.0;

        return Opacity(
          opacity: fadeOut.clamp(0.0, 1.0),
          child: SizedBox(
            width: width,
            height: height,
            child: CustomPaint(
              painter: _PendulumPainter(
                angle: _computeSwingAngle(),
                phase: controller.phase,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _PendulumPainter extends CustomPainter {
  final double angle;
  final OtpVisualPhase phase;

  const _PendulumPainter({required this.angle, required this.phase});

  @override
  void paint(Canvas canvas, Size size) {
    // Base pad on isometric floor
    final baseCenter = Offset(size.width * 0.28, size.height * 0.87);

    // Base shadow
    canvas.drawOval(
      Rect.fromCenter(
        center: baseCenter + const Offset(0, 3),
        width: 22,
        height: 10,
      ),
      Paint()
        ..color = const Color(0x220F172A)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );

    // Metallic base disc
    canvas.drawOval(
      Rect.fromCenter(center: baseCenter, width: 18, height: 8),
      Paint()
        ..shader =
            const LinearGradient(
              colors: [Color(0xFFE2E8F0), Color(0xFF94A3B8)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ).createShader(
              Rect.fromCenter(center: baseCenter, width: 18, height: 8),
            ),
    );
    canvas.drawOval(
      Rect.fromCenter(center: baseCenter, width: 18, height: 8),
      Paint()
        ..color = const Color(0xFFCBD5E1)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );

    // L-shaped stand rising up and curving to pivot
    final topY = size.height * 0.16;
    final pivot = Offset(size.width * 0.72, size.height * 0.25);

    final standPath = Path()
      ..moveTo(baseCenter.dx, baseCenter.dy - 2)
      ..lineTo(baseCenter.dx, topY + 10)
      ..quadraticBezierTo(baseCenter.dx, topY, baseCenter.dx + 10, topY)
      ..lineTo(pivot.dx, pivot.dy - 4);

    // Stand shadow
    canvas.drawPath(
      standPath.shift(const Offset(2, 2)),
      Paint()
        ..color = const Color(0x160F172A)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.2
        ..strokeCap = StrokeCap.round,
    );

    // Metallic pole
    canvas.drawPath(
      standPath,
      Paint()
        ..shader = LinearGradient(
          colors: const [
            Color(0xFFCBD5E1),
            Color(0xFF64748B),
            Color(0xFF94A3B8),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(Offset.zero & size)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round,
    );

    // Pivot ring
    canvas.drawCircle(pivot, 3.8, Paint()..color = const Color(0xFF94A3B8));
    canvas.drawCircle(pivot, 1.8, Paint()..color = const Color(0xFFF8FAFC));

    // Swinging rod + 3D sphere bob
    final rodLength = size.height * 0.44;
    final bobCenter = Offset(
      pivot.dx + rodLength * math.sin(angle),
      pivot.dy + rodLength * math.cos(angle),
    );

    // Floor shadow under bob
    final bobShadowCenter = Offset(bobCenter.dx, baseCenter.dy - 4);
    canvas.drawOval(
      Rect.fromCenter(center: bobShadowCenter, width: 22, height: 8),
      Paint()
        ..color = const Color(0x200F172A)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );

    // Rod
    canvas.drawLine(
      pivot,
      bobCenter,
      Paint()
        ..color = const Color(0xFF64748B)
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round,
    );

    // 3D metallic sphere bob
    const bobRadius = 13.5;
    final bobRect = Rect.fromCircle(center: bobCenter, radius: bobRadius);
    canvas.drawCircle(
      bobCenter,
      bobRadius,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.38, -0.42),
          radius: 0.95,
          colors: [
            Color(0xFFFFFFFF),
            Color(0xFFCBD5E1),
            Color(0xFF64748B),
            Color(0xFF334155),
          ],
          stops: [0.0, 0.32, 0.72, 1.0],
        ).createShader(bobRect),
    );

    // Specular rim highlight
    canvas.drawCircle(
      bobCenter + const Offset(-4.5, -4.5),
      3.0,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.75)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.5),
    );
  }

  @override
  bool shouldRepaint(covariant _PendulumPainter oldDelegate) {
    return oldDelegate.angle != angle || oldDelegate.phase != phase;
  }
}
