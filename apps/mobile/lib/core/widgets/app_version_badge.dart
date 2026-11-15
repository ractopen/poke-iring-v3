import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import '../constants/app_version.dart';
import '../services/audio_haptic_service.dart';
import '../theme/calico_theme_controller.dart';
import '../tutorial/tutorial_coordinator.dart';
import 'calico_button.dart';
import 'calico_tap.dart';

/// Discreet version badge indicator placed at the bottom-left corner of pre-auth,
/// loading, and connection/lockout screens. Tapping opens the interactive
/// semantic version breakdown dialog.
class AppVersionBadge extends StatelessWidget {
  const AppVersionBadge({super.key, this.interactive = true});

  final bool interactive;

  @override
  Widget build(BuildContext context) {
    final badge = Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
      decoration: BoxDecoration(
        color: AppColors.dynamicChromeTrack.withAlpha(190),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(
          color: AppColors.dynamicBorder.withAlpha(160),
          width: 0.9,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(20),
            blurRadius: 4,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Text(
        AppVersion.displaySemVer,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: AppColors.dynamicTextSecondary,
          letterSpacing: 0.3,
        ),
      ),
    );

    if (!interactive) {
      return IgnorePointer(child: badge);
    }

    return CalicoTap(
      onTap: () => showVersionBreakdownDialog(context),
      sfx: CalicoSfxType.clickPop,
      borderRadius: BorderRadius.circular(99),
      child: badge,
    );
  }
}

Future<void> showVersionBreakdownDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (_) => const _VersionBreakdownDialog(),
  );
}

class VersionPill extends StatelessWidget {
  const VersionPill({
    super.key,
    this.tutorialCoordinator,
    this.compact = false,
  });

  final TutorialCoordinator? tutorialCoordinator;
  final bool compact;

  Future<void> _openBreakdownDialog(BuildContext context) async {
    final coordinator = tutorialCoordinator;
    if (coordinator != null && coordinator.isActive) return;
    coordinator?.beginModalOverlay();
    try {
      await showVersionBreakdownDialog(context);
    } finally {
      coordinator?.endModalOverlay();
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = CalicoThemeRebuildScope.paletteOf(context);
    final radius = BorderRadius.circular(999);

    return CalicoTap(
      onTap: () => _openBreakdownDialog(context),
      sfx: CalicoSfxType.clickPop,
      borderRadius: radius,
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 10 : 12,
          vertical: compact ? 5 : 6,
        ),
        decoration: BoxDecoration(
          color: palette.surfaceAlt,
          borderRadius: radius,
          border: Border.all(color: palette.border, width: 1.5),
          boxShadow: [
            BoxShadow(
              color: palette.border.withValues(alpha: 0.7),
              offset: const Offset(0, 2),
              blurRadius: 0,
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.sell_outlined, size: 14, color: palette.primary),
            const SizedBox(width: 6),
            Text(
              AppVersion.displaySemVer,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: palette.textPrimary,
                fontSize: compact ? 11.5 : 12,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.1,
              ),
            ),
            if (!compact) ...[
              const SizedBox(width: 4),
              Icon(
                Icons.info_outline_rounded,
                size: 13.5,
                color: palette.textSecondary,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _VersionBreakdownDialog extends StatelessWidget {
  const _VersionBreakdownDialog();

  @override
  Widget build(BuildContext context) {
    final palette = CalicoThemeRebuildScope.paletteOf(context);
    final screenHeight = MediaQuery.sizeOf(context).height;

    return AlertDialog(
      title: Row(
        children: [
          Icon(Icons.verified_outlined, color: palette.primary, size: 22),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Poke: Iring ${AppVersion.displaySemVer}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 420,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: screenHeight < 480 ? screenHeight * 0.52 : 420,
          ),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: palette.surfaceAlt,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: palette.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Semantic Version Formula',
                        style: TextStyle(
                          color: palette.textPrimary,
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Base ${AppVersion.current} + '
                        '(${AppVersion.existingFeatureCount} existing + '
                        '${AppVersion.newFeatureCount} new = +0.${AppVersion.totalMinorFeatureCount}.0) + '
                        '(${AppVersion.fixAndRefactorCount} fixes/refactors = +0.0.${AppVersion.fixAndRefactorCount}) '
                        '= ${AppVersion.displaySemVer}',
                        style: TextStyle(
                          color: palette.textSecondary,
                          fontSize: 12.5,
                          height: 1.4,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Compatibility gate version remains ${AppVersion.current}.',
                        style: TextStyle(
                          color: palette.primary,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                _BreakdownSection(
                  title: 'New Features (${AppVersion.newFeatureCount})',
                  icon: Icons.add_circle_outline_rounded,
                  accent: palette.success,
                  items: AppVersion.newFeatures,
                ),
                const SizedBox(height: 12),
                _BreakdownSection(
                  title:
                      'Fixes & Refactors (${AppVersion.fixAndRefactorCount})',
                  icon: Icons.build_circle_outlined,
                  accent: palette.primary,
                  items: AppVersion.fixesAndRefactors,
                ),
                const SizedBox(height: 12),
                _BreakdownSection(
                  title:
                      'Baseline Existing Features (${AppVersion.existingFeatureCount})',
                  icon: Icons.pets_rounded,
                  accent: palette.accent,
                  items: AppVersion.existingFeatures,
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        CalicoButton(
          label: 'Close',
          expanded: false,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}

class _BreakdownSection extends StatelessWidget {
  const _BreakdownSection({
    required this.title,
    required this.icon,
    required this.accent,
    required this.items,
  });

  final String title;
  final IconData icon;
  final Color accent;
  final List<String> items;

  @override
  Widget build(BuildContext context) {
    final palette = CalicoThemeRebuildScope.paletteOf(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 16, color: accent),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  color: palette.textPrimary,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        for (var i = 0; i < items.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 24,
                  child: Text(
                    '${i + 1}.',
                    style: TextStyle(
                      color: palette.textSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    items[i],
                    style: TextStyle(
                      color: palette.textSecondary,
                      fontSize: 12.5,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
