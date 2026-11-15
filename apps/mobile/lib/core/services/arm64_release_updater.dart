import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:universal_io/io.dart' as uio;

import '../../features/auth/bootstrap_gate_evaluator.dart';
import '../contracts/v3_collections.dart';

class DetectedDeviceProfile {
  const DetectedDeviceProfile({
    required this.appVersion,
    required this.buildNumber,
    required this.tier,
    required this.supportedAbis,
    required this.isArm64Compatible,
    required this.canInstallPackages,
    this.androidRelease,
    this.sdkInt,
    this.manufacturer,
    this.model,
    this.isAndroid = false,
  });

  final String appVersion;
  final String buildNumber;
  final String? androidRelease;
  final int? sdkInt;
  final AndroidTargetTier tier;
  final List<String> supportedAbis;
  final bool isArm64Compatible;
  final bool canInstallPackages;
  final String? manufacturer;
  final String? model;
  final bool isAndroid;

  String get formattedVersion => buildNumber.trim().isNotEmpty
      ? 'v$appVersion+$buildNumber'
      : 'v$appVersion';

  String get osDisplayLabel {
    if (!isAndroid) {
      if (kIsWeb) return 'Web Browser';
      return 'Non-Android Platform';
    }
    final releaseText = (androidRelease ?? '').trim();
    if (releaseText.isNotEmpty && sdkInt != null) {
      return 'Android $releaseText (API $sdkInt)';
    }
    if (sdkInt != null) {
      return 'Android (API $sdkInt)';
    }
    return 'Android';
  }

  String get architectureLabel {
    if (!isAndroid) {
      return 'ARM64 (arm64-v8a) Target';
    }
    if (isArm64Compatible) {
      return 'ARM64 (arm64-v8a)';
    }
    if (supportedAbis.isEmpty) {
      return 'Unknown ABI (arm64-v8a required)';
    }
    return 'Unsupported (${supportedAbis.join(', ')})';
  }
}

class ReleaseAssetEntry {
  const ReleaseAssetEntry({
    required this.name,
    required this.downloadUrl,
    required this.sizeBytes,
  });

  final String name;
  final String downloadUrl;
  final int sizeBytes;
}

class ReleaseInfo {
  const ReleaseInfo({
    required this.tagName,
    required this.name,
    required this.body,
    required this.assets,
    this.publishedAt,
  });

  final String tagName;
  final String name;
  final DateTime? publishedAt;
  final String body;
  final Map<String, ReleaseAssetEntry> assets;

  Map<String, String> get assetUrls => {
    for (final entry in assets.entries) entry.key: entry.value.downloadUrl,
  };

  static ReleaseInfo? fromJson(Map<String, dynamic> json) {
    final tag = (json['tag_name'] as String?)?.trim();
    if (tag == null || tag.isEmpty) return null;
    final rawAssets = json['assets'];
    final parsedAssets = <String, ReleaseAssetEntry>{};
    if (rawAssets is List) {
      for (final item in rawAssets) {
        if (item is Map<String, dynamic>) {
          final assetName = item['name'] as String?;
          final url = item['browser_download_url'] as String?;
          final size = (item['size'] as num?)?.toInt() ?? 0;
          if (assetName != null &&
              url != null &&
              SplitAbiReleaseResolver.isArm64ReleaseAsset(assetName)) {
            parsedAssets[assetName] = ReleaseAssetEntry(
              name: assetName,
              downloadUrl: url,
              sizeBytes: size,
            );
          }
        }
      }
    }

    final publishedRaw = json['published_at'] as String?;
    return ReleaseInfo(
      tagName: tag,
      name: (json['name'] as String?)?.trim().isNotEmpty == true
          ? (json['name'] as String).trim()
          : tag,
      publishedAt: publishedRaw != null
          ? DateTime.tryParse(publishedRaw)
          : null,
      body: (json['body'] as String?) ?? '',
      assets: parsedAssets,
    );
  }
}

enum Arm64InstallStatus { launched, permissionRequired, error }

class Arm64InstallResult {
  const Arm64InstallResult({
    required this.status,
    required this.message,
    this.downloadedFilePath,
  });

  final Arm64InstallStatus status;
  final String message;
  final String? downloadedFilePath;
}

class Arm64ReleaseUpdater {
  Arm64ReleaseUpdater._();

  static String formatBytes(int bytes) {
    if (bytes <= 0) return 'Unknown size';
    const mb = 1024 * 1024;
    if (bytes >= mb) {
      return '${(bytes / mb).toStringAsFixed(1)} MB';
    }
    const kb = 1024;
    if (bytes >= kb) {
      return '${(bytes / kb).toStringAsFixed(0)} KB';
    }
    return '$bytes B';
  }

