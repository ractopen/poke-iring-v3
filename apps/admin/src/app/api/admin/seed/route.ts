import { NextResponse } from "next/server";
import { seedV3BaselineData } from "@/lib/admin/v3-store";
import { guardRequest } from "@/lib/security/rate-limit";

export async function POST(request: Request) {
  const guard = await guardRequest("mutation", request.headers);
  if (!guard.ok || !guard.user) {
    return NextResponse.json(
      { ok: false, error: guard.error || "Unauthorized." },
      { status: guard.status }
    );
  }

  try {
    const body = (await request.json().catch(() => ({}))) as Record<
      string,
      unknown
    >;
    const result = await seedV3BaselineData(
      {
        seedConfigAndSeason: body.seedConfigAndSeason !== false,
        seedTerritories: body.seedTerritories !== false,
        seedQuests: body.seedQuests !== false,
        seedDexAndAchievements: body.seedDexAndAchievements !== false,
        seedStarterEvents: body.seedStarterEvents !== false,
        seedSampleSightingAndStory: body.seedSampleSightingAndStory === true,
      },
      guard.user
    );

    return NextResponse.json({ ok: true, ...result });
  } catch (error) {
    return NextResponse.json(
      {
        ok: false,
        error:
          error instanceof Error ? error.message : "Failed to seed v3 baseline.",
      },
      { status: 500 }
    );
  }
}
