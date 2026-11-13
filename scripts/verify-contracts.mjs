import { existsSync, readdirSync, readFileSync, statSync } from "node:fs";
import { extname, relative, resolve } from "node:path";

const root = process.cwd();
const strict = process.argv.includes("--strict");
const errors = [];
const checks = [];

const LEGACY_COLLECTION_NAMES = [
  "app_config",
  "users",
  "sightings",
  "live_sightings",
  "stories",
  "dex_species",
  "territories",
  "events",
  "quest_pool",
  "quest_templates",
  "achievement_tracks",
  "seasons",
  "moderation_flags",
  "moderation_logs",
];

const V2_COLLECTION_NAMES = LEGACY_COLLECTION_NAMES.map((name) => `v2_${name}`);

const LEGACY_STORAGE_PREFIXES = [
  "sightings",
  "stickers",
  "stories",
  "vault",
  "users",
  "events",
];

const EMOJI_RE =
  /(?![\u00A9\u00AE\u2122])[\p{Extended_Pictographic}\u2600-\u27BF\uFE0F]/u;

function fail(msg) {
  errors.push(msg);
}

function pass(msg) {
  checks.push(msg);
}

function readJson(relPath) {
  const fullPath = resolve(root, relPath);
  if (!existsSync(fullPath)) {
    fail(`Missing required JSON file: ${relPath}`);
    return null;
  }
  try {
    return JSON.parse(readFileSync(fullPath, "utf8"));
  } catch (err) {
    fail(`Invalid JSON in ${relPath}: ${err.message}`);
    return null;
  }
}

function walkFiles(dirPath, extensions = null) {
  if (!existsSync(dirPath)) return [];
  const results = [];
  for (const entry of readdirSync(dirPath)) {
    if (
      entry === "node_modules" ||
      entry === ".next" ||
      entry === ".dart_tool" ||
      entry === "build" ||
      entry === ".git"
    ) {
      continue;
    }
    const full = resolve(dirPath, entry);
    const stat = statSync(full);
    if (stat.isDirectory()) {
      results.push(...walkFiles(full, extensions));
    } else if (!extensions || extensions.has(extname(entry).toLowerCase())) {
      results.push(full);
    }
  }
  return results;
}

// 1. Canonical collections.json vs Firestore & Storage rules
const collections = readJson("packages/contracts/collections.json");
const firestoreRulesPath = resolve(root, "firebase/firestore.rules");
const storageRulesPath = resolve(root, "firebase/storage.rules");

if (!existsSync(firestoreRulesPath)) {
  fail("Missing firebase/firestore.rules");
}
if (!existsSync(storageRulesPath)) {
  fail("Missing firebase/storage.rules");
}

if (
  collections &&
  existsSync(firestoreRulesPath) &&
  existsSync(storageRulesPath)
) {
  const firestoreRules = readFileSync(firestoreRulesPath, "utf8");
  const storageRules = readFileSync(storageRulesPath, "utf8");

  if (collections.namespace !== "v3") {
    fail(
      `packages/contracts/collections.json namespace must be "v3", got "${collections.namespace}"`
    );
  }
  if (collections.storageRoot !== "v3") {
    fail(
      `packages/contracts/collections.json storageRoot must be "v3", got "${collections.storageRoot}"`
    );
  }

  for (const name of collections.collections ?? []) {
    if (!name.startsWith("v3_")) {
      fail(
        `Collection "${name}" in collections.json does not start with "v3_"`
      );
    }
    if (!firestoreRules.includes(`match /${name}/`)) {
      fail(
        `Collection "${name}" is missing match /${name}/ in firebase/firestore.rules`
      );
    }
  }

  for (const legacy of [...LEGACY_COLLECTION_NAMES, ...V2_COLLECTION_NAMES]) {
    if (firestoreRules.includes(`match /${legacy}/`)) {
      fail(
        `Non-v3 collection match /${legacy}/ found in firebase/firestore.rules`
      );
    }
  }

  if (firestoreRules.includes("ractenopen@gmail.com")) {
    fail(
      "firebase/firestore.rules must NOT include ractenopen@gmail.com in client isAdmin()"
    );
  }

  for (const fnName of [
    "isBoopUpdate",
    "isPointsIncrement",
    "isAuditUpdate",
    "isStoryBoopUpdate",
  ]) {
    if (!firestoreRules.includes(`function ${fnName}`)) {
      fail(`firebase/firestore.rules is missing atomic guard ${fnName}`);
    }
  }

  const userSubs = collections.subcollections?.v3_users ?? [];
  for (const sub of userSubs) {
    if (!firestoreRules.includes(`match /${sub}/`)) {
      fail(
        `Subcollection "${sub}" under v3_users is missing match /${sub}/ in firebase/firestore.rules`
      );
    }
  }

  for (const bucket of collections.storageBuckets ?? []) {
    if (!bucket.startsWith("v3/")) {
      fail(
        `Storage bucket "${bucket}" in collections.json does not start with "v3/"`
      );
    }
    if (!storageRules.includes(`match /${bucket}/`)) {
      fail(
        `Storage path "${bucket}" is missing flat match /${bucket}/ in firebase/storage.rules`
      );
    }
  }

  for (const legacy of LEGACY_STORAGE_PREFIXES) {
    if (
      storageRules.includes(`match /${legacy}/`) ||
      storageRules.includes(`match /v2/${legacy}/`)
    ) {
      fail(
        `Non-v3 storage match /${legacy}/ or /v2/${legacy}/ found in firebase/storage.rules`
      );
    }
  }

  pass(
    `Firestore (${collections.collections.length} v3_ collections, ${userSubs.length} subcollections) & Storage (${collections.storageBuckets.length} v3/ paths)`
  );
}

