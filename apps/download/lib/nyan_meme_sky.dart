import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

enum NyanCatVariant {
  classicPopTart,
  sakura,
  marmalade,
  pixelBlep,
  matcha,
  espresso,
}

class NyanMemeSpriteSpec {
  const NyanMemeSpriteSpec({
    required this.variant,
    required this.yFraction,
    required this.speed,
    required this.phaseOffset,
    required this.scale,
    required this.callout,
  });

  final NyanCatVariant variant;
  final double yFraction;
  final double speed;
  final double phaseOffset;
  final double scale;
  final String callout;
}

const List<NyanMemeSpriteSpec> defaultNyanMemeSprites = <NyanMemeSpriteSpec>[
  NyanMemeSpriteSpec(
    variant: NyanCatVariant.classicPopTart,
    yFraction: 0.14,
    speed: 0.11,
    phaseOffset: 0.08,
    scale: 1.05,
    callout: 'NYAN~',
  ),
  NyanMemeSpriteSpec(
    variant: NyanCatVariant.sakura,
    yFraction: 0.25,
    speed: 0.085,
    phaseOffset: 0.42,
    scale: 0.86,
    callout: 'MEOW!',
  ),
  NyanMemeSpriteSpec(
    variant: NyanCatVariant.marmalade,
    yFraction: 0.38,
    speed: 0.095,
    phaseOffset: 0.72,
    scale: 0.94,
    callout: 'PURR~',
  ),
  NyanMemeSpriteSpec(
    variant: NyanCatVariant.pixelBlep,
    yFraction: 0.56,
    speed: 0.125,
    phaseOffset: 0.24,
    scale: 0.90,
    callout: 'BOOP!',
  ),
  NyanMemeSpriteSpec(
    variant: NyanCatVariant.matcha,
    yFraction: 0.70,
    speed: 0.078,
    phaseOffset: 0.57,
    scale: 0.82,
    callout: 'MEW~',
  ),
  NyanMemeSpriteSpec(
    variant: NyanCatVariant.espresso,
    yFraction: 0.82,
    speed: 0.105,
    phaseOffset: 0.89,
    scale: 0.96,
    callout: 'NYAN!',
  ),
  NyanMemeSpriteSpec(
    variant: NyanCatVariant.sakura,
    yFraction: 0.10,
    speed: 0.068,
    phaseOffset: 0.61,
    scale: 0.68,
    callout: 'PURR!',
  ),
  NyanMemeSpriteSpec(
    variant: NyanCatVariant.marmalade,
    yFraction: 0.90,
    speed: 0.088,
    phaseOffset: 0.34,
    scale: 0.74,
    callout: 'BOOP!',
  ),
];

class SparkleBurst {
  const SparkleBurst({required this.origin, required this.createdAtSeconds});

  final Offset origin;
  final double createdAtSeconds;
}

class NyanMemeSky extends StatefulWidget {
  const NyanMemeSky({
    super.key,
    this.sprites = defaultNyanMemeSprites,
    this.child,
  });

  final List<NyanMemeSpriteSpec> sprites;
  final Widget? child;

  @override
  State<NyanMemeSky> createState() => NyanMemeSkyState();
}

class NyanMemeSkyState extends State<NyanMemeSky>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  final List<SparkleBurst> _bursts = <SparkleBurst>[];

  double get _elapsedSeconds =>
      (_controller.lastElapsedDuration?.inMicroseconds ?? 0) / 1000000.0;

  @visibleForTesting
  int get activeBurstCount => _bursts.length;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 24),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _handlePointerDown(PointerDownEvent event) {
    final now = _elapsedSeconds;
    setState(() {
      _bursts.removeWhere((b) => (now - b.createdAtSeconds).abs() > 0.85);
      if (_bursts.length >= 12) {
        _bursts.removeAt(0);
      }
      _bursts.add(
        SparkleBurst(origin: event.localPosition, createdAtSeconds: now),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: _handlePointerDown,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _controller,
                builder: (context, _) {
                  final elapsed = _elapsedSeconds;
                  return CustomPaint(
                    painter: NyanMemeSkyPainter(
                      progress: _controller.value,
                      elapsedSeconds: elapsed,
                      sprites: widget.sprites,
                      bursts: List<SparkleBurst>.unmodifiable(_bursts),
                    ),
                  );
                },
              ),
            ),
          ),
          if (widget.child != null) widget.child!,
        ],
      ),
    );
  }
}

