import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../features/dex/data/datasources/firebase_dex_datasource.dart';
import '../../features/dex/domain/entities/feline_dex_species.dart';
import '../../features/events/data/repositories/event_repository_impl.dart';
import '../../features/events/domain/entities/feline_event.dart';
import '../../features/leaderboard/data/datasources/firebase_leaderboard_datasource.dart';
import '../../features/leaderboard/domain/entities/leaderboard_entry.dart';
import '../../features/quests/data/datasources/firebase_quest_datasource.dart';
import '../../features/quests/domain/entities/quest_template.dart';
import '../../features/scanner/data/datasources/firebase_sightings_datasource.dart';

class RecacheReport {
  final int syncedCollectionsCount;
  final bool hasNetworkErrors;
  final String statusSummary;
  final DateTime timestamp;

  const RecacheReport({
    required this.syncedCollectionsCount,
    required this.hasNetworkErrors,
    required this.statusSummary,
    required this.timestamp,
  });
}

class AppCacheCoordinator {
  static final AppCacheCoordinator instance = AppCacheCoordinator._internal();

  AppCacheCoordinator._internal();

  Future<RecacheReport> forceRecacheAll({String? userId}) async {
    int syncedCount = 0;
    bool hasError = false;

    try {
      await FirebaseDexDataSource.instance.forceRefreshSpecies();
      syncedCount++;
    } catch (e) {
      hasError = true;
      debugPrint('Recache dex species error: $e');
    }

    try {
      await EventRepositoryImpl.instance.forceRefreshActiveEvents();
      syncedCount++;
    } catch (e) {
      hasError = true;
      debugPrint('Recache active events error: $e');
    }

    try {
      await FirebaseQuestDataSource.instance.forceRefreshQuestPool();
      syncedCount++;
    } catch (e) {
      hasError = true;
      debugPrint('Recache quest pool error: $e');
    }

    try {
      await FirebaseLeaderboardDataSource.instance.forceRefreshEntries(
        currentUserId: userId,
      );
      syncedCount++;
    } catch (e) {
      hasError = true;
      debugPrint('Recache leaderboard error: $e');
    }

    try {
      await FirebaseSightingsDataSource.instance.syncPendingSightings();
    } catch (e) {
      debugPrint('Pending sightings sync skipped: $e');
    }

    return RecacheReport(
      syncedCollectionsCount: syncedCount,
      hasNetworkErrors: hasError,
      statusSummary: hasError
          ? 'Synchronized $syncedCount collections with fallback data retained.'
          : 'Successfully synchronized all $syncedCount catalog collections.',
      timestamp: DateTime.now(),
    );
  }

  Future<void> refreshHomeFeed({String? userId}) async {
    await Future.wait([
      EventRepositoryImpl.instance.forceRefreshActiveEvents().catchError(
        (_) => const <FelineEvent>[],
      ),
      FirebaseLeaderboardDataSource.instance
          .forceRefreshEntries(currentUserId: userId)
          .catchError((_) => const <LeaderboardEntry>[]),
      FirebaseQuestDataSource.instance.forceRefreshQuestPool().catchError(
        (_) => const <QuestTemplate>[],
      ),
      FirebaseSightingsDataSource.instance.syncPendingSightings().catchError(
        (_) => 0,
      ),
    ]);
  }

  Future<void> refreshDex() async {
    await FirebaseDexDataSource.instance.forceRefreshSpecies().catchError(
      (_) => const <FelineDexSpecies>[],
    );
  }

  Future<void> refreshLeaderboard({String? userId}) async {
    await FirebaseLeaderboardDataSource.instance
        .forceRefreshEntries(currentUserId: userId)
        .catchError((_) => const <LeaderboardEntry>[]);
  }
}
