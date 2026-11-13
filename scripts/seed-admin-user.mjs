import { existsSync, readFileSync } from "node:fs";
import { createRequire } from "node:module";
import { dirname, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const __dirname = dirname(fileURLToPath(import.meta.url));
const rootDir = resolve(__dirname, "..");
const dryRun = process.argv.includes("--dry-run");
const userOnly = process.argv.includes("--user-only");

function loadEnvFile(filePath) {
  if (!existsSync(filePath)) return;
  const content = readFileSync(filePath, "utf8");
  for (const rawLine of content.split(/\r?\n/)) {
    const line = rawLine.trim();
    if (!line || line.startsWith("#")) continue;
    const eqIdx = line.indexOf("=");
    if (eqIdx <= 0) continue;
    const key = line.slice(0, eqIdx).trim();
    let val = line.slice(eqIdx + 1).trim();
    if (
      (val.startsWith('"') && val.endsWith('"')) ||
      (val.startsWith("'") && val.endsWith("'"))
    ) {
      val = val.slice(1, -1);
    }
    if (!(key in process.env) || !process.env[key]) {
      process.env[key] = val;
    }
  }
}

loadEnvFile(resolve(rootDir, ".env.local"));
loadEnvFile(resolve(rootDir, "apps/admin/.env.local"));

function loadContracts() {
  const collections = JSON.parse(
    readFileSync(resolve(rootDir, "packages/contracts/collections.json"), "utf8")
  );
  const catalogs = JSON.parse(
    readFileSync(resolve(rootDir, "packages/contracts/catalogs.json"), "utf8")
  );
  return { collections, catalogs };
}

function loadFirebaseAdmin() {
  const candidateRoots = [
    resolve(rootDir, "package.json"),
    resolve(rootDir, "apps/admin/package.json"),
  ];
  for (const pkgPath of candidateRoots) {
    if (!existsSync(pkgPath)) continue;
    try {
      const req = createRequire(pkgPath);
      const appMod = req("firebase-admin/app");
      const authMod = req("firebase-admin/auth");
      const firestoreMod = req("firebase-admin/firestore");
      return { ...appMod, ...authMod, ...firestoreMod };
    } catch {
      // Try next candidate
    }
  }
  throw new Error(
    "Could not resolve firebase-admin. Run `pnpm install` in the monorepo root first."
  );
}

function stripWrappingQuotes(value) {
  if (!value) return undefined;
  let cleaned = value.trim();
  while (
    (cleaned.startsWith('"') && cleaned.endsWith('"')) ||
    (cleaned.startsWith("'") && cleaned.endsWith("'"))
  ) {
    cleaned = cleaned.slice(1, -1).trim();
  }
  return cleaned || undefined;
}

function formatPrivateKey(key) {
  if (!key) return undefined;
  return key
    .trim()
    .replace(/\\\\n/g, "\n")
    .replace(/\\n/g, "\n")
    .replace(/\r\n/g, "\n")
    .replace(/\r/g, "\n")
    .trim();
}

function parseServiceAccountFromEnv() {
  const rawJson = process.env.FIREBASE_SERVICE_ACCOUNT_JSON?.trim();
  if (rawJson) {
    const jsonText = rawJson.startsWith("{")
      ? rawJson
      : Buffer.from(rawJson, "base64").toString("utf8");
    const parsed = JSON.parse(jsonText);
    return {
      projectId: parsed.project_id,
      clientEmail: parsed.client_email,
      privateKey: formatPrivateKey(parsed.private_key),
    };
  }

  const projectId = stripWrappingQuotes(process.env.FIREBASE_ADMIN_PROJECT_ID);
  const clientEmail = stripWrappingQuotes(
    process.env.FIREBASE_ADMIN_CLIENT_EMAIL
  );
  const privateKey = formatPrivateKey(
    stripWrappingQuotes(process.env.FIREBASE_ADMIN_PRIVATE_KEY)
  );

  if (projectId && clientEmail && privateKey) {
    return { projectId, clientEmail, privateKey };
  }

  return null;
}

function buildBaselineSeason(now = new Date()) {
  const startsAt = new Date(now.getTime() - 24 * 3600 * 1000).toISOString();
  const endsAt = new Date(now.getTime() + 30 * 24 * 3600 * 1000).toISOString();
  return {
    id: "season_1",
    number: 1,
    title: "Season 1: Sunshine Strays",
    description:
      "Document sunny street cats and establish neighborhood territory control.",
    startsAt,
    endsAt,
    status: "active",
  };
}

async function main() {
  const email = (process.env.ADMIN_SEED_EMAIL || "ractenopen@gmail.com")
    .trim()
    .toLowerCase();
  const password = process.env.ADMIN_SEED_PASSWORD || "Royette2005";
  const { catalogs } = loadContracts();

  if (dryRun) {
    console.log(
      JSON.stringify(
        {
          dryRun: true,
          user: {
            email,
            emailVerified: true,
            customClaims: null,
            collection: "v3_users",
            role: "player",
            status: "active",
          },
          catalogs: userOnly
            ? null
            : {
                v3_app_config: 1,
                v3_seasons: 1,
                v3_dex_species: catalogs.dexSpecies.length,
                v3_territories: catalogs.territories.length,
                v3_quest_pool: catalogs.questPool.length,
                v3_achievement_tracks: catalogs.achievementTracks.length,
              },
        },
        null,
        2
      )
    );
    return;
  }

  const adminSdk = loadFirebaseAdmin();
  const creds = parseServiceAccountFromEnv();

  let app;
  if (adminSdk.getApps().length > 0) {
    app = adminSdk.getApp();
  } else if (creds) {
    app = adminSdk.initializeApp({
      credential: adminSdk.cert(creds),
    });
  } else if (
    process.env.GOOGLE_APPLICATION_CREDENTIALS ||
    process.env.K_SERVICE
  ) {
    app = adminSdk.initializeApp();
  } else {
    console.error(
      "Missing Firebase Admin credentials. Set FIREBASE_SERVICE_ACCOUNT_JSON, GOOGLE_APPLICATION_CREDENTIALS, or FIREBASE_ADMIN_* in apps/admin/.env.local (or run with --dry-run)."
    );
    process.exit(1);
  }

  const auth = adminSdk.getAuth(app);
  const db = adminSdk.getFirestore(app);

  let userRecord;
  try {
    userRecord = await auth.getUserByEmail(email);
    userRecord = await auth.updateUser(userRecord.uid, {
      password,
      emailVerified: true,
      disabled: false,
    });
    console.log(`Updated Firebase Auth user ${email} (uid=${userRecord.uid}).`);
  } catch (err) {
    if (err && typeof err === "object" && err.code === "auth/user-not-found") {
      userRecord = await auth.createUser({
        email,
        password,
        emailVerified: true,
        displayName: "Calico Explorer",
      });
      console.log(`Created Firebase Auth user ${email} (uid=${userRecord.uid}).`);
    } else {
      throw err;
    }
  }

  // Strictly clear custom claims so this account has zero admin privileges in apps/mobile.
  await auth.setCustomUserClaims(userRecord.uid, null);
  console.log(
    `Cleared custom claims for ${email} (mobile app stays standard explorer).`
  );

  const userRef = db.collection("v3_users").doc(userRecord.uid);
  const existingUserSnap = await userRef.get();
  const nowIso = new Date().toISOString();

  if (!existingUserSnap.exists) {
    await userRef.set({
      uid: userRecord.uid,
      email,
      username: "ractenopen",
      displayName: "Calico Explorer",
      role: "player",
      status: "active",
      felineClubActive: false,
      totalPawPoints: 0,
      spendablePoints: 0,
      lifetimePawPoints: 0,
      unlockedSpecies: [],
      claimedQuests: [],
      claimedAchievements: [],
      createdAt: nowIso,
      updatedAt: nowIso,
    });
    console.log(
      `Created standard explorer profile at v3_users/${userRecord.uid} (role=player).`
    );
  } else {
    await userRef.set(
      {
        uid: userRecord.uid,
        email,
        role: "player",
        status: existingUserSnap.data()?.status || "active",
        updatedAt: nowIso,
      },
      { merge: true }
    );
    console.log(
      `Verified standard explorer profile at v3_users/${userRecord.uid} (role=player).`
    );
  }

  if (!userOnly) {
    const batch = db.batch();
    batch.set(
      db.collection("v3_app_config").doc("global"),
      {
        ...catalogs.defaultAppConfig,
        updatedAt: nowIso,
        updatedBy: "v3 Baseline Seeder",
      },
      { merge: true }
    );

    const season = buildBaselineSeason();
    batch.set(db.collection("v3_seasons").doc(season.id), season, {
      merge: true,
    });

    for (const species of catalogs.dexSpecies) {
      batch.set(db.collection("v3_dex_species").doc(species.id), species, {
        merge: true,
      });
    }

    for (const territory of catalogs.territories) {
      batch.set(
        db.collection("v3_territories").doc(territory.docId),
        territory,
        { merge: true }
      );
    }

    for (const quest of catalogs.questPool) {
      batch.set(db.collection("v3_quest_pool").doc(quest.id), quest, {
        merge: true,
      });
    }

    for (const track of catalogs.achievementTracks) {
      batch.set(
        db.collection("v3_achievement_tracks").doc(track.id),
        track,
        { merge: true }
      );
    }

    await batch.commit();
    console.log(
      `Seeded v3 baseline catalogs: 1 config, 1 season, ${catalogs.dexSpecies.length} species, ${catalogs.territories.length} territories, ${catalogs.questPool.length} quests, ${catalogs.achievementTracks.length} achievement tracks.`
    );
  }
}

main().catch((err) => {
  console.error("Failed to seed v3 admin user and baseline catalogs:", err);
  process.exit(1);
});
