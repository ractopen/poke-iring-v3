import "server-only";
import { existsSync, readFileSync } from "node:fs";
import { resolve } from "node:path";
import { Timestamp } from "firebase-admin/firestore";
import {
  buildBaselineActiveSeason,
  buildBaselineAppConfig,
  buildCalicoStarterEvents,
  createSeedSightingDefaults,
  createSeedStoryDefaults,
  DEFAULT_CATALOGS,
  isTestOrSeedDoc,
  V3_COLLECTIONS,
  type CatalogBundle,
} from "@/lib/contracts/v3_collections";
import {
  getAdminDb,
  getFirebaseAdminDiagnostics,
  isFirebaseAdminConfigured,
} from "@/lib/firebase/admin";
import type { AdminUser } from "@/lib/security/auth-guard";
import type {
  GameEventInput,
  GlobalAppConfig,
} from "@/lib/security/validators";

export interface DashboardDailyBar {
  day: string;
  dateKey: string;
  sightings: number;
  height: string;
}

export interface DashboardActivityItem {
  id: string;
  actor: string;
  badge: string;
  action: string;
  timestampIso: string;
  relativeTime: string;
}

export interface DashboardTelemetry {
  isConfigured: boolean;
  totalSightings: number;
  sightingsLast7Days: number;
  totalExplorers: number;
  totalMockRecords: number;
  totalTerritories: number;
  totalBarangays: number;
  weeklyActivity: DashboardDailyBar[];
  recentActivity: DashboardActivityItem[];
}

export interface OverviewSnapshot {
  dryRun: boolean;
  adminConfigured: boolean;
  diagnostics: ReturnType<typeof getFirebaseAdminDiagnostics>;
  counts: {
    users: number;
    sightings: number;
    liveSightings: number;
    stories: number;
    events: number;
    activeEvents: number;
    openFlags: number;
    territories: number;
    barangays: number;
    quests: number;
    dexSpecies: number;
  };
  config: GlobalAppConfig;
  activeSeason: ReturnType<typeof buildBaselineActiveSeason> | null;
  recentLogs: Array<Record<string, unknown>>;
  telemetry: DashboardTelemetry;
}

export function loadWorkspaceCatalogs(): CatalogBundle {
  const candidates = [
    resolve(process.cwd(), "packages/contracts/catalogs.json"),
    resolve(process.cwd(), "../../packages/contracts/catalogs.json"),
  ];
  for (const candidate of candidates) {
    if (existsSync(candidate)) {
      try {
        const parsed = JSON.parse(
          readFileSync(candidate, "utf8")
        ) as Partial<CatalogBundle>;
        if (
          Array.isArray(parsed.dexSpecies) &&
          Array.isArray(parsed.territories) &&
          Array.isArray(parsed.questPool) &&
          Array.isArray(parsed.achievementTracks) &&
          parsed.defaultAppConfig
        ) {
          return {
            dexSpecies: parsed.dexSpecies,
            territories: parsed.territories,
            questPool: parsed.questPool,
            achievementTracks: parsed.achievementTracks,
            rewardStoreItems:
              parsed.rewardStoreItems ?? DEFAULT_CATALOGS.rewardStoreItems,
            defaultAppConfig: {
              ...DEFAULT_CATALOGS.defaultAppConfig,
              ...parsed.defaultAppConfig,
            },
          };
        }
      } catch {
        // Fall back to embedded canonical catalogs
      }
    }
  }
  return DEFAULT_CATALOGS;
}

