import 'package:flutter/material.dart';

import '../services/audio_haptic_service.dart';
import '../theme/calico_theme_controller.dart';
import 'calico_tap.dart';

class CalicoIconButton extends StatelessWidget {
  const CalicoIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.tooltip,
    this.size = 44,
    this.backgroundColor,
    this.iconColor,
    this.sfx = CalicoSfxType.clickPop,
  });

  final Widget icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final double size;
  final Color? backgroundColor;
  final Color? iconColor;
  final CalicoSfxType sfx;

  @override
  Widget build(BuildContext context) {
    final palette = CalicoThemeRebuildScope.paletteOf(context);
    final radius = BorderRadius.circular(CalicoGeometry.buttonRadius);

    Widget button = CalicoTap(
      enabled: onPressed != null,
      onTap: onPressed,
      sfx: sfx,
      borderRadius: radius,
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: backgroundColor ?? palette.surface,
          borderRadius: radius,
          border: Border.all(
            color: palette.border,
            width: CalicoGeometry.borderWidth,
          ),
          boxShadow: [
            BoxShadow(
              color: palette.border,
              offset: const Offset(0, 2),
              blurRadius: 0,
            ),
          ],
        ),
        child: IconTheme(
          data: IconThemeData(
            color: iconColor ?? palette.textPrimary,
            size: size * 0.48,
          ),
          child: icon,
        ),
      ),
    );

    if (tooltip != null && tooltip!.isNotEmpty) {
      button = Tooltip(message: tooltip!, child: button);
    }
    return button;
  }
}
