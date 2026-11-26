import { NextResponse } from "next/server";
import { saveEventRecord, writeModerationLog } from "@/lib/admin/v3-store";
import {
  isTestOrSeedDoc,
  V3_COLLECTIONS,
} from "@/lib/contracts/v3_collections";
import { getAdminDb, isFirebaseAdminConfigured } from "@/lib/firebase/admin";
import { guardRequest } from "@/lib/security/rate-limit";
import {
  stripControlChars,
  validateAppConfigUpdates,
  validateDocId,
  validateEventInput,
} from "@/lib/security/validators";

type ActionPayload =
  | { type: "update_config"; payload: unknown }
  | { type: "upsert_event"; payload: unknown }
  | { type: "toggle_event"; id: unknown; isActive: unknown }
  | { type: "delete_event"; id: unknown }
  | {
      type: "upsert_territory";
      docId?: unknown;
      city: unknown;
      province: unknown;
      region: unknown;
      barangays: unknown;
    }
  | { type: "delete_territory"; id: unknown }
  | {
      type: "resolve_flag";
      id: unknown;
      status: unknown;
      resolutionNote?: unknown;
    }
  | { type: "delete_sighting"; id: unknown; reason?: unknown }
  | { type: "delete_story"; id: unknown; reason?: unknown }
  | {
      type: "set_user_status";
      uid: unknown;
      status: unknown;
      reason?: unknown;
      suspendDays?: unknown;
    }
  | { type: "upsert_quest"; payload: unknown }
  | { type: "delete_quest"; id: unknown }
  | { type: "upsert_season"; payload: unknown }
  | { type: "purge_seed_docs"; collection: unknown };

