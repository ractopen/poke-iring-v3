import 'package:flutter/material.dart';

import '../../core/services/audio_haptic_service.dart';
import '../../core/services/inactivity_notification_service.dart';
import '../../core/services/notification_center_service.dart';
import '../../core/services/onboarding_tutorial_service.dart';
import '../../core/services/remote_config_service.dart';
import '../../core/theme/calico_theme_controller.dart';
import '../../core/tutorial/tutorial_coordinator.dart';
import '../../core/widgets/calico_button.dart';
import '../../core/widgets/calico_icon_button.dart';
import '../../core/widgets/calico_ui_kit.dart';
import '../../core/widgets/cat_empty_state.dart';

class NotificationsModalSheet extends StatelessWidget {
  const NotificationsModalSheet({super.key, this.service});

  final NotificationCenterService? service;

  static Future<void> show(
    BuildContext context, {
    TutorialCoordinator? tutorialCoordinator,
    NotificationCenterService? service,
  }) async {
    final coordinator = tutorialCoordinator ?? TutorialCoordinator.instance;
    if (coordinator.isActive ||
        OnboardingTutorialService.instance.isTutorialActive) {
      return;
    }

    coordinator.beginModalOverlay();
    try {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: Colors.transparent,
        builder: (_) => NotificationsModalSheet(service: service),
      );
    } finally {
      coordinator.endModalOverlay();
    }
  }

  static IconData _iconForCategory(String category) {
    switch (category.trim().toLowerCase()) {
      case 'reminder':
        return Icons.pets_rounded;
      case 'weather':
        return Icons.wb_sunny_rounded;
      case 'quest':
        return Icons.emoji_events_rounded;
      case 'social':
      case 'boop':
        return Icons.favorite_rounded;
      case 'event':
        return Icons.celebration_rounded;
      case 'sync':
        return Icons.cloud_done_rounded;
      default:
        return Icons.notifications_rounded;
    }
  }

  static String _formatTimestamp(DateTime utcTime) {
    final local = utcTime.toLocal();
    final diff = DateTime.now().difference(local);
    if (diff.inSeconds < 45) {
      return 'Just now';
    }
    if (diff.inMinutes < 60) {
      return '${diff.inMinutes}m ago';
    }
    if (diff.inHours < 24) {
      return '${diff.inHours}h ago';
    }
    if (diff.inDays < 7) {
      return '${diff.inDays}d ago';
    }
    final month = local.month.toString().padLeft(2, '0');
    final day = local.day.toString().padLeft(2, '0');
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '${local.year}-$month-$day $hour:$minute';
  }

  @override
  Widget build(BuildContext context) {
    final activeService = service ?? NotificationCenterService.instance;
    final palette = CalicoThemeRebuildScope.paletteOf(context);
    final maxHeight = MediaQuery.sizeOf(context).height * 0.78;

    return AnimatedBuilder(
      animation: Listenable.merge(<Listenable>[
        activeService,
        RemoteConfigService.instance.configNotifier,
      ]),
      builder: (context, _) {
        final items = List<AppNotificationItem>.from(activeService.items)
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
        final unreadCount = activeService.unreadCount;
        final notificationsEnabled =
            RemoteConfigService.instance.config.notificationsEnabled;

        return SafeArea(
          top: false,
          child: Container(
            constraints: BoxConstraints(maxHeight: maxHeight),
            decoration: BoxDecoration(
              color: palette.surface,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(26),
              ),
              border: Border(
                top: BorderSide(color: palette.border, width: 1.6),
                left: BorderSide(color: palette.border, width: 1.6),
                right: BorderSide(color: palette.border, width: 1.6),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: palette.border,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Icon(
                        Icons.notifications_active_rounded,
                        color: palette.primary,
                        size: 22,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Row(
                          children: [
                            Flexible(
                              child: Text(
                                'Alerts & Reminders',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: palette.textPrimary,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                            if (unreadCount > 0 && notificationsEnabled) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: palette.primary,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  '$unreadCount new',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      CalicoIconButton(
                        icon: const Icon(Icons.close_rounded),
                        tooltip: 'Close Notifications',
                        size: 36,
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                  if (!notificationsEnabled) ...[
                    const SizedBox(height: 10),
                    CalicoSpotCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      borderRadius: 14,
                      backgroundColor: palette.surfaceAlt,
                      borderColor: palette.border,
                      showCalicoPatches: false,
                      child: Row(
                        children: [
                          Icon(
                            Icons.notifications_paused_rounded,
                            size: 18,
                            color: palette.primary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Inactivity reminders are currently paused by moderators.',
                              style: TextStyle(
                                color: palette.textSecondary,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: CalicoButton(
                          label: 'Mark All Read',
                          icon: Icons.done_all_rounded,
                          variant: CalicoButtonVariant.secondary,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 9,
                          ),
                          onPressed: unreadCount > 0
                              ? () {
                                  AudioHapticService.instance
                                      .unlockFromUserGesture();
                                  AudioHapticService.instance.playClickPop();
                                  InactivityNotificationService.instance
                                      .markActive();
                                  activeService.markAllRead();
                                }
                              : null,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: CalicoButton(
                          label: 'Clear',
                          icon: Icons.delete_sweep_outlined,
                          variant: CalicoButtonVariant.ghost,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 9,
                          ),
                          onPressed: items.isNotEmpty
                              ? () {
                                  AudioHapticService.instance
                                      .unlockFromUserGesture();
                                  AudioHapticService.instance.playClickPop();
                                  InactivityNotificationService.instance
                                      .markActive();
                                  activeService.clearAll();
                                }
                              : null,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (items.isEmpty)
                    const Flexible(
                      child: SingleChildScrollView(
                        child: CatEmptyState(
                          compact: true,
                          title: 'All Caught Up',
                          subtitle: 'Neighborhood cat reminders, quest updates, and sync alerts will appear here.',
                        ),
                      ),
                    )
                  else
                    Flexible(
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: items.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final item = items[index];
                          final unread = !item.read;
                          return CalicoSpotCard(
                            borderRadius: 18,
                            backgroundColor: unread
                                ? palette.surfaceAlt
                                : palette.surface,
                            borderColor: unread
                                ? palette.primary
                                : palette.border,
                            padding: const EdgeInsets.all(12),
                            showCalicoPatches: unread,
                            onTap: () {
                              InactivityNotificationService.instance
                                  .markActive();
                              activeService.markRead(item.id);
                            },
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 36,
                                  height: 36,
                                  decoration: BoxDecoration(
                                    color: unread
                                        ? palette.primary.withValues(
                                            alpha: 0.14,
                                          )
                                        : palette.surfaceAlt,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: unread
                                          ? palette.primary
                                          : palette.border,
                                      width: 1.4,
                                    ),
                                  ),
                                  child: Icon(
                                    _iconForCategory(item.category),
                                    size: 19,
                                    color: unread
                                        ? palette.primary
                                        : palette.textSecondary,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          if (unread) ...[
                                            Container(
                                              width: 8,
                                              height: 8,
                                              decoration: BoxDecoration(
                                                color: palette.primary,
                                                shape: BoxShape.circle,
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                          ],
                                          Expanded(
                                            child: Text(
                                              item.title,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                color: palette.textPrimary,
                                                fontSize: 13.5,
                                                fontWeight: unread
                                                    ? FontWeight.w800
                                                    : FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Text(
                                            _formatTimestamp(item.createdAt),
                                            style: TextStyle(
                                              color: palette.textSecondary,
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                      ),
                                      if (item.body.isNotEmpty) ...[
                                        const SizedBox(height: 4),
                                        Text(
                                          item.body,
                                          style: TextStyle(
                                            color: palette.textSecondary,
                                            fontSize: 12.5,
                                            height: 1.35,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