// 2. Tokens & Catalogs contracts
const tokens = readJson("packages/contracts/tokens.json");
if (tokens) {
  const themeKeys = Object.keys(tokens.themes ?? {});
  const expectedThemes = [
    "calicoDark",
    "calicoLight",
    "calicoPink",
    "calicoWhite",
  ];
  if (
    themeKeys.length !== expectedThemes.length ||
    !expectedThemes.every((k) => themeKeys.includes(k))
  ) {
    fail(
      `packages/contracts/tokens.json themes must be strictly [${expectedThemes.join(", ")}], got [${themeKeys.join(", ")}]`
    );
  }
  const requiredGeometry = [
    "cardRadius",
    "buttonRadius",
    "borderWidth",
    "tactileLipHeight",
  ];
  for (const key of requiredGeometry) {
    if (typeof tokens.geometry?.[key] !== "number") {
      fail(`packages/contracts/tokens.json geometry.${key} must be a number`);
    }
  }
  pass(`Tokens (${themeKeys.length} v1 Calico themes + geometry)`);
}

const catalogs = readJson("packages/contracts/catalogs.json");
if (catalogs) {
  if ((catalogs.dexSpecies ?? []).length !== 16) {
    fail(
      `catalogs.json dexSpecies must have 16 items, got ${(catalogs.dexSpecies ?? []).length}`
    );
  }
  if ((catalogs.territories ?? []).length !== 14) {
    fail(
      `catalogs.json territories must have 14 items, got ${(catalogs.territories ?? []).length}`
    );
  }
  if ((catalogs.questPool ?? []).length !== 15) {
    fail(
      `catalogs.json questPool must have 15 items, got ${(catalogs.questPool ?? []).length}`
    );
  }
  if ((catalogs.achievementTracks ?? []).length !== 6) {
    fail(
      `catalogs.json achievementTracks must have 6 items, got ${(catalogs.achievementTracks ?? []).length}`
    );
  }
  if ((catalogs.rewardStoreItems ?? []).length === 0) {
    fail("catalogs.json rewardStoreItems must not be empty");
  }
  for (const item of catalogs.rewardStoreItems ?? []) {
    if (typeof item.assetKey === "string" && item.assetKey.includes("sprites/")) {
      fail(
        `catalogs.json rewardStoreItems "${item.id}" references forbidden assets/sprites/ path`
      );
    }
  }
  if (catalogs.defaultAppConfig?.minAppVersion !== "3.0.0") {
    fail(`catalogs.json defaultAppConfig.minAppVersion must be "3.0.0"`);
  }
  for (const flag of [
    "showcaseEnabled",
    "notificationsEnabled",
    "capturePaused",
  ]) {
    if (typeof catalogs.defaultAppConfig?.[flag] !== "boolean") {
      fail(`catalogs.json defaultAppConfig.${flag} must be a boolean`);
    }
  }
  if (typeof catalogs.defaultAppConfig?.capturePausedMessage !== "string") {
    fail(`catalogs.json defaultAppConfig.capturePausedMessage must be a string`);
  }
  pass(
    "Catalogs (16 species, 14 territories, 15 quests, 6 tracks, store, defaultAppConfig v3.0.0)"
  );
}

// 3. Firestore indexes (only v3_*)
const indexes = readJson("firebase/firestore.indexes.json");
if (indexes) {
  for (const idx of indexes.indexes ?? []) {
    if (!idx.collectionGroup?.startsWith("v3_")) {
      fail(
        `firebase/firestore.indexes.json contains non-v3 collectionGroup: "${idx.collectionGroup}"`
      );
    }
  }
  pass(`Firestore indexes (${(indexes.indexes ?? []).length} v3_* indexes)`);
}