export async function POST(request: Request) {
  const guard = await guardRequest("mutation", request.headers);
  if (!guard.ok || !guard.user) {
    return NextResponse.json(
      { ok: false, error: guard.error || "Unauthorized." },
      { status: guard.status }
    );
  }

  let body: ActionPayload;
  try {
    body = (await request.json()) as ActionPayload;
  } catch {
    return NextResponse.json(
      { ok: false, error: "Invalid JSON body." },
      { status: 400 }
    );
  }

  const db = getAdminDb();
  const isDryRun = !db || !isFirebaseAdminConfigured();

  try {
    switch (body.type) {
      case "update_config": {
        const parsed = validateAppConfigUpdates(body.payload);
        if (!parsed.ok) {
          return NextResponse.json(
            { ok: false, error: parsed.error },
            { status: 400 }
          );
        }
        const updateDoc = {
          ...parsed.data,
          updatedAt: new Date().toISOString(),
          updatedBy: guard.user.email,
        };
        if (isDryRun) {
          return NextResponse.json({
            ok: true,
            dryRun: true,
            config: updateDoc,
          });
        }
        await db
          .collection(V3_COLLECTIONS.appConfig)
          .doc("global")
          .set(updateDoc, { merge: true });
        await writeModerationLog({
          actor: guard.user,
          action: "update_app_config",
          targetCollection: V3_COLLECTIONS.appConfig,
          targetId: "global",
          details: JSON.stringify(parsed.data),
        });
        return NextResponse.json({
          ok: true,
          dryRun: false,
          config: updateDoc,
        });
      }

      case "upsert_event": {
        const parsed = validateEventInput(body.payload);
        if (!parsed.ok) {
          return NextResponse.json(
            { ok: false, error: parsed.error },
            { status: 400 }
          );
        }
        const saved = await saveEventRecord(parsed.data, guard.user);
        return NextResponse.json({ ok: true, ...saved });
      }

      case "toggle_event": {
        const idCheck = validateDocId(body.id, "Event ID");
        if (!idCheck.ok) {
          return NextResponse.json(
            { ok: false, error: idCheck.error },
            { status: 400 }
          );
        }
        const isActive = Boolean(body.isActive);
        if (isDryRun) {
          return NextResponse.json({
            ok: true,
            dryRun: true,
            id: idCheck.data,
            isActive,
          });
        }
        await db
          .collection(V3_COLLECTIONS.events)
          .doc(idCheck.data)
          .set(
            { isActive, updatedAt: new Date().toISOString() },
            { merge: true }
          );
        await writeModerationLog({
          actor: guard.user,
          action: "toggle_event",
          targetCollection: V3_COLLECTIONS.events,
          targetId: idCheck.data,
          details: `isActive=${isActive}`,
        });
        return NextResponse.json({ ok: true, dryRun: false });
      }

      case "delete_event": {
        const idCheck = validateDocId(body.id, "Event ID");
        if (!idCheck.ok) {
          return NextResponse.json(
            { ok: false, error: idCheck.error },
            { status: 400 }
          );
        }
        if (isDryRun) {
          return NextResponse.json({
            ok: true,
            dryRun: true,
            id: idCheck.data,
          });
        }
        await db.collection(V3_COLLECTIONS.events).doc(idCheck.data).delete();
        await writeModerationLog({
          actor: guard.user,
          action: "delete_event",
          targetCollection: V3_COLLECTIONS.events,
          targetId: idCheck.data,
          details: "Removed event document",
        });
        return NextResponse.json({ ok: true, dryRun: false });
      }

      case "upsert_territory": {
        const city =
          typeof body.city === "string" ? stripControlChars(body.city) : "";
        const province =
          typeof body.province === "string"
            ? stripControlChars(body.province)
            : "";
        const region =
          typeof body.region === "string" ? stripControlChars(body.region) : "";
        if (city.length < 2 || province.length < 2 || region.length < 2) {
          return NextResponse.json(
            { ok: false, error: "City, province, and region are required." },
            { status: 400 }
          );
        }
        const barangays = Array.isArray(body.barangays)
          ? body.barangays
              .map((b) => (typeof b === "string" ? stripControlChars(b) : ""))
              .filter(Boolean)
          : [];
        let docId: string;
        if (
          body.docId !== undefined &&
          body.docId !== null &&
          body.docId !== ""
        ) {
          const idCheck = validateDocId(body.docId, "Territory ID");
          if (!idCheck.ok) {
            return NextResponse.json(
              { ok: false, error: idCheck.error },
              { status: 400 }
            );
          }
          docId = idCheck.data;
        } else {
          const generated = city
            .toLowerCase()
            .replace(/[^a-z0-9]+/g, "-")
            .replace(/^-|-$/g, "");
          const idCheck = validateDocId(generated, "Territory ID");
          if (!idCheck.ok) {
            return NextResponse.json(
              { ok: false, error: idCheck.error },
              { status: 400 }
            );
          }
          docId = idCheck.data;
        }
        const docData = { docId, city, province, region, barangays };
        if (isDryRun) {
          return NextResponse.json({
            ok: true,
            dryRun: true,
            territory: docData,
          });
        }
        await db
          .collection(V3_COLLECTIONS.territories)
          .doc(docId)
          .set(docData, { merge: true });
        await writeModerationLog({
          actor: guard.user,
          action: "upsert_territory",
          targetCollection: V3_COLLECTIONS.territories,
          targetId: docId,
          details: `${city} (${barangays.length} barangays)`,
        });
        return NextResponse.json({
          ok: true,
          dryRun: false,
          territory: docData,
        });
      }

      case "delete_territory": {
        const idCheck = validateDocId(body.id, "Territory ID");
        if (!idCheck.ok) {
          return NextResponse.json(
            { ok: false, error: idCheck.error },
            { status: 400 }
          );
        }
        if (isDryRun) {
          return NextResponse.json({ ok: true, dryRun: true });
        }
        await db
          .collection(V3_COLLECTIONS.territories)
          .doc(idCheck.data)
          .delete();
        await writeModerationLog({
          actor: guard.user,
          action: "delete_territory",
          targetCollection: V3_COLLECTIONS.territories,
          targetId: idCheck.data,
          details: "Removed territory",
        });
        return NextResponse.json({ ok: true, dryRun: false });
      }

      case "resolve_flag": {
        const idCheck = validateDocId(body.id, "Flag ID");
        if (!idCheck.ok) {
          return NextResponse.json(
            { ok: false, error: idCheck.error },
            { status: 400 }
          );
        }
        const status =
          body.status === "resolved" || body.status === "dismissed"
            ? body.status
            : "resolved";
        const note =
          typeof body.resolutionNote === "string"
            ? stripControlChars(body.resolutionNote)
            : "";
        if (isDryRun) {
          return NextResponse.json({ ok: true, dryRun: true });
        }
        await db
          .collection(V3_COLLECTIONS.moderationFlags)
          .doc(idCheck.data)
          .set(
            {
              status,
              resolutionNote: note,
              resolvedBy: guard.user.email,
              resolvedAt: new Date().toISOString(),
            },
            { merge: true }
          );
        await writeModerationLog({
          actor: guard.user,
          action: "resolve_flag",
          targetCollection: V3_COLLECTIONS.moderationFlags,
          targetId: idCheck.data,
          details: `${status}${note ? `: ${note}` : ""}`,
        });
        return NextResponse.json({ ok: true, dryRun: false });
      }

      case "delete_sighting": {
        const idCheck = validateDocId(body.id, "Sighting ID");
        if (!idCheck.ok) {
          return NextResponse.json(
            { ok: false, error: idCheck.error },
            { status: 400 }
          );
        }
        const reason =
          typeof body.reason === "string"
            ? stripControlChars(body.reason)
            : "Removed by moderator";
        if (isDryRun) {
          return NextResponse.json({ ok: true, dryRun: true });
        }
        const batch = db.batch();
        batch.delete(db.collection(V3_COLLECTIONS.sightings).doc(idCheck.data));
        batch.delete(
          db.collection(V3_COLLECTIONS.liveSightings).doc(idCheck.data)
        );
        await batch.commit();
        await writeModerationLog({
          actor: guard.user,
          action: "delete_sighting",
          targetCollection: V3_COLLECTIONS.sightings,
          targetId: idCheck.data,
          details: `Deleted sighting and synced v3_live_sightings (${reason})`,
        });
        return NextResponse.json({ ok: true, dryRun: false });
      }

      case "delete_story": {
        const idCheck = validateDocId(body.id, "Story ID");
        if (!idCheck.ok) {
          return NextResponse.json(
            { ok: false, error: idCheck.error },
            { status: 400 }
          );
        }
        const reason =
          typeof body.reason === "string"
            ? stripControlChars(body.reason)
            : "Removed by moderator";
        if (isDryRun) {
          return NextResponse.json({ ok: true, dryRun: true });
        }
        await db.collection(V3_COLLECTIONS.stories).doc(idCheck.data).delete();
        await writeModerationLog({
          actor: guard.user,
          action: "delete_story",
          targetCollection: V3_COLLECTIONS.stories,
          targetId: idCheck.data,
          details: reason,
        });
        return NextResponse.json({ ok: true, dryRun: false });
      }

      case "set_user_status": {
        const idCheck = validateDocId(body.uid, "User ID");
        if (!idCheck.ok) {
          return NextResponse.json(
            { ok: false, error: idCheck.error },
            { status: 400 }
          );
        }
        const status =
          body.status === "banned" ||
          body.status === "suspended" ||
          body.status === "active"
            ? body.status
            : "active";
        const reason =
          typeof body.reason === "string" ? stripControlChars(body.reason) : "";
        const suspendDays = Number(body.suspendDays ?? 7);
        const suspendedUntil =
          status === "suspended"
            ? new Date(
                Date.now() + Math.max(1, suspendDays) * 24 * 3600 * 1000
              ).toISOString()
            : null;

        if (isDryRun) {
          return NextResponse.json({ ok: true, dryRun: true });
        }
        await db
          .collection(V3_COLLECTIONS.users)
          .doc(idCheck.data)
          .set(
            {
              status,
              suspensionReason:
                status === "active" ? null : reason || "Admin action",
              suspendedUntil,
              updatedAt: new Date().toISOString(),
            },
            { merge: true }
          );
        await writeModerationLog({
          actor: guard.user,
          action: `user_status_${status}`,
          targetCollection: V3_COLLECTIONS.users,
          targetId: idCheck.data,
          details: reason || status,
        });
        return NextResponse.json({ ok: true, dryRun: false });
      }

      case "upsert_quest": {
        const raw = (body.payload ?? {}) as Record<string, unknown>;
        const idCheck = validateDocId(
          raw.id || `quest_${Date.now().toString(36)}`,
          "Quest ID"
        );
        if (!idCheck.ok) {
          return NextResponse.json(
            { ok: false, error: idCheck.error },
            { status: 400 }
          );
        }
        const title =
          typeof raw.title === "string" ? stripControlChars(raw.title) : "";
        const description =
          typeof raw.description === "string"
            ? stripControlChars(raw.description)
            : "";
        if (title.length < 3 || description.length < 5) {
          return NextResponse.json(
            { ok: false, error: "Quest title and description are required." },
            { status: 400 }
          );
        }
        const questDoc = {
          id: idCheck.data,
          title,
          description,
          category: raw.category === "weekly" ? "weekly" : "daily",
          type: typeof raw.type === "string" ? raw.type : "scanCat",
          targetValue: Math.max(1, Number(raw.targetValue ?? 1)),
          rewardPawPoints: Math.max(10, Number(raw.rewardPawPoints ?? 50)),
          targetBreed:
            typeof raw.targetBreed === "string" && raw.targetBreed.trim()
              ? raw.targetBreed.trim()
              : null,
          isActive: raw.isActive !== false,
          weight: Math.max(1, Number(raw.weight ?? 10)),
        };
        if (isDryRun) {
          return NextResponse.json({ ok: true, dryRun: true, quest: questDoc });
        }
        await db
          .collection(V3_COLLECTIONS.questPool)
          .doc(idCheck.data)
          .set(questDoc, { merge: true });
        await writeModerationLog({
          actor: guard.user,
          action: "upsert_quest",
          targetCollection: V3_COLLECTIONS.questPool,
          targetId: idCheck.data,
          details: title,
        });
        return NextResponse.json({ ok: true, dryRun: false, quest: questDoc });
      }

      case "delete_quest": {
        const idCheck = validateDocId(body.id, "Quest ID");
        if (!idCheck.ok) {
          return NextResponse.json(
            { ok: false, error: idCheck.error },
            { status: 400 }
          );
        }
        if (isDryRun) {
          return NextResponse.json({ ok: true, dryRun: true });
        }
        await db
          .collection(V3_COLLECTIONS.questPool)
          .doc(idCheck.data)
          .delete();
        await writeModerationLog({
          actor: guard.user,
          action: "delete_quest",
          targetCollection: V3_COLLECTIONS.questPool,
          targetId: idCheck.data,
          details: "Removed quest template",
        });
        return NextResponse.json({ ok: true, dryRun: false });
      }

      case "upsert_season": {
        const raw = (body.payload ?? {}) as Record<string, unknown>;
        const idCheck = validateDocId(
          raw.id || `season_${Date.now().toString(36)}`,
          "Season ID"
        );
        if (!idCheck.ok) {
          return NextResponse.json(
            { ok: false, error: idCheck.error },
            { status: 400 }
          );
        }
        const title =
          typeof raw.title === "string" ? stripControlChars(raw.title) : "";
        if (title.length < 3) {
          return NextResponse.json(
            { ok: false, error: "Season title is required." },
            { status: 400 }
          );
        }
        const seasonDoc = {
          id: idCheck.data,
          number: Math.max(1, Number(raw.number ?? 1)),
          title,
          description:
            typeof raw.description === "string"
              ? stripControlChars(raw.description)
              : "",
          startsAt:
            typeof raw.startsAt === "string" && raw.startsAt
              ? raw.startsAt
              : new Date().toISOString(),
          endsAt:
            typeof raw.endsAt === "string" && raw.endsAt
              ? raw.endsAt
              : new Date(Date.now() + 30 * 24 * 3600 * 1000).toISOString(),
          status: raw.status === "ended" ? "ended" : "active",
        };
        if (isDryRun) {
          return NextResponse.json({
            ok: true,
            dryRun: true,
            season: seasonDoc,
          });
        }
        await db
          .collection(V3_COLLECTIONS.seasons)
          .doc(idCheck.data)
          .set(seasonDoc, { merge: true });
        await writeModerationLog({
          actor: guard.user,
          action: "upsert_season",
          targetCollection: V3_COLLECTIONS.seasons,
          targetId: idCheck.data,
          details: `${title} (${seasonDoc.status})`,
        });
        return NextResponse.json({
          ok: true,
          dryRun: false,
          season: seasonDoc,
        });
      }

      case "purge_seed_docs": {
        const collection =
          typeof body.collection === "string" ? body.collection : "";
        const allowedCollections = new Set<string>(
          Object.values(V3_COLLECTIONS)
        );
        if (!allowedCollections.has(collection)) {
          return NextResponse.json(
            {
              ok: false,
              error: "Only v3_* collections can be inspected or purged.",
            },
            { status: 400 }
          );
        }
        if (isDryRun) {
          return NextResponse.json({ ok: true, dryRun: true, purged: 0 });
        }
        const snap = await db.collection(collection).limit(200).get();
        const batch = db.batch();
        let purged = 0;
        for (const docSnap of snap.docs) {
          if (
            isTestOrSeedDoc(
              docSnap.id,
              docSnap.data() as Record<string, unknown>
            )
          ) {
            batch.delete(docSnap.ref);
            purged += 1;
          }
        }
        if (purged > 0) {
          await batch.commit();
        }
        await writeModerationLog({
          actor: guard.user,
          action: "purge_seed_docs",
          targetCollection: collection,
          targetId: "seed_records",
          details: `Purged ${purged} seed/mock docs`,
        });
        return NextResponse.json({ ok: true, dryRun: false, purged });
      }

      default:
        return NextResponse.json(
          { ok: false, error: "Unsupported action type." },
          { status: 400 }
        );
    }
  } catch (error) {
    return NextResponse.json(
      {
        ok: false,
        error:
          error instanceof Error ? error.message : "Failed to execute action.",
      },
      { status: 500 }
    );
  }
}
