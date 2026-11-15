import 'package:flutter/material.dart';

import '../services/audio_haptic_service.dart';
import '../theme/calico_theme_controller.dart';

class CalicoTap extends StatefulWidget {
  const CalicoTap({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.enabled = true,
    this.sfx = CalicoSfxType.clickPop,
    this.enableHaptics = true,
    this.enableSparkle = true,
    this.borderRadius,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool enabled;
  final CalicoSfxType sfx;
  final bool enableHaptics;
  final bool enableSparkle;
  final BorderRadius? borderRadius;

  @override
  State<CalicoTap> createState() => _CalicoTapState();
}

class _CalicoTapState extends State<CalicoTap> with TickerProviderStateMixin {
  late final AnimationController _scaleController;
  late final Animation<double> _scaleAnim;
  late final AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _scaleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 80),
      reverseDuration: const Duration(milliseconds: 260),
      value: 0.0,
    );
    _scaleAnim = Tween<double>(begin: 1.0, end: 0.94).animate(
      CurvedAnimation(
        parent: _scaleController,
        curve: Curves.easeOut,
        reverseCurve: Curves.elasticOut,
      ),
    );
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 360),
    );
  }

  @override
  void dispose() {
    _scaleController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  bool get _isInteractive =>
      widget.enabled && (widget.onTap != null || widget.onLongPress != null);

  void _handleTapDown(TapDownDetails details) {
    if (!_isInteractive) return;
    _scaleController.forward();
  }

  void _handleTapUp(TapUpDetails details) {
    if (!_isInteractive) return;
    _scaleController.reverse();
    if (widget.enableSparkle) {
      _pulseController.forward(from: 0.0);
    }
  }

  void _handleTapCancel() {
    if (!_isInteractive) return;
    _scaleController.reverse();
  }

  void _handleTap() {
    if (!widget.enabled || widget.onTap == null) return;
    AudioHapticService.instance.unlockFromUserGesture();
    AudioHapticService.instance.playSfx(widget.sfx);
    if (widget.enableHaptics) {
      AudioHapticService.instance.triggerLightHaptic();
    }
    widget.onTap?.call();
  }

  @override
  Widget build(BuildContext context) {
    final palette = CalicoThemeRebuildScope.paletteOf(context);
    final radius =
        widget.borderRadius ??
        BorderRadius.circular(CalicoGeometry.buttonRadius);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: _handleTapDown,
      onTapUp: _handleTapUp,
      onTapCancel: _handleTapCancel,
      onTap: _isInteractive && widget.onTap != null ? _handleTap : null,
      onLongPress: _isInteractive ? widget.onLongPress : null,
      child: AnimatedBuilder(
        animation: Listenable.merge(<Listenable>[_scaleAnim, _pulseController]),
        builder: (context, child) {
          return Transform.scale(
            scale: _scaleAnim.value,
            child: Stack(
              alignment: Alignment.center,
              fit: StackFit.passthrough,
              children: [
                child!,
                if (widget.enableSparkle && _pulseController.isAnimating)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: ClipRRect(
                        borderRadius: radius,
                        child: CustomPaint(
                          painter: _SparklePulsePainter(
                            progress: _pulseController.value,
                            color: palette.accent,
                            ringColor: palette.primary,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
        child: widget.child,
      ),
    );
  }
}

class _SparklePulsePainter extends CustomPainter {
  const _SparklePulsePainter({
    required this.progress,
    required this.color,
    required this.ringColor,
  });

  final double progress;
  final Color color;
  final Color ringColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxRadius = (size.shortestSide * 0.72).clamp(16.0, 90.0);
    final alpha = (1.0 - progress).clamp(0.0, 1.0);

    final ringPaint = Paint()
      ..color = ringColor.withValues(alpha: alpha * 0.32)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4 * (1.0 - progress * 0.5);

    canvas.drawCircle(center, maxRadius * (0.3 + 0.7 * progress), ringPaint);

    final innerPaint = Paint()
      ..color = color.withValues(alpha: alpha * 0.24)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    canvas.drawCircle(center, maxRadius * (0.15 + 0.55 * progress), innerPaint);
  }

  @override
  bool shouldRepaint(covariant _SparklePulsePainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.color != color ||
        oldDelegate.ringColor != ringColor;
  }
}
