import 'dart:convert';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:qr_flutter/qr_flutter.dart';

import 'nyan_meme_sky.dart';
import 'web_bridge_stub.dart'
    if (dart.library.js_interop) 'web_bridge_web.dart';

void main() {
  runApp(const PokeIringDownloadApp());
}

enum AndroidTargetTier {
  android12(id: 'android12', shortLabel: 'Android 12', apiLabel: 'API 31-32'),
  android13(id: 'android13', shortLabel: 'Android 13', apiLabel: 'API 33'),
  android14(id: 'android14', shortLabel: 'Android 14', apiLabel: 'API 34'),
  android15up(
    id: 'android15up',
    shortLabel: 'Android 15+',
    apiLabel: 'API 35+',
  );

  const AndroidTargetTier({
    required this.id,
    required this.shortLabel,
    required this.apiLabel,
  });

  final String id;
  final String shortLabel;
  final String apiLabel;

  String get apkFileName => 'pokeiring-$id-arm64-v8a.apk';
}

class DetectedAndroidAgent {
  const DetectedAndroidAgent({
    required this.isAndroid,
    required this.majorVersion,
    required this.recommendedTier,
  });

  final bool isAndroid;
  final int? majorVersion;
  final AndroidTargetTier recommendedTier;
}

class ReleaseAssetMeta {
  const ReleaseAssetMeta({
    required this.name,
    required this.downloadUrl,
    this.sizeBytes,
  });

  final String name;
  final String downloadUrl;
  final int? sizeBytes;
}

class ReleaseSnapshot {
  const ReleaseSnapshot({
    required this.tagName,
    required this.publishedAt,
    required this.assetsByName,
    required this.isLiveFromApi,
  });

  final String tagName;
  final String publishedAt;
  final Map<String, ReleaseAssetMeta> assetsByName;
  final bool isLiveFromApi;

  String resolveApkUrl(AndroidTargetTier tier) {
    final live = assetsByName[tier.apkFileName]?.downloadUrl;
    if (live != null && live.isNotEmpty) return live;
    return ReleaseRepository.staticApkUrl(tier);
  }

  String resolveUniversalApkUrl() {
    final live = assetsByName[ReleaseRepository.universalApkName]?.downloadUrl;
    if (live != null && live.isNotEmpty) return live;
    return ReleaseRepository.staticUniversalApkUrl;
  }

  int? resolveApkSize(AndroidTargetTier tier) {
    return assetsByName[tier.apkFileName]?.sizeBytes;
  }
}

class ReleaseRepository {
  ReleaseRepository._();

  static const String repoSlug = 'ractopen/poke-iring-v3';
  static const String releaseTag = 'dev-latest';
  static const String releaseApiUrl =
      'https://api.github.com/repos/$repoSlug/releases/tags/$releaseTag';
  static const String releasePageUrl =
      'https://github.com/$repoSlug/releases/tag/$releaseTag';
  static const String universalApkName = 'pokeiring-dev.apk';

  static String staticApkUrl(AndroidTargetTier tier) {
    return 'https://github.com/$repoSlug/releases/download/$releaseTag/${tier.apkFileName}';
  }

  static String get staticUniversalApkUrl =>
      'https://github.com/$repoSlug/releases/download/$releaseTag/$universalApkName';

  static ReleaseSnapshot fallbackSnapshot() {
    final map = <String, ReleaseAssetMeta>{
      for (final tier in AndroidTargetTier.values)
        tier.apkFileName: ReleaseAssetMeta(
          name: tier.apkFileName,
          downloadUrl: staticApkUrl(tier),
        ),
      universalApkName: ReleaseAssetMeta(
        name: universalApkName,
        downloadUrl: staticUniversalApkUrl,
      ),
    };
    return ReleaseSnapshot(
      tagName: releaseTag,
      publishedAt: '',
      assetsByName: map,
      isLiveFromApi: false,
    );
  }

