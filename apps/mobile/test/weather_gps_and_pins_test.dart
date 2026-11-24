import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:pokeiring/core/constants/app_config.dart';
import 'package:pokeiring/core/gps/gps_guard.dart';
import 'package:pokeiring/core/services/offline_upload_queue.dart';
import 'package:pokeiring/core/services/weather_service.dart';

String _openMeteoJson({
  required double tempC,
  required int weatherCode,
  required int isDay,
}) {
  return jsonEncode(<String, dynamic>{
    'current': <String, dynamic>{
      'temperature_2m': tempC,
      'weather_code': weatherCode,
      'is_day': isDay,
    },
  });
}

class _FakeGpsPlatformAdapter implements GpsPlatformAdapter {
  _FakeGpsPlatformAdapter({
    this.serviceEnabled = true,
    this.initialPermission = LocationPermission.whileInUse,
    this.requestedPermission = LocationPermission.whileInUse,
    this.cameraGranted = true,
    this.requestedCameraGranted = true,
    this.position,
  });

  bool serviceEnabled;
  LocationPermission initialPermission;
  LocationPermission requestedPermission;
  bool cameraGranted;
  bool requestedCameraGranted;
  Position? position;

  int requestLocationCalls = 0;
  int requestCameraCalls = 0;
  bool openedLocationSettings = false;
  bool openedAppSettings = false;

  @override
  Future<bool> isLocationServiceEnabled() async => serviceEnabled;

  @override
  Future<LocationPermission> checkLocationPermission() async =>
      initialPermission;

  @override
  Future<LocationPermission> requestLocationPermission() async {
    requestLocationCalls++;
    return requestedPermission;
  }

  @override
  Future<bool> isCameraGranted() async => cameraGranted;

  @override
  Future<bool> requestCameraPermission() async {
    requestCameraCalls++;
    return requestedCameraGranted;
  }

  @override
  Future<Position?> getCurrentPosition({
    Duration timeLimit = const Duration(seconds: 12),
  }) async {
    return position;
  }

  @override
  Future<bool> openLocationSettings() async {
    openedLocationSettings = true;
    return true;
  }