export function serializeFirestoreValue(value: unknown): unknown {
  if (value === null || value === undefined) return value;
  if (
    typeof value === "string" ||
    typeof value === "number" ||
    typeof value === "boolean"
  ) {
    return value;
  }
  if (value instanceof Date) {
    return value.toISOString();
  }
  if (value instanceof Timestamp) {
    return value.toDate().toISOString();
  }
  if (Array.isArray(value)) {
    return value.map((item) => serializeFirestoreValue(item));
  }
  if (typeof value === "object") {
    const obj = value as Record<string, unknown>;
    if (typeof obj.toDate === "function") {
      try {
        const dt = (obj as { toDate: () => Date }).toDate();
        return dt instanceof Date ? dt.toISOString() : String(dt);
      } catch {
        return String(value);
      }
    }
    if (
      typeof obj.seconds === "number" &&
      typeof obj.nanoseconds === "number"
    ) {
      return new Date(obj.seconds * 1000).toISOString();
    }
    if (
      typeof obj._seconds === "number" &&
      typeof obj._nanoseconds === "number"
    ) {
      return new Date(obj._seconds * 1000).toISOString();
    }
    if (
      typeof obj.path === "string" &&
      typeof obj.id === "string" &&
      "firestore" in obj
    ) {
      return obj.path;
    }
    if (
      typeof obj.latitude === "number" &&
      typeof obj.longitude === "number" &&
      Object.keys(obj).length <= 2
    ) {
      return { latitude: obj.latitude, longitude: obj.longitude };
    }
    const out: Record<string, unknown> = {};
    for (const [k, v] of Object.entries(obj)) {
      out[k] = serializeFirestoreValue(v);
    }
    return out;
  }
  return String(value);
}

export function serializeFirestoreDoc(
  id: string,
  data: Record<string, unknown>
): Record<string, unknown> {
  const serialized = serializeFirestoreValue(data) as Record<string, unknown>;
  return {
    id,
    ...serialized,
  };
}

function parseFirestoreDateMs(raw: unknown): number | null {
  if (!raw) return null;
  if (
    typeof raw === "object" &&
    "toDate" in raw &&
    typeof (raw as { toDate?: unknown }).toDate === "function"
  ) {
    const d = (raw as { toDate: () => Date }).toDate();
    return Number.isNaN(d.getTime()) ? null : d.getTime();
  }
  if (typeof raw === "string") {
    const ms = Date.parse(raw);
    return Number.isNaN(ms) ? null : ms;
  }
  if (typeof raw === "number" && Number.isFinite(raw)) {
    return raw;
  }
  return null;
}

function formatRelativeTime(timestampMs: number, nowMs = Date.now()): string {
  const diffSec = Math.max(0, Math.floor((nowMs - timestampMs) / 1000));
  if (diffSec < 60) return "Just now";
  const diffMin = Math.floor(diffSec / 60);
  if (diffMin < 60) return `${diffMin}m ago`;
  const diffHr = Math.floor(diffMin / 60);
  if (diffHr < 24) return `${diffHr}h ago`;
  const diffDays = Math.floor(diffHr / 24);
  return `${diffDays}d ago`;
}

function buildEmptyWeeklyBars(now = new Date()): DashboardDailyBar[] {
  const dayNames = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"];
  const bars: DashboardDailyBar[] = [];
  for (let offset = 6; offset >= 0; offset -= 1) {
    const d = new Date(now.getTime() - offset * 86400000);
    const dateKey = d.toISOString().slice(0, 10);
    bars.push({
      day: dayNames[d.getDay()],
      dateKey,
      sightings: 0,
      height: "6%",
    });
  }
  return bars;
}

export async function writeModerationLog(params: {
  actor: AdminUser;
  action: string;
  targetCollection: string;
  targetId: string;
  details: string;
}): Promise<void> {
  const db = getAdminDb();
  if (!db) return;
  await db.collection(V3_COLLECTIONS.moderationLogs).add({
    action: params.action,
    targetCollection: params.targetCollection,
    targetId: params.targetId,
    details: params.details,
    actorUid: params.actor.uid,
    actorEmail: params.actor.email,
    createdAt: new Date().toISOString(),
  });
}

async function countCollection(name: string): Promise<number> {
  const db = getAdminDb();
  if (!db) return 0;
  try {
    const snap = await db.collection(name).count().get();
    return snap.data().count;
  } catch {
    const docs = await db.collection(name).limit(200).get();
    return docs.size;
  }
}

