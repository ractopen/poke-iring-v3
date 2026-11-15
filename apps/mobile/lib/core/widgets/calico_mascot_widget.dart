import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../services/audio_haptic_service.dart';
import '../theme/calico_theme_controller.dart';

enum MascotReaction {
  purrBliss,
  winkSparkle,
  blepTongue,
  earWiggle,
  cozySleepy,
  excitedMeow,
}

class CalicoMascotWidget extends StatefulWidget {
  const CalicoMascotWidget({
    super.key,
    this.size = 116,
    this.isHandsUp = false,
    this.isOops = false,
    this.isHappy = false,
    this.interactive = true,
    this.onReaction,
  });

  final double size;
  final bool isHandsUp;
  final bool isOops;
  final bool isHappy;
  final bool interactive;
  final VoidCallback? onReaction;

  @override
  State<CalicoMascotWidget> createState() => _CalicoMascotWidgetState();
}

class _CalicoMascotWidgetState extends State<CalicoMascotWidget>
    with TickerProviderStateMixin {
  late final AnimationController _idleController;
  late final AnimationController _stateController;
  late final AnimationController _squashController;
  late final AnimationController _sparkleController;
  late final Animation<double> _squashAnim;

  final math.Random _random = math.Random();
  Timer? _reactionTimer;
  MascotReaction? _activeReaction;
  MascotReaction? _lastReaction;

  @override
  void initState() {
    super.initState();
    _idleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat(reverse: true);
    _stateController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
      value: widget.isHandsUp ? 1.0 : 0.0,
    );
    _squashController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 560),
    );
    _squashAnim = TweenSequence<double>(<TweenSequenceItem<double>>[
      TweenSequenceItem<double>(
        tween: Tween<double>(
          begin: 0.0,
          end: 1.0,
        ).chain(CurveTween(curve: Curves.easeOut)),
        weight: 18,
      ),
      TweenSequenceItem<double>(
        tween: Tween<double>(
          begin: 1.0,
          end: 0.0,
        ).chain(CurveTween(curve: Curves.elasticOut)),
        weight: 82,
      ),
    ]).animate(_squashController);
    _sparkleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    );
  }

  void _triggerPokeReaction() {
    if (!widget.interactive) return;

    final candidates = MascotReaction.values
        .where((reaction) => reaction != _lastReaction)
        .toList(growable: false);
    final next = candidates[_random.nextInt(candidates.length)];

    _reactionTimer?.cancel();
    setState(() {
      _activeReaction = next;
      _lastReaction = next;
    });

    _squashController.forward(from: 0.0);
    _sparkleController.forward(from: 0.0);

    AudioHapticService.instance.unlockFromUserGesture();
    AudioHapticService.instance.playBoop();
    AudioHapticService.instance.triggerLightHaptic();
    widget.onReaction?.call();

    _reactionTimer = Timer(const Duration(milliseconds: 1800), () {
      if (!mounted) return;
      setState(() {
        _activeReaction = null;
      });
    });
  }

  @override
  void didUpdateWidget(covariant CalicoMascotWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isHandsUp != oldWidget.isHandsUp) {
      if (widget.isHandsUp) {
        _stateController.forward();
      } else {
        _stateController.reverse();
      }
    }
  }

  @override
  void dispose() {
    _reactionTimer?.cancel();
    _idleController.dispose();
    _stateController.dispose();
    _squashController.dispose();
    _sparkleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = CalicoThemeRebuildScope.paletteOf(context);

    final content = SizedBox(
      width: widget.size,
      height: widget.size,
      child: AnimatedBuilder(
        animation: Listenable.merge(<Listenable>[
          _idleController,
          _stateController,
          _squashController,
          _sparkleController,
        ]),
        builder: (context, _) {
          final bob =
              math.sin(_idleController.value * math.pi * 2) *
              (widget.isHappy || _activeReaction != null ? 4.0 : 2.0);
          final s = _squashAnim.value;
          final scaleX = 1.0 + 0.15 * s;
          final scaleY = 1.0 - 0.15 * s;

          return Transform.translate(
            offset: Offset(0, bob),
            child: Transform.scale(
              scaleX: scaleX,
              scaleY: scaleY,
              alignment: Alignment.bottomCenter,
              child: CustomPaint(
                painter: _CalicoMascotPainter(
                  palette: palette,
                  idlePhase: _idleController.value,
                  handsUpProgress: _stateController.value,
                  isOops: widget.isOops,
                  isHappy: widget.isHappy,
                  reaction: _activeReaction,
                  sparkleProgress: _sparkleController.value,
                ),
              ),
            ),
          );
        },
      ),
    );

    if (!widget.interactive) {
      return content;
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _triggerPokeReaction,
      child: content,
    );
  }
}

