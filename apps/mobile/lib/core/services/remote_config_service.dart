import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../contracts/v3_catalogs.dart';
import '../contracts/v3_collections.dart';

class RemoteConfigException implements Exception {
  final String message;
  const RemoteConfigException(this.message);

  @override
  String toString() => message;
}

class GlobalAppConfig {
  static const String defaultMaintenanceMessage =
      'Poke: Iring is undergoing routine maintenance. Exploring resumes shortly.';
  static const String defaultCapturePausedMessage =
      AppConfigSnapshot.defaultCapturePausedMessage;

  final bool maintenanceMode;
  final String maintenanceMessage;
  final String minAppVersion;
  final String broadcastBanner;
  final bool isBroadcastActive;
  final bool doublePointsGlobal;
  final bool showcaseEnabled;
  final bool notificationsEnabled;
  final bool capturePaused;
  final String capturePausedMessage;

  const GlobalAppConfig({
    this.maintenanceMode = false,
    this.maintenanceMessage = defaultMaintenanceMessage,
    this.minAppVersion = AppVersion.current,
    this.broadcastBanner = '',
    this.isBroadcastActive = false,
    this.doublePointsGlobal = false,
    this.showcaseEnabled = true,
    this.notificationsEnabled = true,
    this.capturePaused = false,
    this.capturePausedMessage = defaultCapturePausedMessage,
  });

  factory GlobalAppConfig.fromMap(Map<String, dynamic> data) {
    final rawMaintenanceMsg = (data['maintenanceMessage'] as String?)?.trim();
    final rawMinVer = (data['minAppVersion'] as String?)?.trim();
    final rawCapturePausedMsg = (data['capturePausedMessage'] as String?)
        ?.trim();
    return GlobalAppConfig(
      maintenanceMode: data['maintenanceMode'] == true,
      maintenanceMessage:
          (rawMaintenanceMsg != null && rawMaintenanceMsg.isNotEmpty)
          ? rawMaintenanceMsg
          : defaultMaintenanceMessage,
      minAppVersion: (rawMinVer != null && rawMinVer.isNotEmpty)
          ? rawMinVer
          : AppVersion.current,
      broadcastBanner: (data['broadcastBanner'] as String?) ?? '',
      isBroadcastActive: data['isBroadcastActive'] == true,
      doublePointsGlobal: data['doublePointsGlobal'] == true,
      showcaseEnabled: data['showcaseEnabled'] != false,
      notificationsEnabled: data['notificationsEnabled'] != false,
      capturePaused: data['capturePaused'] == true,
      capturePausedMessage:
          (rawCapturePausedMsg != null && rawCapturePausedMsg.isNotEmpty)
          ? rawCapturePausedMsg
          : defaultCapturePausedMessage,
    );
  }

  factory GlobalAppConfig.fromFirestoreRest(Map<String, dynamic> doc) {
    final fields = (doc['fields'] as Map<String, dynamic>?) ?? {};
    final rawMaintenanceMsg =
        (fields['maintenanceMessage']?['stringValue'] as String?)?.trim();
    final rawMinVer = (fields['minAppVersion']?['stringValue'] as String?)
        ?.trim();
    final rawCapturePausedMsg =
        (fields['capturePausedMessage']?['stringValue'] as String?)?.trim();
    final rawShowcase = fields['showcaseEnabled']?['booleanValue'];
    final rawNotifications = fields['notificationsEnabled']?['booleanValue'];

    return GlobalAppConfig(
      maintenanceMode: fields['maintenanceMode']?['booleanValue'] == true,
      maintenanceMessage:
          (rawMaintenanceMsg != null && rawMaintenanceMsg.isNotEmpty)
          ? rawMaintenanceMsg
          : defaultMaintenanceMessage,
      minAppVersion: (rawMinVer != null && rawMinVer.isNotEmpty)
          ? rawMinVer
          : AppVersion.current,
      broadcastBanner:
          fields['broadcastBanner']?['stringValue'] as String? ?? '',
      isBroadcastActive: fields['isBroadcastActive']?['booleanValue'] == true,
      doublePointsGlobal: fields['doublePointsGlobal']?['booleanValue'] == true,
      showcaseEnabled: rawShowcase is bool ? rawShowcase : true,
      notificationsEnabled: rawNotifications is bool ? rawNotifications : true,
      capturePaused: fields['capturePaused']?['booleanValue'] == true,
      capturePausedMessage:
          (rawCapturePausedMsg != null && rawCapturePausedMsg.isNotEmpty)
          ? rawCapturePausedMsg
          : defaultCapturePausedMessage,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'maintenanceMode': maintenanceMode,
      'maintenanceMessage': maintenanceMessage,
      'minAppVersion': minAppVersion,
      'broadcastBanner': broadcastBanner,
      'isBroadcastActive': isBroadcastActive,
      'doublePointsGlobal': doublePointsGlobal,
      'showcaseEnabled': showcaseEnabled,
      'notificationsEnabled': notificationsEnabled,
      'capturePaused': capturePaused,
      'capturePausedMessage': capturePausedMessage,
    };
  }
}

class RemoteConfigService {
  RemoteConfigService._();
  static final RemoteConfigService instance = RemoteConfigService._();

  static const String restDocumentUrl =
      'https://firestore.googleapis.com/v1/projects/poke-iring/databases/(default)/documents/${V3Collections.appConfig}/global';

