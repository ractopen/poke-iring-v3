import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';

enum GpsGateIssue {
  none,
  serviceDisabled,
  permissionDenied,
  permissionDeniedForever,
  cameraDenied,
}

class GpsGateStatus {
  const GpsGateStatus({
    required this.canCapture,
    required this.issue,
    required this.title,
    required this.message,
    required this.isWeb,
  });

  final bool canCapture;
  final GpsGateIssue issue;
  final String title;
  final String message;
  final bool isWeb;

  static GpsGateStatus ready({required bool isWeb}) => GpsGateStatus(
    canCapture: true,
    issue: GpsGateIssue.none,
    title: 'GPS Ready',
    message: 'Location and camera access are ready.',
    isWeb: isWeb,
  );
}

abstract class GpsPlatformAdapter {
  Future<bool> isLocationServiceEnabled();
  Future<LocationPermission> checkLocationPermission();
  Future<LocationPermission> requestLocationPermission();
  Future<bool> isCameraGranted();
  Future<bool> requestCameraPermission();
  Future<Position?> getCurrentPosition({Duration timeLimit});
  Future<bool> openLocationSettings();
  Future<bool> openAppSettings();
}

class DefaultGpsPlatformAdapter implements GpsPlatformAdapter {
  const DefaultGpsPlatformAdapter();

  @override
  Future<bool> isLocationServiceEnabled() async {
    try {
      return await Geolocator.isLocationServiceEnabled();
    } catch (_) {
      return false;
    }
  }

  @override
  Future<LocationPermission> checkLocationPermission() async {
    try {
      return await Geolocator.checkPermission();
    } catch (_) {
      return LocationPermission.denied;
    }
  }

  @override
  Future<LocationPermission> requestLocationPermission() async {
    try {
      return await Geolocator.requestPermission();
    } catch (_) {
      return LocationPermission.denied;
    }
  }

  @override
  Future<bool> isCameraGranted() async {
    if (kIsWeb) return true;
    try {
      final status = await Permission.camera.status;
      return status.isGranted || status.isLimited;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> requestCameraPermission() async {
    if (kIsWeb) return true;
    try {
      final status = await Permission.camera.request();
      return status.isGranted || status.isLimited;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<Position?> getCurrentPosition({
    Duration timeLimit = const Duration(seconds: 12),
  }) async {
    try {
      return await Geolocator.getCurrentPosition(
        locationSettings: LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: timeLimit,
        ),
      );
    } catch (_) {
      try {
        return await Geolocator.getLastKnownPosition();
      } catch (_) {
        return null;
      }
    }
  }

  @override
  Future<bool> openLocationSettings() async {
    if (kIsWeb) return false;
    try {
      return await Geolocator.openLocationSettings();
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> openAppSettings() async {
    if (kIsWeb) return false;
    try {
      return await Geolocator.openAppSettings();
    } catch (_) {
      return false;
    }
  }
}

class GpsGuard {
  GpsGuard({GpsPlatformAdapter? adapter, bool? isWebOverride})
    : _adapter = adapter ?? const DefaultGpsPlatformAdapter(),
      _isWeb = isWebOverride ?? kIsWeb;

  final GpsPlatformAdapter _adapter;
  final bool _isWeb;

  Future<GpsGateStatus> checkPermissions({
    bool requireCamera = true,
    bool requestIfDenied = true,
  }) async {
    final serviceEnabled = await _adapter.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return GpsGateStatus(
        canCapture: false,
        issue: GpsGateIssue.serviceDisabled,
        title: 'Turn On GPS to Tag Your Cat',
        message: _isWeb
            ? 'Enable location access in your browser site settings before tagging a cat.'
            : 'Device Location Services are off. Turn on GPS so sightings pin at exact coordinates.',
        isWeb: _isWeb,
      );
    }

    var permission = await _adapter.checkLocationPermission();
    if (permission == LocationPermission.denied && requestIfDenied) {
      permission = await _adapter.requestLocationPermission();
    }

    if (permission == LocationPermission.deniedForever) {
      return GpsGateStatus(
        canCapture: false,
        issue: GpsGateIssue.permissionDeniedForever,
        title: 'Turn On GPS to Tag Your Cat',
        message: _isWeb
            ? 'Location permission is blocked in your browser. Allow location for this site and tap Retry GPS.'
            : 'Location permission is permanently denied. Enable Location in app settings to unlock the scanner.',
        isWeb: _isWeb,
      );
    }

    if (permission == LocationPermission.denied ||
        permission == LocationPermission.unableToDetermine) {
      return GpsGateStatus(
        canCapture: false,
        issue: GpsGateIssue.permissionDenied,
        title: 'Turn On GPS to Tag Your Cat',
        message: 'Location permission is required to lock exact capture coordinates before taking a cat photo.',
        isWeb: _isWeb,
      );
    }

    if (requireCamera && !_isWeb) {
      var camGranted = await _adapter.isCameraGranted();
      if (!camGranted && requestIfDenied) {
        camGranted = await _adapter.requestCameraPermission();
      }
      if (!camGranted) {
        return GpsGateStatus(
          canCapture: false,
          issue: GpsGateIssue.cameraDenied,
          title: 'Camera Access Needed',
          message: 'Allow camera permission in app settings to snap live cat sightings.',
          isWeb: _isWeb,
        );
      }
    }

    return GpsGateStatus.ready(isWeb: _isWeb);
  }

  Future<Position?> acquireCurrentFix({
    Duration timeLimit = const Duration(seconds: 12),
  }) {
    return _adapter.getCurrentPosition(timeLimit: timeLimit);
  }

  Future<bool> openLocationSettingsSafe() async {
    if (_isWeb) return false;
    return _adapter.openLocationSettings();
  }

  Future<bool> openAppSettingsSafe() async {
    if (_isWeb) return false;
    return _adapter.openAppSettings();
  }

  static double haversineMeters(
    double lat1,
    double lng1,
    double lat2,
    double lng2,
  ) {
    const earthRadiusM = 6371000.0;
    final dLat = _degToRad(lat2 - lat1);
    final dLng = _degToRad(lng2 - lng1);
    final a =
        math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_degToRad(lat1)) *
            math.cos(_degToRad(lat2)) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return earthRadiusM * c;
  }

  static double bearingDegrees(
    double lat1,
    double lng1,
    double lat2,
    double lng2,
  ) {
    final phi1 = _degToRad(lat1);
    final phi2 = _degToRad(lat2);
    final dLambda = _degToRad(lng2 - lng1);
    final y = math.sin(dLambda) * math.cos(phi2);
    final x =
        math.cos(phi1) * math.sin(phi2) -
        math.sin(phi1) * math.cos(phi2) * math.cos(dLambda);
    final theta = math.atan2(y, x);
    return (_radToDeg(theta) + 360.0) % 360.0;
  }

  static int walkingEtaMinutes(double meters) {
    const metersPerMinute = 80.0;
    return math.max(1, (meters / metersPerMinute).ceil());
  }

  static double _degToRad(double deg) => deg * (math.pi / 180.0);
  static double _radToDeg(double rad) => rad * (180.0 / math.pi);
}