// 4. Mobile Dart contracts & namespace scan (incremental unless --strict)
const dartCollectionsPath = resolve(
  root,
  "apps/mobile/lib/core/contracts/v3_collections.dart"
);
if (existsSync(dartCollectionsPath)) {
  const dartSrc = readFileSync(dartCollectionsPath, "utf8");
  for (const name of collections?.collections ?? []) {
    if (!dartSrc.includes(name)) {
      fail(
        `apps/mobile/lib/core/contracts/v3_collections.dart is missing "${name}"`
      );
    }
  }
  for (const bucket of collections?.storageBuckets ?? []) {
    if (!dartSrc.includes(bucket)) {
      fail(
        `apps/mobile/lib/core/contracts/v3_collections.dart is missing "${bucket}"`
      );
    }
  }
  for (const legacy of [...LEGACY_COLLECTION_NAMES, ...V2_COLLECTION_NAMES]) {
    const legacyLiteralRe = new RegExp(`['"]${legacy}['"]`);
    if (legacyLiteralRe.test(dartSrc)) {
      fail(
        `Non-v3 collection literal "${legacy}" found in v3_collections.dart`
      );
    }
  }
  pass("Mobile Dart v3_collections.dart parity");
} else if (strict) {
  fail(
    "Missing apps/mobile/lib/core/contracts/v3_collections.dart (required in --strict)"
  );
}

