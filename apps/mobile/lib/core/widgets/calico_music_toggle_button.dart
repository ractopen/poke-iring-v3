import 'package:flutter/material.dart';

import '../services/audio_haptic_service.dart';
import '../theme/calico_theme_controller.dart';
import 'calico_icon_button.dart';

class CalicoMusicToggleButton extends StatelessWidget {
  const CalicoMusicToggleButton({super.key, this.size = 38});

  final double size;

  @override
  Widget build(BuildContext context) {
    final palette = CalicoThemeRebuildScope.paletteOf(context);

    return ValueListenableBuilder<bool>(
      valueListenable: AudioHapticService.instance.bgmEnabledListenable,
      builder: (context, bgmEnabled, _) {
        return CalicoIconButton(
          size: size,
          tooltip: bgmEnabled ? 'Music On' : 'Music Off',
          backgroundColor: bgmEnabled ? palette.surfaceAlt : palette.surface,
          iconColor: bgmEnabled ? palette.primary : palette.textSecondary,
          icon: Icon(
            bgmEnabled ? Icons.music_note_rounded : Icons.music_off_rounded,
          ),
          onPressed: () {
            AudioHapticService.instance.unlockFromUserGesture();
            AudioHapticService.instance.toggleBgm();
          },
        );
      },
    );
  }
}