class _PixelStarSpec {
  const _PixelStarSpec(this.xFrac, this.yFrac, this.phase, this.size);

  final double xFrac;
  final double yFrac;
  final double phase;
  final double size;
}

const List<_PixelStarSpec> _pixelStars = <_PixelStarSpec>[
  _PixelStarSpec(0.06, 0.08, 0.2, 3.0),
  _PixelStarSpec(0.14, 0.22, 1.3, 2.4),
  _PixelStarSpec(0.21, 0.11, 2.4, 3.4),
  _PixelStarSpec(0.31, 0.30, 0.7, 2.2),
  _PixelStarSpec(0.42, 0.07, 1.9, 3.0),
  _PixelStarSpec(0.55, 0.17, 2.8, 2.6),
  _PixelStarSpec(0.67, 0.09, 0.5, 3.2),
  _PixelStarSpec(0.79, 0.21, 1.6, 2.5),
  _PixelStarSpec(0.89, 0.12, 2.1, 3.4),
  _PixelStarSpec(0.94, 0.33, 0.9, 2.4),
  _PixelStarSpec(0.08, 0.47, 1.7, 2.6),
  _PixelStarSpec(0.17, 0.65, 2.5, 3.2),
  _PixelStarSpec(0.28, 0.86, 0.4, 2.8),
  _PixelStarSpec(0.45, 0.91, 1.4, 3.0),
  _PixelStarSpec(0.61, 0.78, 2.6, 2.4),
  _PixelStarSpec(0.75, 0.88, 0.8, 3.2),
  _PixelStarSpec(0.86, 0.64, 1.8, 2.8),
  _PixelStarSpec(0.93, 0.77, 2.9, 2.6),
  _PixelStarSpec(0.11, 0.82, 1.1, 3.0),
  _PixelStarSpec(0.72, 0.45, 2.2, 2.5),
];

class _VariantTheme {
  const _VariantTheme({
    required this.trailColors,
    required this.crustColor,
    required this.icingColor,
    required this.sprinkleColors,
    required this.furColor,
    required this.earInnerColor,
    required this.cheekColor,
    required this.tagBackground,
    required this.tagBorder,
    required this.tagText,
    this.hasBlep = false,
    this.hasCalicoSpots = false,
  });

  final List<Color> trailColors;
  final Color crustColor;
  final Color icingColor;
  final List<Color> sprinkleColors;
  final Color furColor;
  final Color earInnerColor;
  final Color cheekColor;
  final Color tagBackground;
  final Color tagBorder;
  final Color tagText;
  final bool hasBlep;
  final bool hasCalicoSpots;
}

