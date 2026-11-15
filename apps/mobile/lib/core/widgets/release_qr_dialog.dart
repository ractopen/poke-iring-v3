import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../features/auth/bootstrap_gate_evaluator.dart';
import '../services/audio_haptic_service.dart';
import '../theme/calico_theme_controller.dart';
import '../tutorial/tutorial_coordinator.dart';
import 'calico_button.dart';
import 'calico_chip.dart';
import 'calico_icon_button.dart';
import 'calico_ui_kit.dart';

enum ReleaseQrTarget { directApk, webPage }

class ReleaseQrDialog extends StatefulWidget {
  const ReleaseQrDialog({
    super.key,
    required this.apkUrl,
    String? webUrl,
    this.tierLabel,
    this.initialTarget = ReleaseQrTarget.directApk,
  }) : webUrl = webUrl ?? '';

  final String apkUrl;
  final String webUrl;
  final String? tierLabel;
  final ReleaseQrTarget initialTarget;

  static Future<void> show(
    BuildContext context, {
    required String apkUrl,
    String? webUrl,
    String? tierLabel,
    ReleaseQrTarget initialTarget = ReleaseQrTarget.directApk,
    TutorialCoordinator? tutorialCoordinator,
  }) async {
    if (tutorialCoordinator?.isActive == true) {
      return;
    }
    tutorialCoordinator?.beginModalOverlay();
    try {
      await showDialog<void>(
        context: context,
        builder: (_) => ReleaseQrDialog(
          apkUrl: apkUrl,
          webUrl: webUrl,
          tierLabel: tierLabel,
          initialTarget: initialTarget,
        ),
      );
    } finally {
      tutorialCoordinator?.endModalOverlay();
    }
  }

  @override
  State<ReleaseQrDialog> createState() => _ReleaseQrDialogState();
}

class _ReleaseQrDialogState extends State<ReleaseQrDialog> {
  late ReleaseQrTarget _target;

  @override
  void initState() {
    super.initState();
    _target = widget.initialTarget;
  }

  String get _resolvedWebUrl {
    final trimmed = widget.webUrl.trim();
    return trimmed.isNotEmpty
        ? trimmed
        : SplitAbiReleaseResolver.shareableWebUrl;
  }

  String get _activeUrl =>
      _target == ReleaseQrTarget.directApk ? widget.apkUrl : _resolvedWebUrl;

  Future<void> _copyLink() async {
    AudioHapticService.instance.unlockFromUserGesture();
    AudioHapticService.instance.playClickPop();
    try {
      await Clipboard.setData(ClipboardData(text: _activeUrl));
    } catch (_) {}
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _target == ReleaseQrTarget.directApk
              ? 'Copied direct ARM64 APK link.'
              : 'Copied download web page link.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = CalicoThemeRebuildScope.paletteOf(context);
    final activeUrl = _activeUrl;

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: CalicoSpotCard(
          padding: const EdgeInsets.all(18),
          borderRadius: 24,
          backgroundColor: palette.surface,
          borderColor: palette.border,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(Icons.qr_code_2_rounded, color: palette.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Share Poke: Iring APK',
                        style: TextStyle(
                          color: palette.textPrimary,
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    CalicoIconButton(
                      tooltip: 'Close',
                      size: 34,
                      onPressed: () => Navigator.of(context).pop(),
                      icon: Icon(
                        Icons.close_rounded,
                        color: palette.textSecondary,
                      ),
                    ),
                  ],
                ),
                if (widget.tierLabel != null &&
                    widget.tierLabel!.trim().isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    'ARM64 Build  -  ${widget.tierLabel}',
                    style: TextStyle(
                      color: palette.textSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    CalicoChip(
                      label: 'Direct ARM64 APK',
                      icon: Icons.android_rounded,
                      selected: _target == ReleaseQrTarget.directApk,
                      onTap: () =>
                          setState(() => _target = ReleaseQrTarget.directApk),
                    ),
                    CalicoChip(
                      label: 'Download Web Page',
                      icon: Icons.language_rounded,
                      selected: _target == ReleaseQrTarget.webPage,
                      onTap: () =>
                          setState(() => _target = ReleaseQrTarget.webPage),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Center(
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: palette.border,
                        width: CalicoGeometry.borderWidth,
                      ),
                    ),
                    child: QrImageView(
                      data: activeUrl,
                      version: QrVersions.auto,
                      size: 168,
                      backgroundColor: Colors.white,
                      eyeStyle: const QrEyeStyle(
                        eyeShape: QrEyeShape.square,
                        color: Color(0xFF1E1410),
                      ),
                      dataModuleStyle: const QrDataModuleStyle(
                        dataModuleShape: QrDataModuleShape.square,
                        color: Color(0xFF1E1410),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: palette.surfaceAlt,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: palette.border),
                  ),
                  child: SelectableText(
                    activeUrl,
                    style: TextStyle(
                      color: palette.textSecondary,
                      fontSize: 11.5,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: CalicoButton(
                        label: 'Copy Link',
                        icon: Icons.copy_rounded,
                        variant: CalicoButtonVariant.secondary,
                        onPressed: _copyLink,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: CalicoButton(
                        label: 'Done',
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