  static DetectedAndroidAgent parseUserAgent(String userAgent) {
    if (userAgent.trim().isEmpty) {
      return const DetectedAndroidAgent(
        isAndroid: false,
        majorVersion: null,
        recommendedTier: AndroidTargetTier.android14,
      );
    }
    final match = RegExp(
      r'Android\s+(\d+)(?:\.\d+)?',
      caseSensitive: false,
    ).firstMatch(userAgent);
    if (match == null) {
      return const DetectedAndroidAgent(
        isAndroid: false,
        majorVersion: null,
        recommendedTier: AndroidTargetTier.android14,
      );
    }

    final major = int.tryParse(match.group(1) ?? '');
    if (major == null) {
      return const DetectedAndroidAgent(
        isAndroid: true,
        majorVersion: null,
        recommendedTier: AndroidTargetTier.android14,
      );
    }

    final AndroidTargetTier tier;
    if (major >= 15) {
      tier = AndroidTargetTier.android15up;
    } else if (major == 14) {
      tier = AndroidTargetTier.android14;
    } else if (major == 13) {
      tier = AndroidTargetTier.android13;
    } else {
      tier = AndroidTargetTier.android12;
    }

    return DetectedAndroidAgent(
      isAndroid: true,
      majorVersion: major,
      recommendedTier: tier,
    );
  }

  static Future<ReleaseSnapshot> fetchLatestRelease({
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
          .timeout(const Duration(seconds: 8));
      if (response.statusCode != 200) {
        return fallbackSnapshot();
      }
      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        return fallbackSnapshot();
      }
      final assetsRaw = decoded['assets'];
      if (assetsRaw is! List) {
        return fallbackSnapshot();
      }
      final assetsByName = <String, ReleaseAssetMeta>{};
      for (final item in assetsRaw) {
        if (item is Map<String, dynamic>) {
          final name = item['name'] as String?;
          final url = item['browser_download_url'] as String?;
          final size = item['size'] as int?;
          if (name == null || url == null) continue;
          final isArm64 = name.endsWith('-arm64-v8a.apk');
          final isUniversal = name == universalApkName;
          if (!isArm64 && !isUniversal) continue;
          assetsByName[name] = ReleaseAssetMeta(
            name: name,
            downloadUrl: url,
            sizeBytes: size,
          );
        }
      }
      if (assetsByName.isEmpty) {
        return fallbackSnapshot();
      }
      final tagName = (decoded['tag_name'] as String?)?.trim();
      final publishedAt = (decoded['published_at'] as String?)?.trim() ?? '';
      return ReleaseSnapshot(
        tagName: (tagName != null && tagName.isNotEmpty) ? tagName : releaseTag,
        publishedAt: publishedAt,
        assetsByName: assetsByName,
        isLiveFromApi: true,
      );
    } catch (_) {
      return fallbackSnapshot();
    } finally {
      if (ownsClient) {
        httpClient.close();
      }
    }
  }
}

typedef DownloadTrigger = void Function(String url, {String? fileName});

class PokeIringDownloadApp extends StatelessWidget {
  const PokeIringDownloadApp({
    super.key,
    this.httpClient,
    this.userAgentOverride,
    this.onDownloadTriggered,
  });

  final http.Client? httpClient;
  final String? userAgentOverride;
  final DownloadTrigger? onDownloadTriggered;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Poke: Iring v3 - Gotta Spot \'Em All',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF171210),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFFFF8F3D),
          secondary: Color(0xFFFFB347),
          surface: Color(0xFF211712),
          onPrimary: Color(0xFF171210),
          onSurface: Color(0xFFFAF2EA),
        ),
        useMaterial3: true,
      ),
      home: DownloadPortalPage(
        httpClient: httpClient,
        userAgentOverride: userAgentOverride,
        onDownloadTriggered: onDownloadTriggered,
      ),
    );
  }
}

class DownloadPortalPage extends StatefulWidget {
  const DownloadPortalPage({
    super.key,
    this.httpClient,
    this.userAgentOverride,
    this.onDownloadTriggered,
  });

  final http.Client? httpClient;
  final String? userAgentOverride;
  final DownloadTrigger? onDownloadTriggered;

  @override
  State<DownloadPortalPage> createState() => _DownloadPortalPageState();
}

