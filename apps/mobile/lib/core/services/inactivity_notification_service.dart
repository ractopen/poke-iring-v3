import 'dart:async';
import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../contracts/v3_collections.dart';
import 'inactivity_web_bridge_stub.dart'
    if (dart.library.js_interop) 'inactivity_web_bridge_web.dart';
import 'notification_center_service.dart';
import 'remote_config_service.dart';

class InactivityNotificationService extends ChangeNotifier
    with WidgetsBindingObserver {
  InactivityNotificationService({
    this.inactivityDelay = defaultInactivityDelay,
    NotificationCenterService? notificationCenter,
    FirebaseFirestore? firestore,
    FirebaseMessaging? messaging,
    bool Function()? isTutorialActive,
    bool Function()? isNotificationsEnabled,
    DateTime Function()? clock,
  }) : _notificationCenter =
           notificationCenter ?? NotificationCenterService.instance,
       _firestoreOverride = firestore,
       _messagingOverride = messaging,
       _tutorialActiveChecker = isTutorialActive,
       _notificationsEnabledChecker = isNotificationsEnabled,
       _clock = clock ?? DateTime.now;

  static final InactivityNotificationService instance =
      InactivityNotificationService();

  static const Duration defaultInactivityDelay = Duration(seconds: 120);
  static const String defaultTitle = 'Neighborhood Cats Miss You';
  static const String defaultBody =
      'A calico might be loafing nearby. Open Poke: Iring to scan a cat and claim Paw Points!';
  static const MethodChannel deviceChannel = MethodChannel(
    'com.ryme.pokeiring/device',
  );
  static const String webVapidKey = String.fromEnvironment('FCM_WEB_VAPID_KEY');

  final Duration inactivityDelay;
  final NotificationCenterService _notificationCenter;
  final FirebaseFirestore? _firestoreOverride;
  final FirebaseMessaging? _messagingOverride;
  final DateTime Function() _clock;
  final InactivityWebBridge _webBridge = InactivityWebBridge();

  bool Function()? _tutorialActiveChecker;
  bool Function()? _notificationsEnabledChecker;
  String? _activeUid;
  Timer? _foregroundTimer;
  bool _started = false;
  bool _observerAttached = false;
  bool _configObserverAttached = false;
  bool _permissionGranted = false;
  String? _fcmToken;
  int? _lastActiveAtMs;
  int? _scheduledAtMs;
  bool _firedForCurrentIdleWindow = false;
  StreamSubscription<RemoteMessage>? _onMessageSub;
  StreamSubscription<RemoteMessage>? _onMessageOpenedSub;

  bool get isStarted => _started;
  bool get permissionGranted => _permissionGranted;
  String? get fcmToken => _fcmToken;
  int? get lastActiveAtMs => _lastActiveAtMs;
  int? get scheduledAtMs => _scheduledAtMs;
  bool get isTutorialSuppressed => _tutorialActiveChecker?.call() ?? false;
  bool get isRemoteNotificationsEnabled =>
      _notificationsEnabledChecker?.call() ??
      RemoteConfigService.instance.config.notificationsEnabled;

  FirebaseFirestore? get _db {
    if (_firestoreOverride != null) return _firestoreOverride;
    if (Firebase.apps.isEmpty) return null;
    try {
      return FirebaseFirestore.instance;
    } catch (_) {
      return null;
    }
  }

  FirebaseMessaging? get _messaging {
    if (_messagingOverride != null) return _messagingOverride;
    if (Firebase.apps.isEmpty) return null;
    try {
      return FirebaseMessaging.instance;
    } catch (_) {
      return null;
    }
  }

  void setTutorialActiveChecker(bool Function()? checker) {
    _tutorialActiveChecker = checker;
  }

  void setNotificationsEnabledChecker(bool Function()? checker) {
    _notificationsEnabledChecker = checker;
  }

  VoidCallback registerOnlineCallback(void Function() onOnline) {
    final remove = kIsWeb ? _webBridge.addOnlineListener(onOnline) : null;
    return remove ?? () {};
  }

  void onTutorialStateChanged(bool tutorialActive) {
    if (tutorialActive || !isRemoteNotificationsEnabled) {
      _foregroundTimer?.cancel();
      _foregroundTimer = null;
      unawaited(_cancelNativeAndSwAlarms());
    } else if (_started) {
      unawaited(markActive());
    }
  }

  void _handleRemoteConfigChanged() {
    if (!isRemoteNotificationsEnabled) {
      _foregroundTimer?.cancel();
      _foregroundTimer = null;
      unawaited(_cancelNativeAndSwAlarms());
      notifyListeners();
    } else if (_started && !isTutorialSuppressed) {
      unawaited(markActive());
      notifyListeners();
    }
  }

  Future<void> start({String? uid, bool Function()? isTutorialActive}) async {
    _activeUid = uid?.trim().isNotEmpty == true ? uid!.trim() : null;
    if (isTutorialActive != null) {
      _tutorialActiveChecker = isTutorialActive;
    }

    if (!_observerAttached) {
      try {
        WidgetsBinding.instance.addObserver(this);
        _observerAttached = true;
      } catch (_) {}
    }

    if (!_configObserverAttached) {
      RemoteConfigService.instance.configNotifier.addListener(
        _handleRemoteConfigChanged,
      );
      _configObserverAttached = true;
    }

    if (kIsWeb) {
      _webBridge.attachVisibilityListener(
        onHidden: () => unawaited(onAppPaused()),
        onVisible: () => unawaited(onAppResumed()),
      );
    }

    _started = true;
    await refreshPermissionStatus();
    if (isRemoteNotificationsEnabled) {
      await reconcileMissedInactivity();
      if (!isTutorialSuppressed) {
        await markActive();
      }
    } else {
      await _cancelNativeAndSwAlarms();
    }
  }

  Future<void> stop() async {
    _started = false;
    _foregroundTimer?.cancel();
    _foregroundTimer = null;
    if (_observerAttached) {
      try {
        WidgetsBinding.instance.removeObserver(this);
      } catch (_) {}
      _observerAttached = false;
    }
    if (_configObserverAttached) {
      RemoteConfigService.instance.configNotifier.removeListener(
        _handleRemoteConfigChanged,
      );
      _configObserverAttached = false;
    }
    if (kIsWeb) {
      _webBridge.detachVisibilityListener();
    }
    await _onMessageSub?.cancel();
    _onMessageSub = null;
    await _onMessageOpenedSub?.cancel();
    _onMessageOpenedSub = null;
    await _cancelNativeAndSwAlarms();
  }

  Future<void> markActive() async {
    _foregroundTimer?.cancel();
    _foregroundTimer = null;

    if (!isRemoteNotificationsEnabled) {
      await _cancelNativeAndSwAlarms();
      return;
    }

    final nowMs = _clock().millisecondsSinceEpoch;
    _lastActiveAtMs = nowMs;
    _scheduledAtMs = nowMs;
    _firedForCurrentIdleWindow = false;

    if (_started) {
      _foregroundTimer = Timer(inactivityDelay, () {
        unawaited(_onForegroundTimerExpired());
      });
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(V3PrefsKeys.lastActiveAt, nowMs);
      await prefs.setInt(V3PrefsKeys.inactivityScheduledAt, nowMs);
    } catch (_) {}

    await _cancelNativeAndSwAlarms();
  }

  Future<void> _onForegroundTimerExpired() async {
    if (!_started || !isRemoteNotificationsEnabled) return;
    if (isTutorialSuppressed) {
      _foregroundTimer = Timer(inactivityDelay, () {
        unawaited(_onForegroundTimerExpired());
      });
      return;
    }
    if (_firedForCurrentIdleWindow) return;

    final windowKey = _scheduledAtMs ?? _clock().millisecondsSinceEpoch;
    _firedForCurrentIdleWindow = true;
    await _emitInactivityNotification(windowKey: windowKey);
  }

  Future<void> _emitInactivityNotification({required int windowKey}) async {
    if (!isRemoteNotificationsEnabled) return;

    await _notificationCenter.addNotification(
      id: 'inactivity_$windowKey',
      title: defaultTitle,
      body: defaultBody,
      category: 'reminder',
      source: 'inactivity',
      createdAt: _clock().toUtc(),
    );

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(V3PrefsKeys.inactivityScheduledAt);
    } catch (_) {}

    if (kIsWeb) {
      await _webBridge.showBrowserNotification(
        title: defaultTitle,
        body: defaultBody,
      );
    }
  }

  Future<void> onAppPaused() async {
    _foregroundTimer?.cancel();
    _foregroundTimer = null;

    if (!isRemoteNotificationsEnabled ||
        isTutorialSuppressed ||
        _firedForCurrentIdleWindow) {
      await _cancelNativeAndSwAlarms();
      return;
    }

    final nowMs = _clock().millisecondsSinceEpoch;
    final scheduledAt = _scheduledAtMs ?? _lastActiveAtMs ?? nowMs;
    _scheduledAtMs = scheduledAt;

    final elapsedMs = math.max(0, nowMs - scheduledAt);
    final remainingMs = math.max(
      1000,
      inactivityDelay.inMilliseconds - elapsedMs,
    );

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(V3PrefsKeys.inactivityScheduledAt, scheduledAt);
    } catch (_) {}

    if (kIsWeb) {
      await _webBridge.scheduleSwInactivity(
        delayMs: remainingMs,
        scheduledAtMs: scheduledAt,
        title: defaultTitle,
        body: defaultBody,
      );
    } else if (defaultTargetPlatform == TargetPlatform.android) {
      try {
        await deviceChannel.invokeMethod<bool>(
          'scheduleInactivityNotification',
          <String, dynamic>{
            'delayMs': remainingMs,
            'title': defaultTitle,
            'body': defaultBody,
          },
        );
      } catch (_) {}
    }
  }

  Future<void> onAppResumed() async {
    await _cancelNativeAndSwAlarms();
    if (!isRemoteNotificationsEnabled) return;
    await reconcileMissedInactivity();
    if (_started && !isTutorialSuppressed) {
      await markActive();
    }
  }

  Future<bool> reconcileMissedInactivity() async {
    if (!isRemoteNotificationsEnabled) return false;

    int? scheduledAt = _scheduledAtMs;
    try {
      final prefs = await SharedPreferences.getInstance();
      scheduledAt ??= prefs.getInt(V3PrefsKeys.inactivityScheduledAt);
    } catch (_) {}

    if (scheduledAt == null || scheduledAt <= 0) {
      return false;
    }
    if (isTutorialSuppressed || _firedForCurrentIdleWindow) {
      return false;
    }

    final nowMs = _clock().millisecondsSinceEpoch;
    if (nowMs - scheduledAt >= inactivityDelay.inMilliseconds) {
      _firedForCurrentIdleWindow = true;
      _scheduledAtMs = null;
      await _emitInactivityNotification(windowKey: scheduledAt);
      return true;
    }
    return false;
  }

  Future<void> _cancelNativeAndSwAlarms() async {
    if (kIsWeb) {
      await _webBridge.cancelSwInactivity();
    } else if (defaultTargetPlatform == TargetPlatform.android) {
      try {
        await deviceChannel.invokeMethod<bool>('cancelInactivityNotification');
      } catch (_) {}
    }
  }

  Future<bool> refreshPermissionStatus() async {
    bool granted = false;
    if (kIsWeb) {
      granted = await _webBridge.hasNotificationPermission();
    } else if (defaultTargetPlatform == TargetPlatform.android) {
      try {
        granted =
            await deviceChannel.invokeMethod<bool>(
              'hasNotificationPermission',
            ) ??
            false;
      } catch (_) {
        granted = false;
      }
    }
    if (granted != _permissionGranted) {
      _permissionGranted = granted;
      notifyListeners();
    }
    return granted;
  }

  Future<bool> requestPermission() async {
    bool granted = false;
    if (kIsWeb) {
      granted = await _webBridge.requestNotificationPermission();
      final messaging = _messaging;
      if (messaging != null) {
        try {
          final settings = await messaging.requestPermission();
          granted =
              granted ||
              settings.authorizationStatus == AuthorizationStatus.authorized ||
              settings.authorizationStatus == AuthorizationStatus.provisional;
        } catch (_) {}
      }
    } else if (defaultTargetPlatform == TargetPlatform.android) {
      try {
        granted =
            await deviceChannel.invokeMethod<bool>(
              'requestNotificationPermission',
            ) ??
            false;
      } catch (_) {
        granted = false;
      }
      final messaging = _messaging;
      if (messaging != null) {
        try {
          final settings = await messaging.requestPermission();
          granted =
              granted ||
              settings.authorizationStatus == AuthorizationStatus.authorized ||
              settings.authorizationStatus == AuthorizationStatus.provisional;
        } catch (_) {}
      }
    } else {
      final messaging = _messaging;
      if (messaging != null) {
        try {
          final settings = await messaging.requestPermission();
          granted =
              settings.authorizationStatus == AuthorizationStatus.authorized ||
              settings.authorizationStatus == AuthorizationStatus.provisional;
        } catch (_) {}
      }
    }

    _permissionGranted = granted;
    notifyListeners();
    if (granted && _activeUid != null) {
      await initializeMessaging(_activeUid);
    }
    return granted;
  }

  Future<void> initializeMessaging(String? uid) async {
    _activeUid = uid?.trim().isNotEmpty == true ? uid!.trim() : null;
    final messaging = _messaging;
    if (messaging == null) return;

    try {
      if (kIsWeb) {
        await _webBridge.registerMessagingServiceWorker();
      }

      final supported = await messaging.isSupported();
      if (!supported) return;

      await _onMessageSub?.cancel();
      _onMessageSub = FirebaseMessaging.onMessage.listen((message) {
        unawaited(_handleRemoteMessage(message));
      });

      await _onMessageOpenedSub?.cancel();
      _onMessageOpenedSub = FirebaseMessaging.onMessageOpenedApp.listen((
        message,
      ) {
        unawaited(_handleRemoteMessage(message));
      });

      try {
        final initial = await messaging.getInitialMessage();
        if (initial != null) {
          await _handleRemoteMessage(initial);
        }
      } catch (_) {}

      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        try {
          await messaging.subscribeToTopic('inactive_reminders');
        } catch (_) {}
      }

      String? token;
      try {
        token = await messaging.getToken(
          vapidKey: kIsWeb && webVapidKey.isNotEmpty ? webVapidKey : null,
        );
      } catch (_) {}

      if (token != null && token.trim().isNotEmpty) {
        _fcmToken = token.trim();
        notifyListeners();
      }

      final activeUid = _activeUid;
      final db = _db;
      if (activeUid != null && db != null) {
        final payload = <String, dynamic>{
          'lastActiveAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        };
        if (_fcmToken != null) {
          payload['fcmToken'] = _fcmToken;
        }
        try {
          await db
              .collection(V3Collections.users)
              .doc(activeUid)
              .set(payload, SetOptions(merge: true))
              .timeout(const Duration(seconds: 8));
        } catch (_) {}
      }
    } catch (_) {}
  }

  Future<void> _handleRemoteMessage(RemoteMessage message) async {
    if (!isRemoteNotificationsEnabled) return;
    await _notificationCenter.ingestRemotePayload(<String, dynamic>{
      'messageId': message.messageId,
      'sentTime': message.sentTime?.millisecondsSinceEpoch,
      'notification': <String, dynamic>{
        'title': message.notification?.title,
        'body': message.notification?.body,
      },
      'data': message.data,
    }, source: 'fcm');
  }

  Future<void> sendTestReminder() async {
    if (!isRemoteNotificationsEnabled) return;
    final nowMs = _clock().millisecondsSinceEpoch;
    await _notificationCenter.addNotification(
      id: 'test_reminder_$nowMs',
      title: defaultTitle,
      body: defaultBody,
      category: 'reminder',
      source: 'inactivity',
      createdAt: _clock().toUtc(),
    );

    if (kIsWeb) {
      await _webBridge.showBrowserNotification(
        title: defaultTitle,
        body: defaultBody,
      );
    } else if (defaultTargetPlatform == TargetPlatform.android) {
      try {
        await deviceChannel.invokeMethod<bool>(
          'scheduleInactivityNotification',
          <String, dynamic>{
            'delayMs': 1000,
            'title': defaultTitle,
            'body': defaultBody,
          },
        );
      } catch (_) {}
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_started) return;
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      unawaited(onAppPaused());
    } else if (state == AppLifecycleState.resumed) {
      unawaited(onAppResumed());
    }
  }

  @override
  void dispose() {
    unawaited(stop());
    super.dispose();
  }
}
