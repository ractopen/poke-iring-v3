import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../contracts/v3_collections.dart';

class OfflineQueuedSighting {
  const OfflineQueuedSighting({
    required this.id,
    required this.userId,
    required this.latitude,
    required this.longitude,
    required this.photoBase64,
    required this.stickerBase64,
    required this.breed,
    required this.coatPattern,
    required this.dominantColor,
    required this.rarity,
    required this.rarityMultiplier,
    required this.patternBonusPts,
    required this.quirk,
    required this.nickname,
    required this.notes,
    required this.saveToVault,
    required this.shareToStory,
    required this.createdAtIso,
    this.weatherCode,
    this.weatherCondition,
    this.weatherBadgeTitle,
    this.weatherTempC,
  });

  final String id;
  final String userId;
  final double latitude;
  final double longitude;
  final String photoBase64;
  final String stickerBase64;
  final String breed;
  final String coatPattern;
  final String dominantColor;
  final String rarity;
  final double rarityMultiplier;
  final int patternBonusPts;
  final String quirk;
  final String nickname;
  final String notes;
  final bool saveToVault;
  final bool shareToStory;
  final String createdAtIso;
  final int? weatherCode;
  final String? weatherCondition;
  final String? weatherBadgeTitle;
  final double? weatherTempC;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'userId': userId,
    'latitude': latitude,
    'longitude': longitude,
    'photoBase64': photoBase64,
    'stickerBase64': stickerBase64,
    'breed': breed,
    'coatPattern': coatPattern,
    'dominantColor': dominantColor,
    'rarity': rarity,
    'rarityMultiplier': rarityMultiplier,
    'patternBonusPts': patternBonusPts,
    'quirk': quirk,
    'nickname': nickname,
    'notes': notes,
    'saveToVault': saveToVault,
    'shareToStory': shareToStory,
    'createdAtIso': createdAtIso,
    if (weatherCode != null) 'weatherCode': weatherCode,
    if (weatherCondition != null) 'weatherCondition': weatherCondition,
    if (weatherBadgeTitle != null) 'weatherBadgeTitle': weatherBadgeTitle,
    if (weatherTempC != null) 'weatherTempC': weatherTempC,
  };

  factory OfflineQueuedSighting.fromJson(Map<String, dynamic> json) {
    final rawWeatherCondition = (json['weatherCondition'] as String?)?.trim();
    final rawWeatherBadgeTitle = (json['weatherBadgeTitle'] as String?)?.trim();
    return OfflineQueuedSighting(
      id: (json['id'] as String?) ?? '',
      userId: (json['userId'] as String?) ?? '',
      latitude: (json['latitude'] as num?)?.toDouble() ?? 0.0,
      longitude: (json['longitude'] as num?)?.toDouble() ?? 0.0,
      photoBase64: (json['photoBase64'] as String?) ?? '',
      stickerBase64: (json['stickerBase64'] as String?) ?? '',
      breed: (json['breed'] as String?) ?? 'Domestic Shorthair',
      coatPattern: (json['coatPattern'] as String?) ?? 'Tabby',
      dominantColor: (json['dominantColor'] as String?) ?? 'Orange',
      rarity: (json['rarity'] as String?) ?? 'common',
      rarityMultiplier: (json['rarityMultiplier'] as num?)?.toDouble() ?? 1.1,
      patternBonusPts: (json['patternBonusPts'] as num?)?.toInt() ?? 0,
      quirk: (json['quirk'] as String?) ?? '',
      nickname: (json['nickname'] as String?) ?? '',
      notes: (json['notes'] as String?) ?? '',
      saveToVault: json['saveToVault'] == true,
      shareToStory: json['shareToStory'] == true,
      createdAtIso: (json['createdAtIso'] as String?) ?? '',
      weatherCode: (json['weatherCode'] as num?)?.toInt(),
      weatherCondition:
          rawWeatherCondition != null && rawWeatherCondition.isNotEmpty
          ? rawWeatherCondition
          : null,
      weatherBadgeTitle:
          rawWeatherBadgeTitle != null && rawWeatherBadgeTitle.isNotEmpty
          ? rawWeatherBadgeTitle
          : null,
      weatherTempC: (json['weatherTempC'] as num?)?.toDouble(),
    );
  }
}

class OfflineUploadQueue extends ChangeNotifier {
  OfflineUploadQueue._();

  static final OfflineUploadQueue instance = OfflineUploadQueue._();

  final List<OfflineQueuedSighting> _items = <OfflineQueuedSighting>[];
  bool _loaded = false;

  List<OfflineQueuedSighting> get items => List.unmodifiable(_items);
  int get count => _items.length;
  bool get hasPending => _items.isNotEmpty;

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(V3PrefsKeys.offlineUploadQueue);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        _items
          ..clear()
          ..addAll(
            decoded.whereType<Map<String, dynamic>>().map(
              OfflineQueuedSighting.fromJson,
            ),
          );
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<bool> enqueue(OfflineQueuedSighting sighting) async {
    await load();
    if (kIsWeb && _items.length >= 3) {
      return false;
    }
    _items.removeWhere((item) => item.id == sighting.id);
    _items.add(sighting);
    notifyListeners();
    await _persist();
    return true;
  }

  Future<void> removeById(String id) async {
    await load();
    _items.removeWhere((item) => item.id == id);
    notifyListeners();
    await _persist();
  }

  Future<void> clear() async {
    _items.clear();
    notifyListeners();
    await _persist();
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final payload = jsonEncode(_items.map((e) => e.toJson()).toList());
      await prefs.setString(V3PrefsKeys.offlineUploadQueue, payload);
    } catch (_) {}
  }
}
