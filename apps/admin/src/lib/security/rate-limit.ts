import "server-only";
import { headers } from "next/headers";
import { verifyAdminSession, type AdminUser } from "@/lib/security/auth-guard";

export type RateLimitBucket = "read" | "mutation" | "upload" | "vision";

export interface GuardResult {
  ok: boolean;
  status: number;
  error?: string;
  clientIp: string;
  user?: AdminUser;
}

interface RateWindowEntry {
  timestamps: number[];
}

const BUCKET_LIMITS: Record<
  RateLimitBucket,
  { maxRequests: number; windowMs: number }
> = {
  read: { maxRequests: 120, windowMs: 60_000 },
  mutation: { maxRequests: 30, windowMs: 60_000 },
  upload: { maxRequests: 12, windowMs: 60_000 },
  vision: { maxRequests: 20, windowMs: 60_000 },
};

const MAX_TRACKED_KEYS = 1000;
const rateLimitStore = new Map<string, RateWindowEntry>();

function pruneStore(now: number, maxWindowMs: number): void {
  if (rateLimitStore.size < MAX_TRACKED_KEYS) return;
  for (const [key, entry] of rateLimitStore.entries()) {
    const active = entry.timestamps.filter((t) => now - t < maxWindowMs);
    if (active.length === 0) {
      rateLimitStore.delete(key);
    } else {
      entry.timestamps = active;
    }
  }
}

export function checkIpRateLimit(
  clientIp: string,
  bucket: RateLimitBucket
): { allowed: boolean; remaining: number; retryAfterSeconds: number } {
  const now = Date.now();
  const { maxRequests, windowMs } = BUCKET_LIMITS[bucket];
  pruneStore(now, windowMs);

  const key = `${bucket}:${clientIp}`;
  const existing = rateLimitStore.get(key);
  const recent = existing
    ? existing.timestamps.filter((t) => now - t < windowMs)
    : [];

  if (recent.length >= maxRequests) {
    rateLimitStore.set(key, { timestamps: recent });
    const oldest = recent[0] ?? now;
    const retryAfterSeconds = Math.max(
      1,
      Math.ceil((windowMs - (now - oldest)) / 1000)
    );
    return { allowed: false, remaining: 0, retryAfterSeconds };
  }

  recent.push(now);
  rateLimitStore.set(key, { timestamps: recent });
  return {
    allowed: true,
    remaining: Math.max(0, maxRequests - recent.length),
    retryAfterSeconds: 0,
  };
}

export function extractClientIpFromHeaders(hdrs: Headers): string {
  const forwardedFor = hdrs.get("x-forwarded-for");
  return (
    (forwardedFor ? forwardedFor.split(",")[0]?.trim() : null) ||
    hdrs.get("x-real-ip")?.trim() ||
    "local"
  );
}

function extractHost(urlOrOrigin: string): string | null {
  try {
    return new URL(urlOrOrigin).host.toLowerCase();
  } catch {
    return null;
  }
}

export async function guardRequest(
  bucket: RateLimitBucket,
  requestHeaders?: Headers
): Promise<GuardResult> {
  let hdrs: Headers | null = requestHeaders ?? null;
  if (!hdrs) {
    try {
      hdrs = await headers();
    } catch {
      hdrs = null;
    }
  }

  if (!hdrs) {
    return { ok: true, status: 200, clientIp: "server-internal" };
  }

  const clientIp = extractClientIpFromHeaders(hdrs);
  let verifiedUser: AdminUser | undefined;

  if (bucket === "mutation" || bucket === "upload") {
    const session = await verifyAdminSession();
    if (!session.ok) {
      return {
        ok: false,
        status: 403,
        error: session.error || "Forbidden: Admin privileges required.",
        clientIp,
      };
    }
    verifiedUser = session.user;

    const expectedHost = (
      hdrs.get("x-forwarded-host") ||
      hdrs.get("host") ||
      ""
    )
      .split(",")[0]
      .trim()
      .toLowerCase();

    const origin = hdrs.get("origin");
    const referer = hdrs.get("referer");
    const sourceHost = origin
      ? extractHost(origin)
      : referer
        ? extractHost(referer)
        : null;

    const configuredSecret = process.env.ADMIN_ACTION_SECRET?.trim();
    const providedSecret = hdrs.get("x-admin-action-secret")?.trim();

    if (configuredSecret && providedSecret) {
      if (providedSecret !== configuredSecret) {
        return {
          ok: false,
          status: 401,
          error: "Invalid request verification token.",
          clientIp,
        };
      }
    } else if (expectedHost && sourceHost && sourceHost !== expectedHost) {
      return {
        ok: false,
        status: 403,
        error: "Forbidden: untrusted request origin.",
        clientIp,
      };
    }
  }

  const limit = checkIpRateLimit(clientIp, bucket);
  if (!limit.allowed) {
    return {
      ok: false,
      status: 429,
      error: `Rate limit exceeded. Retry in ${limit.retryAfterSeconds}s.`,
      clientIp,
    };
  }

  return { ok: true, status: 200, clientIp, user: verifiedUser };
}