export async function getOverviewSnapshot(): Promise<OverviewSnapshot> {
  const diagnostics = getFirebaseAdminDiagnostics();
  const db = getAdminDb();
  const catalogs = loadWorkspaceCatalogs();
  const defaultBarangays = catalogs.territories.reduce(
    (sum, t) => sum + t.barangays.length,
    0
  );

  const fallbackSnapshot = (): OverviewSnapshot => ({
    dryRun: true,
    adminConfigured: false,
    diagnostics,
    counts: {
      users: 0,
      sightings: 0,
      liveSightings: 0,
      stories: 0,
      events: buildCalicoStarterEvents().length,
      activeEvents: buildCalicoStarterEvents().filter((e) => e.isActive).length,
      openFlags: 0,
      territories: catalogs.territories.length,
      barangays: defaultBarangays,
      quests: catalogs.questPool.length,
      dexSpecies: catalogs.dexSpecies.length,
    },
    config: catalogs.defaultAppConfig,
    activeSeason: buildBaselineActiveSeason(),
    recentLogs: [],
    telemetry: {
      isConfigured: false,
      totalSightings: 0,
      sightingsLast7Days: 0,
      totalExplorers: 0,
      totalMockRecords: 0,
      totalTerritories: catalogs.territories.length,
      totalBarangays: defaultBarangays,
      weeklyActivity: buildEmptyWeeklyBars(),
      recentActivity: [],
    },
  });

  if (!db || !isFirebaseAdminConfigured()) {
    return fallbackSnapshot();
  }

  try {
    const [
      usersSnap,
      sightingsSnap,
      liveSightingsCount,
      storiesSnap,
      eventsSnap,
      territoriesSnap,
      questsCount,
      dexSpeciesCount,
      flagsSnap,
      configSnap,
      seasonsSnap,
      logsSnap,
    ] = await Promise.all([
      db.collection(V3_COLLECTIONS.users).limit(500).get(),
      db.collection(V3_COLLECTIONS.sightings).limit(500).get(),
      countCollection(V3_COLLECTIONS.liveSightings),
      db.collection(V3_COLLECTIONS.stories).limit(200).get(),
      db.collection(V3_COLLECTIONS.events).limit(100).get(),
      db.collection(V3_COLLECTIONS.territories).limit(100).get(),
      countCollection(V3_COLLECTIONS.questPool),
      countCollection(V3_COLLECTIONS.dexSpecies),
      db
        .collection(V3_COLLECTIONS.moderationFlags)
        .where("status", "==", "open")
        .get(),
      db.collection(V3_COLLECTIONS.appConfig).doc("global").get(),
      db.collection(V3_COLLECTIONS.seasons).limit(10).get(),
      db
        .collection(V3_COLLECTIONS.moderationLogs)
        .orderBy("createdAt", "desc")
        .limit(12)
        .get(),
    ]);

    const nowMs = Date.now();
    const sevenDaysAgoMs = nowMs - 7 * 86400000;
    const weeklyBars = buildEmptyWeeklyBars(new Date(nowMs));
    const barByDateKey = new Map<string, DashboardDailyBar>();
    for (const bar of weeklyBars) {
      barByDateKey.set(bar.dateKey, bar);
    }

    let totalMockRecords = 0;
    let realSightingsCount = 0;
    let sightingsLast7Days = 0;
    const activityCandidates: Array<{
      id: string;
      actor: string;
      badge: string;
      action: string;
      tsMs: number;
    }> = [];

    for (const doc of sightingsSnap.docs) {
      const data = doc.data();
      if (isTestOrSeedDoc(doc.id, data)) {
        totalMockRecords += 1;
        continue;
      }
      realSightingsCount += 1;
      const tsMs =
        parseFirestoreDateMs(
          data.timestamp ?? data.capturedAt ?? data.createdAt
        ) ?? nowMs;
      if (tsMs >= sevenDaysAgoMs) {
        sightingsLast7Days += 1;
        const dateKey = new Date(tsMs).toISOString().slice(0, 10);
        const bucket = barByDateKey.get(dateKey);
        if (bucket) {
          bucket.sightings += 1;
        }
      }
      const actor =
        (typeof data.ownerName === "string" && data.ownerName.trim()) ||
        (typeof data.authorName === "string" && data.authorName.trim()) ||
        (typeof data.username === "string" && data.username.trim()) ||
        "Explorer";
      const breed =
        (typeof data.breed === "string" && data.breed.trim()) ||
        (typeof data.coatPattern === "string" && data.coatPattern.trim()) ||
        "Community Cat";
      const barangay =
        (typeof data.barangay === "string" && data.barangay.trim()) ||
        "Local Patrol";
      activityCandidates.push({
        id: `sighting-${doc.id}`,
        actor,
        badge: barangay,
        action: `Logged ${breed} sighting on Live Map`,
        tsMs,
      });
    }

    let realExplorersCount = 0;
    for (const doc of usersSnap.docs) {
      const data = doc.data();
      if (isTestOrSeedDoc(doc.id, data)) {
        totalMockRecords += 1;
        continue;
      }
      realExplorersCount += 1;
      const joinedMs = parseFirestoreDateMs(data.createdAt ?? data.updatedAt);
      if (joinedMs) {
        const actor =
          (typeof data.username === "string" && data.username.trim()) ||
          (typeof data.displayName === "string" && data.displayName.trim()) ||
          "Explorer";
        const city =
          (typeof data.city === "string" && data.city.trim()) || "Unassigned";
        activityCandidates.push({
          id: `user-${doc.id}`,
          actor,
          badge: city,
          action: "Registered explorer profile",
          tsMs: joinedMs,
        });
      }
    }

    let realStoriesCount = 0;
    for (const doc of storiesSnap.docs) {
      const data = doc.data();
      if (isTestOrSeedDoc(doc.id, data)) {
        totalMockRecords += 1;
        continue;
      }
      realStoriesCount += 1;
      const tsMs = parseFirestoreDateMs(data.createdAt ?? data.timestamp);
      if (tsMs) {
        const actor =
          (typeof data.username === "string" && data.username.trim()) ||
          (typeof data.explorerName === "string" && data.explorerName.trim()) ||
          "Explorer";
        activityCandidates.push({
          id: `story-${doc.id}`,
          actor,
          badge: "24h Story",
          action: "Published a neighborhood feline story",
          tsMs,
        });
      }
    }

    let totalBarangays = 0;
    for (const doc of territoriesSnap.docs) {
      const data = doc.data();
      if (Array.isArray(data.barangays)) {
        totalBarangays += data.barangays.length;
      }
    }

    const maxDailySightings = Math.max(
      1,
      ...weeklyBars.map((b) => b.sightings)
    );
    const normalizedWeekly = weeklyBars.map((b) => ({
      ...b,
      height:
        b.sightings === 0
          ? "6%"
          : `${Math.max(14, Math.round((b.sightings / maxDailySightings) * 100))}%`,
    }));

    activityCandidates.sort((a, b) => b.tsMs - a.tsMs);
    const recentActivity: DashboardActivityItem[] = activityCandidates
      .slice(0, 12)
      .map((item) => ({
        id: item.id,
        actor: item.actor,
        badge: item.badge,
        action: item.action,
        timestampIso: new Date(item.tsMs).toISOString(),
        relativeTime: formatRelativeTime(item.tsMs, nowMs),
      }));

    const rawConfig = (serializeFirestoreValue(configSnap.data() ?? {}) ??
      {}) as Partial<GlobalAppConfig>;
    const config: GlobalAppConfig = {
      ...catalogs.defaultAppConfig,
      ...rawConfig,
    };

    const seasons = seasonsSnap.docs.map((d) =>
      serializeFirestoreDoc(d.id, d.data() as Record<string, unknown>)
    ) as Array<ReturnType<typeof buildBaselineActiveSeason>>;
    const activeSeason =
      seasons.find((s) => s.status === "active") ?? seasons[0] ?? null;

    const activeEventsCount = eventsSnap.docs.filter((d) =>
      Boolean(d.data().isActive)
    ).length;

    return {
      dryRun: false,
      adminConfigured: true,
      diagnostics,
      counts: {
        users: realExplorersCount,
        sightings: realSightingsCount,
        liveSightings: liveSightingsCount,
        stories: realStoriesCount,
        events: eventsSnap.size,
        activeEvents: activeEventsCount,
        openFlags: flagsSnap.size,
        territories: territoriesSnap.size,
        barangays: totalBarangays,
        quests: questsCount,
        dexSpecies: dexSpeciesCount,
      },
      config,
      activeSeason,
      recentLogs: logsSnap.docs.map((d) =>
        serializeFirestoreDoc(d.id, d.data() as Record<string, unknown>)
      ),
      telemetry: {
        isConfigured: true,
        totalSightings: realSightingsCount,
        sightingsLast7Days,
        totalExplorers: realExplorersCount,
        totalMockRecords,
        totalTerritories: territoriesSnap.size,
        totalBarangays,
        weeklyActivity: normalizedWeekly,
        recentActivity,
      },
    };
  } catch {
    return fallbackSnapshot();
  }
}