const mobileLibDir = resolve(root, "apps/mobile/lib");
if (existsSync(mobileLibDir)) {
  const dartFiles = walkFiles(mobileLibDir, new Set([".dart"]));
  const forbiddenCollectionCallRe = new RegExp(
    `\\.(collection|collectionGroup)\\(\\s*["'](${LEGACY_COLLECTION_NAMES.join("|")}|v2_[a-z_]+)["']\\s*\\)`
  );
  const forbiddenV2Re = /["']v2[_/]/;
  const forbiddenLegacyStorageRe =
    /["'](sightings|stickers|stories|vault|users|events)\//;
  const forbiddenAssetsRe = /assets\/(sprites|music)\//;

  for (const file of dartFiles) {
    const src = readFileSync(file, "utf8");
    const rel = relative(root, file);
    const colMatch = src.match(forbiddenCollectionCallRe);
    if (colMatch) {
      fail(`Non-v3 Firestore collection call "${colMatch[0]}" in ${rel}`);
    }
    if (forbiddenV2Re.test(src)) {
      fail(`Forbidden v2_ or v2/ literal in ${rel}`);
    }
    if (forbiddenLegacyStorageRe.test(src)) {
      fail(`Unprefixed v1 storage path literal in ${rel}`);
    }
    if (forbiddenAssetsRe.test(src)) {
      fail(`Forbidden assets/sprites/ or assets/music/ reference in ${rel}`);
    }
  }
  pass(`Mobile lib v3 namespace scan (${dartFiles.length} Dart files clean)`);
} else if (strict) {
  fail("Missing apps/mobile/lib directory (required in --strict)");
}

// 5. Admin TS contracts & namespace scan (incremental unless --strict)
const adminContractsCandidates = [
  resolve(root, "apps/admin/src/lib/contracts/v3_collections.ts"),
  resolve(root, "apps/admin/src/lib/contracts/collections.ts"),
];
const adminContractsPath = adminContractsCandidates.find((p) => existsSync(p));
if (adminContractsPath) {
  const tsSrc = readFileSync(adminContractsPath, "utf8");
  const rel = relative(root, adminContractsPath);
  for (const name of collections?.collections ?? []) {
    if (!tsSrc.includes(name)) {
      fail(`${rel} is missing "${name}"`);
    }
  }
  for (const bucket of collections?.storageBuckets ?? []) {
    if (!tsSrc.includes(bucket)) {
      fail(`${rel} is missing "${bucket}"`);
    }
  }
  pass(`Admin TS contracts parity (${rel})`);
} else if (strict) {
  fail(
    "Missing apps/admin/src/lib/contracts/v3_collections.ts or collections.ts (required in --strict)"
  );
}

const adminSrcDir = resolve(root, "apps/admin/src");
if (existsSync(adminSrcDir)) {
  const adminFiles = walkFiles(adminSrcDir, new Set([".ts", ".tsx"]));
  const legacyCallRe = new RegExp(
    `\\.collection\\(\\s*["'](${LEGACY_COLLECTION_NAMES.join("|")}|v2_[a-z_]+)["']\\s*\\)`
  );
  const v2LiteralRe = /["']v2[_/]/;
  const legacyStorageRe = /["'](sightings|stickers|stories|vault|users|events)\//;

  for (const file of adminFiles) {
    const src = readFileSync(file, "utf8");
    const rel = relative(root, file);
    const match = src.match(legacyCallRe);
    if (match) {
      fail(`Non-v3 .collection("${match[1]}") call in ${rel}`);
    }
    if (v2LiteralRe.test(src)) {
      fail(`Forbidden v2_ or v2/ literal in ${rel}`);
    }
    if (legacyStorageRe.test(src)) {
      fail(`Unprefixed storage prefix literal in ${rel}`);
    }
  }
  pass(`Admin src v3 namespace scan (${adminFiles.length} files clean)`);
} else if (strict) {
  fail("Missing apps/admin/src directory (required in --strict)");
}

// 6. Platform wrappers (mobile web/android & download app) v3 compliance
for (const wrapperRel of [
  "apps/mobile/web",
  "apps/mobile/android",
  "apps/download",
]) {
  const wrapperDir = resolve(root, wrapperRel);
  if (!existsSync(wrapperDir)) {
    if (strict) {
      fail(`Missing ${wrapperRel} directory (required in --strict)`);
    }
    continue;
  }
  const files = walkFiles(
    wrapperDir,
    new Set([".dart", ".js", ".html", ".json", ".kt", ".xml", ".gradle", ".kts", ".sh"])
  );
  for (const file of files) {
    const src = readFileSync(file, "utf8");
    const rel = relative(root, file);
    if (/v2_|["']v2\//.test(src)) {
      fail(`Forbidden v2_ or v2/ reference in ${rel}`);
    }
    if (/["']app_config["']|["']events\/["']/.test(src)) {
      fail(`Unprefixed v1 app_config or events/ reference in ${rel}`);
    }
  }
  pass(`${wrapperRel} namespace check (${files.length} files clean)`);
}

// 7. Mobile asset manifest & binary/schema validation (incremental unless --strict)
const manifestPath = resolve(root, "apps/mobile/assets/manifest.json");
function collectAssetPaths(node, out) {
  if (typeof node === "string") {
    if (
      !node.startsWith("http://") &&
      !node.startsWith("https://") &&
      /\.(png|svg|json|wav|ogg|riv)$/i.test(node) &&
      !node.endsWith("manifest.json")
    ) {
      out.push(node);
    }
    return;
  }
  if (Array.isArray(node)) {
    for (const item of node) collectAssetPaths(item, out);
    return;
  }
  if (node && typeof node === "object") {
    for (const val of Object.values(node)) collectAssetPaths(val, out);
  }
}

if (existsSync(manifestPath)) {
  const manifest = readJson("apps/mobile/assets/manifest.json");
  if (manifest) {
    if ("sprites" in manifest && Array.isArray(manifest.sprites) && manifest.sprites.length > 0) {
      fail("apps/mobile/assets/manifest.json must not define Flappy/legacy sprites");
    }
    const assetPaths = [];
    collectAssetPaths(manifest, assetPaths);
    const uniquePaths = [...new Set(assetPaths)];
    if (uniquePaths.length === 0) {
      fail("apps/mobile/assets/manifest.json lists zero asset files");
    }
    for (const rawAssetPath of uniquePaths) {
      if (rawAssetPath.includes("sprites/") || /flappy/i.test(rawAssetPath)) {
        fail(`Forbidden asset path in manifest.json: ${rawAssetPath}`);
        continue;
      }
      const normalized = rawAssetPath.startsWith("assets/")
        ? rawAssetPath
        : `assets/${rawAssetPath.replace(/^\/+/, "")}`;
      const diskPath = resolve(root, "apps/mobile", normalized);
      if (!existsSync(diskPath)) {
        fail(
          `Missing asset referenced in manifest.json: apps/mobile/${normalized}`
        );
        continue;
      }
      const buf = readFileSync(diskPath);
      if (buf.length === 0) {
        fail(`Empty asset file: apps/mobile/${normalized}`);
        continue;
      }
      const ext = extname(diskPath).toLowerCase();
      if (ext === ".png") {
        if (
          buf.length < 8 ||
          buf[0] !== 0x89 ||
          buf[1] !== 0x50 ||
          buf[2] !== 0x4e ||
          buf[3] !== 0x47
        ) {
          fail(`Invalid PNG magic bytes in apps/mobile/${normalized}`);
        }
      } else if (ext === ".svg") {
        const text = buf.toString("utf8");
        if (!text.includes("<svg") || !text.includes("</svg>")) {
          fail(`Invalid SVG markup in apps/mobile/${normalized}`);
        }
      } else if (ext === ".json") {
        try {
          const lottie = JSON.parse(buf.toString("utf8"));
          const requiredKeys = ["v", "fr", "ip", "op", "w", "h", "layers"];
          for (const k of requiredKeys) {
            if (!(k in lottie)) {
              fail(`Lottie JSON missing "${k}" in apps/mobile/${normalized}`);
            }
          }
          if (!Array.isArray(lottie.layers)) {
            fail(
              `Lottie JSON "layers" must be an array in apps/mobile/${normalized}`
            );
          }
        } catch (err) {
          fail(
            `Invalid Lottie JSON in apps/mobile/${normalized}: ${err.message}`
          );
        }
      } else if (ext === ".wav") {
        if (
          buf.length < 12 ||
          buf.subarray(0, 4).toString("ascii") !== "RIFF" ||
          buf.subarray(8, 12).toString("ascii") !== "WAVE"
        ) {
          fail(`Invalid WAV RIFF/WAVE header in apps/mobile/${normalized}`);
        }
      } else if (ext === ".ogg") {
        if (
          buf.length < 4 ||
          buf.subarray(0, 4).toString("ascii") !== "OggS"
        ) {
          fail(`Invalid OGG OggS header in apps/mobile/${normalized}`);
        }
      } else if (ext === ".riv") {
        if (
          buf.length < 4 ||
          buf.subarray(0, 4).toString("ascii") !== "RIVE"
        ) {
          fail(`Invalid Rive RIVE header in apps/mobile/${normalized}`);
        }
      }
    }
    pass(`Mobile asset manifest (${uniquePaths.length} validated assets)`);
  }
} else if (strict) {
  fail("Missing apps/mobile/assets/manifest.json (required in --strict)");
}

// 8. Global policy scans: zero generic emojis, zero Flappy Cat, zero poke-iring-v2, zero RealGoodStudent
const scanTargets = [
  resolve(root, "packages"),
  resolve(root, "firebase"),
  resolve(root, "docs"),
  resolve(root, "scripts"),
  resolve(root, "README.md"),
  resolve(root, "AGENTS.md"),
  resolve(root, ".github/workflows"),
  resolve(root, "apps/mobile/lib"),
  resolve(root, "apps/mobile/web"),
  resolve(root, "apps/mobile/android"),
  resolve(root, "apps/mobile/test"),
  resolve(root, "apps/mobile/pubspec.yaml"),
  resolve(root, "apps/admin/src"),
  resolve(root, "apps/download"),
];

const textExtensions = new Set([
  ".json",
  ".md",
  ".yml",
  ".yaml",
  ".dart",
  ".ts",
  ".tsx",
  ".css",
  ".mjs",
  ".js",
  ".html",
  ".kt",
  ".xml",
  ".gradle",
  ".kts",
  ".sh",
  ".rules",
]);

let scannedTextFiles = 0;
for (const target of scanTargets) {
  if (!existsSync(target)) continue;
  const stat = statSync(target);
  const files = stat.isDirectory()
    ? walkFiles(target, textExtensions)
    : [target];
  for (const file of files) {
    scannedTextFiles++;
    const rel = relative(root, file);
    const content = readFileSync(file, "utf8");
    const lines = content.split(/\r?\n/);

    for (let i = 0; i < lines.length; i++) {
      const m = lines[i].match(EMOJI_RE);
      if (m) {
        fail(`Disallowed emoji/symbol "${m[0]}" in ${rel}:${i + 1}`);
      }
    }

    if (rel === "scripts/verify-contracts.mjs") {
      continue;
    }

    if (/flappy/i.test(content)) {
      fail(`Forbidden Flappy Cat reference found in ${rel}`);
    }
    if (content.includes("poke-iring-v2")) {
      fail(`Forbidden poke-iring-v2 reference found in ${rel}`);
    }
    if (/RealGoodStudent/i.test(content)) {
      fail(`Forbidden RealGoodStudent identity found in ${rel}`);
    }
  }
}
pass(`Policy & emoji scan (${scannedTextFiles} files)`);

if (errors.length > 0) {
  console.error(`Contract verification failed (${errors.length} issue(s)):`);
  for (const err of errors) {
    console.error(`- ${err}`);
  }
  process.exit(1);
}

console.log(
  `Contract verification passed (${strict ? "strict" : "incremental"} mode): ${checks.join("; ")}.`
);
