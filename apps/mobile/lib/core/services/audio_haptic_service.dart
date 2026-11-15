import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../constants/app_assets.dart';
import '../contracts/v3_collections.dart';

enum BgmTrack { calicoWalk, arcadeHype }

enum CalicoSfxType { clickPop, shutterMeow, boop, coin, questWin, error }

class AudioHapticService with WidgetsBindingObserver {
  AudioHapticService._();

  static final AudioHapticService instance = AudioHapticService._();

  bool _initialized = false;
  bool _disposed = false;
  bool _bgmEnabled = true;
  bool _sfxEnabled = true;
  bool _hapticsEnabled = true;
  double _bgmVolume = 0.35;
  double _sfxVolume = 0.75;
  BgmTrack _activeTrack = BgmTrack.calicoWalk;
  bool _isWebUnlocked = !kIsWeb;
  bool _bgmPlaying = false;
  final ValueNotifier<bool> _bgmEnabledNotifier = ValueNotifier<bool>(true);

  AudioPlayer? _bgmPlayer;
  final Map<CalicoSfxType, AudioPlayer> _sfxPool =
      <CalicoSfxType, AudioPlayer>{};

  bool get bgmEnabled => _bgmEnabled;
  bool get isBgmEnabled => _bgmEnabled;
  ValueListenable<bool> get bgmEnabledListenable => _bgmEnabledNotifier;
  bool get sfxEnabled => _sfxEnabled;
  bool get isSfxEnabled => _sfxEnabled;
  bool get hapticsEnabled => _hapticsEnabled;
  bool get isHapticsEnabled => _hapticsEnabled;
  double get bgmVolume => _bgmVolume;
  double get sfxVolume => _sfxVolume;
  BgmTrack get activeTrack => _activeTrack;
  bool get isWebUnlocked => _isWebUnlocked;
  bool get isInitialized => _initialized;

  static String bgmAssetPath(BgmTrack track) {
    switch (track) {
      case BgmTrack.calicoWalk:
        return AppAssets.bgmCalicoWalk;
      case BgmTrack.arcadeHype:
        return AppAssets.bgmArcadeHype;
    }
  }

  static String sfxAssetPath(CalicoSfxType type) {
    switch (type) {
      case CalicoSfxType.clickPop:
        return AppAssets.sfxClickPop;
      case CalicoSfxType.shutterMeow:
        return AppAssets.sfxShutterMeow;
      case CalicoSfxType.boop:
        return AppAssets.sfxBoop;
      case CalicoSfxType.coin:
        return AppAssets.sfxCoin;
      case CalicoSfxType.questWin:
        return AppAssets.sfxQuestWin;
      case CalicoSfxType.error:
        return AppAssets.sfxError;
    }
  }

  Future<void> init() async {
    if (_initialized) return;
    _disposed = false;
    _isWebUnlocked = !kIsWeb;

    try {
      WidgetsBinding.instance.addObserver(this);
    } catch (_) {}

    try {
      final prefs = await SharedPreferences.getInstance();
      _bgmEnabled = prefs.getBool(V3PrefsKeys.audioBgmEnabled) ?? true;
      _bgmEnabledNotifier.value = _bgmEnabled;
      _sfxEnabled = prefs.getBool(V3PrefsKeys.audioSfxEnabled) ?? true;
      _hapticsEnabled = prefs.getBool(V3PrefsKeys.audioHapticsEnabled) ?? true;
      _bgmVolume = (prefs.getDouble(V3PrefsKeys.audioBgmVolume) ?? 0.35).clamp(
        0.0,
        1.0,
      );
      _sfxVolume = (prefs.getDouble(V3PrefsKeys.audioSfxVolume) ?? 0.75).clamp(
        0.0,
        1.0,
      );
    } catch (_) {}

    try {
      _bgmPlayer = AudioPlayer();
      await _bgmPlayer?.setReleaseMode(ReleaseMode.loop);
      await _bgmPlayer?.setVolume(_bgmVolume);
    } catch (_) {
      _bgmPlayer = null;
    }

    for (final sfx in CalicoSfxType.values) {
      try {
        final player = AudioPlayer();
        await player.setReleaseMode(ReleaseMode.stop);
        await player.setVolume(_sfxVolume);
        _sfxPool[sfx] = player;
      } catch (_) {}
    }

    _initialized = true;

    if (_bgmEnabled && _isWebUnlocked) {
      await _startBgm();
    }
  }

  Future<void> unlockFromUserGesture() async {
    if (_isWebUnlocked) return;
    _isWebUnlocked = true;
    if (_bgmEnabled && !_bgmPlaying) {
      await _startBgm();
    }
  }

