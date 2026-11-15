import 'package:flutter/material.dart';

import '../services/audio_haptic_service.dart';
import '../theme/calico_theme_controller.dart';
import 'calico_tap.dart';

enum CalicoButtonVariant { primary, secondary, danger, ghost }

class CalicoButton extends StatelessWidget {
  const CalicoButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.leading,
    this.variant = CalicoButtonVariant.primary,
    this.isLoading = false,
    this.expanded = true,
    this.sfx = CalicoSfxType.clickPop,
    this.padding = const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final Widget? leading;
  final CalicoButtonVariant variant;
  final bool isLoading;
  final bool expanded;
  final CalicoSfxType sfx;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final palette = CalicoThemeRebuildScope.paletteOf(context);
    final enabled = onPressed != null && !isLoading;

    final Color fillColor;
    final Color lipColor;
    final Color textColor;
    final Color borderColor;

    switch (variant) {
      case CalicoButtonVariant.primary:
        fillColor = enabled ? palette.primary : palette.border;
        lipColor = enabled ? palette.primaryDark : palette.border;
        textColor = enabled ? Colors.white : palette.textSecondary;
        borderColor = enabled ? palette.primaryDark : palette.border;
      case CalicoButtonVariant.secondary:
        fillColor = palette.surfaceAlt;
        lipColor = palette.border;
        textColor = enabled ? palette.textPrimary : palette.textSecondary;
        borderColor = palette.border;
      case CalicoButtonVariant.danger:
        fillColor = enabled ? palette.danger : palette.border;
        lipColor = enabled ? const Color(0xFFA72224) : palette.border;
        textColor = enabled ? Colors.white : palette.textSecondary;
        borderColor = lipColor;
      case CalicoButtonVariant.ghost:
        fillColor = Colors.transparent;
        lipColor = Colors.transparent;
        textColor = enabled ? palette.primary : palette.textSecondary;
        borderColor = enabled
            ? palette.border
            : palette.border.withValues(alpha: 0.6);
    }

    final radius = BorderRadius.circular(CalicoGeometry.buttonRadius);

    return CalicoTap(
      enabled: enabled,
      onTap: onPressed,
      sfx: sfx,
      borderRadius: radius,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 140),
        opacity: enabled ? 1.0 : 0.72,
        child: Container(
          width: expanded ? double.infinity : null,
          padding: padding,
          decoration: BoxDecoration(
            color: fillColor,
            borderRadius: radius,
            border: Border.all(
              color: borderColor,
              width: CalicoGeometry.borderWidth,
            ),
            boxShadow: variant == CalicoButtonVariant.ghost
                ? null
                : [
                    BoxShadow(
                      color: lipColor,
                      offset: const Offset(0, CalicoGeometry.tactileLipHeight),
                      blurRadius: 0,
                    ),
                  ],
          ),
          child: Row(
            mainAxisSize: expanded ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (isLoading) ...[
                SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.3,
                    valueColor: AlwaysStoppedAnimation<Color>(textColor),
                  ),
                ),
                const SizedBox(width: 10),
              ] else if (leading != null) ...[
                leading!,
                const SizedBox(width: 8),
              ] else if (icon != null) ...[
                Icon(icon, size: 19, color: textColor),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: textColor,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.1,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