export async function getModerationWorkspaceData() {
  const db = getAdminDb();
  const catalogs = loadWorkspaceCatalogs();
  if (!db || !isFirebaseAdminConfigured()) {
    return {
      dryRun: true,
      flags: [] as Array<Record<string, unknown>>,
      sightings: [] as Array<Record<string, unknown>>,
      stories: [] as Array<Record<string, unknown>>,
      users: [] as Array<Record<string, unknown>>,
      quests: catalogs.questPool.map((q) => ({ ...q })),
      seasons: [buildBaselineActiveSeason()] as Array<Record<string, unknown>>,
      logs: [] as Array<Record<string, unknown>>,
    };
  }

  try {
    const [flagsS, sightingsS, storiesS, usersS, questsS, seasonsS, logsS] =
      await Promise.all([
        db
          .collection(V3_COLLECTIONS.moderationFlags)
          .orderBy("createdAt", "desc")
          .limit(50)
          .get(),
        db
          .collection(V3_COLLECTIONS.sightings)
          .orderBy("createdAt", "desc")
          .limit(50)
          .get(),
        db
          .collection(V3_COLLECTIONS.stories)
          .orderBy("createdAt", "desc")
          .limit(40)
          .get(),
        db.collection(V3_COLLECTIONS.users).limit(60).get(),
        db.collection(V3_COLLECTIONS.questPool).limit(60).get(),
        db.collection(V3_COLLECTIONS.seasons).limit(20).get(),
        db
          .collection(V3_COLLECTIONS.moderationLogs)
          .orderBy("createdAt", "desc")
          .limit(60)
          .get(),
      ]);

    return {
      dryRun: false,
      flags: flagsS.docs.map((d) =>
        serializeFirestoreDoc(d.id, d.data() as Record<string, unknown>)
      ),
      sightings: sightingsS.docs.map((d) =>
        serializeFirestoreDoc(d.id, d.data() as Record<string, unknown>)
      ),
      stories: storiesS.docs.map((d) =>
        serializeFirestoreDoc(d.id, d.data() as Record<string, unknown>)
      ),
      users: usersS.docs.map((d) =>
        serializeFirestoreDoc(d.id, d.data() as Record<string, unknown>)
      ),
      quests: questsS.docs.map((d) =>
        serializeFirestoreDoc(d.id, d.data() as Record<string, unknown>)
      ),
      seasons: seasonsS.docs.map((d) =>
        serializeFirestoreDoc(d.id, d.data() as Record<string, unknown>)
      ),
      logs: logsS.docs.map((d) =>
        serializeFirestoreDoc(d.id, d.data() as Record<string, unknown>)
      ),
    };
  } catch {
    return {
      dryRun: true,
      flags: [] as Array<Record<string, unknown>>,
      sightings: [] as Array<Record<string, unknown>>,
      stories: [] as Array<Record<string, unknown>>,
      users: [] as Array<Record<string, unknown>>,
      quests: catalogs.questPool.map((q) => ({ ...q })),
      seasons: [buildBaselineActiveSeason()] as Array<Record<string, unknown>>,
      logs: [] as Array<Record<string, unknown>>,
    };
  }
}

