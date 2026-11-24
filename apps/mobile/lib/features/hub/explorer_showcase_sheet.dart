import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import '../../core/contracts/v3_collections.dart';
import '../../core/services/remote_config_service.dart';
import '../../core/theme/calico_theme_controller.dart';
import '../../core/tutorial/tutorial_coordinator.dart';
import '../../core/widgets/calico_button.dart';
import '../../core/widgets/calico_card.dart';
import '../../core/widgets/calico_mascot_widget.dart';
import '../scanner/domain/entities/cat_sighting.dart';

class ExplorerShowcaseSheet extends StatelessWidget {
  const ExplorerShowcaseSheet({
    super.key,
    required this.uid,
    required this.userDoc,
    this.firestore,
  });

  final String uid;
  final Map<String, dynamic> userDoc;
  final FirebaseFirestore? firestore;

  static Future<void> show(
    BuildContext context, {
    required String uid,
    Map<String, dynamic>? userDoc,
    String? fallbackName,
    int? fallbackPoints,
    int? fallbackSnaps,
    FirebaseFirestore? firestore,
  }) async {
    if (!RemoteConfigService.instance.config.showcaseEnabled) {
      return;
    }

    var resolvedDoc = userDoc ?? <String, dynamic>{};
    if (resolvedDoc.isEmpty &&
        (firestore != null || Firebase.apps.isNotEmpty)) {
      try {
        final db = firestore ?? FirebaseFirestore.instance;
        final snap = await db
            .collection(V3Collections.users)
            .doc(uid)
            .get()
            .timeout(const Duration(seconds: 2));
        if (snap.exists && snap.data() != null) {
          resolvedDoc = snap.data()!;
        }
      } catch (_) {}
    }
    if (resolvedDoc['displayName'] == null && fallbackName != null) {
      resolvedDoc = {
        ...resolvedDoc,
        'displayName': fallbackName,
        'totalPawPoints': ?fallbackPoints,
        'totalSnaps': ?fallbackSnaps,
      };
    }

    if (!context.mounted) return;
    TutorialCoordinator.instance.beginModalOverlay();
    try {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: CalicoThemeRebuildScope.paletteOf(context).surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (_) => ExplorerShowcaseSheet(
          uid: uid,
          userDoc: resolvedDoc,
          firestore: firestore,
        ),
      );
    } finally {
      TutorialCoordinator.instance.endModalOverlay();
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = CalicoThemeRebuildScope.paletteOf(context);
    final db = firestore ?? FirebaseFirestore.instance;
    final name = (userDoc['displayName'] as String?) ?? 'Cat Explorer';
    final title = (userDoc['activeTitle'] as String?) ?? 'Neighborhood Spotter';
    final club = userDoc['felineClubActive'] == true;
    final totalPts = (userDoc['totalPawPoints'] as num?)?.toInt() ?? 0;
    final snaps = (userDoc['totalSnaps'] as num?)?.toInt() ?? 0;
    final boopsGiven = (userDoc['totalBoopsGiven'] as num?)?.toInt() ?? 0;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const CalicoMascotWidget(size: 64, isHappy: true),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: TextStyle(
                          color: palette.textPrimary,
                          fontSize: 19,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      Text(
                        club ? '$title • Feline Club' : title,
                        style: TextStyle(
                          color: palette.primary,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            FutureBuilder<QuerySnapshot<Map<String, dynamic>>>(
              future: db
                  .collection(V3Collections.sightings)
                  .where('userId', isEqualTo: uid)
                  .orderBy('createdAt', descending: true)
                  .limit(9)
                  .get(),
              builder: (context, snap) {
                final sightings = (snap.data?.docs ?? const []).map((d) {
                  final map = Map<String, dynamic>.from(d.data());
                  map['id'] = d.id;
                  if (map['createdAt'] is Timestamp) {
                    map['createdAt'] = (map['createdAt'] as Timestamp)
                        .toDate()
                        .toIso8601String();
                  }
                  return CatSighting.fromMap(map);
                }).toList();
                final sortedRare = [...sightings]
                  ..sort(
                    (a, b) => b.rarityMultiplier.compareTo(a.rarityMultiplier),
                  );
                final top3 = sortedRare.take(3).toList();

                final cards = <({String label, String value, String? image})>[
                  (label: 'Title', value: title, image: null),
                  (
                    label: 'Border',
                    value:
                        (userDoc['activeBorderId'] as String?)?.isNotEmpty ==
                            true
                        ? (userDoc['activeBorderId'] as String)
                        : 'Classic Calico',
                    image: null,
                  ),
                  (
                    label: 'Club Status',
                    value: club ? 'Feline Club' : 'Explorer',
                    image: null,
                  ),
                  (label: 'Paw Points', value: '$totalPts', image: null),
                  (label: 'Total Cats', value: '$snaps', image: null),
                  (label: 'Boops Given', value: '$boopsGiven', image: null),
                  for (var i = 0; i < 3; i++)
                    if (i < top3.length)
                      (
                        label: 'Top Cat #${i + 1}',
                        value: top3[i].breed,
                        image: top3[i].stickerUrl,
                      )
                    else
                      (
                        label: 'Top Cat #${i + 1}',
                        value: 'Undiscovered',
                        image: null,
                      ),
                ];

                return GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    childAspectRatio: 0.95,
                  ),
                  itemCount: cards.length,
                  itemBuilder: (context, idx) {
                    final cell = cards[idx];
                    return CalicoCard(
                      useAltSurface: true,
                      padding: const EdgeInsets.all(8),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (cell.image != null && cell.image!.isNotEmpty)
                            Expanded(
                              child: CachedNetworkImage(
                                imageUrl: cell.image!,
                                fit: BoxFit.contain,
                                errorWidget: (_, _, _) => Icon(
                                  Icons.pets_rounded,
                                  color: palette.primary,
                                ),
                              ),
                            )
                          else
                            Text(
                              cell.value,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: palette.primary,
                                fontWeight: FontWeight.w800,
                                fontSize: 12,
                              ),
                            ),
                          const SizedBox(height: 4),
                          Text(
                            cell.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: palette.textSecondary,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
            const SizedBox(height: 16),
            CalicoButton(
              label: 'Close Showcase',
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      ),
    );
  }
}
