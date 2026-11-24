import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'core/constants/app_strings.dart';
import 'core/services/action_queue_service.dart';
import 'core/services/audio_haptic_service.dart';
import 'core/services/data_purge_service.dart';
import 'core/services/inactivity_notification_service.dart';
import 'core/services/notification_center_service.dart';
import 'core/services/offline_upload_queue.dart';
import 'core/services/onboarding_tutorial_service.dart';
import 'core/services/remote_config_service.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/calico_theme_controller.dart';
import 'core/tutorial/tutorial_coordinator.dart';
import 'core/widgets/responsive_web_shell.dart';
import 'features/auth/data/repositories/auth_repository_impl.dart';
import 'features/auth/domain/repositories/auth_repository.dart';
import 'features/auth/presentation/pages/auth_gate.dart';
import 'firebase_options.dart';

@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    }
  } catch (_) {}
  try {
    await NotificationCenterService.instance.ingestRemotePayload(
      <String, dynamic>{
        'messageId': message.messageId,
        'sentTime': message.sentTime?.millisecondsSinceEpoch,
        'notification': <String, dynamic>{
          'title': message.notification?.title,
          'body': message.notification?.body,
        },
        'data': message.data,
      },
      source: 'fcm',
    );
  } catch (_) {}
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  await CalicoThemeController.instance.loadSavedMode();
  await DataPurgeService.init();
  await AudioHapticService.instance.init();
  await OfflineUploadQueue.instance.load();
  await ActionQueueService.instance.load();
  await NotificationCenterService.instance.loadLocal();

  bool firebaseReady = false;
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    firebaseReady = true;
  } catch (e) {
    debugPrint('Firebase initialization error: $e');
  }

  if (firebaseReady) {
    try {
      FirebaseMessaging.onBackgroundMessage(
        _firebaseMessagingBackgroundHandler,
      );
    } catch (_) {}
    unawaited(
      RemoteConfigService.instance.fetchConfig().catchError(
        (_) => RemoteConfigService.instance.config,
      ),
    );
  }

  runApp(PokeIringApp(authRepository: AuthRepositoryImpl()));
}

class PokeIringApp extends StatefulWidget {
  final AuthRepository authRepository;

  const PokeIringApp({super.key, required this.authRepository});

  @override
  State<PokeIringApp> createState() => _PokeIringAppState();
}

class _PokeIringAppState extends State<PokeIringApp> {
  bool _lastTutorialActive = false;

  @override
  void initState() {
    super.initState();
    CalicoThemeController.instance.addListener(_handleThemeChanged);
    TutorialCoordinator.instance.addListener(_handleTutorialChanged);
    OnboardingTutorialService.instance.activeNotifier.addListener(
      _handleTutorialChanged,
    );
    unawaited(
      InactivityNotificationService.instance.start(
        isTutorialActive: _isAnyTutorialActive,
      ),
    );
  }

  bool _isAnyTutorialActive() {
    return TutorialCoordinator.instance.isActive ||
        OnboardingTutorialService.instance.isTutorialActive;
  }

  void _handleTutorialChanged() {
    final active = _isAnyTutorialActive();
    if (active == _lastTutorialActive) return;
    _lastTutorialActive = active;
    InactivityNotificationService.instance.onTutorialStateChanged(active);
  }

  @override
  void dispose() {
    CalicoThemeController.instance.removeListener(_handleThemeChanged);
    TutorialCoordinator.instance.removeListener(_handleTutorialChanged);
    OnboardingTutorialService.instance.activeNotifier.removeListener(
      _handleTutorialChanged,
    );
    unawaited(InactivityNotificationService.instance.stop());
    super.dispose();
  }

  void _handleThemeChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final mode = CalicoThemeController.instance.mode;
    final effective = CalicoThemeController.instance.effectiveMode;

    return CalicoThemeRebuildScope(
      builder: (context) => MaterialApp(
        title: AppStrings.appName,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.themeFor(effective),
        darkTheme: AppTheme.themeFor(CalicoCoatMode.calicoDark),
        themeMode: mode == CalicoCoatMode.system
            ? ThemeMode.system
            : (effective == CalicoCoatMode.calicoDark
                  ? ThemeMode.dark
                  : ThemeMode.light),
        builder: (context, child) =>
            ResponsiveWebShell(child: child ?? const SizedBox.shrink()),
        home: AuthGate(authRepository: widget.authRepository),
      ),
    );
  }
}
