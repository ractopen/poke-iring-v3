import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../../../../core/cache/osm_tile_cache.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/contracts/v3_collections.dart';
import '../../../../core/network/network_info.dart';
import '../../../../core/network/network_info_impl.dart';
import '../../../../core/services/location_service.dart';
import '../../../../core/services/location_service_impl.dart';
import '../../../../core/services/remote_config_service.dart';
import '../../../../core/widgets/app_version_badge.dart';
import '../../../../core/widgets/lockout_views.dart';
import '../../../auth/bootstrap_gate_evaluator.dart';
import '../../../auth/presentation/widgets/calico_login_mascot.dart';

class BootstrapResult {
  final bool isOnline;
  final LocationAccessStatus locationStatus;
  final int cachedTiles;

  const BootstrapResult({
    required this.isOnline,
    required this.locationStatus,
    this.cachedTiles = 0,
  });
}

class AppBootstrapPage extends StatefulWidget {
  final Widget Function(BuildContext context, BootstrapResult result) onReady;
  final String? userId;
  final NetworkInfo? networkInfo;
  final LocationService? locationService;
  final Future<int> Function(LatLng center)? precacheAreaOverride;
  final Future<LatLng?> Function(String userId)? spawnCenterResolver;

  const AppBootstrapPage({
    super.key,
    required this.onReady,
    this.userId,
    this.networkInfo,
    this.locationService,
    this.precacheAreaOverride,
    this.spawnCenterResolver,
  });

  @override
  State<AppBootstrapPage> createState() => _AppBootstrapPageState();
}

