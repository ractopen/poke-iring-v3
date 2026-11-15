import 'package:flutter/foundation.dart';

class InactivityWebBridge {
  bool get isSupported => false;
  bool get isDocumentHidden => false;

  void attachVisibilityListener({
    required void Function() onHidden,
    required void Function() onVisible,
  }) {}

  void detachVisibilityListener() {}

  VoidCallback? addOnlineListener(void Function() callback) => null;

  Future<bool> hasNotificationPermission() async => false;

  Future<bool> requestNotificationPermission() async => false;

  Future<bool> registerMessagingServiceWorker() async => false;

  Future<void> scheduleSwInactivity({
    required int delayMs,
    required int scheduledAtMs,
    required String title,
    required String body,
  }) async {}

  Future<void> cancelSwInactivity() async {}

  Future<void> showBrowserNotification({
    required String title,
    required String body,
  }) async {}
}