export async function getEventsWorkspaceData() {
  const db = getAdminDb();
  if (!db || !isFirebaseAdminConfigured()) {
    return {
      dryRun: true,
      events: buildCalicoStarterEvents() as Array<Record<string, unknown>>,
    };
  }
  try {
    const snap = await db.collection(V3_COLLECTIONS.events).limit(60).get();
    return {
      dryRun: false,
      events: snap.docs.map((d) =>
        serializeFirestoreDoc(d.id, d.data() as Record<string, unknown>)
      ),
    };
  } catch {
    return {
      dryRun: true,
      events: buildCalicoStarterEvents() as Array<Record<string, unknown>>,
    };
  }
}

export async function getTerritoriesWorkspaceData() {
  const db = getAdminDb();
  const catalogs = loadWorkspaceCatalogs();
  if (!db || !isFirebaseAdminConfigured()) {
    return {
      dryRun: true,
      territories: catalogs.territories.map((t) => ({
        id: t.docId,
        ...t,
      })),
    };
  }
  try {
    const snap = await db.collection(V3_COLLECTIONS.territories).limit(80).get();
    return {
      dryRun: false,
      territories: snap.docs.map((d) =>
        serializeFirestoreDoc(d.id, d.data() as Record<string, unknown>)
      ),
    };
  } catch {
    return {
      dryRun: true,
      territories: catalogs.territories.map((t) => ({
        id: t.docId,
        ...t,
      })),
    };
  }
}

