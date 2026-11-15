import 'package:flutter/material.dart';

import '../services/audio_haptic_service.dart';
import '../theme/calico_theme_controller.dart';
import 'calico_tap.dart';

class CalicoChip extends StatelessWidget {
  const CalicoChip({
    super.key,
    required this.label,
    this.selected = false,
    this.onTap,
    this.icon,
    this.sfx = CalicoSfxType.clickPop,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final IconData? icon;
  final CalicoSfxType sfx;

  @override
  Widget build(BuildContext context) {
    final palette = CalicoThemeRebuildScope.paletteOf(context);
    final radius = BorderRadius.circular(999);

    return CalicoTap(
      enabled: onTap != null,
      onTap: onTap,
      sfx: sfx,
      borderRadius: radius,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? palette.primary : palette.surface,
          borderRadius: radius,
          border: Border.all(
            color: selected ? palette.primaryDark : palette.border,
            width: CalicoGeometry.borderWidth,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(
                icon,
                size: 16,
                color: selected ? Colors.white : palette.textPrimary,
              ),
              const SizedBox(width: 6),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: selected ? Colors.white : palette.textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
