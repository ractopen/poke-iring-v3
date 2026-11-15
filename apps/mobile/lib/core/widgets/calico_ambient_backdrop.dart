import 'package:flutter/material.dart';

import '../constants/app_colors.dart';

class CalicoAmbientBackdrop extends StatelessWidget {
  final Widget child;

  const CalicoAmbientBackdrop({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0.92, end: 1.0),
              duration: const Duration(milliseconds: 650),
              curve: Curves.easeOutCubic,
              builder: (context, progress, _) {
                return CustomPaint(
                  painter: _CalicoBackdropPainter(progress: progress),
                );
              },
            ),
          ),
        ),
        child,
      ],
    );
  }
}

class _CalicoBackdropPainter extends CustomPainter {
  final double progress;

  const _CalicoBackdropPainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final topGlow = Paint()
      ..shader = RadialGradient(
        center: const Alignment(0.75, -0.82),
        radius: 0.95 * progress,
        colors: [
          AppColors.primary.withAlpha(42),
          AppColors.gingerSoft.withAlpha(95),
          AppColors.dynamicBackground.withAlpha(0),
        ],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, topGlow);

    final bottomGlow = Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.82, 0.85),
        radius: 0.85 * progress,
        colors: [
          AppColors.dynamicCalicoCharcoal.withAlpha(22),
          AppColors.dynamicCreamSurface.withAlpha(90),
          AppColors.dynamicBackground.withAlpha(0),
        ],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, bottomGlow);

    final marmaladePatch = Paint()
      ..color = AppColors.primary.withAlpha(24)
      ..style = PaintingStyle.fill;
    final obsidianPatch = Paint()
      ..color = AppColors.calicoBlack.withAlpha(16)
      ..style = PaintingStyle.fill;

    canvas.drawCircle(
      Offset(size.width * 0.90, size.height * 0.08),
      84 * progress,
      marmaladePatch,
    );
    canvas.drawCircle(
      Offset(size.width * 0.97, size.height * 0.16),
      52 * progress,
      obsidianPatch,
    );
    canvas.drawCircle(
      Offset(size.width * 0.08, size.height * 0.88),
      72 * progress,
      marmaladePatch,
    );
    canvas.drawCircle(
      Offset(size.width * 0.02, size.height * 0.79),
      44 * progress,
      obsidianPatch,
    );

    _drawSubtlePaw(
      canvas,
      center: Offset(size.width * 0.15, size.height * 0.15),
      scale: 1.0,
      angle: -0.35,
      color: AppColors.primary.withAlpha(26),
    );
    _drawSubtlePaw(
      canvas,
      center: Offset(size.width * 0.86, size.height * 0.82),
      scale: 1.15,
      angle: 0.28,
      color: AppColors.calicoCharcoal.withAlpha(18),
    );
  }

  void _drawSubtlePaw(
    Canvas canvas, {
    required Offset center,
    required double scale,
    required double angle,
    required Color color,
  }) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);
    canvas.scale(scale);

    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: 18, height: 13),
      paint,
    );
    canvas.drawCircle(const Offset(-9, -10), 4.0, paint);
    canvas.drawCircle(const Offset(-2.5, -13), 4.3, paint);
    canvas.drawCircle(const Offset(4.5, -12.5), 4.3, paint);
    canvas.drawCircle(const Offset(10, -8.5), 3.8, paint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _CalicoBackdropPainter oldDelegate) {
    return oldDelegate.progress != progress;
  }
}
