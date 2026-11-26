import "server-only";
import {
  cert,
  getApp,
  getApps,
  initializeApp,
  type App,
} from "firebase-admin/app";
import type { Auth } from "firebase-admin/auth";
import { getFirestore, type Firestore } from "firebase-admin/firestore";

function stripWrappingQuotes(value?: string): string | undefined {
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

function formatPrivateKey(key?: string): string | undefined {
  if (!key) return undefined;
  let formatted = key.trim();

  if (formatted.startsWith("{")) {
    try {
      const parsed = JSON.parse(formatted) as { private_key?: string };
      if (typeof parsed.private_key === "string") {
        formatted = parsed.private_key.trim();
      }
    } catch {
      // Continue PEM normalization
    }
  }

  while (
    (formatted.startsWith('"') && formatted.endsWith('"')) ||
    (formatted.startsWith("'") && formatted.endsWith("'"))
  ) {
    formatted = formatted.slice(1, -1).trim();
  }

  if (formatted.endsWith(",")) {
    formatted = formatted.slice(0, -1).trim();
    while (
      (formatted.startsWith('"') && formatted.endsWith('"')) ||
      (formatted.startsWith("'") && formatted.endsWith("'"))
    ) {
      formatted = formatted.slice(1, -1).trim();
    }
  }

  formatted = formatted
    .replace(/\\\\n/g, "\n")
    .replace(/\\n/g, "\n")
    .replace(/\r\n/g, "\n")
    .replace(/\r/g, "\n")
    .trim();

  const pemMatch = formatted.match(
    /-----BEGIN ([A-Z0-9 ]+)-----([\s\S]*?)-----END \1-----/
  );
  if (pemMatch) {
    const label = pemMatch[1].trim();
    const base64Body = pemMatch[2].replace(/\s+/g, "");
    const wrappedBody = base64Body.match(/.{1,64}/g)?.join("\n") ?? base64Body;
    return `-----BEGIN ${label}-----\n${wrappedBody}\n-----END ${label}-----\n`;
  }

  const compact = formatted.replace(/\s+/g, "");
  if (/^[A-Za-z0-9+/=]{256,}$/.test(compact)) {
    const wrappedBody = compact.match(/.{1,64}/g)?.join("\n") ?? compact;
    return `-----BEGIN PRIVATE KEY-----\n${wrappedBody}\n-----END PRIVATE KEY-----\n`;
  }

  return formatted;
}

function parseServiceAccountJson(): {
  projectId?: string;
  clientEmail?: string;
  privateKey?: string;
} | null {
  const raw = process.env.FIREBASE_SERVICE_ACCOUNT_JSON?.trim();
  if (!raw) return null;
  try {
    const jsonText = raw.startsWith("{")
      ? raw
      : Buffer.from(raw, "base64").toString("utf8");
    const parsed = JSON.parse(jsonText) as {
      project_id?: string;
      client_email?: string;
      private_key?: string;
    };
    if (parsed.project_id && parsed.client_email && parsed.private_key) {
      return {
        projectId: parsed.project_id,
        clientEmail: parsed.client_email,
        privateKey: formatPrivateKey(parsed.private_key),
      };
    }
  } catch (err) {
    console.error("Failed to parse FIREBASE_SERVICE_ACCOUNT_JSON:", err);
  }
  return null;
}

export function getMissingFirebaseAdminVars(): string[] {
  if (parseServiceAccountJson()) return [];
  if (process.env.GOOGLE_APPLICATION_CREDENTIALS || process.env.K_SERVICE) {
    return [];
  }
  const missing: string[] = [];
  if (!process.env.FIREBASE_ADMIN_PROJECT_ID?.trim()) {
    missing.push("FIREBASE_ADMIN_PROJECT_ID");
  }
  if (!process.env.FIREBASE_ADMIN_CLIENT_EMAIL?.trim()) {
    missing.push("FIREBASE_ADMIN_CLIENT_EMAIL");
  }
  if (!process.env.FIREBASE_ADMIN_PRIVATE_KEY?.trim()) {
    missing.push("FIREBASE_ADMIN_PRIVATE_KEY");
  }
  return missing;
}

export function isFirebaseAdminConfigured(): boolean {
  return getMissingFirebaseAdminVars().length === 0;
}

let lastInitError: string | null = null;

export function getFirebaseAdminInitError(): string | null {
  return lastInitError;
}

function initializeFirebaseAdmin(): App | null {
  try {
    lastInitError = null;
    const existingApps = getApps();
    if (existingApps.length > 0) {
      return getApp();
    }

    const jsonCreds = parseServiceAccountJson();
    const projectId =
      stripWrappingQuotes(jsonCreds?.projectId) ||
      stripWrappingQuotes(process.env.FIREBASE_ADMIN_PROJECT_ID);
    const clientEmail =
      stripWrappingQuotes(jsonCreds?.clientEmail) ||
      stripWrappingQuotes(process.env.FIREBASE_ADMIN_CLIENT_EMAIL);
    const privateKey =
      jsonCreds?.privateKey ||
      formatPrivateKey(process.env.FIREBASE_ADMIN_PRIVATE_KEY);
    const storageBucket =
      process.env.FIREBASE_STORAGE_BUCKET?.trim() ||
      process.env.NEXT_PUBLIC_FIREBASE_STORAGE_BUCKET?.trim() ||
      (projectId
        ? `${projectId}.firebasestorage.app`
        : "poke-iring.firebasestorage.app");

    if (projectId && clientEmail && privateKey) {
      return initializeApp({
        credential: cert({
          projectId,
          clientEmail,
          privateKey,
        }),
        ...(storageBucket ? { storageBucket } : {}),
      });
    }

    if (process.env.GOOGLE_APPLICATION_CREDENTIALS || process.env.K_SERVICE) {
      return initializeApp(storageBucket ? { storageBucket } : undefined);
    }

    return null;
  } catch (error) {
    lastInitError = error instanceof Error ? error.message : String(error);
    console.error("Firebase Admin initialization error:", error);
    return null;
  }
}

let appInstance: App | null = null;

function getOrInitAdminApp(): App | null {
  if (appInstance) return appInstance;
  try {
    appInstance = initializeFirebaseAdmin();
  } catch (err) {
    console.error("Failed to initialize Firebase Admin:", err);
    appInstance = null;
  }
  return appInstance;
}

getOrInitAdminApp();

export const adminApp = appInstance;

export function getFirebaseAdminDiagnostics(): {
  configured: boolean;
  initError: string | null;
  missingVars: string[];
  pkLength: number;
  hasBeginHeader: boolean;
  hasEndFooter: boolean;
} {
  const raw = process.env.FIREBASE_ADMIN_PRIVATE_KEY ?? "";
  const formatted = formatPrivateKey(raw) ?? "";
  return {
    configured: isFirebaseAdminConfigured() && Boolean(getOrInitAdminApp()),
    initError: lastInitError,
    missingVars: getMissingFirebaseAdminVars(),
    pkLength: raw.length,
    hasBeginHeader: formatted.includes("-----BEGIN "),
    hasEndFooter: formatted.includes("-----END "),
  };
}

export async function getAdminAuth(): Promise<Auth | null> {
  const app = getOrInitAdminApp();
  if (!app) return null;
  try {
    const { getAuth } = await import("firebase-admin/auth");
    return getAuth(app);
  } catch (error) {
    lastInitError = error instanceof Error ? error.message : String(error);
    console.error("Failed to load firebase-admin/auth:", error);
    return null;
  }
}

export function getAdminDb(): Firestore | null {
  const app = getOrInitAdminApp();
  if (!app) return null;
  return getFirestore(app);
}

export const adminDb = appInstance ? getFirestore(appInstance) : null;

export async function getStorageUploadContext(): Promise<{
  bucketName: string;
  accessToken: string;
} | null> {
  const app = getOrInitAdminApp();
  if (!app || !app.options.credential) {
    return null;
  }

  const projectId =
    stripWrappingQuotes(process.env.FIREBASE_ADMIN_PROJECT_ID) || "poke-iring";
  const bucketName =
    process.env.FIREBASE_STORAGE_BUCKET?.trim() ||
    process.env.NEXT_PUBLIC_FIREBASE_STORAGE_BUCKET?.trim() ||
    `${projectId}.firebasestorage.app`;

  const tokenResult = await app.options.credential.getAccessToken();
  if (!tokenResult?.access_token) {
    return null;
  }

  return {
    bucketName,
    accessToken: tokenResult.access_token,
  };
}
