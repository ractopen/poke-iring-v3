import { NextResponse } from "next/server";
import { getAdminAuth } from "@/lib/firebase/admin";
import { guardRequest } from "@/lib/security/rate-limit";

const CORS_HEADERS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Access-Control-Allow-Headers": "Content-Type, Authorization",
};

const MODEL = process.env.GEMINI_VISION_MODEL?.trim() || "gemini-2.5-flash";
const MIN_CAT_CONFIDENCE = 0.7;
const MAX_BASE64_LENGTH = 8 * 1024 * 1024;
const ALLOWED_MIME = new Set(["image/jpeg", "image/png", "image/webp"]);

const PROMPT = `You are a strict image verifier for the Poke: Iring cat-spotting game.
Players earn real rewards, so be skeptical and never guess.

Decide whether a REAL, LIVE domestic cat (Felis catus) is clearly visible in this photo.

Set "is_cat" to false when ANY of these apply:
- No cat is visible (people, faces, selfies, dogs, other animals, objects, scenery).
- The "cat" is a drawing, cartoon, toy, plush, statue, sticker, print, or a photo of a screen/monitor.
- The image is too dark, blurry, or cropped to be sure.
- Wild big cats (lion, tiger, leopard) - only domestic cats count.

Return ONLY valid JSON with this exact structure:
{
  "is_cat": true,
  "confidence": 0.98,
  "reason": "Short explanation of what is in the image.",
  "breed": "Domestic Shorthair (Puspin)",
  "coat_pattern": "Calico",
  "dominant_color": "Orange and White",
  "rarity_multiplier": 1.4,
  "pattern_bonus_pts": 35,
  "quirk": "Majestic street guardian observing the neighborhood from a sunny brick stoop.",
  "box_2d": [180, 220, 840, 780]
}

Guidelines:
- "confidence": 0.0-1.0, your certainty that a real domestic cat is present.
- "reason": always fill this in, especially when "is_cat" is false.
- "breed": Identify the specific breed if recognizable (e.g. "Siamese", "Persian", "Bengal", "British Shorthair", "Ragdoll", "Scottish Fold", "Russian Blue", "Maine Coon", "Sphynx"). If it is a street cat or ordinary domestic shorthair/Puspin, return "Domestic Shorthair (Puspin)".
- "coat_pattern": Choose from: "Tabby", "Orange Tabby", "Calico", "Tortoiseshell", "Tuxedo", "Solid Black", "Solid White", "Solid Gray", "Bicolor", "Colorpoint", or "Rosetted".
- "rarity_multiplier": 1.0 (common), 1.2-1.5 (distinctive markings like Calico, Tuxedo), 1.6-2.0 (rare or purebred).
- "pattern_bonus_pts": 10 to 40.
- "box_2d": [ymin, xmin, ymax, xmax] integers normalized 0-1000 for the primary cat, or null if no cat.
- "quirk": one charming explorer-journal sentence about what the cat is doing (empty string if no cat).`;

function fail(status: number, error: string) {
  return NextResponse.json(
    { ok: false, error },
    { status, headers: CORS_HEADERS }
  );
}

export async function OPTIONS() {
  return new NextResponse(null, { status: 204, headers: CORS_HEADERS });
}