class _AppBootstrapPageState extends State<AppBootstrapPage>
    with SingleTickerProviderStateMixin {
  late final NetworkInfo _networkInfo;
  late final bool _ownsNetworkInfo;
  late final LocationService _locationService;
  late final AnimationController _breathingController;
  late final Animation<double> _breathingScale;
  late final Animation<double> _subtleBob;

  String _statusText = 'Initializing services...';
  double _progress = 0.15;
  BootstrapResult? _result;

  String? _errorMessage;
  bool _isMaintenance = false;
  String _maintenanceMessage = '';
  bool _isUpdateRequired = false;
  String _minRequiredVersion = '';

  @override
  void initState() {
    super.initState();
    _ownsNetworkInfo = widget.networkInfo == null;
    _networkInfo = widget.networkInfo ?? NetworkInfoImpl();
    _locationService = widget.locationService ?? LocationServiceImpl();

    _breathingController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat(reverse: true);

    _breathingScale = Tween<double>(begin: 0.975, end: 1.025).animate(
      CurvedAnimation(
        parent: _breathingController,
        curve: Curves.easeInOutSine,
      ),
    );

    _subtleBob = Tween<double>(begin: 2.0, end: -3.0).animate(
      CurvedAnimation(
        parent: _breathingController,
        curve: Curves.easeInOutSine,
      ),
    );

    _runBootstrap();
  }

  @override
  void dispose() {
    _breathingController.dispose();
    if (_ownsNetworkInfo) {
      _networkInfo.dispose();
    }
    super.dispose();
  }

  Future<LatLng?> _resolveUserSpawnCenter(String uid) async {
    if (widget.spawnCenterResolver != null) {
      return widget.spawnCenterResolver!(uid);
    }
    if (Firebase.apps.isEmpty || uid.trim().isEmpty) return null;
    try {
      final snap = await FirebaseFirestore.instance
          .collection(V3Collections.users)
          .doc(uid)
          .get()
          .timeout(const Duration(milliseconds: 1200));
      final data = snap.data();
      if (data == null) return null;
      final lat = (data['territoryLat'] as num?)?.toDouble();
      final lng = (data['territoryLng'] as num?)?.toDouble();
      if (lat != null && lng != null) {
        return LatLng(lat, lng);
      }
    } catch (_) {}
    return null;
  }

  Future<void> _runBootstrap() async {
    if (!mounted) return;
    setState(() {
      _errorMessage = null;
      _isMaintenance = false;
      _isUpdateRequired = false;
      _statusText = 'Checking connectivity...';
      _progress = 0.20;
    });

    bool isOnline = false;
    LocationAccessStatus locationStatus = LocationAccessStatus.serviceDisabled;
    var cachedTiles = 0;

    try {
      isOnline = await _networkInfo.isConnected;
      if (!isOnline) {
        if (!mounted) return;
        setState(() {
          _errorMessage = 'Server or network error. Poke: Iring is an online game and requires an active internet connection to load live territories and cat sightings.';
        });
        return;
      }

      setState(() {
        _statusText = 'Syncing remote app configuration...';
        _progress = 0.45;
      });

      final config = await RemoteConfigService.instance.fetchConfig(
        timeout: const Duration(seconds: 10),
      );

      if (config.maintenanceMode) {
        if (!mounted) return;
        setState(() {
          _isMaintenance = true;
          _maintenanceMessage = config.maintenanceMessage;
        });
        return;
      }

      if (!RemoteConfigService.isVersionSupported(
        AppVersion.semanticVersion,
        config.minAppVersion,
      )) {
        if (!mounted) return;
        setState(() {
          _isUpdateRequired = true;
          _minRequiredVersion = config.minAppVersion;
        });
        return;
      }

      setState(() {
        _statusText = 'Verifying GPS permissions...';
        _progress = 0.70;
      });
      locationStatus = await _locationService.checkStatus();

      setState(() {
        _statusText = 'Pre-caching exploration map...';
        _progress = 0.90;
      });

      if (!kIsWeb) {
        LatLng spawnCenter = const LatLng(10.3140, 123.9720);
        try {
          if (locationStatus == LocationAccessStatus.granted) {
            final userLoc = await _locationService.getCurrentLocation();
            if (userLoc != null) {
              spawnCenter = LatLng(userLoc.latitude, userLoc.longitude);
            }
          } else {
            final uid = widget.userId ?? '';
            final resolved = await _resolveUserSpawnCenter(uid);
            if (resolved != null) {
              spawnCenter = resolved;
            }
          }
        } catch (_) {}

        final precacheFn = widget.precacheAreaOverride;
        if (precacheFn != null) {
          cachedTiles = await precacheFn(spawnCenter)
              .timeout(const Duration(milliseconds: 3500), onTimeout: () => 0);
        } else {
          cachedTiles = await OsmTileCacheService.precacheRadius(
            center: spawnCenter,
            radiusKm: 1.5,
            minZoom: 15,
            maxZoom: 16,
          ).timeout(const Duration(milliseconds: 3500), onTimeout: () => 0);
        }
      }
    } on RemoteConfigException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.message;
      });
      return;
    } catch (e) {
      // False-offline fix: never mark offline unless the error is genuinely
      // connectivity-related or _networkInfo reports disconnected.
      if (BootstrapGateEvaluator.isGenuineOfflineError(e)) {
        if (!mounted) return;
        setState(() {
          _errorMessage = 'Server or network error. Please verify your connection and try again.';
        });
        return;
      }
      isOnline = true;
    }

    if (!mounted) return;

    setState(() {
      _statusText = 'Ready';
      _progress = 1.0;
      _result = BootstrapResult(
        isOnline: isOnline,
        locationStatus: locationStatus,
        cachedTiles: cachedTiles,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_errorMessage != null) {
      return NetworkErrorView(message: _errorMessage, onRetry: _runBootstrap);
    }

    if (_isMaintenance) {
      return MaintenanceLockoutView(
        message: _maintenanceMessage,
        onRefresh: _runBootstrap,
      );
    }

    if (_isUpdateRequired) {
      return VersionUpdateRequiredView(requiredVersion: _minRequiredVersion);
    }

    if (_result != null) {
      return widget.onReady(context, _result!);
    }

    return Scaffold(
      backgroundColor: AppColors.dynamicBackground,
      body: CalicoAmbientBackdrop(
        child: SafeArea(
          child: Stack(
            children: [
              Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 40),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Stack(
                        alignment: Alignment.center,
                        children: [
                          Container(
                            width: 180,
                            height: 180,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: RadialGradient(
                                colors: [
                                  AppColors.dynamicPrimary.withAlpha(26),
                                  AppColors.dynamicPrimary.withAlpha(0),
                                ],
                              ),
                            ),
                          ),
                          AnimatedBuilder(
                            animation: _breathingController,
                            builder: (context, child) {
                              return Transform.translate(
                                offset: Offset(0, _subtleBob.value),
                                child: Transform.scale(
                                  scale: _breathingScale.value,
                                  child: child,
                                ),
                              );
                            },
                            child: const SizedBox(
                              width: 140,
                              height: 110,
                              child: CalicoLoginMascot(),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      Text(
                        _statusText,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.dynamicTextSecondary,
                          letterSpacing: -0.2,
                        ),
                      ),
                      const SizedBox(height: 16),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(9999),
                        child: SizedBox(
                          width: 170,
                          height: 6,
                          child: TweenAnimationBuilder<double>(
                            tween: Tween<double>(begin: 0.0, end: _progress),
                            duration: const Duration(milliseconds: 300),
                            curve: Curves.easeOutCubic,
                            builder: (context, progressVal, _) {
                              return LinearProgressIndicator(
                                value: progressVal,
                                backgroundColor: AppColors.dynamicProgressTrack,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  AppColors.dynamicPrimary,
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const Positioned(left: 16, bottom: 12, child: AppVersionBadge()),
            ],
          ),
        ),
      ),
    );
  }
}
