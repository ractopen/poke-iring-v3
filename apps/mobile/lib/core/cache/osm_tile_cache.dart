import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

class OsmTileCacheService {
  OsmTileCacheService._();

  static const String osmUrlTemplate =
      'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
  static const String userAgentPackageName = 'com.ryme.pokeiring';

  static CacheManager? _nativeCacheManager;

  static CacheManager get nativeCacheManager {
    return _nativeCacheManager ??= CacheManager(
      Config(
        'pokeiring_osm_tiles_v3',
        stalePeriod: const Duration(days: 14),
        maxNrOfCacheObjects: 2500,
      ),
    );
  }

  static TileProvider createTileProvider({bool? isWebOverride}) {
    final isWeb = isWebOverride ?? kIsWeb;
    if (isWeb) {
      return NetworkTileProvider();
    }
    return _CachedOsmTileProvider(cacheManager: nativeCacheManager);
  }

  static List<String> buildTileUrlsForRadius({
    required LatLng center,
    double radiusKm = 1.5,
    int minZoom = 14,
    int maxZoom = 16,
  }) {
    final urls = <String>[];
    final latDelta = radiusKm / 111.32;
    final cosLat = math
        .cos(center.latitude * math.pi / 180.0)
        .abs()
        .clamp(0.1, 1.0);
    final lngDelta = radiusKm / (111.32 * cosLat);

    final minLat = (center.latitude - latDelta).clamp(-85.0, 85.0);
    final maxLat = (center.latitude + latDelta).clamp(-85.0, 85.0);
    final minLng = (center.longitude - lngDelta).clamp(-180.0, 180.0);
    final maxLng = (center.longitude + lngDelta).clamp(-180.0, 180.0);

    for (var z = minZoom; z <= maxZoom; z++) {
      final topLeft = _latLngToTile(maxLat, minLng, z);
      final bottomRight = _latLngToTile(minLat, maxLng, z);
      for (var x = topLeft.x; x <= bottomRight.x; x++) {
        for (var y = topLeft.y; y <= bottomRight.y; y++) {
          urls.add(
            osmUrlTemplate
                .replaceAll('{z}', '$z')
                .replaceAll('{x}', '$x')
                .replaceAll('{y}', '$y'),
          );
        }
      }
    }
    return urls;
  }

  static int estimateTileCount({
    required LatLng center,
    double radiusKm = 1.5,
    int minZoom = 14,
    int maxZoom = 16,
  }) {
    return buildTileUrlsForRadius(
      center: center,
      radiusKm: radiusKm,
      minZoom: minZoom,
      maxZoom: maxZoom,
    ).length;
  }

  static double estimateMegabytes(int tileCount) {
    const avgKbPerTile = 24.0;
    return (tileCount * avgKbPerTile) / 1024.0;
  }

  static Future<int> precacheRadius({
    required LatLng center,
    double radiusKm = 1.5,
    int minZoom = 14,
    int maxZoom = 16,
    void Function(int completed, int total)? onProgress,
    bool Function()? isCancelled,
  }) async {
    if (kIsWeb) {
      return 0;
    }
    final urls = buildTileUrlsForRadius(
      center: center,
      radiusKm: radiusKm,
      minZoom: minZoom,
      maxZoom: maxZoom,
    );
    final manager = nativeCacheManager;
    var downloaded = 0;
    for (var i = 0; i < urls.length; i++) {
      if (isCancelled != null && isCancelled()) {
        break;
      }
      try {
        await manager.downloadFile(
          urls[i],
          authHeaders: const {'User-Agent': userAgentPackageName},
        );
        downloaded++;
      } catch (_) {}
      onProgress?.call(i + 1, urls.length);
    }
    return downloaded;
  }

  static math.Point<int> _latLngToTile(double lat, double lng, int zoom) {
    final n = 1 << zoom;
    final x = ((lng + 180.0) / 360.0 * n).floor().clamp(0, n - 1);
    final latRad = lat * math.pi / 180.0;
    final y =
        ((1.0 - math.log(math.tan(latRad) + 1.0 / math.cos(latRad)) / math.pi) /
                2.0 *
                n)
            .floor()
            .clamp(0, n - 1);
    return math.Point<int>(x, y);
  }
}

class _CachedOsmTileProvider extends TileProvider {
  _CachedOsmTileProvider({required this.cacheManager});

  final CacheManager cacheManager;

  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) {
    final url = getTileUrl(coordinates, options);
    return CachedNetworkImageProvider(
      url,
      cacheManager: cacheManager,
      headers: const {'User-Agent': OsmTileCacheService.userAgentPackageName},
    );
  }
}