_VariantTheme _themeForVariant(NyanCatVariant variant) {
  switch (variant) {
    case NyanCatVariant.classicPopTart:
      return const _VariantTheme(
        trailColors: <Color>[
          Color(0xFFFF3B30),
          Color(0xFFFF9500),
          Color(0xFFFFCC00),
          Color(0xFF34C759),
          Color(0xFF007AFF),
          Color(0xFFAF52DE),
        ],
        crustColor: Color(0xFFE4B476),
        icingColor: Color(0xFFFF99C8),
        sprinkleColors: <Color>[
          Color(0xFFFF3B7F),
          Color(0xFFFFE066),
          Color(0xFF6EC1FF),
        ],
        furColor: Color(0xFF9CA3AF),
        earInnerColor: Color(0xFFFFB5C9),
        cheekColor: Color(0xFFFF8CA8),
        tagBackground: Color(0xFF2B1B12),
        tagBorder: Color(0xFFFFB347),
        tagText: Color(0xFFFAF2EA),
        hasCalicoSpots: true,
      );
    case NyanCatVariant.sakura:
      return const _VariantTheme(
        trailColors: <Color>[
          Color(0xFFFF85B3),
          Color(0xFFFFA8CC),
          Color(0xFFFFD1E3),
          Color(0xFFFFE8F1),
          Color(0xFFFFC1D9),
          Color(0xFFF472B6),
        ],
        crustColor: Color(0xFFF6D2B8),
        icingColor: Color(0xFFFFC2DC),
        sprinkleColors: <Color>[
          Color(0xFFFFFFFF),
          Color(0xFFFF5C93),
          Color(0xFFFFD166),
        ],
        furColor: Color(0xFFFFE5EE),
        earInnerColor: Color(0xFFFF8FB8),
        cheekColor: Color(0xFFFF7AA8),
        tagBackground: Color(0xFF3A1D2B),
        tagBorder: Color(0xFFFF99C8),
        tagText: Color(0xFFFFF2F7),
      );
    case NyanCatVariant.marmalade:
      return const _VariantTheme(
        trailColors: <Color>[
          Color(0xFFFF6B1A),
          Color(0xFFFF8F3D),
          Color(0xFFFFB347),
          Color(0xFFFFD873),
          Color(0xFFFFAE52),
          Color(0xFFE86A17),
        ],
        crustColor: Color(0xFFD9965B),
        icingColor: Color(0xFFFFD599),
        sprinkleColors: <Color>[
          Color(0xFFFF7A1A),
          Color(0xFFFAF2EA),
          Color(0xFF7B4829),
        ],
        furColor: Color(0xFFF59E42),
        earInnerColor: Color(0xFFFFCBA4),
        cheekColor: Color(0xFFFF7F50),
        tagBackground: Color(0xFF2B1B12),
        tagBorder: Color(0xFFFF8F3D),
        tagText: Color(0xFFFFF5EB),
      );
    case NyanCatVariant.pixelBlep:
      return const _VariantTheme(
        trailColors: <Color>[
          Color(0xFF5EEAD4),
          Color(0xFF67E8F9),
          Color(0xFF93C5FD),
          Color(0xFFC4B5FD),
          Color(0xFFF0ABFC),
          Color(0xFFFDA4AF),
        ],
        crustColor: Color(0xFF6E4734),
        icingColor: Color(0xFFFDF2F8),
        sprinkleColors: <Color>[
          Color(0xFF38BDF8),
          Color(0xFFF472B6),
          Color(0xFFFACC15),
        ],
        furColor: Color(0xFF332926),
        earInnerColor: Color(0xFFF9A8D4),
        cheekColor: Color(0xFFFB7185),
        tagBackground: Color(0xFF1F1816),
        tagBorder: Color(0xFF67E8F9),
        tagText: Color(0xFFF8FAFC),
        hasBlep: true,
      );
    case NyanCatVariant.matcha:
      return const _VariantTheme(
        trailColors: <Color>[
          Color(0xFF86EFAC),
          Color(0xFFBBF7D0),
          Color(0xFFFEF08A),
          Color(0xFFFED7AA),
          Color(0xFFFECDD3),
          Color(0xFF6EE7B7),
        ],
        crustColor: Color(0xFFE7C59A),
        icingColor: Color(0xFFA7F3D0),
        sprinkleColors: <Color>[
          Color(0xFF10B981),
          Color(0xFFFFFBEB),
          Color(0xFFFB923C),
        ],
        furColor: Color(0xFFFAF2EA),
        earInnerColor: Color(0xFFFDA4AF),
        cheekColor: Color(0xFFFCA5A5),
        tagBackground: Color(0xFF1B2B22),
        tagBorder: Color(0xFF86EFAC),
        tagText: Color(0xFFECFDF5),
      );
    case NyanCatVariant.espresso:
      return const _VariantTheme(
        trailColors: <Color>[
          Color(0xFFFFB347),
          Color(0xFFFF8F3D),
          Color(0xFFC87D4B),
          Color(0xFF8D5524),
          Color(0xFFD4A373),
          Color(0xFFFFDDA1),
        ],
        crustColor: Color(0xFFA66E44),
        icingColor: Color(0xFFFFE6C7),
        sprinkleColors: <Color>[
          Color(0xFF6B3E1E),
          Color(0xFFFF8F3D),
          Color(0xFFFFFFFF),
        ],
        furColor: Color(0xFF5C3A28),
        earInnerColor: Color(0xFFE6A57E),
        cheekColor: Color(0xFFFF8F3D),
        tagBackground: Color(0xFF1C1410),
        tagBorder: Color(0xFFFFB347),
        tagText: Color(0xFFFAF2EA),
        hasCalicoSpots: true,
      );
  }
}

