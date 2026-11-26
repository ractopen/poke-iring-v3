import { NextResponse } from "next/server";
import {
  getAdminAuth,
  getFirebaseAdminDiagnostics,
  isFirebaseAdminConfigured,
} from "@/lib/firebase/admin";
import {
  ADMIN_SESSION_COOKIE,
  hasAdminPrivileges,
} from "@/lib/security/auth-guard";

const SESSION_DURATION_MS = 1000 * 60 * 60 * 24 * 5;

export async function POST(request: Request) {
  try {
    const body = (await request.json()) as { idToken?: unknown };
    const idToken =
      typeof body.idToken === "string" ? body.idToken.trim() : "";

    if (!idToken) {
      return NextResponse.json(
        { error: "Missing Firebase ID token." },
        { status: 400 }
      );
    }

    const adminAuth = await getAdminAuth();
    if (!isFirebaseAdminConfigured() || !adminAuth) {
      const diag = getFirebaseAdminDiagnostics();
      const missingText =
        diag.missingVars.length > 0
          ? ` Missing: ${diag.missingVars.join(", ")}.`
          : "";
      return NextResponse.json(
        {
          error: `Firebase Admin SDK is not configured on the server.${missingText}`,
        },
        { status: 503 }
      );
    }

    const decoded = await adminAuth.verifyIdToken(idToken, true);
    if (!hasAdminPrivileges(decoded)) {
      return NextResponse.json(
        {
          error:
            "Forbidden: Account lacks verified administrative privileges.",
        },
        { status: 403 }
      );
    }

    const sessionCookie = await adminAuth.createSessionCookie(idToken, {
      expiresIn: SESSION_DURATION_MS,
    });

    const response = NextResponse.json({
      ok: true,
      user: {
        uid: decoded.uid,
        email: decoded.email || "",
        name: decoded.name || "",
      },
    });
    response.cookies.set(ADMIN_SESSION_COOKIE, sessionCookie, {
      httpOnly: true,
      secure: process.env.NODE_ENV === "production",
      sameSite: "lax",
      maxAge: Math.floor(SESSION_DURATION_MS / 1000),
      path: "/",
    });
    return response;
  } catch (error) {
    const errMsg = error instanceof Error ? error.message : String(error);
    return NextResponse.json(
      { error: `Authentication failed: ${errMsg}` },
      { status: 401 }
    );
  }
}

export async function DELETE() {
  const response = NextResponse.json({ ok: true });
  response.cookies.delete(ADMIN_SESSION_COOKIE);
  return response;
}