export async function getAppConfigData(): Promise<{
  dryRun: boolean;
  config: GlobalAppConfig;
}> {
  const db = getAdminDb();
  const catalogs = loadWorkspaceCatalogs();
  if (!db || !isFirebaseAdminConfigured()) {
    return {
      dryRun: true,
      config: catalogs.defaultAppConfig,
    };
  }
  try {
    const snap = await db
      .collection(V3_COLLECTIONS.appConfig)
      .doc("global")
      .get();
    const rawConfig = (serializeFirestoreValue(snap.data() ?? {}) ??
      {}) as Partial<GlobalAppConfig>;
    return {
      dryRun: false,
      config: {
        ...catalogs.defaultAppConfig,
        ...rawConfig,
      },
    };
  } catch {
    return {
      dryRun: true,
      config: catalogs.defaultAppConfig,
    };
  }
}

export async function getDatabaseInspectorData() {
  const db = getAdminDb();
  const collectionNames = Object.values(V3_COLLECTIONS);

  if (!db || !isFirebaseAdminConfigured()) {
    return {
      dryRun: true,
      collections: collectionNames.map((name) => ({
        name,
        count: 0,
        sampleSeedCount: 0,
        sampleDocs: [] as Array<{ id: string; isSeed: boolean }>,
      })),
    };
  }

  try {
    const collections = await Promise.all(
      collectionNames.map(async (name) => {
        const snap = await db.collection(name).limit(50).get();
        const count = await countCollection(name);
        const sampleDocs = snap.docs.slice(0, 8).map((d) => ({
          id: d.id,
          isSeed: isTestOrSeedDoc(d.id, d.data() as Record<string, unknown>),
        }));
        const sampleSeedCount = snap.docs.filter((d) =>
          isTestOrSeedDoc(d.id, d.data() as Record<string, unknown>)
        ).length;
        return {
          name,
          count,
          sampleSeedCount,
          sampleDocs,
        };
      })
    );

    return { dryRun: false, collections };
  } catch {
    return {
      dryRun: true,
      collections: collectionNames.map((name) => ({
        name,
        count: 0,
        sampleSeedCount: 0,
        sampleDocs: [] as Array<{ id: string; isSeed: boolean }>,
      })),
    };
  }
}

export interface SeedSelection {
  seedConfigAndSeason: boolean;
  seedTerritories: boolean;
  seedQuests: boolean;
  seedDexAndAchievements: boolean;
  seedStarterEvents: boolean;
  seedSampleSightingAndStory: boolean;
}

