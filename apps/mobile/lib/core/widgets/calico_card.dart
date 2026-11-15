import 'package:flutter/material.dart';

import '../services/audio_haptic_service.dart';
import '../theme/calico_theme_controller.dart';
import 'calico_tap.dart';

class CalicoCard extends StatelessWidget {
  const CalicoCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(16),
    this.useAltSurface = false,
    this.borderColor,
    this.sfx = CalicoSfxType.clickPop,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final bool useAltSurface;
  final Color? borderColor;
  final CalicoSfxType sfx;

  @override
  Widget build(BuildContext context) {
    final palette = CalicoThemeRebuildScope.paletteOf(context);
    final radius = BorderRadius.circular(CalicoGeometry.cardRadius);

    final box = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: useAltSurface ? palette.surfaceAlt : palette.surface,
        borderRadius: radius,
        border: Border.all(
          color: borderColor ?? palette.border,
          width: CalicoGeometry.borderWidth,
        ),
        boxShadow: [
          BoxShadow(
            color: (borderColor ?? palette.border).withValues(alpha: 0.75),
            offset: const Offset(0, CalicoGeometry.tactileLipHeight),
            blurRadius: 0,
          ),
        ],
      ),
      child: child,
    );

    if (onTap == null) return box;
    return CalicoTap(onTap: onTap, sfx: sfx, borderRadius: radius, child: box);
  }
}