  static const Set<String> _nonOfflineCodes = <String>{
    'permission-denied',
    'not-found',
    'invalid-argument',
  };

  final ValueNotifier<GlobalAppConfig> configNotifier =
      ValueNotifier<GlobalAppConfig>(const GlobalAppConfig());

  GlobalAppConfig get config => configNotifier.value;
  bool _hasSuccessfullySynced = false;

  bool get hasSuccessfullySynced => _hasSuccessfullySynced;

  void _updateConfig(GlobalAppConfig next) {
    configNotifier.value = next;
  }

  FirebaseFirestore? get _firestore {
    try {
      if (Firebase.apps.isEmpty) return null;
      return FirebaseFirestore.instance;
    } catch (_) {
      return null;
    }
  }

  Future<GlobalAppConfig> fetchConfig({
    Duration timeout = const Duration(seconds: 10),
    http.Client? httpClient,
  }) async {
    final db = _firestore;
    if (db != null) {
      try {
        DocumentSnapshot<Map<String, dynamic>>? docSnap;
        try {
          docSnap = await db
              .collection(V3Collections.appConfig)
              .doc('global')
              .get(const GetOptions(source: Source.server))
              .timeout(timeout);
        } on FirebaseException catch (e) {
          if (_nonOfflineCodes.contains(e.code.toLowerCase().trim())) {
            _updateConfig(const GlobalAppConfig());
            _hasSuccessfullySynced = true;
            return config;
          }
          docSnap = await db
              .collection(V3Collections.appConfig)
              .doc('global')
              .get()
              .timeout(timeout);
        } catch (_) {
          docSnap = await db
              .collection(V3Collections.appConfig)
              .doc('global')
              .get()
              .timeout(timeout);
        }

        if (docSnap.exists && docSnap.data() != null) {
          _updateConfig(GlobalAppConfig.fromMap(docSnap.data()!));
          _hasSuccessfullySynced = true;
          return config;
        }
        // Document not yet created in v3_app_config/global: use safe defaults
        _updateConfig(const GlobalAppConfig());
        _hasSuccessfullySynced = true;
        return config;
      } on FirebaseException catch (e) {
        if (_nonOfflineCodes.contains(e.code.toLowerCase().trim())) {
          _updateConfig(const GlobalAppConfig());
          _hasSuccessfullySynced = true;
          return config;
        }
        debugPrint('Firestore SDK fetchConfig failed: $e. Trying REST API.');
      } catch (e) {
        debugPrint('Firestore SDK fetchConfig failed: $e. Trying REST API.');
      }
    }

    final client = httpClient ?? http.Client();
    final ownsClient = httpClient == null;
    try {
      final res = await client.get(Uri.parse(restDocumentUrl)).timeout(timeout);

      if (res.statusCode == 200) {
        final data = json.decode(res.body) as Map<String, dynamic>;
        _updateConfig(GlobalAppConfig.fromFirestoreRest(data));
        _hasSuccessfullySynced = true;
        return config;
      }
      // 404 (not-found) or 403 (permission-denied) are NOT offline errors.
      if (res.statusCode == 404 || res.statusCode == 403) {
        _updateConfig(const GlobalAppConfig());
        _hasSuccessfullySynced = true;
        return config;
      }
    } on TimeoutException {
      throw const RemoteConfigException(
        'Server or network error: unable to load remote configuration.',
      );
    } on SocketException {
      throw const RemoteConfigException(
        'Server or network error: unable to load remote configuration.',
      );
    } catch (restErr) {
      debugPrint('Firestore REST fetchConfig failed: $restErr');
      throw const RemoteConfigException(
        'Server or network error: unable to load remote configuration.',
      );
    } finally {
      if (ownsClient) {
        client.close();
      }
    }

    throw const RemoteConfigException(
      'Server or network error: unable to load remote configuration.',
    );
  }

  Stream<GlobalAppConfig> streamConfig() {
    final db = _firestore;
    if (db == null) {
      return Stream.value(config);
    }

    return db
        .collection(V3Collections.appConfig)
        .doc('global')
        .snapshots()
        .map((snap) {
          if (!snap.exists || snap.data() == null) {
            const fallback = GlobalAppConfig();
            _updateConfig(fallback);
            return fallback;
          }
          final newConfig = GlobalAppConfig.fromMap(snap.data()!);
          _updateConfig(newConfig);
          _hasSuccessfullySynced = true;
          return newConfig;
        })
        .handleError((_) {});
  }

  static bool isVersionSupported(String currentVersion, String minVersion) {
    try {
      final currentParts = _parseSemVer(currentVersion);
      final minParts = _parseSemVer(minVersion);

      for (var i = 0; i < 3; i++) {
        final cur = currentParts[i];
        final min = minParts[i];
        if (cur > min) return true;
        if (cur < min) return false;
      }
      return true;
    } catch (_) {
      return true;
    }
  }

  static List<int> _parseSemVer(String ver) {
    var clean = ver.trim();
    if (clean.startsWith('v')) clean = clean.substring(1);
    final hyphenIndex = clean.indexOf('-');
    if (hyphenIndex != -1) {
      clean = clean.substring(0, hyphenIndex);
    }
    final plusIndex = clean.indexOf('+');
    if (plusIndex != -1) {
      clean = clean.substring(0, plusIndex);
    }

    final parts = clean.split('.').map((p) => int.tryParse(p) ?? 0).toList();
    while (parts.length < 3) {
      parts.add(0);
    }
    return parts.take(3).toList();
  }
}