class NyanMemeSkyPainter extends CustomPainter {
  const NyanMemeSkyPainter({
    required this.progress,
    required this.elapsedSeconds,
    required this.sprites,
    required this.bursts,
  });

  final double progress;
  final double elapsedSeconds;
  final List<NyanMemeSpriteSpec> sprites;
  final List<SparkleBurst> bursts;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    _paintStars(canvas, size);

    for (final sprite in sprites) {
      _paintSprite(canvas, size, sprite);
    }

    _paintBursts(canvas);
  }

  void _paintStars(Canvas canvas, Size size) {
    final starPaint = Paint()..style = PaintingStyle.fill;
    for (final star in _pixelStars) {
      final twinkle =
          0.35 +
          0.65 *
              (0.5 +
                  0.5 *
                      math.sin(
                        progress * math.pi * 2 * 4 + star.phase * math.pi,
                      ));
      final cx = star.xFrac * size.width;
      final cy = star.yFrac * size.height;
      final s = star.size * (0.8 + twinkle * 0.45);
      starPaint.color = const Color(0xFFFFE7C7)
          .withValues(alpha: 0.25 + twinkle * 0.55);

      canvas.drawRect(
        Rect.fromCenter(center: Offset(cx, cy), width: s, height: s),
        starPaint,
      );
      canvas.drawRect(
        Rect.fromCenter(
          center: Offset(cx - s, cy),
          width: s * 0.85,
          height: s * 0.65,
        ),
        starPaint,
      );
      canvas.drawRect(
        Rect.fromCenter(
          center: Offset(cx + s, cy),
          width: s * 0.85,
          height: s * 0.65,
        ),
        starPaint,
      );
      canvas.drawRect(
        Rect.fromCenter(
          center: Offset(cx, cy - s),
          width: s * 0.65,
          height: s * 0.85,
        ),
        starPaint,
      );
      canvas.drawRect(
        Rect.fromCenter(
          center: Offset(cx, cy + s),
          width: s * 0.65,
          height: s * 0.85,
        ),
        starPaint,
      );
    }
  }

  void _paintSprite(Canvas canvas, Size size, NyanMemeSpriteSpec sprite) {
    final theme = _themeForVariant(sprite.variant);
    final travelSpan = size.width + 320;
    final cycle = (sprite.phaseOffset + elapsedSeconds * sprite.speed) % 1.0;
    final x = -160 + cycle * travelSpan;
    final bobY =
        math.sin(elapsedSeconds * 3.4 + sprite.phaseOffset * math.pi * 2) *
        9.0 *
        sprite.scale;
    final y = sprite.yFraction * size.height + bobY;

    canvas.save();
    canvas.translate(x, y);
    canvas.scale(sprite.scale, sprite.scale);

    const trailLength = 128.0;
    const segments = 16;
    const segmentWidth = trailLength / segments;
    const bandHeight = 4.2;
    for (int s = 0; s < segments; s++) {
      final segX = -trailLength + s * segmentWidth;
      final waveOffset =
          math.sin(elapsedSeconds * 8.0 + s * 0.75 + sprite.phaseOffset * 6) *
          3.2;
      final snappedWave = (waveOffset / 2.0).round() * 2.0;
      for (int b = 0; b < theme.trailColors.length; b++) {
        final paint = Paint()
          ..color = theme.trailColors[b].withValues(
            alpha: (0.28 + 0.65 * (s / segments)).clamp(0.0, 0.92),
          );
        canvas.drawRect(
          Rect.fromLTWH(
            segX,
            -12.5 + b * bandHeight + snappedWave,
            segmentWidth + 0.8,
            bandHeight + 0.3,
          ),
          paint,
        );
      }
    }

    final pawBounce =
        math.sin(elapsedSeconds * 11.0 + sprite.phaseOffset * 5) * 2.2;
    final darkOutline = Paint()..color = const Color(0xFF1A120E);
    final furPaint = Paint()..color = theme.furColor;

    final tailSwing =
        math.cos(elapsedSeconds * 9.0 + sprite.phaseOffset * 4) * 2.5;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(-12, -2 + tailSwing, 13, 6),
        const Radius.circular(3),
      ),
      darkOutline,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(-11, -1 + tailSwing, 11, 4),
        const Radius.circular(2),
      ),
      furPaint,
    );

    for (final pawX in <double>[2.0, 12.0, 25.0, 34.0]) {
      final shift = (pawX < 18) ? pawBounce : -pawBounce;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(pawX, 13 + shift * 0.5, 6, 7),
          const Radius.circular(2.5),
        ),
        darkOutline,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(pawX + 1, 13.5 + shift * 0.5, 4, 5),
          const Radius.circular(2),
        ),
        furPaint,
      );
    }

    final bodyRect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(0, -15, 36, 29),
      const Radius.circular(6),
    );
    canvas.drawRRect(bodyRect, darkOutline);

    final crustRect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(2, -13, 32, 25),
      const Radius.circular(5),
    );
    canvas.drawRRect(crustRect, Paint()..color = theme.crustColor);

    final icingRect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(5, -10, 26, 19),
      const Radius.circular(4),
    );
    canvas.drawRRect(icingRect, Paint()..color = theme.icingColor);

    final sprinkleOffsets = <Offset>[
      const Offset(9, -6),
      const Offset(16, -7),
      const Offset(24, -4),
      const Offset(11, 2),
      const Offset(20, 4),
      const Offset(26, 1),
    ];
    for (int i = 0; i < sprinkleOffsets.length; i++) {
      final sp = sprinkleOffsets[i];
      final color = theme.sprinkleColors[i % theme.sprinkleColors.length];
      canvas.drawRect(
        Rect.fromLTWH(sp.dx, sp.dy, 2.8, 2.8),
        Paint()..color = color,
      );
    }

    final leftEar = Path()
      ..moveTo(28, -11)
      ..lineTo(31, -22)
      ..lineTo(38, -13)
      ..close();
    final rightEar = Path()
      ..moveTo(43, -13)
      ..lineTo(49, -22)
      ..lineTo(52, -11)
      ..close();
    canvas.drawPath(leftEar, darkOutline);
    canvas.drawPath(rightEar, darkOutline);

    final leftEarInner = Path()
      ..moveTo(30, -12)
      ..lineTo(32, -19)
      ..lineTo(36, -13)
      ..close();
    final rightEarInner = Path()
      ..moveTo(45, -13)
      ..lineTo(48, -19)
      ..lineTo(50, -12)
      ..close();
    canvas.drawPath(leftEarInner, Paint()..color = theme.earInnerColor);
    canvas.drawPath(rightEarInner, Paint()..color = theme.earInnerColor);

    final headOutline = RRect.fromRectAndRadius(
      const Rect.fromLTWH(27, -14, 27, 23),
      const Radius.circular(8),
    );
    canvas.drawRRect(headOutline, darkOutline);

    final headFill = RRect.fromRectAndRadius(
      const Rect.fromLTWH(29, -12, 23, 19),
      const Radius.circular(6.5),
    );
    canvas.drawRRect(headFill, furPaint);

    if (theme.hasCalicoSpots) {
      canvas.drawCircle(
        const Offset(34, -8),
        3.6,
        Paint()..color = const Color(0xFFFF8F3D).withValues(alpha: 0.75),
      );
      canvas.drawCircle(
        const Offset(48, 2),
        3.2,
        Paint()..color = const Color(0xFF4A372D).withValues(alpha: 0.55),
      );
    }

    final cheekPaint = Paint()..color = theme.cheekColor.withValues(alpha: 0.8);
    canvas.drawRect(const Rect.fromLTWH(31, -1, 4, 3), cheekPaint);
    canvas.drawRect(const Rect.fromLTWH(46, -1, 4, 3), cheekPaint);

    final eyePaint = Paint()..color = const Color(0xFF140E0C);
    final shinePaint = Paint()..color = const Color(0xFFFFFFFF);
    canvas.drawRect(const Rect.fromLTWH(34, -6, 3.5, 4), eyePaint);
    canvas.drawRect(const Rect.fromLTWH(44, -6, 3.5, 4), eyePaint);
    canvas.drawRect(const Rect.fromLTWH(34.5, -5.5, 1.5, 1.5), shinePaint);
    canvas.drawRect(const Rect.fromLTWH(44.5, -5.5, 1.5, 1.5), shinePaint);

    canvas.drawRect(const Rect.fromLTWH(39.5, -3, 2.5, 2), eyePaint);
    if (theme.hasBlep) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(39.2, -0.5, 3.2, 4.2),
          const Radius.circular(1.5),
        ),
        Paint()..color = const Color(0xFFFF5C93),
      );
    } else {
      canvas.drawRect(const Rect.fromLTWH(37.5, -0.5, 2, 1.5), eyePaint);
      canvas.drawRect(const Rect.fromLTWH(42, -0.5, 2, 1.5), eyePaint);
    }

    final whiskerPaint = Paint()
      ..color = const Color(0xFFFAF2EA).withValues(alpha: 0.72)
      ..strokeWidth = 1.1;
    canvas.drawLine(const Offset(26, -3), const Offset(30, -2), whiskerPaint);
    canvas.drawLine(const Offset(26, 0), const Offset(30, 0), whiskerPaint);
    canvas.drawLine(const Offset(51, -2), const Offset(55, -3), whiskerPaint);
    canvas.drawLine(const Offset(51, 0), const Offset(55, 0), whiskerPaint);

    final textPainter = TextPainter(
      text: TextSpan(
        text: sprite.callout,
        style: TextStyle(
          color: theme.tagText,
          fontSize: 9.5,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.7,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    final tagRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(46, -32, textPainter.width + 12, 16),
      const Radius.circular(8),
    );
    canvas.drawRRect(
      tagRect,
      Paint()..color = theme.tagBackground.withValues(alpha: 0.90),
    );
    canvas.drawRRect(
      tagRect,
      Paint()
        ..color = theme.tagBorder.withValues(alpha: 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
    textPainter.paint(canvas, const Offset(52, -29.5));

    canvas.restore();
  }

  void _paintBursts(Canvas canvas) {
    const burstColors = <Color>[
      Color(0xFFFFB347),
      Color(0xFFFF85B3),
      Color(0xFF67E8F9),
      Color(0xFF86EFAC),
      Color(0xFFFAF2EA),
    ];

    for (final burst in bursts) {
      final age = elapsedSeconds - burst.createdAtSeconds;
      if (age < 0 || age > 0.85) continue;
      final t = (age / 0.85).clamp(0.0, 1.0);
      final alpha = (1.0 - t).clamp(0.0, 1.0);
      final radius = 8.0 + t * 44.0;

      for (int i = 0; i < 8; i++) {
        final angle = (i * math.pi / 4) + t * 0.45;
        final px = burst.origin.dx + math.cos(angle) * radius;
        final py = burst.origin.dy + math.sin(angle) * radius;
        final color = burstColors[i % burstColors.length].withValues(
          alpha: alpha,
        );
        final size = 5.0 * (1.0 - t * 0.55);
        canvas.drawRect(
          Rect.fromCenter(center: Offset(px, py), width: size, height: size),
          Paint()..color = color,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant NyanMemeSkyPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.elapsedSeconds != elapsedSeconds ||
        oldDelegate.bursts.length != bursts.length ||
        oldDelegate.sprites != sprites;
  }
}
