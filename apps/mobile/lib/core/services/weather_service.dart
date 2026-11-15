import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

class WeatherSnapshot {
  const WeatherSnapshot({
    required this.conditionKey,
    required this.label,
    required this.cuteBadgeTitle,
    required this.weatherCode,
    required this.temperatureC,
    required this.isDay,
  });

  final String conditionKey;
  final String label;
  final String cuteBadgeTitle;
  final int weatherCode;
  final double temperatureC;
  final bool isDay;

  IconData get icon => iconForCondition(conditionKey, isDay: isDay);

  String get badgeText => '$label - $cuteBadgeTitle';

  String get tooltipText => '$label - ${temperatureC.round()} C';

  Map<String, dynamic> toMap() => <String, dynamic>{
    'conditionKey': conditionKey,
    'label': label,
    'cuteBadgeTitle': cuteBadgeTitle,
    'weatherCode': weatherCode,
    'temperatureC': temperatureC,
    'isDay': isDay,
  };

  factory WeatherSnapshot.fromMap(Map<String, dynamic> map) {
    final code = (map['weatherCode'] as num?)?.toInt() ?? 0;
    final temp = (map['temperatureC'] as num?)?.toDouble() ?? 0.0;
    final isDay = map['isDay'] != false;
    final mapped = WeatherSnapshot.fromWmoCode(
      weatherCode: code,
      temperatureC: temp,
      isDay: isDay,
    );
    final conditionKey =
        (map['conditionKey'] as String?)?.trim().isNotEmpty == true
        ? (map['conditionKey'] as String).trim()
        : mapped.conditionKey;
    final label = (map['label'] as String?)?.trim().isNotEmpty == true
        ? (map['label'] as String).trim()
        : mapped.label;
    final cuteBadgeTitle =
        (map['cuteBadgeTitle'] as String?)?.trim().isNotEmpty == true
        ? (map['cuteBadgeTitle'] as String).trim()
        : mapped.cuteBadgeTitle;

    return WeatherSnapshot(
      conditionKey: conditionKey,
      label: label,
      cuteBadgeTitle: cuteBadgeTitle,
      weatherCode: code,
      temperatureC: temp,
      isDay: isDay,
    );
  }

  factory WeatherSnapshot.fromWmoCode({
    required int weatherCode,
    required double temperatureC,
    required bool isDay,
  }) {
    if (weatherCode == 0) {
      if (isDay) {
        return WeatherSnapshot(
          conditionKey: 'sunny',
          label: 'Sunny',
          cuteBadgeTitle: 'Sunbeam Patrol',
          weatherCode: weatherCode,
          temperatureC: temperatureC,
          isDay: isDay,
        );
      }
      return WeatherSnapshot(
        conditionKey: 'starry',
        label: 'Starry',
        cuteBadgeTitle: 'Moonlit Prowl',
        weatherCode: weatherCode,
        temperatureC: temperatureC,
        isDay: isDay,
      );
    }

    if (weatherCode == 1 || weatherCode == 2) {
      return WeatherSnapshot(
        conditionKey: 'partlyCloudy',
        label: 'Partly Cloudy',
        cuteBadgeTitle: 'Breezy Loaf',
        weatherCode: weatherCode,
        temperatureC: temperatureC,
        isDay: isDay,
      );
    }

    if (weatherCode == 3) {
      return WeatherSnapshot(
        conditionKey: 'cloudy',
        label: 'Cloudy',
        cuteBadgeTitle: 'Cloud Cuddle',
        weatherCode: weatherCode,
        temperatureC: temperatureC,
        isDay: isDay,
      );
    }

    if (weatherCode == 45 || weatherCode == 48) {
      return WeatherSnapshot(
        conditionKey: 'misty',
        label: 'Misty',
        cuteBadgeTitle: 'Misty Whiskers',
        weatherCode: weatherCode,
        temperatureC: temperatureC,
        isDay: isDay,
      );
    }

    if (weatherCode >= 51 && weatherCode <= 57) {
      return WeatherSnapshot(
        conditionKey: 'drizzly',
        label: 'Drizzly',
        cuteBadgeTitle: 'Dewdrop Paws',
        weatherCode: weatherCode,
        temperatureC: temperatureC,
        isDay: isDay,
      );
    }

    if ((weatherCode >= 61 && weatherCode <= 67) ||
        (weatherCode >= 80 && weatherCode <= 82)) {
      return WeatherSnapshot(
        conditionKey: 'rainy',
        label: 'Rainy',
        cuteBadgeTitle: 'Rainy Nap',
        weatherCode: weatherCode,
        temperatureC: temperatureC,
        isDay: isDay,
      );
    }

    if ((weatherCode >= 71 && weatherCode <= 77) ||
        weatherCode == 85 ||
        weatherCode == 86) {
      return WeatherSnapshot(
        conditionKey: 'snowy',
        label: 'Snowy',
        cuteBadgeTitle: 'Snowflake Bean',
        weatherCode: weatherCode,
        temperatureC: temperatureC,
        isDay: isDay,
      );
    }

    if (weatherCode >= 95 && weatherCode <= 99) {
      return WeatherSnapshot(
        conditionKey: 'stormy',
        label: 'Stormy',
        cuteBadgeTitle: 'Thunder Purr',
        weatherCode: weatherCode,
        temperatureC: temperatureC,
        isDay: isDay,
      );
    }

    return WeatherSnapshot(
      conditionKey: 'cloudy',
      label: 'Cloudy',
      cuteBadgeTitle: 'Cloud Cuddle',
      weatherCode: weatherCode,
      temperatureC: temperatureC,
      isDay: isDay,
    );
  }