export async function POST(request: Request) {
  const guard = await guardRequest("vision", request.headers);
  if (!guard.ok) {
    return fail(guard.status, guard.error || "Request blocked.");
  }

  const apiKey = process.env.GEMINI_API_KEY?.trim();
  if (!apiKey) {
    return fail(503, "Vision proxy is not configured on the server.");
  }

  const authHeader = request.headers.get("authorization") || "";
  const idToken = authHeader.startsWith("Bearer ")
    ? authHeader.slice(7).trim()
    : "";
  const adminAuth = await getAdminAuth();
  if (!adminAuth && process.env.NODE_ENV === "production") {
    return fail(503, "Vision authentication service is not configured.");
  }
  if (adminAuth) {
    if (!idToken) {
      return fail(
        401,
        "Authentication required. Please sign in to verify sightings."
      );
    }
    try {
      await adminAuth.verifyIdToken(idToken);
    } catch {
      return fail(401, "Invalid or expired session. Please sign in again.");
    }
  }

  let base64Data = "";
  let mimeType = "image/jpeg";
  const contentType = request.headers.get("content-type") || "";

  try {
    if (contentType.includes("multipart/form-data")) {
      const formData = await request.formData();
      const fileEntry = formData.get("file") || formData.get("image");
      if (!(fileEntry instanceof File)) {
        return fail(400, "No image file provided in form data.");
      }
      mimeType = fileEntry.type || "image/jpeg";
      base64Data = Buffer.from(await fileEntry.arrayBuffer()).toString(
        "base64"
      );
    } else {
      const body = (await request.json()) as {
        imageBase64?: unknown;
        mimeType?: unknown;
      };
      if (typeof body.imageBase64 !== "string" || !body.imageBase64) {
        return fail(400, "Invalid payload: missing imageBase64 field.");
      }
      base64Data = body.imageBase64;
      if (typeof body.mimeType === "string") mimeType = body.mimeType;
    }
  } catch {
    return fail(400, "Failed to parse request body.");
  }

  if (!ALLOWED_MIME.has(mimeType)) mimeType = "image/jpeg";
  if (base64Data.length > MAX_BASE64_LENGTH) {
    return fail(413, "Image too large. Please use a smaller photo.");
  }

  try {
    const response = await fetch(
      `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(
        MODEL
      )}:generateContent`,
      {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          "x-goog-api-key": apiKey,
        },
        body: JSON.stringify({
          contents: [
            {
              parts: [
                { text: PROMPT },
                { inline_data: { mime_type: mimeType, data: base64Data } },
              ],
            },
          ],
          generationConfig: {
            temperature: 0.1,
            responseMimeType: "application/json",
          },
        }),
        signal: AbortSignal.timeout(45_000),
      }
    );

    if (!response.ok) {
      console.error(
        "Gemini vision error",
        response.status,
        await response.text()
      );
      return fail(502, "Vision model request failed.");
    }

    const data = (await response.json()) as {
      candidates?: Array<{
        content?: { parts?: Array<{ text?: string }> };
      }>;
    };
    let text = data?.candidates?.[0]?.content?.parts?.[0]?.text?.trim() || "";
    if (!text) return fail(502, "Empty response from vision model.");

    text = text
      .replace(/^```[a-zA-Z]*\s*/, "")
      .replace(/```\s*$/, "")
      .trim();
    const parsed = JSON.parse(text) as Record<string, unknown>;

    const confidence =
      typeof parsed.confidence === "number" ? parsed.confidence : 0;
    const isCat = parsed.is_cat === true && confidence >= MIN_CAT_CONFIDENCE;

    const normalized = {
      is_cat: isCat,
      confidence,
      reason:
        typeof parsed.reason === "string" && parsed.reason.trim().length > 0
          ? parsed.reason.trim()
          : isCat
            ? "Domestic cat verified."
            : `Not sure this is a cat (${Math.round(
                confidence * 100
              )}% confidence). Try a clearer, closer photo.`,
      breed:
        isCat && typeof parsed.breed === "string"
          ? parsed.breed
          : "Domestic Shorthair (Puspin)",
      coat_pattern:
        isCat && typeof parsed.coat_pattern === "string"
          ? parsed.coat_pattern
          : "Tabby",
      dominant_color:
        isCat && typeof parsed.dominant_color === "string"
          ? parsed.dominant_color
          : "Mixed",
      rarity_multiplier:
        isCat && typeof parsed.rarity_multiplier === "number"
          ? parsed.rarity_multiplier
          : 1.0,
      pattern_bonus_pts:
        isCat && typeof parsed.pattern_bonus_pts === "number"
          ? parsed.pattern_bonus_pts
          : 10,
      quirk:
        isCat && typeof parsed.quirk === "string" ? parsed.quirk : "",
      box_2d:
        isCat && Array.isArray(parsed.box_2d) && parsed.box_2d.length === 4
          ? parsed.box_2d
          : null,
    };

    return NextResponse.json(
      { ok: true, ...normalized, data: normalized },
      { headers: CORS_HEADERS }
    );
  } catch (err: unknown) {
    console.error("Vision inference failed", err);
    return fail(500, "Vision inference failed.");
  }
}