export async function seedV3BaselineData(
  selection: SeedSelection,
  actor: AdminUser
) {
  const db = getAdminDb();
  const catalogs = loadWorkspaceCatalogs();
  const now = new Date();
  const nowIso = now.toISOString();

  const summary: Record<string, number> = {};

  if (!db || !isFirebaseAdminConfigured()) {
    if (selection.seedConfigAndSeason) {
      summary[V3_COLLECTIONS.appConfig] = 1;
      summary[V3_COLLECTIONS.seasons] = 1;
    }
    if (selection.seedTerritories) {
      summary[V3_COLLECTIONS.territories] = catalogs.territories.length;
    }
    if (selection.seedQuests) {
      summary[V3_COLLECTIONS.questPool] = catalogs.questPool.length;
    }
    if (selection.seedDexAndAchievements) {
      summary[V3_COLLECTIONS.dexSpecies] = catalogs.dexSpecies.length;
      summary[V3_COLLECTIONS.achievementTracks] =
        catalogs.achievementTracks.length;
    }
    if (selection.seedStarterEvents) {
      summary[V3_COLLECTIONS.events] = buildCalicoStarterEvents(now).length;
    }
    if (selection.seedSampleSightingAndStory) {
      summary[V3_COLLECTIONS.sightings] = 1;
      summary[V3_COLLECTIONS.liveSightings] = 1;
      summary[V3_COLLECTIONS.stories] = 1;
    }
    return {
      dryRun: true,
      written: summary,
      sightingDefaults: createSeedSightingDefaults(),
      storyDefaults: createSeedStoryDefaults(),
    };
  }

  const batch = db.batch();

  if (selection.seedConfigAndSeason) {
    batch.set(
      db.collection(V3_COLLECTIONS.appConfig).doc("global"),
      buildBaselineAppConfig(nowIso, catalogs),
      { merge: true }
    );
    const season = buildBaselineActiveSeason(now);
    batch.set(db.collection(V3_COLLECTIONS.seasons).doc(season.id), season, {
      merge: true,
    });
    summary[V3_COLLECTIONS.appConfig] = 1;
    summary[V3_COLLECTIONS.seasons] = 1;
  }

  if (selection.seedTerritories) {
    for (const territory of catalogs.territories) {
      batch.set(
        db.collection(V3_COLLECTIONS.territories).doc(territory.docId),
        territory,
        { merge: true }
      );
    }
    summary[V3_COLLECTIONS.territories] = catalogs.territories.length;
  }

  if (selection.seedQuests) {
    for (const quest of catalogs.questPool) {
      batch.set(db.collection(V3_COLLECTIONS.questPool).doc(quest.id), quest, {
        merge: true,
      });
    }
    summary[V3_COLLECTIONS.questPool] = catalogs.questPool.length;
  }

  if (selection.seedDexAndAchievements) {
    for (const species of catalogs.dexSpecies) {
      batch.set(
        db.collection(V3_COLLECTIONS.dexSpecies).doc(species.id),
        species,
        { merge: true }
      );
    }
    for (const track of catalogs.achievementTracks) {
      batch.set(
        db.collection(V3_COLLECTIONS.achievementTracks).doc(track.id),
        track,
        { merge: true }
      );
    }
    summary[V3_COLLECTIONS.dexSpecies] = catalogs.dexSpecies.length;
    summary[V3_COLLECTIONS.achievementTracks] =
      catalogs.achievementTracks.length;
  }

  if (selection.seedStarterEvents) {
    const events = buildCalicoStarterEvents(now);
    for (const eventItem of events) {
      batch.set(
        db.collection(V3_COLLECTIONS.events).doc(eventItem.id),
        {
          ...eventItem,
          startAt: Timestamp.fromDate(new Date(eventItem.startDate)),
          endAt: Timestamp.fromDate(new Date(eventItem.endDate)),
          bannerImageUrl: eventItem.bannerImageUrl || "",
          logoImageUrl: eventItem.logoImageUrl || "",
        },
        { merge: true }
      );
    }
    summary[V3_COLLECTIONS.events] = events.length;
  }

  if (selection.seedSampleSightingAndStory) {
    const sightingDefaults = createSeedSightingDefaults();
    const storyDefaults = createSeedStoryDefaults();
    const sampleSightingId = "seed_sighting_calico_001";
    const sampleStoryId = "seed_story_calico_001";
    const sampleSightingPayload = {
      id: sampleSightingId,
      userId: "seed-explorer-001",
      username: "CalicoScout",
      breed: "Puspin Calico",
      coatPattern: "Calico",
      dominantColor: "Orange, Black and White",
      rarity: "uncommon",
      rarityMultiplier: 1.3,
      quirk: "Sunbathing beside a warm bakery doorway.",
      nickname: "Marmalade",
      territoryId: "cebu-city",
      barangay: "Lahug",
      latitude: 10.3321,
      longitude: 123.8992,
      photoUrl: "",
      stickerUrl: "",
      isSeed: true,
      createdAt: nowIso,
      ...sightingDefaults,
    };
    batch.set(
      db.collection(V3_COLLECTIONS.sightings).doc(sampleSightingId),
      sampleSightingPayload,
      { merge: true }
    );
    batch.set(
      db.collection(V3_COLLECTIONS.liveSightings).doc(sampleSightingId),
      {
        id: sampleSightingId,
        userId: "seed-explorer-001",
        breed: "Puspin Calico",
        rarity: "uncommon",
        latitude: 10.3321,
        longitude: 123.8992,
        stickerUrl: "",
        isSeed: true,
        createdAt: nowIso,
      },
      { merge: true }
    );
    batch.set(
      db.collection(V3_COLLECTIONS.stories).doc(sampleStoryId),
      {
        id: sampleStoryId,
        userId: "seed-explorer-001",
        username: "CalicoScout",
        caption: "Morning patrol spotted a friendly Calico.",
        imageUrl: "",
        isSeed: true,
        createdAt: nowIso,
        expiresAt: new Date(now.getTime() + 24 * 3600 * 1000).toISOString(),
        ...storyDefaults,
      },
      { merge: true }
    );
    summary[V3_COLLECTIONS.sightings] = 1;
    summary[V3_COLLECTIONS.liveSightings] = 1;
    summary[V3_COLLECTIONS.stories] = 1;
  }

  await batch.commit();
  await writeModerationLog({
    actor,
    action: "seed_v3_baseline",
    targetCollection: V3_COLLECTIONS.appConfig,
    targetId: "baseline",
    details: JSON.stringify(summary),
  });

  return { dryRun: false, written: summary };
}