  static IconData iconForCondition(String? condition, {bool isDay = true}) {
    final normalized = (condition ?? '')
        .trim()
        .toLowerCase()
        .replaceAll(' ', '')
        .replaceAll('_', '')
        .replaceAll('-', '');
    switch (normalized) {
      case 'sunny':
        return Icons.wb_sunny_rounded;
      case 'starry':
        return Icons.nights_stay_rounded;
      case 'partlycloudy':
        return Icons.wb_cloudy_rounded;
      case 'cloudy':
        return Icons.cloud_rounded;
      case 'misty':
        return Icons.foggy;
      case 'drizzly':
        return Icons.grain_rounded;
      case 'rainy':
        return Icons.umbrella_rounded;
      case 'snowy':
        return Icons.ac_unit_rounded;
      case 'stormy':
        return Icons.thunderstorm_rounded;
      default:
        return isDay ? Icons.wb_sunny_rounded : Icons.nights_stay_rounded;
    }
  }
}

class _CachedWeatherEntry {
  const _CachedWeatherEntry({required this.snapshot, required this.cachedAt});

  final WeatherSnapshot snapshot;
  final DateTime cachedAt;
}

class WeatherService {
  WeatherService({http.Client? client, DateTime Function()? clock})
    : _client = client ?? http.Client(),
      _clock = clock ?? DateTime.now;

  static final WeatherService instance = WeatherService();

  static const Duration cacheTtl = Duration(minutes: 5);
  static const Duration requestTimeout = Duration(seconds: 8);
  static const Duration panDebounce = Duration(milliseconds: 450);
  static const double panThresholdDegrees = 0.01;

  final http.Client _client;
  final DateTime Function() _clock;
  final Map<String, _CachedWeatherEntry> _cache =
      <String, _CachedWeatherEntry>{};

  static String cacheKeyFor(double lat, double lng) =>
      '${lat.toStringAsFixed(2)},${lng.toStringAsFixed(2)}';

  static Uri buildForecastUri(double lat, double lng) {
    return Uri.https('api.open-meteo.com', '/v1/forecast', <String, String>{
      'latitude': lat.toStringAsFixed(4),
      'longitude': lng.toStringAsFixed(4),
      'current': 'temperature_2m,weather_code,is_day',
      'timezone': 'auto',
    });
  }

  void clearCache() => _cache.clear();

  Future<WeatherSnapshot?> fetchCurrentWeather({
    required double lat,
    required double lng,
    bool forceRefresh = false,
  }) async {
    if (!lat.isFinite || !lng.isFinite) {
      return null;
    }

    final key = cacheKeyFor(lat, lng);
    final now = _clock();
    if (!forceRefresh) {
      final cached = _cache[key];
      if (cached != null && now.difference(cached.cachedAt) < cacheTtl) {
        return cached.snapshot;
      }
    }

    try {
      final uri = buildForecastUri(lat, lng);
      final response = await _client.get(uri).timeout(requestTimeout);
      if (response.statusCode != 200) {
        return null;
      }

      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        return null;
      }
      final current = decoded['current'];
      if (current is! Map<String, dynamic>) {
        return null;
      }

      final tempRaw = current['temperature_2m'];
      final codeRaw = current['weather_code'];
      if (tempRaw is! num || codeRaw is! num) {
        return null;
      }

      final isDayRaw = current['is_day'];
      final isDay = isDayRaw is num
          ? isDayRaw.toInt() != 0
          : (isDayRaw is bool ? isDayRaw : true);

      final snapshot = WeatherSnapshot.fromWmoCode(
        weatherCode: codeRaw.toInt(),
        temperatureC: tempRaw.toDouble(),
        isDay: isDay,
      );
      _cache[key] = _CachedWeatherEntry(snapshot: snapshot, cachedAt: now);
      return snapshot;
    } catch (_) {
      return null;
    }
  }
}
