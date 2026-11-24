import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/services/audio_haptic_service.dart';
import '../../../../core/services/notification_center_service.dart';
import '../../../../core/services/remote_config_service.dart';
import '../../../../core/widgets/calico_ui_kit.dart';

class AppBottomNavBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTabSelected;
  final VoidCallback? onAlertsTap;

  const AppBottomNavBar({
    super.key,
    required this.currentIndex,
    required this.onTabSelected,
    this.onAlertsTap,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.15,
          child: Container(
            height: 66,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: AppColors.dynamicSurface.withAlpha(248),
              borderRadius: BorderRadius.circular(28),
              border: Border.all(
                color: AppColors.primary.withAlpha(
                  AppColors.isCalicoLight ? 45 : 65,
                ),
                width: 1.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: AppColors.isCalicoLight
                      ? Colors.black.withAlpha(25)
                      : AppColors.dynamicBackground.withAlpha(95),
                  blurRadius: 20,
                  offset: const Offset(0, 10),
                ),
                BoxShadow(
                  color: AppColors.primary.withAlpha(28),
                  blurRadius: 14,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Expanded(
                        child: _NavBarItem(
                          icon: Icons.home_outlined,
                          activeIcon: Icons.home_rounded,
                          label: 'Home',
                          isSelected: currentIndex == 0,
                          onTap: () => onTabSelected(0),
                        ),
                      ),
                      Expanded(
                        child: _NavBarItem(
                          icon: Icons.radar_outlined,
                          activeIcon: Icons.radar_rounded,
                          label: 'Radar',
                          isSelected: currentIndex == 1,
                          onTap: () => onTabSelected(1),
                        ),
                      ),
                      Expanded(
                        child: _NavBarItem(
                          icon: Icons.auto_awesome_mosaic_outlined,
                          activeIcon: Icons.auto_awesome_mosaic_rounded,
                          label: 'Dex',
                          isSelected: currentIndex == 2,
                          onTap: () => onTabSelected(2),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 72),
                Expanded(
                  child: Row(
                    children: [
                      Expanded(
                        child: _NavBarItem(
                          icon: Icons.emoji_events_outlined,
                          activeIcon: Icons.emoji_events_rounded,
                          label: 'Ranks',
                          isSelected: currentIndex == 3,
                          onTap: () => onTabSelected(3),
                        ),
                      ),
                      Expanded(
                        child: _NavBarItem(
                          icon: Icons.grid_view_outlined,
                          activeIcon: Icons.grid_view_rounded,
                          label: 'Hub',
                          isSelected: currentIndex == 4,
                          onTap: () => onTabSelected(4),
                        ),
                      ),
                      Expanded(
                        child: _AlertsNavBarItem(onTap: onAlertsTap ?? () {}),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavBarItem extends StatefulWidget {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _NavBarItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  State<_NavBarItem> createState() => _NavBarItemState();
}

class _NavBarItemState extends State<_NavBarItem>
    with SingleTickerProviderStateMixin {
  late final AnimationController _triggerController;
  late final Animation<double> _scaleAnim;
  late final Animation<double> _tiltAnim;

  @override
  void initState() {
    super.initState();
    _triggerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 340),
    );
    _scaleAnim = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(
          begin: 1.0,
          end: 1.24,
        ).chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 40,
      ),
      TweenSequenceItem(
        tween: Tween<double>(
          begin: 1.24,
          end: 0.94,
        ).chain(CurveTween(curve: Curves.easeInOut)),
        weight: 30,
      ),
      TweenSequenceItem(
        tween: Tween<double>(
          begin: 0.94,
          end: 1.0,
        ).chain(CurveTween(curve: Curves.easeOutBack)),
        weight: 30,
      ),
    ]).animate(_triggerController);

    _tiltAnim = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.0, end: -0.12),
        weight: 30,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: -0.12, end: 0.10),
        weight: 35,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.10, end: 0.0),
        weight: 35,
      ),
    ]).animate(_triggerController);
  }

  @override
  void didUpdateWidget(covariant _NavBarItem oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isSelected && !oldWidget.isSelected) {
      _triggerController.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _triggerController.dispose();
    super.dispose();
  }

  void _handleTap() {
    AudioHapticService.instance.unlockFromUserGesture();
    AudioHapticService.instance.playClickPop();
    AudioHapticService.instance.triggerLightHaptic();
    _triggerController.forward(from: 0.0);
    widget.onTap();
  }

  @override
  Widget build(BuildContext context) {
    final isSelected = widget.isSelected;
    final iconColor = isSelected
        ? AppColors.primary
        : AppColors.dynamicTextSecondary;
    final labelColor = isSelected
        ? AppColors.primary
        : AppColors.dynamicTextSecondary;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _handleTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 1, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CalicoAnimatedBar(isActive: isSelected, activeWidth: 22),
            AnimatedBuilder(
              animation: _triggerController,
              builder: (context, child) {
                return Transform.rotate(
                  angle: _tiltAnim.value,
                  child: Transform.scale(scale: _scaleAnim.value, child: child),
                );
              },
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 180),
                opacity: isSelected ? 1.0 : 0.72,
                child: Icon(
                  isSelected ? widget.activeIcon : widget.icon,
                  size: 20,
                  color: iconColor,
                ),
              ),
            ),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                widget.label,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                  color: labelColor,
                  letterSpacing: 0.1,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AlertsNavBarItem extends StatelessWidget {
  final VoidCallback onTap;

  const _AlertsNavBarItem({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<GlobalAppConfig>(
      valueListenable: RemoteConfigService.instance.configNotifier,
      builder: (context, config, _) {
        return ListenableBuilder(
          listenable: NotificationCenterService.instance,
          builder: (context, _) {
            final unread = config.notificationsEnabled
                ? NotificationCenterService.instance.unreadCount
                : 0;
            final iconColor = config.notificationsEnabled
                ? AppColors.dynamicTextSecondary
                : AppColors.dynamicTextSecondary.withAlpha(110);

            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                AudioHapticService.instance.unlockFromUserGesture();
                AudioHapticService.instance.playClickPop();
                AudioHapticService.instance.triggerLightHaptic();
                onTap();
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 1, vertical: 6),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const CalicoAnimatedBar(isActive: false, activeWidth: 22),
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Icon(
                          config.notificationsEnabled
                              ? Icons.notifications_outlined
                              : Icons.notifications_off_outlined,
                          size: 20,
                          color: iconColor,
                        ),
                        if (unread > 0)
                          Positioned(
                            right: -6,
                            top: -4,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 1,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFF5252),
                                borderRadius: BorderRadius.circular(99),
                                border: Border.all(
                                  color: Colors.white,
                                  width: 1,
                                ),
                              ),
                              child: Text(
                                unread > 9 ? '9+' : '$unread',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 8,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'Alerts',
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w600,
                          color: iconColor,
                          letterSpacing: 0.1,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}
