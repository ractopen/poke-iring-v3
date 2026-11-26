import "server-only";

export const ADMIN_SESSION_COOKIE = "poke_iring_v3_admin_session" as const;

export interface AdminUser {
  uid: string;
  email: string;
  name?: string;
}

export interface AuthVerificationResult {
  ok: boolean;
  user?: AdminUser;
  dryRun?: boolean;
  error?: string;
}

export function isExactAllowlistAdminEmail(email?: string | null): boolean {
  if (!email) return false;
  const normalized = email.trim().toLowerCase();
  return (
    normalized === "admin@pokeiring.app" ||
    normalized === "admin@iring.ph" ||
    normalized === "ractenopen@gmail.com"
  );
}

export function isAdminDomainEmail(email?: string | null): boolean {
  if (!email) return false;
  const normalized = email.trim().toLowerCase();
  return (
    normalized.endsWith("@iring.ph") ||
    normalized.endsWith("@admin.pokeiring.com")
  );
}

export function isAdminEmail(email?: string | null): boolean {
  return isExactAllowlistAdminEmail(email) || isAdminDomainEmail(email);
}

export function hasAdminPrivileges(decoded: {
  admin?: unknown;
  role?: unknown;
  email?: string;
  email_verified?: boolean;
}): boolean {
  const hasAdminClaim = Boolean(
    decoded.admin === true || decoded.role === "admin"
  );
  const email = (decoded.email || "").trim().toLowerCase();
  const isExactAllowlist = isExactAllowlistAdminEmail(email);
  const isVerifiedDomainAdmin =
    decoded.email_verified === true && isAdminDomainEmail(email);

  return hasAdminClaim || isExactAllowlist || isVerifiedDomainAdmin;
}

export async function verifyAdminSession(): Promise<AuthVerificationResult> {
  const [{ cookies }, { getAdminAuth, isFirebaseAdminConfigured }] =
    await Promise.all([
      import("next/headers"),
      import("@/lib/firebase/admin"),
    ]);

  const cookieStore = await cookies();
  const sessionCookie = cookieStore.get(ADMIN_SESSION_COOKIE)?.value;
  const isProduction = process.env.NODE_ENV === "production";

  if (!sessionCookie) {
    if (!isProduction && !isFirebaseAdminConfigured()) {
      return {
        ok: true,
        dryRun: true,
        user: {
          uid: "local-dry-run-admin",
          email: "admin@pokeiring.app",
          name: "Local Dry-Run Admin",
        },
      };
    }
    return { ok: false, error: "Authentication required. Please log in." };
  }

  const adminAuth = await getAdminAuth();
  if (!isFirebaseAdminConfigured() || !adminAuth) {
    if (!isProduction) {
      return {
        ok: true,
        dryRun: true,
        user: {
          uid: "local-dry-run-admin",
          email: "admin@pokeiring.app",
          name: "Local Dry-Run Admin",
        },
      };
    }
    return {
      ok: false,
      error: "Server authentication is not configured.",
    };
  }

  try {
    const decoded = await adminAuth.verifySessionCookie(sessionCookie, true);
    if (!hasAdminPrivileges(decoded)) {
      return {
        ok: false,
        error:
          "Forbidden: Account lacks verified administrative privileges.",
      };
    }

    return {
      ok: true,
      user: {
        uid: decoded.uid,
        email: decoded.email || "",
        name: decoded.name,
      },
    };
  } catch (err) {
    return {
      ok: false,
      error: err instanceof Error ? err.message : "Invalid or expired session.",
    };
  }
}