  Future<void> playClickPop() => playSfx(CalicoSfxType.clickPop);
  Future<void> playShutterMeow() => playSfx(CalicoSfxType.shutterMeow);
  Future<void> playBoop() => playSfx(CalicoSfxType.boop);
  Future<void> playCoin() => playSfx(CalicoSfxType.coin);
  Future<void> playQuestWin() => playSfx(CalicoSfxType.questWin);
  Future<void> playError() => playSfx(CalicoSfxType.error);

  Future<void> snapShutter() async {
    await unlockFromUserGesture();
    await triggerMediumHaptic();
    await playShutterMeow();
  }

  Future<void> boopPin() async {
    await unlockFromUserGesture();
    await triggerLightHaptic();
    await playBoop();
  }

  Future<void> claimQuest() async {
    await unlockFromUserGesture();
    await triggerLightHaptic();
    await playQuestWin();
  }

  Future<void> tierUp() async {
    await unlockFromUserGesture();
    await triggerMediumHaptic();
    await playQuestWin();
  }

  Future<void> playSfx(CalicoSfxType type) async {
    if (_disposed || !_sfxEnabled) return;
    if (kIsWeb && !_isWebUnlocked) {
      _isWebUnlocked = true;
    }
    final player = _sfxPool[type];
    if (player == null) return;
    try {
      await player.stop();
      await player.setVolume(_sfxVolume);
      await player.play(AssetSource(sfxAssetPath(type)));
    } catch (_) {}
  }

  Future<void> triggerLightHaptic() async {
    if (_disposed || !_hapticsEnabled || kIsWeb) return;
    try {
      await HapticFeedback.lightImpact();
    } catch (_) {}
  }

  Future<void> triggerMediumHaptic() async {
    if (_disposed || !_hapticsEnabled || kIsWeb) return;
    try {
      await HapticFeedback.mediumImpact();
    } catch (_) {}
  }

  Future<void> setBgmTrack(BgmTrack track) async {
    if (_activeTrack == track && _bgmPlaying) return;
    _activeTrack = track;
    if (_bgmEnabled && _isWebUnlocked) {
      await _startBgm(forceRestart: true);
    }
  }

  Future<void> toggleBgm() => setBgmEnabled(!_bgmEnabled);

  Future<void> setBgmEnabled(bool enabled) async {
    _bgmEnabled = enabled;
    _bgmEnabledNotifier.value = enabled;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(V3PrefsKeys.audioBgmEnabled, enabled);
    } catch (_) {}

    if (enabled && _isWebUnlocked) {
      await _startBgm();
    } else {
      await _pauseBgm();
    }
  }

  Future<void> setSfxEnabled(bool enabled) async {
    _sfxEnabled = enabled;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(V3PrefsKeys.audioSfxEnabled, enabled);
    } catch (_) {}
  }

  Future<void> setHapticsEnabled(bool enabled) async {
    _hapticsEnabled = enabled;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(V3PrefsKeys.audioHapticsEnabled, enabled);
    } catch (_) {}
  }

  Future<void> setBgmVolume(double volume) async {
    _bgmVolume = volume.clamp(0.0, 1.0);
    try {
      await _bgmPlayer?.setVolume(_bgmVolume);
    } catch (_) {}
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble(V3PrefsKeys.audioBgmVolume, _bgmVolume);
    } catch (_) {}
  }

  Future<void> setSfxVolume(double volume) async {
    _sfxVolume = volume.clamp(0.0, 1.0);
    for (final player in _sfxPool.values) {
      try {
        await player.setVolume(_sfxVolume);
      } catch (_) {}
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble(V3PrefsKeys.audioSfxVolume, _sfxVolume);
    } catch (_) {}
  }

  Future<void> _startBgm({bool forceRestart = false}) async {
    if (_disposed || !_bgmEnabled || !_isWebUnlocked) return;
    final player = _bgmPlayer;
    if (player == null) return;
    try {
      if (forceRestart) {
        await player.stop();
      }
      await player.setVolume(_bgmVolume);
      await player.play(AssetSource(bgmAssetPath(_activeTrack)));
      _bgmPlaying = true;
    } catch (_) {}
  }

  Future<void> _pauseBgm() async {
    try {
      await _bgmPlayer?.pause();
      _bgmPlaying = false;
    } catch (_) {}
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_disposed) return;
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      _pauseBgm();
    } else if (state == AppLifecycleState.resumed) {
      if (_bgmEnabled && _isWebUnlocked) {
        _startBgm();
      }
    }
  }

  Future<void> dispose() async {
    _disposed = true;
    _initialized = false;
    _bgmPlaying = false;
    try {
      WidgetsBinding.instance.removeObserver(this);
    } catch (_) {}
    try {
      await _bgmPlayer?.dispose();
    } catch (_) {}
    _bgmPlayer = null;
    for (final player in _sfxPool.values) {
      try {
        await player.dispose();
      } catch (_) {}
    }
    _sfxPool.clear();
  }
}