  static Future<DetectedDeviceProfile> detectDeviceProfile() async {
    var appVersion = AppVersion.current;
    var buildNumber = '1';
    try {
      final info = await PackageInfo.fromPlatform();
      if (info.version.trim().isNotEmpty) {
        appVersion = info.version.trim();
      }
      if (info.buildNumber.trim().isNotEmpty) {
        buildNumber = info.buildNumber.trim();
      }
    } catch (_) {}

    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return DetectedDeviceProfile(
        appVersion: appVersion,
        buildNumber: buildNumber,
        tier: AndroidTargetTier.android12,
        supportedAbis: const <String>['arm64-v8a'],
        isArm64Compatible: true,
        canInstallPackages: false,
        isAndroid: false,
      );
    }

    int? sdkInt;
    String? release;
    String? manufacturer;
    String? model;
    var abis = const <String>[];
    var canInstall = false;

    try {
      final infoMap = await SplitAbiReleaseResolver.deviceChannel
          .invokeMapMethod<String, dynamic>('getDeviceInfo');
      if (infoMap != null) {
        sdkInt = (infoMap['sdkInt'] as num?)?.toInt();
        release = infoMap['release'] as String?;
        manufacturer = infoMap['manufacturer'] as String?;
        model = infoMap['model'] as String?;
        final rawAbis = infoMap['supportedAbis'];
        if (rawAbis is List) {
          abis = rawAbis.whereType<String>().toList(growable: false);
        }
        final nativeVersion = (infoMap['appVersionName'] as String?)?.trim();
        if (nativeVersion != null && nativeVersion.isNotEmpty) {
          appVersion = nativeVersion;
        }
        final nativeBuild = infoMap['appVersionCode'];
        if (nativeBuild != null) {
          buildNumber = nativeBuild.toString();
        }
        canInstall = infoMap['canInstallPackages'] == true;
      }
    } catch (_) {
      try {
        sdkInt = await SplitAbiReleaseResolver.deviceChannel.invokeMethod<int>(
          'getAndroidSdkInt',
        );
      } catch (_) {}
      try {
        final rawAbis = await SplitAbiReleaseResolver.deviceChannel
            .invokeListMethod<String>('getSupportedAbis');
        if (rawAbis != null) {
          abis = rawAbis;
        }
      } catch (_) {}
      try {
        canInstall =
            await SplitAbiReleaseResolver.deviceChannel.invokeMethod<bool>(
              'canRequestPackageInstalls',
            ) ==
            true;
      } catch (_) {}
    }

    final isCompatible = abis.isEmpty || DeviceAbiOption.isArm64Supported(abis);