export async function saveEventRecord(
  input: GameEventInput,
  actor: AdminUser
) {
  const db = getAdminDb();
  const id =
    input.id ||
    `event_${input.title
      .toLowerCase()
      .replace(/[^a-z0-9]+/g, "_")
      .replace(/^_|_$/g, "")
      .slice(0, 36)}_${Date.now().toString(36)}`;
  const nowIso = new Date().toISOString();
  const { partnerName, externalLink, ...restInput } = input;

  const jsonPayload: Record<string, unknown> = {
    ...restInput,
    id,
    startsAt: input.startDate,
    endsAt: input.endDate,
    startAt: input.startDate,
    endAt: input.endDate,
    bannerImageUrl: input.bannerImageUrl || "",
    logoImageUrl: input.logoImageUrl || "",
    partnerName: partnerName || "",
    externalLink: externalLink || "",
    updatedAt: nowIso,
  };

  if (!db || !isFirebaseAdminConfigured()) {
    return {
      dryRun: true,
      event: {
        ...jsonPayload,
        createdAt: nowIso,
      },
    };
  }

  const docRef = db.collection(V3_COLLECTIONS.events).doc(id);
  const existingSnap = await docRef.get();
  const existingData = existingSnap.exists
    ? (existingSnap.data() as Record<string, unknown> | undefined)
    : undefined;
  const existingCreatedAt =
    existingData?.createdAt !== undefined
      ? serializeFirestoreValue(existingData.createdAt)
      : undefined;
  const resolvedCreatedAt =
    typeof existingCreatedAt === "string" && existingCreatedAt.length > 0
      ? existingCreatedAt
      : nowIso;

  const firestorePayload: Record<string, unknown> = {
    ...jsonPayload,
    startAt: Timestamp.fromDate(new Date(input.startDate)),
    endAt: Timestamp.fromDate(new Date(input.endDate)),
    ...(existingSnap.exists && existingData?.createdAt !== undefined
      ? {}
      : { createdAt: resolvedCreatedAt }),
  };

  await docRef.set(firestorePayload, { merge: true });

  await writeModerationLog({
    actor,
    action: "upsert_event",
    targetCollection: V3_COLLECTIONS.events,
    targetId: id,
    details: `${input.title} (active=${input.isActive}, modalKind=${input.modalKind})`,
  });

  return {
    dryRun: false,
    event: {
      ...jsonPayload,
      createdAt: resolvedCreatedAt,
    },
  };
}