  @override
  Future<bool> openAppSettings() async {
    openedAppSettings = true;
    return true;
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('WeatherService Open-Meteo parsing, badges & 5-minute TTL cache', () {
    test('maps WMO codes & day/night to WeatherSnapshot cuteBadgeTitles', () {
      final cases =
          <({int code, bool isDay, String key, String badge, IconData icon})>[
            (
              code: 0,
              isDay: true,
              key: 'sunny',
              badge: 'Sunbeam Patrol',
              icon: Icons.wb_sunny_rounded,
            ),
            (
              code: 0,
              isDay: false,
              key: 'starry',
              badge: 'Moonlit Prowl',
              icon: Icons.nights_stay_rounded,
            ),
            (
              code: 2,
              isDay: true,
              key: 'partlyCloudy',
              badge: 'Breezy Loaf',
              icon: Icons.wb_cloudy_rounded,
            ),
            (
              code: 3,
              isDay: true,
              key: 'cloudy',
              badge: 'Cloud Cuddle',
              icon: Icons.cloud_rounded,
            ),
            (
              code: 45,
              isDay: true,
              key: 'misty',
              badge: 'Misty Whiskers',
              icon: Icons.foggy,
            ),
            (
              code: 53,
              isDay: true,
              key: 'drizzly',
              badge: 'Dewdrop Paws',
              icon: Icons.grain_rounded,
            ),
            (
              code: 63,
              isDay: true,
              key: 'rainy',
              badge: 'Rainy Nap',
              icon: Icons.umbrella_rounded,
            ),
            (
              code: 73,
              isDay: true,
              key: 'snowy',
              badge: 'Snowflake Bean',
              icon: Icons.ac_unit_rounded,
            ),
            (
              code: 95,
              isDay: false,
              key: 'stormy',
              badge: 'Thunder Purr',
              icon: Icons.thunderstorm_rounded,
            ),
          ];

      for (final c in cases) {
        final snap = WeatherSnapshot.fromWmoCode(
          weatherCode: c.code,
          temperatureC: 27.4,
          isDay: c.isDay,
        );
        expect(snap.conditionKey, c.key);
        expect(snap.cuteBadgeTitle, c.badge);
        expect(snap.icon, c.icon);
        expect(snap.tooltipText, '${snap.label} - 27 C');
        expect(snap.badgeText, '${snap.label} - ${c.badge}');

        final roundTrip = WeatherSnapshot.fromMap(snap.toMap());
        expect(roundTrip.conditionKey, c.key);
        expect(roundTrip.cuteBadgeTitle, c.badge);
        expect(roundTrip.weatherCode, c.code);
      }
    });

    test('caches 5 minutes per 2-decimal coord bucket and respects expiry and forceRefresh', () async {
      expect(WeatherService.cacheTtl, const Duration(minutes: 5));
      expect(WeatherService.panDebounce, const Duration(milliseconds: 450));
      expect(WeatherService.panThresholdDegrees, 0.01);

      var now = DateTime.utc(2026, 11, 20, 12, 0, 0);
      var callCount = 0;

      final client = MockClient((http.Request req) async {
        callCount++;
        expect(req.url.host, 'api.open-meteo.com');
        expect(req.url.path, '/v1/forecast');
        return http.Response(
          _openMeteoJson(
            tempC: 29.0 + callCount,
            weatherCode: callCount == 1 ? 0 : 61,
            isDay: 1,
          ),
          200,
        );
      });

      final service = WeatherService(client: client, clock: () => now);

      final first = await service.fetchCurrentWeather(
        lat: 10.3141,
        lng: 123.8842,
      );
      expect(first, isNotNull);
      expect(first!.conditionKey, 'sunny');
      expect(callCount, 1);

      now = now.add(const Duration(minutes: 4, seconds: 30));
      final cached = await service.fetchCurrentWeather(
        lat: 10.3149,
        lng: 123.8844,
      );
      expect(cached, isNotNull);
      expect(cached!.conditionKey, 'sunny');
      expect(callCount, 1);

      final otherBucket = await service.fetchCurrentWeather(
        lat: 10.3510,
        lng: 123.9110,
      );
      expect(otherBucket, isNotNull);
      expect(otherBucket!.conditionKey, 'rainy');
      expect(callCount, 2);

      now = now.add(const Duration(minutes: 1));
      final expired = await service.fetchCurrentWeather(
        lat: 10.3141,
        lng: 123.8842,
      );
      expect(expired, isNotNull);
      expect(callCount, 3);

      final forced = await service.fetchCurrentWeather(
        lat: 10.3141,
        lng: 123.8842,
        forceRefresh: true,
      );
      expect(forced, isNotNull);
      expect(callCount, 4);
    });

    test('returns null safely on HTTP errors, malformed JSON, network failure, and non-finite coords', () async {
      final errorService = WeatherService(
        client: MockClient((_) async => http.Response('Server Error', 503)),
      );
      expect(
        await errorService.fetchCurrentWeather(lat: 10.3157, lng: 123.8854),
        isNull,
      );

      final badJsonService = WeatherService(
        client: MockClient((_) async => http.Response('{invalid', 200)),
      );
      expect(
        await badJsonService.fetchCurrentWeather(lat: 10.3157, lng: 123.8854),
        isNull,
      );

      final offlineService = WeatherService(
        client: MockClient((_) async {
          throw http.ClientException('Offline');
        }),
      );
      expect(
        await offlineService.fetchCurrentWeather(lat: 10.3157, lng: 123.8854),
        isNull,
      );
      expect(
        await offlineService.fetchCurrentWeather(
          lat: double.nan,
          lng: 123.8854,
        ),
        isNull,
      );
    });
  });

  group('GpsGuard mandatory lock & geo math', () {
    test(
      'locks capture when GPS service is disabled (Android & Web)',
      () async {
        final androidGuard = GpsGuard(
          adapter: _FakeGpsPlatformAdapter(serviceEnabled: false),
          isWebOverride: false,
        );
        final androidStatus = await androidGuard.checkPermissions();
        expect(androidStatus.canCapture, isFalse);
        expect(androidStatus.issue, GpsGateIssue.serviceDisabled);
        expect(androidStatus.title, 'Turn On GPS to Tag Your Cat');
        expect(androidStatus.message, contains('Location Services are off'));

        final webGuard = GpsGuard(
          adapter: _FakeGpsPlatformAdapter(serviceEnabled: false),
          isWebOverride: true,
        );
        final webStatus = await webGuard.checkPermissions();
        expect(webStatus.canCapture, isFalse);
        expect(webStatus.issue, GpsGateIssue.serviceDisabled);
        expect(webStatus.isWeb, isTrue);
        expect(webStatus.message, contains('browser site settings'));
      },
    );

    test(
      'locks capture when location permission is denied or deniedForever',
      () async {
        final deniedAdapter = _FakeGpsPlatformAdapter(
          initialPermission: LocationPermission.denied,
          requestedPermission: LocationPermission.denied,
        );
        final deniedGuard = GpsGuard(
          adapter: deniedAdapter,
          isWebOverride: false,
        );
        final deniedStatus = await deniedGuard.checkPermissions();
        expect(deniedAdapter.requestLocationCalls, 1);
        expect(deniedStatus.canCapture, isFalse);
        expect(deniedStatus.issue, GpsGateIssue.permissionDenied);

        final foreverGuard = GpsGuard(
          adapter: _FakeGpsPlatformAdapter(
            initialPermission: LocationPermission.deniedForever,
          ),
          isWebOverride: false,
        );
        final foreverStatus = await foreverGuard.checkPermissions();
        expect(foreverStatus.canCapture, isFalse);
        expect(foreverStatus.issue, GpsGateIssue.permissionDeniedForever);
        expect(foreverStatus.message, contains('permanently denied'));
      },
    );

    test(
      'locks capture when camera permission is denied on native Android',
      () async {
        final adapter = _FakeGpsPlatformAdapter(
          cameraGranted: false,
          requestedCameraGranted: false,
        );
        final guard = GpsGuard(adapter: adapter, isWebOverride: false);
        final status = await guard.checkPermissions(requireCamera: true);
        expect(adapter.requestCameraCalls, 1);
        expect(status.canCapture, isFalse);
        expect(status.issue, GpsGateIssue.cameraDenied);
        expect(status.title, 'Camera Access Needed');
      },
    );

    test(
      'unlocks when GPS + permissions are granted and acquires fix',
      () async {
        final pos = Position(
          longitude: 123.8854,
          latitude: 10.3157,
          timestamp: DateTime.utc(2026, 11, 20),
          accuracy: 6.5,
          altitude: 0,
          altitudeAccuracy: 0,
          heading: 0,
          headingAccuracy: 0,
          speed: 0,
          speedAccuracy: 0,
        );
        final adapter = _FakeGpsPlatformAdapter(position: pos);
        final guard = GpsGuard(adapter: adapter, isWebOverride: false);

        final status = await guard.checkPermissions();
        expect(status.canCapture, isTrue);
        expect(status.issue, GpsGateIssue.none);

        final fix = await guard.acquireCurrentFix();
        expect(fix, isNotNull);
        expect(fix!.latitude, 10.3157);
        expect(fix.longitude, 123.8854);

        expect(await guard.openLocationSettingsSafe(), isTrue);
        expect(adapter.openedLocationSettings, isTrue);
        expect(await guard.openAppSettingsSafe(), isTrue);
        expect(adapter.openedAppSettings, isTrue);

        final webGuard = GpsGuard(adapter: adapter, isWebOverride: true);
        expect(await webGuard.openLocationSettingsSafe(), isFalse);
        expect(await webGuard.openAppSettingsSafe(), isFalse);
      },
    );

    test('haversineMeters, bearingDegrees, and walkingEtaMinutes calculate accurately', () {
      final sameSpot = GpsGuard.haversineMeters(
        10.3157,
        123.8854,
        10.3157,
        123.8854,
      );
      expect(sameSpot, closeTo(0.0, 0.01));

      final northDist = GpsGuard.haversineMeters(
        10.3157,
        123.8854,
        10.3167,
        123.8854,
      );
      expect(northDist, inInclusiveRange(105.0, 115.0));

      final northBearing = GpsGuard.bearingDegrees(
        10.3157,
        123.8854,
        10.3167,
        123.8854,
      );
      expect(northBearing, closeTo(0.0, 0.5));

      final eastBearing = GpsGuard.bearingDegrees(
        10.3157,
        123.8854,
        10.3157,
        123.8864,
      );
      expect(eastBearing, closeTo(90.0, 0.5));

      expect(GpsGuard.walkingEtaMinutes(40), 1);
      expect(GpsGuard.walkingEtaMinutes(240), 3);
    });
  });

  group('Permanent map pins & offline sighting weather preservation', () {
    test(
      'AppConfig.keepMapSightingsAlive defaults to true (zero TTL expiry)',
      () {
        expect(AppConfig.keepMapSightingsAlive, isTrue);
      },
    );

    test('OfflineQueuedSighting persists weather fields without expiry under v3 key', () async {
      const sighting = OfflineQueuedSighting(
        id: 'q_perm_1',
        userId: 'u_1',
        latitude: 10.3157,
        longitude: 123.8854,
        photoBase64: 'cGhvdG8=',
        stickerBase64: 'c3RpY2tlcg==',
        breed: 'Puspin Calico',
        coatPattern: 'Calico',
        dominantColor: 'Tricolor',
        rarity: 'uncommon',
        rarityMultiplier: 1.3,
        patternBonusPts: 15,
        quirk: 'Sunbeam napper',
        nickname: 'Miso',
        notes: 'Permanent pin test',
        saveToVault: false,
        shareToStory: false,
        createdAtIso: '2026-11-20T09:00:00Z',
        weatherCode: 0,
        weatherCondition: 'Sunny',
        weatherBadgeTitle: 'Sunbeam Patrol',
        weatherTempC: 31.0,
      );

      final jsonMap = sighting.toJson();
      expect(jsonMap.containsKey('expiresAt'), isFalse);

      final roundTrip = OfflineQueuedSighting.fromJson(jsonMap);
      expect(roundTrip.weatherCode, 0);
      expect(roundTrip.weatherCondition, 'Sunny');
      expect(roundTrip.weatherBadgeTitle, 'Sunbeam Patrol');
      expect(roundTrip.weatherTempC, 31.0);
    });
  });
}