    return DetectedDeviceProfile(
      appVersion: appVersion,
      buildNumber: buildNumber,
      androidRelease: release,
      sdkInt: sdkInt,
      tier: AndroidTargetTier.fromSdkInt(sdkInt ?? 31),
      supportedAbis: abis,
      isArm64Compatible: isCompatible,
      canInstallPackages: canInstall,
      manufacturer: manufacturer,
      model: model,
      isAndroid: true,
    );
  }

  static Future<ReleaseInfo?> fetchLatestReleaseInfo({
    http.Client? client,
  }) async {
    final httpClient = client ?? http.Client();
    final ownsClient = client == null;
    try {
      final response = await httpClient
          .get(
            Uri.parse(SplitAbiReleaseResolver.releaseApiUrl),
            headers: const {'Accept': 'application/vnd.github+json'},
          )
          .timeout(const Duration(seconds: 12));
      if (response.statusCode != 200) return null;
      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) return null;
      return ReleaseInfo.fromJson(decoded);
    } catch (_) {
      return null;
    } finally {
      if (ownsClient) {
        httpClient.close();
      }
    }
  }

  static Future<bool> canRequestPackageInstalls() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }
    try {
      return await SplitAbiReleaseResolver.deviceChannel.invokeMethod<bool>(
            'canRequestPackageInstalls',
          ) ==
          true;
    } catch (_) {
      return false;
    }
  }

  static Future<Arm64InstallResult> installDownloadedApk(
    String filePath,
  ) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return Arm64InstallResult(
        status: Arm64InstallStatus.error,
        message: 'Direct APK installation is only supported on Android.',
        downloadedFilePath: filePath,
      );
    }
    try {
      final status = await SplitAbiReleaseResolver.deviceChannel
          .invokeMethod<String>('installApk', {'filePath': filePath});
      return _mapInstallStatus(status, filePath);
    } catch (e) {
      return Arm64InstallResult(
        status: Arm64InstallStatus.error,
        message: 'Failed to invoke Android installer: $e',
        downloadedFilePath: filePath,
      );
    }
  }

  static Arm64InstallResult _mapInstallStatus(String? status, String filePath) {
    switch (status) {
      case 'launched':
        return Arm64InstallResult(
          status: Arm64InstallStatus.launched,
          message: 'Android installer opened. Follow the prompt to update.',
          downloadedFilePath: filePath,
        );
      case 'permission_required':
        return Arm64InstallResult(
          status: Arm64InstallStatus.permissionRequired,
          message: 'Enable "Install unknown apps" for Poke: Iring in Settings, then tap Install Downloaded APK.',
          downloadedFilePath: filePath,
        );
      default:
        return Arm64InstallResult(
          status: Arm64InstallStatus.error,
          message:
              'Could not open Android package installer for downloaded APK.',
          downloadedFilePath: filePath,
        );
    }
  }

  static Future<Arm64InstallResult> downloadAndInstallApk({
    required String apkUrl,
    required String fileName,
    void Function(double progress)? onProgress,
    http.Client? client,
    String? cacheDirOverride,
    Future<String> Function(String filePath)? installInvoker,
  }) async {
    if (kIsWeb && cacheDirOverride == null) {
      final opened = await SplitAbiReleaseResolver.openExternalUrl(apkUrl);
      return Arm64InstallResult(
        status: opened ? Arm64InstallStatus.launched : Arm64InstallStatus.error,
        message: opened
            ? 'Opened APK download link in browser.'
            : 'Open the download page to fetch the ARM64 APK.',
      );
    }

    String? cacheDir = cacheDirOverride;
    if (cacheDir == null || cacheDir.trim().isEmpty) {
      try {
        cacheDir = await SplitAbiReleaseResolver.deviceChannel
            .invokeMethod<String>('getApkCacheDir');
      } catch (_) {}
    }

    if (cacheDir == null || cacheDir.trim().isEmpty) {
      return const Arm64InstallResult(
        status: Arm64InstallStatus.error,
        message: 'Unable to resolve Android APK cache directory.',
      );
    }

    final safeName = fileName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    final separator = cacheDir.endsWith('/') ? '' : '/';
    final finalPath = '$cacheDir$separator$safeName';
    final tempPath = '$finalPath.tmp';
    final tempFile = uio.File(tempPath);
    final finalFile = uio.File(finalPath);

    final httpClient = client ?? http.Client();
    final ownsClient = client == null;
    uio.IOSink? sink;

    try {
      final dir = uio.Directory(cacheDir);
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      if (await tempFile.exists()) {
        await tempFile.delete();
      }

      final streamedResponse = await _sendWithRedirects(
        httpClient,
        Uri.parse(apkUrl),
      );
      if (streamedResponse.statusCode < 200 ||
          streamedResponse.statusCode >= 300) {
        return Arm64InstallResult(
          status: Arm64InstallStatus.error,
          message:
              'Download failed with HTTP ${streamedResponse.statusCode}. Check release availability.',
        );
      }

      final totalBytes = streamedResponse.contentLength ?? -1;
      var receivedBytes = 0;
      sink = tempFile.openWrite();

      await for (final chunk in streamedResponse.stream) {
        sink.add(chunk);
        receivedBytes += chunk.length;
        if (onProgress != null && totalBytes > 0) {
          onProgress((receivedBytes / totalBytes).clamp(0.0, 1.0));
        }
      }

      await sink.flush();
      await sink.close();
      sink = null;

      if (receivedBytes <= 0) {
        if (await tempFile.exists()) {
          await tempFile.delete();
        }
        return const Arm64InstallResult(
          status: Arm64InstallStatus.error,
          message: 'Downloaded APK file was empty.',
        );
      }

      if (await finalFile.exists()) {
        await finalFile.delete();
      }
      await tempFile.rename(finalPath);
      onProgress?.call(1.0);

      if (installInvoker != null) {
        final resultCode = await installInvoker(finalPath);
        return _mapInstallStatus(resultCode, finalPath);
      }
      return await installDownloadedApk(finalPath);
    } catch (e) {
      try {
        await sink?.close();
      } catch (_) {}
      try {
        if (await tempFile.exists()) {
          await tempFile.delete();
        }
      } catch (_) {}
      return Arm64InstallResult(
        status: Arm64InstallStatus.error,
        message: 'APK download failed: $e',
      );
    } finally {
      if (ownsClient) {
        httpClient.close();
      }
    }
  }

  static Future<http.StreamedResponse> _sendWithRedirects(
    http.Client client,
    Uri uri, {
    int maxRedirects = 5,
  }) async {
    var currentUri = uri;
    for (var hop = 0; hop <= maxRedirects; hop++) {
      final request = http.Request('GET', currentUri)
        ..followRedirects = false
        ..headers['Accept'] = 'application/octet-stream';
      final response = await client
          .send(request)
          .timeout(const Duration(seconds: 30));
      final code = response.statusCode;
      final isRedirect =
          code == 301 ||
          code == 302 ||
          code == 303 ||
          code == 307 ||
          code == 308;
      if (!isRedirect) {
        return response;
      }
      final location = response.headers['location'];
      await response.stream.drain<void>();
      if (location == null || location.trim().isEmpty) {
        return response;
      }
      currentUri = currentUri.resolve(location.trim());
    }
    throw const uio.HttpException('Too many redirects while downloading APK.');
  }
}
