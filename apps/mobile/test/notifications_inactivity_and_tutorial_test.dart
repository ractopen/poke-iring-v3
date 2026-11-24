import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:pokeiring/core/contracts/v3_collections.dart';
import 'package:pokeiring/core/services/inactivity_notification_service.dart';
import 'package:pokeiring/core/services/notification_center_service.dart';
import 'package:pokeiring/core/services/onboarding_tutorial_service.dart';
import 'package:pokeiring/core/services/remote_config_service.dart';
import 'package:pokeiring/core/theme/app_theme.dart';
import 'package:pokeiring/core/theme/calico_theme_controller.dart';
import 'package:pokeiring/core/tutorial/tutorial_coordinator.dart';
import 'package:pokeiring/features/notifications/notifications_modal.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    RemoteConfigService.instance.configNotifier.value = const GlobalAppConfig();
    TutorialCoordinator.instance.clearActive();
    OnboardingTutorialService.instance.setTutorialActive(false);
  });

  group(
    'NotificationCenterService persistence, dedup, retention & read state',
    () {
      test('adds, deduplicates by ID, enforces max-50 retention, and persists under v3 key', () async {
        final service = NotificationCenterService();
        await service.bindUser('u_notif_1');

        final baseTime = DateTime.utc(2026, 11, 20, 10, 0, 0);
        for (var i = 0; i < 55; i++) {
          await service.addNotification(
            id: 'n_$i',
            title: 'Alert $i',
            body: 'Body $i',
            category: i.isEven ? 'quest' : 'reminder',
            createdAt: baseTime.add(Duration(seconds: i)),
          );
        }

        expect(service.items.length, NotificationCenterService.maxItems);
        expect(service.items.length, 50);
        expect(service.items.first.id, 'n_54');
        expect(service.items.last.id, 'n_5');
        expect(service.unreadCount, 50);

        await service.markRead('n_54');
        expect(service.items.first.read, isTrue);
        expect(service.unreadCount, 49);

        await service.addNotification(
          id: 'n_54',
          title: 'Alert 54 Updated',
          body: 'Updated Body',
          createdAt: baseTime.add(const Duration(seconds: 54)),
          read: false,
        );
        expect(service.items.length, 50);
        expect(service.items.first.title, 'Alert 54 Updated');
        expect(service.items.first.read, isTrue);
        expect(service.unreadCount, 49);

        final prefs = await SharedPreferences.getInstance();
        final cachedRaw = prefs.getString(
          V3PrefsKeys.notificationsCache('u_notif_1'),
        );
        expect(cachedRaw, isNotNull);
        expect((jsonDecode(cachedRaw!) as List).length, 50);

        final reloaded = NotificationCenterService();
        await reloaded.bindUser('u_notif_1');
        expect(reloaded.items.length, 50);
        expect(reloaded.items.first.id, 'n_54');
        expect(reloaded.items.first.title, 'Alert 54 Updated');
        expect(reloaded.items.first.read, isTrue);
        expect(reloaded.unreadCount, 49);

        await reloaded.markAllRead();
        expect(reloaded.unreadCount, 0);
        expect(reloaded.items.every((item) => item.read), isTrue);

        await reloaded.clearAll();
        expect(reloaded.items, isEmpty);
        expect(reloaded.unreadCount, 0);

        await service.dispose();
        await reloaded.dispose();
      });

      test('ingests remote FCM payload cleanly', () async {
        final service = NotificationCenterService();
        await service.bindUser('u_fcm');

        final added = await service.ingestRemotePayload(<String, dynamic>{
          'messageId': 'msg_99',
          'notification': <String, dynamic>{
            'title': 'Calico Nearby',
            'body': 'Check the Radar Map.',
          },
          'data': <String, dynamic>{'category': 'weather'},
        });

        expect(added, isNotNull);
        expect(added!.id, 'msg_99');
        expect(added.title, 'Calico Nearby');
        expect(added.category, 'weather');
        expect(service.items.single.id, 'msg_99');

        await service.dispose();
      });
    },
  );

  group(
    'InactivityNotificationService 2-min scheduling, suppression & lifecycle',
    () {
      test('defaultInactivityDelay is exactly 2 minutes (120 seconds)', () {
        expect(
          InactivityNotificationService.defaultInactivityDelay,
          const Duration(seconds: 120),
        );
      });

      test(
        'fires return notification after delay and resets on markActive',
        () async {
          final center = NotificationCenterService();
          await center.bindUser('u_idle');

          final inactivity = InactivityNotificationService(
            inactivityDelay: const Duration(milliseconds: 50),
            notificationCenter: center,
            isNotificationsEnabled: () => true,
          );

          await inactivity.start(uid: 'u_idle');
          await Future<void>.delayed(const Duration(milliseconds: 25));
          expect(center.items, isEmpty);

          await inactivity.markActive();
          await Future<void>.delayed(const Duration(milliseconds: 25));
          expect(center.items, isEmpty);

          await Future<void>.delayed(const Duration(milliseconds: 50));
          expect(center.items.length, 1);
          expect(
            center.items.single.title,
            InactivityNotificationService.defaultTitle,
          );
          expect(
            center.items.single.body,
            InactivityNotificationService.defaultBody,
          );
          expect(center.items.single.source, 'inactivity');

          await inactivity.stop();
          await center.dispose();
        },
      );

      test(
        'suppresses notifications when notificationsEnabled == false',
        () async {
          final center = NotificationCenterService();
          await center.bindUser('u_disabled');

          var enabled = false;
          final inactivity = InactivityNotificationService(
            inactivityDelay: const Duration(milliseconds: 40),
            notificationCenter: center,
            isNotificationsEnabled: () => enabled,
          );

          await inactivity.start(uid: 'u_disabled');
          await Future<void>.delayed(const Duration(milliseconds: 70));
          expect(center.items, isEmpty);

          await inactivity.sendTestReminder();
          expect(center.items, isEmpty);

          enabled = true;
          await inactivity.sendTestReminder();
          expect(center.items.length, 1);

          await inactivity.stop();
          await center.dispose();
        },
      );

      test('suppresses firing while tutorial is active and resumes after tutorial ends', () async {
        final center = NotificationCenterService();
        await center.bindUser('u_tut_idle');

        var tutorialActive = true;
        final inactivity = InactivityNotificationService(
          inactivityDelay: const Duration(milliseconds: 45),
          notificationCenter: center,
          isTutorialActive: () => tutorialActive,
          isNotificationsEnabled: () => true,
        );

        await inactivity.start(uid: 'u_tut_idle');
        inactivity.onTutorialStateChanged(true);
        await Future<void>.delayed(const Duration(milliseconds: 80));
        expect(center.items, isEmpty);

        tutorialActive = false;
        inactivity.onTutorialStateChanged(false);
        await Future<void>.delayed(const Duration(milliseconds: 75));
        expect(center.items.length, 1);

        await inactivity.stop();
        await center.dispose();
      });

      test('onAppPaused persists v3_inactivity_scheduled_at and onAppResumed reconciles elapsed inactivity', () async {
        final center = NotificationCenterService();
        await center.bindUser('u_bg');

        var now = DateTime.utc(2026, 11, 20, 15, 0, 0);
        final inactivity = InactivityNotificationService(
          inactivityDelay: const Duration(seconds: 120),
          notificationCenter: center,
          isNotificationsEnabled: () => true,
          clock: () => now,
        );

        await inactivity.start(uid: 'u_bg');
        await inactivity.onAppPaused();

        final prefs = await SharedPreferences.getInstance();
        expect(
          prefs.getInt(V3PrefsKeys.inactivityScheduledAt),
          now.millisecondsSinceEpoch,
        );

        now = now.add(const Duration(seconds: 60));
        await inactivity.onAppResumed();
        expect(center.items, isEmpty);

        await inactivity.onAppPaused();
        now = now.add(const Duration(seconds: 125));
        await inactivity.onAppResumed();

        expect(center.items.length, 1);
        expect(
          center.items.single.title,
          InactivityNotificationService.defaultTitle,
        );
        expect(
          prefs.getInt(V3PrefsKeys.inactivityScheduledAt),
          now.millisecondsSinceEpoch,
        );

        await inactivity.stop();
        await center.dispose();
      });

      test('Android AlarmManager channel does not reschedule after foreground reminder fired until markActive', () async {
        debugDefaultTargetPlatformOverride = TargetPlatform.android;
        final methodCalls = <String>[];
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(
              InactivityNotificationService.deviceChannel,
              (MethodCall call) async {
                methodCalls.add(call.method);
                if (call.method == 'hasNotificationPermission') return true;
                return true;
              },
            );
        addTearDown(() {
          debugDefaultTargetPlatformOverride = null;
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(
                InactivityNotificationService.deviceChannel,
                null,
              );
        });

        final center = NotificationCenterService();
        await center.bindUser('u_fired_pause');

        final inactivity = InactivityNotificationService(
          inactivityDelay: const Duration(milliseconds: 40),
          notificationCenter: center,
          isNotificationsEnabled: () => true,
        );

        await inactivity.start(uid: 'u_fired_pause');
        await Future<void>.delayed(const Duration(milliseconds: 70));
        expect(center.items.length, 1);

        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getInt(V3PrefsKeys.inactivityScheduledAt), isNull);

        methodCalls.clear();
        await inactivity.onAppPaused();

        expect(
          methodCalls.where((m) => m == 'scheduleInactivityNotification'),
          isEmpty,
        );
        expect(prefs.getInt(V3PrefsKeys.inactivityScheduledAt), isNull);

        await inactivity.markActive();
        methodCalls.clear();
        await inactivity.onAppPaused();

        expect(
          methodCalls.where((m) => m == 'scheduleInactivityNotification'),
          hasLength(1),
        );
        expect(prefs.getInt(V3PrefsKeys.inactivityScheduledAt), isNotNull);

        await inactivity.stop();
        await center.dispose();
      });
    },
  );

  group('NotificationsModalSheet & TutorialCoordinator full-UI lockdown', () {
    testWidgets(
      'renders Alerts & Reminders newest-first, handles markRead / markAllRead / clear, paused banner & tutorial lock',
      (WidgetTester tester) async {
        final coordinator = TutorialCoordinator();
        final center = NotificationCenterService();
        await center.bindUser('u_modal');

        final t0 = DateTime.utc(2026, 11, 20, 12, 0, 0);
        await center.addNotification(
          id: 'old_1',
          title: 'Older Quest Alert',
          body: 'Quest progress updated.',
          category: 'quest',
          createdAt: t0,
        );
        await center.addNotification(
          id: 'new_1',
          title: 'Fresh Cat Alert',
          body: 'A calico loafed nearby.',
          category: 'reminder',
          createdAt: t0.add(const Duration(minutes: 5)),
        );

        final targetKey = GlobalKey();
        late BuildContext capturedContext;

        await tester.pumpWidget(
          CalicoThemeRebuildScope(
            builder: (context) => MaterialApp(
              theme: AppTheme.darkTheme,
              home: Scaffold(
                body: Builder(
                  builder: (context) {
                    capturedContext = context;
                    return Center(
                      child: SizedBox(
                        key: targetKey,
                        width: 100,
                        height: 40,
                        child: const Text('Host'),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        await coordinator.startPageTutorial(
          TutorialPage.home,
          <TutorialStepSpec>[
            TutorialStepSpec(
              targetKey: targetKey,
              title: 'Step',
              instruction: 'Wait',
            ),
          ],
        );
        expect(coordinator.isActive, isTrue);
        expect(OnboardingTutorialService.instance.isTutorialActive, isTrue);

        await NotificationsModalSheet.show(
          capturedContext,
          tutorialCoordinator: coordinator,
          service: center,
        );
        await tester.pump();
        expect(find.byType(NotificationsModalSheet), findsNothing);
        expect(coordinator.isModalOverlayOpen, isFalse);

        await coordinator.skipPage();
        expect(coordinator.isActive, isFalse);
        expect(OnboardingTutorialService.instance.isTutorialActive, isFalse);

        final showFuture = NotificationsModalSheet.show(
          capturedContext,
          tutorialCoordinator: coordinator,
          service: center,
        );
        await tester.pumpAndSettle();

        expect(find.byType(NotificationsModalSheet), findsOneWidget);
        expect(coordinator.isModalOverlayOpen, isTrue);
        expect(find.text('Alerts & Reminders'), findsOneWidget);
        expect(find.text('2 new'), findsOneWidget);
        expect(find.text('Fresh Cat Alert'), findsOneWidget);
        expect(find.text('Older Quest Alert'), findsOneWidget);

        RemoteConfigService.instance.configNotifier.value =
            const GlobalAppConfig(notificationsEnabled: false);
        await tester.pump();
        expect(
          find.text('Inactivity reminders are currently paused by moderators.'),
          findsOneWidget,
        );
        expect(find.text('2 new'), findsNothing);

        RemoteConfigService.instance.configNotifier.value =
            const GlobalAppConfig(notificationsEnabled: true);
        await tester.pump();

        await tester.tap(find.text('Fresh Cat Alert'));
        await tester.pump();
        expect(find.text('1 new'), findsOneWidget);

        await tester.tap(find.text('Mark All Read'));
        await tester.pump();
        expect(center.unreadCount, 0);
        expect(find.text('1 new'), findsNothing);

        await tester.tap(find.text('Clear'));
        await tester.pump();
        expect(find.text('All Caught Up'), findsOneWidget);

        await tester.tap(find.byTooltip('Close Notifications'));
        await tester.pumpAndSettle();
        await showFuture;
        expect(coordinator.isModalOverlayOpen, isFalse);

        coordinator.dispose();
        await center.dispose();
      },
    );

    testWidgets(
      'TutorialSpotlightOverlay blocks underlying button taps and manages begin/endModalOverlay',
      (WidgetTester tester) async {
        final coordinator = TutorialCoordinator();
        final targetKey = GlobalKey();
        var backgroundTapped = false;

        await tester.pumpWidget(
          CalicoThemeRebuildScope(
            builder: (context) => MaterialApp(
              theme: AppTheme.darkTheme,
              home: AnimatedBuilder(
                animation: coordinator,
                builder: (context, _) {
                  final active = coordinator.isActive;
                  return PopScope(
                    canPop: !active,
                    child: Scaffold(
                      body: Stack(
                        children: [
                          ExcludeFocus(
                            excluding: active,
                            child: AbsorbPointer(
                              absorbing: active,
                              child: Column(
                                children: [
                                  SizedBox(
                                    key: targetKey,
                                    width: 120,
                                    height: 40,
                                    child: const Text('Spotlight Target'),
                                  ),
                                  ElevatedButton(
                                    onPressed: () => backgroundTapped = true,
                                    child: const Text('Blocked Button'),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          TutorialSpotlightOverlay(coordinator: coordinator),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        );
        await tester.pump();

        coordinator.beginModalOverlay();
        expect(coordinator.isModalOverlayOpen, isTrue);
        expect(OnboardingTutorialService.instance.isModalOverlayOpen, isTrue);
        await coordinator.maybeStartFirstVisit(
          uid: 'u_tut',
          page: TutorialPage.home,
          steps: <TutorialStepSpec>[
            TutorialStepSpec(
              targetKey: targetKey,
              title: 'Step 1',
              instruction: 'Do not open while modal open',
            ),
          ],
        );
        expect(coordinator.isActive, isFalse);

        coordinator.endModalOverlay();
        expect(coordinator.isModalOverlayOpen, isFalse);

        await coordinator.startPageTutorial(
          TutorialPage.home,
          <TutorialStepSpec>[
            TutorialStepSpec(
              targetKey: targetKey,
              title: 'Step 1',
              instruction: 'Tap Next to finish',
            ),
          ],
          uid: 'u_tut',
        );
        await tester.pump();

        expect(coordinator.isActive, isTrue);
        expect(find.text('Step 1 of 1'), findsOneWidget);

        await tester.tap(find.text('Blocked Button'), warnIfMissed: false);
        await tester.pump();
        expect(backgroundTapped, isFalse);

        await tester.tap(find.text('Got It'));
        await tester.pump(const Duration(milliseconds: 100));
        expect(coordinator.isActive, isFalse);

        coordinator.dispose();
      },
    );
  });
}