class _DownloadPortalPageState extends State<DownloadPortalPage> {
  late final DetectedAndroidAgent _detectedAgent;
  late AndroidTargetTier _selectedTier;
  ReleaseSnapshot _release = ReleaseRepository.fallbackSnapshot();
  bool _isCheckingRelease = true;

  @override
  void initState() {
    super.initState();
    final ua = widget.userAgentOverride ?? readBrowserUserAgent();
    _detectedAgent = ReleaseRepository.parseUserAgent(ua);
    _selectedTier = _detectedAgent.recommendedTier;
    _loadRelease();
  }

  Future<void> _loadRelease() async {
    final snapshot = await ReleaseRepository.fetchLatestRelease(
      client: widget.httpClient,
    );
    if (!mounted) return;
    setState(() {
      _release = snapshot;
      _isCheckingRelease = false;
    });
  }

  void _startDownload(String url, String fileName) {
    final trigger = widget.onDownloadTriggered ?? triggerBrowserDownload;
    trigger(url, fileName: fileName);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: const Color(0xFF2B1B12),
        behavior: SnackBarBehavior.floating,
        content: Text(
          'Starting download: $fileName',
          style: const TextStyle(color: Color(0xFFFAF2EA)),
        ),
      ),
    );
  }

  Future<void> _copyDirectLink(String url) async {
    await Clipboard.setData(ClipboardData(text: url));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        backgroundColor: Color(0xFF2B1B12),
        behavior: SnackBarBehavior.floating,
        content: Text(
          'Copied ARM64 APK link to clipboard',
          style: TextStyle(color: Color(0xFFFAF2EA)),
        ),
      ),
    );
  }

  String _formatSize(int? bytes) {
    if (bytes == null || bytes <= 0) return 'ARM64 APK';
    final mb = bytes / (1024 * 1024);
    return '${mb.toStringAsFixed(1)} MB';
  }

  String _formatDateLabel(String iso) {
    if (iso.isEmpty) return '';
    final parsed = DateTime.tryParse(iso);
    if (parsed == null) return '';
    final local = parsed.toLocal();
    final month = local.month.toString().padLeft(2, '0');
    final day = local.day.toString().padLeft(2, '0');
    return '${local.year}-$month-$day';
  }

  @override
  Widget build(BuildContext context) {
    final activeUrl = _release.resolveApkUrl(_selectedTier);
    final activeSize = _formatSize(_release.resolveApkSize(_selectedTier));
    final universalUrl = _release.resolveUniversalApkUrl();
    final publishedDate = _formatDateLabel(_release.publishedAt);

    return Scaffold(
      backgroundColor: const Color(0xFF171210),
      body: Stack(
        fit: StackFit.expand,
        children: [
          const Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(painter: _EspressoLayeredBackdropPainter()),
            ),
          ),
          NyanMemeSky(
            child: SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 28,
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 540),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          'Poke: Iring',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Color(0xFFFAF2EA),
                            fontSize: 42,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -0.6,
                            height: 1.05,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Gotta Spot \'Em All',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Color(0xFFBBA89B),
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.2,
                          ),
                        ),
                        const SizedBox(height: 8),
                        const _StatusChip(
                          icon: Icons.auto_awesome_rounded,
                          label: 'v3.0.0 Calico Edition',
                          accent: Color(0xFFFF8F3D),
                        ),
                        const SizedBox(height: 16),

                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(22),
                          decoration: BoxDecoration(
                            color: const Color(0xFF211712)
                                .withValues(alpha: 0.88),
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(
                              color: const Color(0xFFFF8F3D)
                                  .withValues(alpha: 0.28),
                              width: 1.2,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.45),
                                blurRadius: 28,
                                offset: const Offset(0, 14),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Wrap(
                                alignment: WrapAlignment.spaceBetween,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  const _StatusChip(
                                    icon: Icons.memory_rounded,
                                    label: 'ARM64 (arm64-v8a) Only',
                                    accent: Color(0xFFFFB347),
                                  ),
                                  _StatusChip(
                                    icon: _release.isLiveFromApi
                                        ? Icons.verified_rounded
                                        : Icons.cloud_download_rounded,
                                    label: _isCheckingRelease
                                        ? 'Checking release...'
                                        : (_release.isLiveFromApi
                                              ? 'Release: ${_release.tagName}${publishedDate.isNotEmpty ? ' ($publishedDate)' : ''}'
                                              : 'Direct Mirror: ${_release.tagName}'),
                                    accent: _release.isLiveFromApi
                                        ? const Color(0xFF86EFAC)
                                        : const Color(0xFFFFD599),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),

                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF171210)
                                      .withValues(alpha: 0.65),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: const Color(0xFFFAF2EA)
                                        .withValues(alpha: 0.10),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      _detectedAgent.isAndroid
                                          ? Icons.android_rounded
                                          : Icons.phonelink_setup_rounded,
                                      size: 20,
                                      color: const Color(0xFFFF8F3D),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        _detectedAgent.isAndroid
                                            ? 'Auto-detected Android ${_detectedAgent.majorVersion ?? ''} browser -> ${_selectedTier.shortLabel} selected'
                                            : 'Select your Android version or scan the QR code from your phone',
                                        style: const TextStyle(
                                          color: Color(0xFFE7D8CE),
                                          fontSize: 13,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 18),

                              const Text(
                                'Android Target (ARM64)',
                                style: TextStyle(
                                  color: Color(0xFFBBA89B),
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.4,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: AndroidTargetTier.values.map((tier) {
                                  final selected = tier == _selectedTier;
                                  return ChoiceChip(
                                    selected: selected,
                                    onSelected: (_) {
                                      setState(() {
                                        _selectedTier = tier;
                                      });
                                    },
                                    showCheckmark: false,
                                    label: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          tier.shortLabel,
                                          style: TextStyle(
                                            color: selected
                                                ? const Color(0xFF171210)
                                                : const Color(0xFFFAF2EA),
                                            fontWeight: FontWeight.w800,
                                            fontSize: 13,
                                          ),
                                        ),
                                        Text(
                                          tier.apiLabel,
                                          style: TextStyle(
                                            color: selected
                                                ? const Color(0xFF2B1B12)
                                                : const Color(0xFFBBA89B),
                                            fontWeight: FontWeight.w600,
                                            fontSize: 10.5,
                                          ),
                                        ),
                                      ],
                                    ),
                                    backgroundColor: const Color(0xFF2B1B12),
                                    selectedColor: const Color(0xFFFF8F3D),
                                    side: BorderSide(
                                      color: selected
                                          ? const Color(0xFFFFB347)
                                          : const Color(0xFFFAF2EA)
                                                .withValues(alpha: 0.14),
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 8,
                                    ),
                                  );
                                }).toList(),
                              ),
                              const SizedBox(height: 20),

                              FilledButton.icon(
                                key: const Key('primary-download-button'),
                                onPressed: () => _startDownload(
                                  activeUrl,
                                  _selectedTier.apkFileName,
                                ),
                                icon: const Icon(
                                  Icons.download_rounded,
                                  size: 22,
                                ),
                                label: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 14,
                                  ),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        'Download ${_selectedTier.shortLabel} APK',
                                        style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w900,
                                          letterSpacing: 0.1,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${_selectedTier.apkFileName} ($activeSize)',
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                style: FilledButton.styleFrom(
                                  backgroundColor: const Color(0xFFFF8F3D),
                                  foregroundColor: const Color(0xFF171210),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),

                              Wrap(
                                alignment: WrapAlignment.spaceBetween,
                                spacing: 8,
                                runSpacing: 6,
                                children: [
                                  TextButton.icon(
                                    key: const Key('universal-download-button'),
                                    onPressed: () => _startDownload(
                                      universalUrl,
                                      ReleaseRepository.universalApkName,
                                    ),
                                    icon: const Icon(
                                      Icons.file_download_outlined,
                                      size: 18,
                                    ),
                                    label: const Text(
                                      'Universal ARM64 (${ReleaseRepository.universalApkName})',
                                    ),
                                    style: TextButton.styleFrom(
                                      foregroundColor: const Color(0xFFFFD599),
                                    ),
                                  ),
                                  TextButton.icon(
                                    key: const Key('copy-link-button'),
                                    onPressed: () => _copyDirectLink(activeUrl),
                                    icon: const Icon(
                                      Icons.copy_rounded,
                                      size: 17,
                                    ),
                                    label: const Text('Copy APK Link'),
                                    style: TextButton.styleFrom(
                                      foregroundColor: const Color(0xFFBBA89B),
                                    ),
                                  ),
                                ],
                              ),

                              const SizedBox(height: 18),
                              Divider(
                                height: 1,
                                color: const Color(0xFFFAF2EA)
                                    .withValues(alpha: 0.12),
                              ),
                              const SizedBox(height: 18),

                              Row(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    child: Semantics(
                                      container: true,
                                      excludeSemantics: true,
                                      label: 'QR code for $activeUrl',
                                      child: QrImageView(
                                        key: const Key('apk-qr-code'),
                                        data: activeUrl,
                                        version: QrVersions.auto,
                                        size: 112,
                                        backgroundColor: Colors.white,
                                        eyeStyle: const QrEyeStyle(
                                          eyeShape: QrEyeShape.square,
                                          color: Color(0xFF171210),
                                        ),
                                        dataModuleStyle:
                                            const QrDataModuleStyle(
                                              dataModuleShape:
                                                  QrDataModuleShape.square,
                                              color: Color(0xFF171210),
                                            ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const Text(
                                          'Scan on Android',
                                          style: TextStyle(
                                            color: Color(0xFFFAF2EA),
                                            fontSize: 15,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          'Point your phone camera at this QR code to download ${_selectedTier.apkFileName} directly from GitHub Releases.',
                                          style: const TextStyle(
                                            color: Color(0xFFBBA89B),
                                            fontSize: 12.5,
                                            height: 1.35,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({
    required this.icon,
    required this.label,
    required this.accent,
  });

  final IconData icon;
  final String label;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: accent.withValues(alpha: 0.38)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: accent),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: accent,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _EspressoLayeredBackdropPainter extends CustomPainter {
  const _EspressoLayeredBackdropPainter();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final rect = Offset.zero & size;

    final basePaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[
          Color(0xFF171210),
          Color(0xFF2B1B12),
          Color(0xFF1C1410),
        ],
        stops: <double>[0.0, 0.52, 1.0],
      ).createShader(rect);
    canvas.drawRect(rect, basePaint);

    canvas.save();
    canvas.translate(size.width * 0.42, size.height * 0.30);
    canvas.rotate(-math.pi / 4.2);
    final beamRect = Rect.fromCenter(
      center: Offset.zero,
      width: size.width * 0.65,
      height: size.longestSide * 1.8,
    );
    final beamPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: <Color>[
          const Color(0xFF6B3E1E).withValues(alpha: 0.0),
          const Color(0xFF6B3E1E).withValues(alpha: 0.34),
          const Color(0xFF6B3E1E).withValues(alpha: 0.0),
        ],
      ).createShader(beamRect);
    canvas.drawRect(beamRect, beamPaint);
    canvas.restore();

    _drawBokehCircle(
      canvas,
      Offset(size.width * 0.88, size.height * 0.06),
      size.shortestSide * 0.28,
      const Color(0xFFFF8F3D).withValues(alpha: 0.11),
    );
    _drawBokehCircle(
      canvas,
      Offset(size.width * 0.12, size.height * 0.84),
      size.shortestSide * 0.24,
      const Color(0xFFFF8F3D).withValues(alpha: 0.06),
    );
    _drawBokehCircle(
      canvas,
      Offset(size.width * 0.72, size.height * 0.74),
      size.shortestSide * 0.16,
      const Color(0xFFFFB347).withValues(alpha: 0.05),
    );
  }

  void _drawBokehCircle(
    Canvas canvas,
    Offset center,
    double radius,
    Color color,
  ) {
    final rect = Rect.fromCircle(center: center, radius: radius);
    final paint = Paint()
      ..shader = RadialGradient(
        colors: <Color>[color, color.withValues(alpha: 0.0)],
      ).createShader(rect);
    canvas.drawCircle(center, radius, paint);
  }

  @override
  bool shouldRepaint(covariant _EspressoLayeredBackdropPainter oldDelegate) =>
      false;
}
