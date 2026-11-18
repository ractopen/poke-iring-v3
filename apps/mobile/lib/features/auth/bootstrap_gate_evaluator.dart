import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import '../../core/contracts/v3_catalogs.dart';
import '../../core/contracts/v3_collections.dart';
import '../../core/services/remote_config_service.dart';

enum BootstrapGateOutcome {
  maintenance,
  updateRequired,
  signedOut,
  emailUnverified,
  lockedOut,
  ready,
}

class BootstrapGateState {
  const BootstrapGateState({
    required this.outcome,
    this.lockReason = '',
    this.suspendedUntil,
  });

  final BootstrapGateOutcome outcome;
  final String lockReason;
  final DateTime? suspendedUntil;
}

class BootstrapGateEvaluator {
  const BootstrapGateEvaluator._();

  static const Set<String> _nonOfflineFirestoreCodes = <String>{
    'permission-denied',
    'not-found',
    'invalid-argument',
    'already-exists',
    'failed-precondition',
    'unauthenticated',
  };

  static const Set<String> _genuineOfflineCodes = <String>{
    'unavailable',
    'network-request-failed',
    'deadline-exceeded',
  };

  /// Returns true only when [error] represents a genuine network/transport
  /// failure (never for Firestore `permission-denied`, `not-found`, or cache
  /// metadata).
  static bool isGenuineOfflineError(Object error) {
    if (error is TimeoutException || error is SocketException) {
      return true;
    }
    if (error is RemoteConfigException) {
      return true;
    }
    if (error is FirebaseException) {
      final code = error.code.toLowerCase().trim();
      if (_nonOfflineFirestoreCodes.contains(code)) {
        return false;
      }
      if (_genuineOfflineCodes.contains(code)) {
        return true;
      }
    }
    final msg = error.toString().toLowerCase();
    if (msg.contains('permission-denied') ||
        msg.contains('not-found') ||
        msg.contains('invalid-argument')) {
      return false;
    }
    return msg.contains('network-request-failed') ||
        msg.contains('socketexception') ||
        msg.contains('failed host lookup') ||
        msg.contains('connection refused') ||
        msg.contains('connection reset') ||
        msg.contains('timed out') ||
        msg.contains('unavailable');
  }

  /// Never derive offline status from Firestore `metadata.isFromCache`.
  static bool resolveOfflineFromConnectivity({
    required bool isConnected,
    Object? lastError,
  }) {
    if (!isConnected) return true;
    if (lastError != null && isGenuineOfflineError(lastError)) {
      return true;
    }
    return false;
  }

  static BootstrapGateState evaluate({
    required AppConfigSnapshot config,
    required String currentVersion,
    required bool isSignedIn,
    required bool emailVerified,
    String accountStatus = 'active',
    DateTime? suspendedUntil,
    String banReason = '',
    DateTime? now,
  }) {
    if (config.maintenanceMode) {
      return const BootstrapGateState(
        outcome: BootstrapGateOutcome.maintenance,
      );
    }

    if (AppVersion.isBelowMinimum(currentVersion, config.minAppVersion)) {
      return const BootstrapGateState(
        outcome: BootstrapGateOutcome.updateRequired,
      );
    }

    if (!isSignedIn) {
      return const BootstrapGateState(outcome: BootstrapGateOutcome.signedOut);
    }

    if (!emailVerified) {
      return const BootstrapGateState(
        outcome: BootstrapGateOutcome.emailUnverified,
      );
    }

    final normalizedStatus = accountStatus.trim().toLowerCase();
    final checkTime = now ?? DateTime.now();
    final isSuspended =
        normalizedStatus == 'suspended' &&
        (suspendedUntil == null || suspendedUntil.isAfter(checkTime));
    if (normalizedStatus == 'banned' || isSuspended) {
      return BootstrapGateState(
        outcome: BootstrapGateOutcome.lockedOut,
        lockReason: banReason.trim().isNotEmpty
            ? banReason.trim()
            : (normalizedStatus == 'banned'
                  ? 'This explorer account has been permanently suspended.'
                  : 'This explorer account is temporarily suspended.'),
        suspendedUntil: suspendedUntil,
      );
    }

    return const BootstrapGateState(outcome: BootstrapGateOutcome.ready);
  }
}

enum AndroidTargetTier {
  android12('android12', 'Android 12 (API 31-32)'),
  android13('android13', 'Android 13 (API 33)'),
  android14('android14', 'Android 14 (API 34)'),
  android15up('android15up', 'Android 15+ (API 35+)');

