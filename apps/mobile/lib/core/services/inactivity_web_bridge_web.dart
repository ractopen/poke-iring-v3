import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:flutter/foundation.dart';

class InactivityWebBridge {
  JSFunction? _visibilityHandler;

  bool get isSupported => true;

  bool get isDocumentHidden {
    try {
      final doc = _document;
      if (doc == null) return false;
      final state = doc['visibilityState'];
      return state.isA<JSString>() && (state as JSString).toDart == 'hidden';
    } catch (_) {
      return false;
    }
  }

  JSObject? get _document {
    try {
      if (!globalContext.has('document')) return null;
      final doc = globalContext['document'];
      return doc.isA<JSObject>() ? (doc as JSObject) : null;
    } catch (_) {
      return null;
    }
  }

  JSObject? get _serviceWorkerContainer {
    try {
      if (!globalContext.has('navigator')) return null;
      final nav = globalContext['navigator'];
      if (!nav.isA<JSObject>()) return null;
      final navObj = nav as JSObject;
      if (!navObj.has('serviceWorker')) return null;
      final sw = navObj['serviceWorker'];
      return sw.isA<JSObject>() ? (sw as JSObject) : null;
    } catch (_) {
      return null;
    }
  }

  void attachVisibilityListener({
    required void Function() onHidden,
    required void Function() onVisible,
  }) {
    detachVisibilityListener();
    final doc = _document;
    if (doc == null) return;
    try {
      _visibilityHandler = ((JSAny? _) {
        if (isDocumentHidden) {
          onHidden();
        } else {
          onVisible();
        }
      }).toJS;
      doc.callMethod(
        'addEventListener'.toJS,
        'visibilitychange'.toJS,
        _visibilityHandler,
      );
    } catch (_) {
      _visibilityHandler = null;
    }
  }

  void detachVisibilityListener() {
    final doc = _document;
    final handler = _visibilityHandler;
    _visibilityHandler = null;
    if (doc == null || handler == null) return;
    try {
      doc.callMethod(
        'removeEventListener'.toJS,
        'visibilitychange'.toJS,
        handler,
      );
    } catch (_) {}
  }

  VoidCallback? addOnlineListener(void Function() callback) {
    try {
      final win = globalContext['window'];
      final target = win.isA<JSObject>() ? (win as JSObject) : globalContext;
      final handler = ((JSAny? _) => callback()).toJS;
      target.callMethod('addEventListener'.toJS, 'online'.toJS, handler);
      return () {
        try {
          target.callMethod('removeEventListener'.toJS, 'online'.toJS, handler);
        } catch (_) {}
      };
    } catch (_) {
      return null;
    }
  }

  Future<bool> hasNotificationPermission() async {
    try {
      if (!globalContext.has('Notification')) return false;
      final notifClass = globalContext['Notification'];
      if (!notifClass.isA<JSObject>()) return false;
      final permission = (notifClass as JSObject)['permission'];
      return permission.isA<JSString>() &&
          (permission as JSString).toDart == 'granted';
    } catch (_) {
      return false;
    }
  }

  Future<bool> requestNotificationPermission() async {
    try {
      if (!globalContext.has('Notification')) return false;
      final notifClass = globalContext['Notification'];
      if (!notifClass.isA<JSObject>()) return false;
      final notifObj = notifClass as JSObject;
      final current = notifObj['permission'];
      if (current.isA<JSString>()) {
        final currentStr = (current as JSString).toDart;
        if (currentStr == 'granted') return true;
        if (currentStr == 'denied') return false;
      }
      final promise = notifObj.callMethod<JSPromise<JSString>>(
        'requestPermission'.toJS,
      );
      final result = (await promise.toDart).toDart;
      return result == 'granted';
    } catch (_) {
      return false;
    }
  }

  Future<bool> registerMessagingServiceWorker() async {
    final sw = _serviceWorkerContainer;
    if (sw == null) return false;
    try {
      final promise = sw.callMethod<JSPromise<JSAny?>>(
        'register'.toJS,
        'firebase-messaging-sw.js'.toJS,
      );
      await promise.toDart;
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> scheduleSwInactivity({
    required int delayMs,
    required int scheduledAtMs,
    required String title,
    required String body,
  }) async {
    final msg = JSObject();
    msg['type'] = 'SCHEDULE_INACTIVITY'.toJS;
    msg['delayMs'] = delayMs.toJS;
    msg['scheduledAt'] = scheduledAtMs.toJS;
    msg['title'] = title.toJS;
    msg['body'] = body.toJS;
    await _postMessageToSw(msg);
  }

  Future<void> cancelSwInactivity() async {
    final msg = JSObject();
    msg['type'] = 'CANCEL_INACTIVITY'.toJS;
    await _postMessageToSw(msg);
  }

  Future<void> _postMessageToSw(JSObject message) async {
    final sw = _serviceWorkerContainer;
    if (sw == null) return;
    try {
      final controller = sw['controller'];
      if (controller.isA<JSObject>()) {
        (controller as JSObject).callMethod('postMessage'.toJS, message);
        return;
      }
      final ready = sw['ready'];
      if (ready.isA<JSPromise<JSAny?>>()) {
        final reg = await (ready as JSPromise<JSAny?>).toDart;
        if (reg.isA<JSObject>()) {
          final active = (reg as JSObject)['active'];
          if (active.isA<JSObject>()) {
            (active as JSObject).callMethod('postMessage'.toJS, message);
          }
        }
      }
    } catch (_) {}
  }

  Future<void> showBrowserNotification({
    required String title,
    required String body,
  }) async {
    if (!await hasNotificationPermission()) return;
    try {
      final options = JSObject();
      options['body'] = body.toJS;
      options['icon'] = 'icons/Icon-192.png'.toJS;
      options['badge'] = 'icons/Icon-192.png'.toJS;
      options['tag'] = 'pokeiring-inactivity'.toJS;

      final sw = _serviceWorkerContainer;
      if (sw != null) {
        final ready = sw['ready'];
        if (ready.isA<JSPromise<JSAny?>>()) {
          final reg = await (ready as JSPromise<JSAny?>).toDart;
          if (reg.isA<JSObject>()) {
            final regObj = reg as JSObject;
            if (regObj.has('showNotification')) {
              final promise = regObj.callMethod<JSPromise<JSAny?>>(
                'showNotification'.toJS,
                title.toJS,
                options,
              );
              await promise.toDart;
              return;
            }
          }
        }
      }

      final notifClass = globalContext['Notification'];
      if (notifClass.isA<JSFunction>()) {
        (notifClass as JSFunction).callAsConstructor<JSObject>(
          title.toJS,
          options,
        );
      }
    } catch (_) {}
  }
}