class _CalicoMascotPainter extends CustomPainter {
  const _CalicoMascotPainter({
    required this.palette,
    required this.idlePhase,
    required this.handsUpProgress,
    required this.isOops,
    required this.isHappy,
    required this.reaction,
    required this.sparkleProgress,
  });

  final CalicoPalette palette;
  final double idlePhase;
  final double handsUpProgress;
  final bool isOops;
  final bool isHappy;
  final MascotReaction? reaction;
  final double sparkleProgress;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w * 0.5;
    final cy = h * 0.56;
    final r = w * 0.35;
    final headRx = r * 1.12;
    final headRy = r * 0.94;

    const inkColor = Color(0xFF2A1D18);
    const creamColor = Color(0xFFFFF8F0);
    const orangeColor = Color(0xFFFF7A1A);
    const chocoColor = Color(0xFF3B2D26);
    const pinkColor = Color(0xFFFF5488);
    const softPinkColor = Color(0xFFFFA8C2);

    final strokeW = math.max(2.0, w * 0.03);
    final outline = Paint()
      ..color = inkColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeW
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;

    final hasActiveReaction = reaction != null;

    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, cy),
        width: headRx * 2.32,
        height: headRy * 2.32,
      ),
      Paint()
        ..color = palette.primary.withValues(
          alpha: (isHappy || hasActiveReaction) ? 0.22 : 0.12,
        ),
    );

    final earWiggleExtra = reaction == MascotReaction.earWiggle
        ? math.sin(sparkleProgress * math.pi * 10) * (w * 0.055)
        : 0.0;
    final earTwitch =
        math.sin(idlePhase * math.pi * 2) * (w * 0.015) + earWiggleExtra;

    final leftEarOuter = Path()
      ..moveTo(cx - headRx * 0.84, cy - headRy * 0.22)
      ..quadraticBezierTo(
        cx - headRx * 0.98,
        cy - headRy * 0.96 + earTwitch,
        cx - headRx * 0.86,
        cy - headRy * 1.14 + earTwitch,
      )
      ..quadraticBezierTo(
        cx - headRx * 0.52,
        cy - headRy * 1.04 + earTwitch * 0.5,
        cx - headRx * 0.22,
        cy - headRy * 0.78,
      )
      ..close();
    canvas.drawPath(leftEarOuter, Paint()..color = orangeColor);
    canvas.drawPath(leftEarOuter, outline);

    final leftEarInner = Path()
      ..moveTo(cx - headRx * 0.74, cy - headRy * 0.36)
      ..lineTo(cx - headRx * 0.78, cy - headRy * 0.92 + earTwitch)
      ..lineTo(cx - headRx * 0.36, cy - headRy * 0.72)
      ..close();
    canvas.drawPath(
      leftEarInner,
      Paint()..color = softPinkColor.withValues(alpha: 0.85),
    );

    final rightEarOuter = Path()
      ..moveTo(cx + headRx * 0.84, cy - headRy * 0.22)
      ..quadraticBezierTo(
        cx + headRx * 0.98,
        cy - headRy * 0.96 - earTwitch,
        cx + headRx * 0.86,
        cy - headRy * 1.14 - earTwitch,
      )
      ..quadraticBezierTo(
        cx + headRx * 0.52,
        cy - headRy * 1.04 - earTwitch * 0.5,
        cx + headRx * 0.22,
        cy - headRy * 0.78,
      )
      ..close();
    canvas.drawPath(rightEarOuter, Paint()..color = chocoColor);
    canvas.drawPath(rightEarOuter, outline);

    final rightEarInner = Path()
      ..moveTo(cx + headRx * 0.74, cy - headRy * 0.36)
      ..lineTo(cx + headRx * 0.78, cy - headRy * 0.92 - earTwitch)
      ..lineTo(cx + headRx * 0.36, cy - headRy * 0.72)
      ..close();
    canvas.drawPath(
      rightEarInner,
      Paint()..color = softPinkColor.withValues(alpha: 0.72),
    );

    if (reaction == MascotReaction.earWiggle) {
      final motionPaint = Paint()
        ..color = palette.primary.withValues(alpha: 0.75)
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.5, w * 0.02)
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(
        Rect.fromCircle(
          center: Offset(cx - headRx * 0.92, cy - headRy * 1.05),
          radius: r * 0.22,
        ),
        math.pi * 0.85,
        math.pi * 0.55,
        false,
        motionPaint,
      );
      canvas.drawArc(
        Rect.fromCircle(
          center: Offset(cx + headRx * 0.92, cy - headRy * 1.05),
          radius: r * 0.22,
        ),
        -math.pi * 0.4,
        math.pi * 0.55,
        false,
        motionPaint,
      );
    }

    final headPath = Path()
      ..moveTo(cx, cy - headRy)
      ..cubicTo(
        cx + headRx * 0.78,
        cy - headRy,
        cx + headRx * 1.04,
        cy - headRy * 0.35,
        cx + headRx,
        cy + headRy * 0.14,
      )
      ..cubicTo(
        cx + headRx * 0.98,
        cy + headRy * 0.74,
        cx + headRx * 0.56,
        cy + headRy * 0.98,
        cx,
        cy + headRy * 0.98,
      )
      ..cubicTo(
        cx - headRx * 0.56,
        cy + headRy * 0.98,
        cx - headRx * 0.98,
        cy + headRy * 0.74,
        cx - headRx,
        cy + headRy * 0.14,
      )
      ..cubicTo(
        cx - headRx * 1.04,
        cy - headRy * 0.35,
        cx - headRx * 0.78,
        cy - headRy,
        cx,
        cy - headRy,
      )
      ..close();

    canvas.drawPath(headPath, Paint()..color = creamColor);

    canvas.save();
    canvas.clipPath(headPath);
    canvas.drawCircle(
      Offset(cx - headRx * 0.66, cy - headRy * 0.42),
      r * 0.62,
      Paint()..color = orangeColor,
    );
    canvas.drawCircle(
      Offset(cx + headRx * 0.72, cy - headRy * 0.22),
      r * 0.52,
      Paint()..color = chocoColor,
    );
    canvas.restore();

    canvas.drawPath(headPath, outline);

    final blushAlpha =
        (isHappy ||
            reaction == MascotReaction.purrBliss ||
            reaction == MascotReaction.blepTongue)
        ? 0.58
        : 0.38;
    final blushPaint = Paint()..color = pinkColor.withValues(alpha: blushAlpha);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx - headRx * 0.54, cy + headRy * 0.22),
        width: r * 0.34,
        height: r * 0.18,
      ),
      blushPaint,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx + headRx * 0.54, cy + headRy * 0.22),
        width: r * 0.34,
        height: r * 0.18,
      ),
      blushPaint,
    );

    final whiskerPaint = Paint()
      ..color = inkColor.withValues(alpha: 0.68)
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.3, w * 0.016)
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(cx - headRx * 0.68, cy + headRy * 0.14),
      Offset(cx - headRx * 1.08, cy + headRy * 0.05),
      whiskerPaint,
    );
    canvas.drawLine(
      Offset(cx - headRx * 0.68, cy + headRy * 0.28),
      Offset(cx - headRx * 1.06, cy + headRy * 0.32),
      whiskerPaint,
    );
    canvas.drawLine(
      Offset(cx + headRx * 0.68, cy + headRy * 0.14),
      Offset(cx + headRx * 1.08, cy + headRy * 0.05),
      whiskerPaint,
    );
    canvas.drawLine(
      Offset(cx + headRx * 0.68, cy + headRy * 0.28),
      Offset(cx + headRx * 1.06, cy + headRy * 0.32),
      whiskerPaint,
    );

    final eyeY = cy - headRy * 0.04;
    final leftEyeX = cx - headRx * 0.34;
    final rightEyeX = cx + headRx * 0.34;

    void drawGlossyEye(double ex, double ey, {double radiusScale = 1.0}) {
      final er = r * 0.16 * radiusScale;
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(ex, ey),
          width: er * 1.9,
          height: er * 2.1,
        ),
        Paint()..color = inkColor,
      );
      canvas.drawArc(
        Rect.fromCenter(
          center: Offset(ex, ey + er * 0.18),
          width: er * 1.35,
          height: er * 1.2,
        ),
        0.2,
        math.pi - 0.4,
        false,
        Paint()
          ..color = const Color(0xFFFFB347).withValues(alpha: 0.65)
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.4, er * 0.24)
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawCircle(
        Offset(ex - er * 0.32, ey - er * 0.34),
        er * 0.36,
        Paint()..color = Colors.white,
      );
      canvas.drawCircle(
        Offset(ex + er * 0.28, ey + er * 0.22),
        er * 0.17,
        Paint()..color = Colors.white.withValues(alpha: 0.92),
      );
      canvas.drawCircle(
        Offset(ex + er * 0.34, ey - er * 0.28),
        er * 0.11,
        Paint()..color = Colors.white.withValues(alpha: 0.85),
      );
    }

    if (isOops) {
      final oopsStroke = Paint()
        ..color = inkColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(2.0, w * 0.028)
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(
        Offset(leftEyeX - r * 0.13, eyeY - r * 0.1),
        Offset(leftEyeX + r * 0.06, eyeY),
        oopsStroke,
      );
      canvas.drawLine(
        Offset(leftEyeX + r * 0.06, eyeY),
        Offset(leftEyeX - r * 0.13, eyeY + r * 0.1),
        oopsStroke,
      );
      canvas.drawLine(
        Offset(rightEyeX + r * 0.13, eyeY - r * 0.1),
        Offset(rightEyeX - r * 0.06, eyeY),
        oopsStroke,
      );
      canvas.drawLine(
        Offset(rightEyeX - r * 0.06, eyeY),
        Offset(rightEyeX + r * 0.13, eyeY + r * 0.1),
        oopsStroke,
      );
    } else if (reaction == MascotReaction.winkSparkle) {
      final winkPaint = Paint()
        ..color = inkColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(2.2, w * 0.03)
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(
        Offset(leftEyeX - r * 0.11, eyeY - r * 0.08),
        Offset(leftEyeX + r * 0.08, eyeY),
        winkPaint,
      );
      canvas.drawLine(
        Offset(leftEyeX + r * 0.08, eyeY),
        Offset(leftEyeX - r * 0.11, eyeY + r * 0.08),
        winkPaint,
      );
      drawGlossyEye(rightEyeX, eyeY, radiusScale: 1.08);
    } else if (reaction == MascotReaction.cozySleepy) {
      final sleepyArc = Paint()
        ..color = inkColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(2.2, w * 0.028)
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(
        Rect.fromCircle(
          center: Offset(leftEyeX, eyeY - r * 0.02),
          radius: r * 0.14,
        ),
        0.15,
        math.pi - 0.3,
        false,
        sleepyArc,
      );
      canvas.drawArc(
        Rect.fromCircle(
          center: Offset(rightEyeX, eyeY - r * 0.02),
          radius: r * 0.14,
        ),
        0.15,
        math.pi - 0.3,
        false,
        sleepyArc,
      );
    } else if (reaction == MascotReaction.purrBliss || isHappy) {
      final happyArc = Paint()
        ..color = inkColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(2.2, w * 0.03)
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(
        Rect.fromCircle(
          center: Offset(leftEyeX, eyeY + r * 0.05),
          radius: r * 0.15,
        ),
        math.pi + 0.15,
        math.pi - 0.3,
        false,
        happyArc,
      );
      canvas.drawArc(
        Rect.fromCircle(
          center: Offset(rightEyeX, eyeY + r * 0.05),
          radius: r * 0.15,
        ),
        math.pi + 0.15,
        math.pi - 0.3,
        false,
        happyArc,
      );
    } else if (reaction == MascotReaction.excitedMeow) {
      drawGlossyEye(leftEyeX, eyeY, radiusScale: 1.12);
      drawGlossyEye(rightEyeX, eyeY, radiusScale: 1.12);
    } else {
      final blink = idlePhase > 0.94;
      if (blink) {
        canvas.drawLine(
          Offset(leftEyeX - r * 0.13, eyeY),
          Offset(leftEyeX + r * 0.13, eyeY),
          outline,
        );
        canvas.drawLine(
          Offset(rightEyeX - r * 0.13, eyeY),
          Offset(rightEyeX + r * 0.13, eyeY),
          outline,
        );
      } else {
        drawGlossyEye(leftEyeX, eyeY);
        drawGlossyEye(rightEyeX, eyeY);
      }
    }

    final nose = Path()
      ..moveTo(cx - r * 0.095, cy + headRy * 0.12)
      ..quadraticBezierTo(
        cx,
        cy + headRy * 0.08,
        cx + r * 0.095,
        cy + headRy * 0.12,
      )
      ..lineTo(cx, cy + headRy * 0.24)
      ..close();
    canvas.drawPath(nose, Paint()..color = pinkColor);

    final mouthPaint = Paint()
      ..color = inkColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.8, w * 0.024)
      ..strokeCap = StrokeCap.round;

    if (isOops) {
      canvas.drawCircle(Offset(cx, cy + headRy * 0.38), r * 0.09, mouthPaint);
    } else if (reaction == MascotReaction.excitedMeow) {
      final openMouth = Path()
        ..moveTo(cx - r * 0.16, cy + headRy * 0.28)
        ..quadraticBezierTo(
          cx,
          cy + headRy * 0.56,
          cx + r * 0.16,
          cy + headRy * 0.28,
        )
        ..close();
      canvas.drawPath(openMouth, Paint()..color = const Color(0xFFD9385A));
      canvas.drawPath(openMouth, mouthPaint);
    } else {
      if (reaction == MascotReaction.blepTongue) {
        final tongueRect = RRect.fromRectAndCorners(
          Rect.fromCenter(
            center: Offset(cx, cy + headRy * 0.42),
            width: r * 0.19,
            height: r * 0.21,
          ),
          bottomLeft: Radius.circular(r * 0.1),
          bottomRight: Radius.circular(r * 0.1),
        );
        canvas.drawRRect(tongueRect, Paint()..color = pinkColor);
        canvas.drawRRect(
          tongueRect,
          Paint()
            ..color = inkColor
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(1.5, w * 0.018),
        );
      }
      canvas.drawArc(
        Rect.fromLTWH(cx - r * 0.2, cy + headRy * 0.22, r * 0.2, r * 0.15),
        0,
        math.pi,
        false,
        mouthPaint,
      );
      canvas.drawArc(
        Rect.fromLTWH(cx, cy + headRy * 0.22, r * 0.2, r * 0.15),
        0,
        math.pi,
        false,
        mouthPaint,
      );
    }

    final pawRestY = cy + headRy * 0.86;
    final pawCoverY = eyeY + r * 0.03;
    final pawY = pawRestY + (pawCoverY - pawRestY) * handsUpProgress;
    final pawSpread = headRx * 0.52 - (headRx * 0.19 * handsUpProgress);
    final pawRadius = r * 0.24;
    final beanPaint = Paint()..color = pinkColor.withValues(alpha: 0.72);

    for (final side in <int>[-1, 1]) {
      final pawCenter = Offset(cx + side * pawSpread, pawY);
      canvas.drawOval(
        Rect.fromCenter(
          center: pawCenter,
          width: pawRadius * 2.1,
          height: pawRadius * 1.85,
        ),
        Paint()..color = side < 0 ? creamColor : orangeColor,
      );
      canvas.drawOval(
        Rect.fromCenter(
          center: pawCenter,
          width: pawRadius * 2.1,
          height: pawRadius * 1.85,
        ),
        outline,
      );
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(pawCenter.dx, pawCenter.dy + pawRadius * 0.18),
          width: pawRadius * 0.74,
          height: pawRadius * 0.56,
        ),
        beanPaint,
      );
      for (final toeOffset in <Offset>[
        Offset(-pawRadius * 0.38, -pawRadius * 0.22),
        Offset(0, -pawRadius * 0.34),
        Offset(pawRadius * 0.38, -pawRadius * 0.22),
      ]) {
        canvas.drawCircle(pawCenter + toeOffset, pawRadius * 0.16, beanPaint);
      }
    }

    if (reaction != null) {
      _paintReactionSparkles(
        canvas: canvas,
        cx: cx,
        cy: cy,
        headRx: headRx,
        headRy: headRy,
        r: r,
        reaction: reaction!,
        progress: sparkleProgress,
        primary: palette.primary,
        accent: palette.accent,
        pink: pinkColor,
      );
    }
  }

  void _paintReactionSparkles({
    required Canvas canvas,
    required double cx,
    required double cy,
    required double headRx,
    required double headRy,
    required double r,
    required MascotReaction reaction,
    required double progress,
    required Color primary,
    required Color accent,
    required Color pink,
  }) {
    final fade = progress < 0.15
        ? (progress / 0.15)
        : (progress > 0.78 ? (1.0 - (progress - 0.78) / 0.22) : 1.0);
    final alpha = fade.clamp(0.0, 1.0);
    if (alpha <= 0.01) return;

    final floatY = -r * 0.38 * progress;
    final starSize = r * 0.17;
    final heartSize = r * 0.2;

    switch (reaction) {
      case MascotReaction.purrBliss:
        _drawVectorHeart(
          canvas,
          Offset(cx - headRx * 0.96, cy - headRy * 0.55 + floatY),
          heartSize,
          pink.withValues(alpha: alpha),
        );
        _drawVectorHeart(
          canvas,
          Offset(cx + headRx * 0.98, cy - headRy * 0.32 + floatY * 0.8),
          heartSize * 0.82,
          primary.withValues(alpha: alpha),
        );
      case MascotReaction.winkSparkle:
        _drawFourPointStar(
          canvas,
          Offset(cx + headRx * 0.92, cy - headRy * 0.62 + floatY * 0.6),
          starSize * 1.15,
          accent.withValues(alpha: alpha),
        );
        _drawFourPointStar(
          canvas,
          Offset(cx - headRx * 0.88, cy - headRy * 0.42 + floatY * 0.4),
          starSize * 0.75,
          primary.withValues(alpha: alpha),
        );
      case MascotReaction.blepTongue:
        _drawVectorHeart(
          canvas,
          Offset(cx + headRx * 0.9, cy - headRy * 0.48 + floatY * 0.7),
          heartSize * 0.88,
          pink.withValues(alpha: alpha),
        );
        _drawFourPointStar(
          canvas,
          Offset(cx - headRx * 0.94, cy - headRy * 0.25 + floatY * 0.5),
          starSize * 0.78,
          accent.withValues(alpha: alpha),
        );
      case MascotReaction.earWiggle:
        _drawFourPointStar(
          canvas,
          Offset(cx, cy - headRy * 1.18 + floatY * 0.35),
          starSize,
          primary.withValues(alpha: alpha),
        );
      case MascotReaction.cozySleepy:
        _drawVectorCrescent(
          canvas,
          Offset(cx + headRx * 0.92, cy - headRy * 0.75 + floatY * 0.5),
          r * 0.16,
          accent.withValues(alpha: alpha),
        );
        _drawFourPointStar(
          canvas,
          Offset(cx - headRx * 0.9, cy - headRy * 0.6 + floatY * 0.7),
          starSize * 0.7,
          primary.withValues(alpha: alpha * 0.85),
        );
      case MascotReaction.excitedMeow:
        _drawFourPointStar(
          canvas,
          Offset(cx - headRx * 0.96, cy - headRy * 0.65 + floatY * 0.5),
          starSize * 1.1,
          primary.withValues(alpha: alpha),
        );
        _drawFourPointStar(
          canvas,
          Offset(cx + headRx * 0.96, cy - headRy * 0.65 + floatY * 0.5),
          starSize * 1.1,
          accent.withValues(alpha: alpha),
        );
        _drawVectorHeart(
          canvas,
          Offset(cx, cy - headRy * 1.15 + floatY * 0.6),
          heartSize * 0.85,
          pink.withValues(alpha: alpha),
        );
    }
  }

  void _drawFourPointStar(
    Canvas canvas,
    Offset center,
    double radius,
    Color color,
  ) {
    final inner = radius * 0.34;
    final path = Path()
      ..moveTo(center.dx, center.dy - radius)
      ..quadraticBezierTo(
        center.dx + inner * 0.35,
        center.dy - inner * 0.35,
        center.dx + radius,
        center.dy,
      )
      ..quadraticBezierTo(
        center.dx + inner * 0.35,
        center.dy + inner * 0.35,
        center.dx,
        center.dy + radius,
      )
      ..quadraticBezierTo(
        center.dx - inner * 0.35,
        center.dy + inner * 0.35,
        center.dx - radius,
        center.dy,
      )
      ..quadraticBezierTo(
        center.dx - inner * 0.35,
        center.dy - inner * 0.35,
        center.dx,
        center.dy - radius,
      )
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  void _drawVectorHeart(
    Canvas canvas,
    Offset center,
    double size,
    Color color,
  ) {
    final top = center.dy - size * 0.35;
    final path = Path()
      ..moveTo(center.dx, center.dy + size * 0.55)
      ..cubicTo(
        center.dx - size * 0.95,
        center.dy + size * 0.05,
        center.dx - size * 0.65,
        top - size * 0.45,
        center.dx,
        top + size * 0.12,
      )
      ..cubicTo(
        center.dx + size * 0.65,
        top - size * 0.45,
        center.dx + size * 0.95,
        center.dy + size * 0.05,
        center.dx,
        center.dy + size * 0.55,
      )
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  void _drawVectorCrescent(
    Canvas canvas,
    Offset center,
    double radius,
    Color color,
  ) {
    final outer = Path()
      ..addOval(Rect.fromCircle(center: center, radius: radius));
    final inner = Path()
      ..addOval(
        Rect.fromCircle(
          center: Offset(center.dx + radius * 0.42, center.dy - radius * 0.16),
          radius: radius * 0.82,
        ),
      );
    final crescent = Path.combine(PathOperation.difference, outer, inner);
    canvas.drawPath(crescent, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _CalicoMascotPainter oldDelegate) {
    return oldDelegate.idlePhase != idlePhase ||
        oldDelegate.handsUpProgress != handsUpProgress ||
        oldDelegate.isOops != isOops ||
        oldDelegate.isHappy != isHappy ||
        oldDelegate.reaction != reaction ||
        oldDelegate.sparkleProgress != sparkleProgress ||
        oldDelegate.palette.id != palette.id;
  }
}