  const AndroidTargetTier(this.id, this.label);

  final String id;
  final String label;

  static AndroidTargetTier fromSdkInt(int sdkInt) {
    if (sdkInt >= 35) return AndroidTargetTier.android15up;
    if (sdkInt == 34) return AndroidTargetTier.android14;
    if (sdkInt == 33) return AndroidTargetTier.android13;
    return AndroidTargetTier.android12;
  }
}

enum DeviceAbiOption {
  arm64V8a('arm64-v8a', 'ARM64 (Modern Android Phones)');

  const DeviceAbiOption(this.id, this.label);

  final String id;
  final String label;

  static bool isArm64Supported(List<String> abis) {
    return abis.any((abi) => abi.trim() == 'arm64-v8a');
  }

  static DeviceAbiOption fromSupportedAbis(List<String> abis) {
    return DeviceAbiOption.arm64V8a;
  }
}

class SplitAbiReleaseResolver {
  SplitAbiReleaseResolver._();

  static const MethodChannel deviceChannel = MethodChannel(
    'com.ryme.pokeiring/device',
  );
  static const String repoSlug = AppVersion.repoSlug;
  static const String releaseTag = 'dev-latest';
  static const String releaseApiUrl =
      'https://api.github.com/repos/$repoSlug/releases/tags/$releaseTag';
  static const String releasePageUrl =
      'https://github.com/$repoSlug/releases/tag/$releaseTag';
  static const String webDownloadUrl = String.fromEnvironment(
    'DOWNLOAD_WEB_URL',
    defaultValue: 'https://poke-iring-download.vercel.app',
  );

  static String get shareableWebUrl {
    final trimmed = webDownloadUrl.trim();
    return trimmed.isNotEmpty ? trimmed : releasePageUrl;
  }

  static bool isArm64ReleaseAsset(String name) {
    return name.contains('arm64-v8a') || name == 'pokeiring-dev.apk';
  }

  static String apkFileName({
    required AndroidTargetTier tier,
    DeviceAbiOption abi = DeviceAbiOption.arm64V8a,
  }) {
    return 'pokeiring-${tier.id}-${abi.id}.apk';
  }

  static String directApkUrl({
    required AndroidTargetTier tier,
    DeviceAbiOption abi = DeviceAbiOption.arm64V8a,
  }) {
    final fileName = apkFileName(tier: tier, abi: abi);
    return 'https://github.com/$repoSlug/releases/download/$releaseTag/$fileName';
  }

  static Future<({AndroidTargetTier tier, DeviceAbiOption abi, int? sdkInt})>
  detectDeviceTarget() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return (
        tier: AndroidTargetTier.android12,
        abi: DeviceAbiOption.arm64V8a,
        sdkInt: null,
      );
    }

    int? sdkInt;
    List<String> abis = const <String>[];
    try {
      sdkInt = await deviceChannel.invokeMethod<int>('getAndroidSdkInt');
    } catch (_) {}
    try {
      final rawAbis = await deviceChannel.invokeListMethod<String>(
        'getSupportedAbis',
      );
      if (rawAbis != null) {
        abis = rawAbis;
      }
    } catch (_) {}

    return (
      tier: AndroidTargetTier.fromSdkInt(sdkInt ?? 31),
      abi: DeviceAbiOption.fromSupportedAbis(abis),
      sdkInt: sdkInt,
    );
  }

  static Future<Map<String, String>> fetchLatestReleaseAssets({
    http.Client? client,
  }) async {
    final httpClient = client ?? http.Client();
    final ownsClient = client == null;
    try {
      final response = await httpClient
          .get(
            Uri.parse(releaseApiUrl),
            headers: const {'Accept': 'application/vnd.github+json'},
          )
          .timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) return const <String, String>{};
      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) return const <String, String>{};
      final assets = decoded['assets'];
      if (assets is! List) return const <String, String>{};
      final result = <String, String>{};
      for (final asset in assets) {
        if (asset is Map<String, dynamic>) {
          final name = asset['name'] as String?;
          final url = asset['browser_download_url'] as String?;
          if (name != null && url != null && isArm64ReleaseAsset(name)) {
            result[name] = url;
          }
        }
      }
      return result;
    } catch (_) {
      return const <String, String>{};
    } finally {
      if (ownsClient) {
        httpClient.close();
      }
    }
  }

  static Future<bool> openExternalUrl(String url) async {
    try {
      final ok = await deviceChannel.invokeMethod<bool>('openUrl', {
        'url': url,
      });
      return ok == true;
    } catch (_) {
      return false;
    }
  }
}
