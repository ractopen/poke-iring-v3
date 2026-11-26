export type ValidationResult<T> =
  | { ok: true; data: T }
  | { ok: false; error: string };

export type EventType =
  | "festival"
  | "partnership"
  | "charity"
  | "spotlight"
  | "double_points"
  | "raid"
  | "seasonal"
  | "community"
  | "general"
  | "info"
  | "announcement";

export type EventModalKind = "event" | "info" | "donation_info";

export interface GameEventInput {
  id?: string;
  title: string;
  subtitle: string;
  description: string;
  eventType: EventType;
  multiplier: number;
  priority: number;
  startDate: string;
  endDate: string;
  isActive: boolean;
  isFeaturedInCarousel: boolean;
  showPopupOnLaunch: boolean;
  modalKind: EventModalKind;
  infoBullets: string[];
  ctaLabel: string;
  isNonTransactionalInfo: boolean;
  currencyName: string;
  currencyCode: string;
  bannerColorValue: number;
  accentColorValue: number;
  bannerImageUrl: string;
  logoImageUrl: string;
  partnerName?: string;
  externalLink?: string;
}

export interface GlobalAppConfig {
  maintenanceMode: boolean;
  maintenanceMessage: string;
  minAppVersion: string;
  broadcastBanner: string;
  isBroadcastActive: boolean;
  doublePointsGlobal: boolean;
  showcaseEnabled: boolean;
  notificationsEnabled: boolean;
  capturePaused: boolean;
  capturePausedMessage: string;
  updatedAt?: string;
  updatedBy?: string;
}

export type EventMediaKind = "banner" | "logo";

export interface VerifiedImageFile {
  mimeType: "image/png" | "image/jpeg" | "image/webp";
  extension: "png" | "jpg" | "webp";
}

const ALLOWED_EVENT_TYPES = new Set<EventType>([
  "festival",
  "partnership",
  "charity",
  "spotlight",
  "double_points",
  "raid",
  "seasonal",
  "community",
  "general",
  "info",
  "announcement",
]);

const ALLOWED_MODAL_KINDS = new Set<EventModalKind>([
  "event",
  "info",
  "donation_info",
]);

const DOC_ID_PATTERN = /^[a-zA-Z0-9_-]{2,80}$/;
const CURRENCY_CODE_PATTERN = /^[A-Z0-9]{2,6}$/;
const SEMVER_PATTERN = /^\d+\.\d+\.\d+$/;

function isPlainObject(value: unknown): value is Record<string, unknown> {
  if (!value || typeof value !== "object" || Array.isArray(value)) {
    return false;
  }
  const proto = Object.getPrototypeOf(value);
  return proto === Object.prototype || proto === null;
}

export function stripControlChars(input: string): string {
  return input
    .replace(/[\u0000-\u0008\u000B\u000C\u000E-\u001F\u007F]/g, "")
    .trim();
}

export function validateSafeHttpsUrl(
  raw: unknown,
  fieldLabel: string
): ValidationResult<string> {
  if (raw === undefined || raw === null || raw === "") {
    return { ok: true, data: "" };
  }
  if (typeof raw !== "string") {
    return { ok: false, error: `${fieldLabel} must be a valid URL string.` };
  }
  const trimmed = stripControlChars(raw);
  if (trimmed.length === 0) {
    return { ok: true, data: "" };
  }
  if (trimmed.length > 2048) {
    return {
      ok: false,
      error: `${fieldLabel} exceeds maximum length (2048 chars).`,
    };
  }
  try {
    const parsed = new URL(trimmed);
    if (parsed.protocol !== "https:") {
      return {
        ok: false,
        error: `${fieldLabel} must use the https:// protocol.`,
      };
    }
    if (parsed.username || parsed.password) {
      return {
        ok: false,
        error: `${fieldLabel} must not embed credentials.`,
      };
    }
    return { ok: true, data: parsed.toString() };
  } catch {
    return { ok: false, error: `${fieldLabel} is not a valid URL.` };
  }
}

export function validateDocId(
  raw: unknown,
  label = "Document ID"
): ValidationResult<string> {
  if (typeof raw !== "string") {
    return { ok: false, error: `${label} must be a string.` };
  }
  const trimmed = raw.trim();
  if (!DOC_ID_PATTERN.test(trimmed)) {
    return {
      ok: false,
      error: `${label} must be 2-80 alphanumeric, dash, or underscore characters.`,
    };
  }
  return { ok: true, data: trimmed };
}

export function validateEventInput(
  raw: unknown
): ValidationResult<GameEventInput> {
  if (!isPlainObject(raw)) {
    return { ok: false, error: "Malformed event payload." };
  }

  let validatedId: string | undefined;
  if (raw.id !== undefined && raw.id !== null && raw.id !== "") {
    const idCheck = validateDocId(raw.id, "Event ID");
    if (!idCheck.ok) return idCheck;
    validatedId = idCheck.data;
  }

  const title = typeof raw.title === "string" ? stripControlChars(raw.title) : "";
  if (title.length < 3 || title.length > 100) {
    return {
      ok: false,
      error: "Event title must be between 3 and 100 characters.",
    };
  }

  const subtitle =
    typeof raw.subtitle === "string" && stripControlChars(raw.subtitle).length > 0
      ? stripControlChars(raw.subtitle)
      : "Limited-Time Event";
  if (subtitle.length < 2 || subtitle.length > 100) {
    return {
      ok: false,
      error: "Subtitle must be between 2 and 100 characters.",
    };
  }

  const description =
    typeof raw.description === "string" ? stripControlChars(raw.description) : "";
  if (description.length < 5 || description.length > 600) {
    return {
      ok: false,
      error: "Description must be between 5 and 600 characters.",
    };
  }

  if (
    typeof raw.eventType !== "string" ||
    !ALLOWED_EVENT_TYPES.has(raw.eventType as EventType)
  ) {
    return { ok: false, error: "Unsupported event type." };
  }

  const multiplierNum = Number(raw.multiplier ?? 1.5);
  if (
    !Number.isFinite(multiplierNum) ||
    multiplierNum < 1.0 ||
    multiplierNum > 5.0
  ) {
    return {
      ok: false,
      error: "Multiplier must be between 1.0 and 5.0.",
    };
  }

  const priorityNum = Number(raw.priority ?? 5);
  if (
    !Number.isFinite(priorityNum) ||
    !Number.isInteger(priorityNum) ||
    priorityNum < 0 ||
    priorityNum > 100
  ) {
    return {
      ok: false,
      error: "Priority must be an integer between 0 and 100.",
    };
  }

  if (typeof raw.startDate !== "string" || typeof raw.endDate !== "string") {
    return { ok: false, error: "Start and end timestamps are required." };
  }
  const startMs = Date.parse(raw.startDate);
  const endMs = Date.parse(raw.endDate);
  if (Number.isNaN(startMs) || Number.isNaN(endMs)) {
    return { ok: false, error: "Invalid start or end timestamp." };
  }
  if (endMs <= startMs) {
    return { ok: false, error: "End time must be after start time." };
  }

  const currencyName =
    typeof raw.currencyName === "string" &&
    stripControlChars(raw.currencyName).length > 0
      ? stripControlChars(raw.currencyName)
      : "Marmalade Tokens";
  if (currencyName.length < 2 || currencyName.length > 40) {
    return {
      ok: false,
      error: "Currency name must be between 2 and 40 characters.",
    };
  }

  const currencyCode =
    typeof raw.currencyCode === "string" && raw.currencyCode.trim().length > 0
      ? raw.currencyCode.trim().toUpperCase()
      : "MRM";
  if (!CURRENCY_CODE_PATTERN.test(currencyCode)) {
    return {
      ok: false,
      error: "Currency code must be 2-6 uppercase letters or digits.",
    };
  }

  const bannerColorValue = Number(raw.bannerColorValue ?? 0xff241e1a);
  const accentColorValue = Number(raw.accentColorValue ?? 0xffff8c1a);
  if (
    !Number.isFinite(bannerColorValue) ||
    bannerColorValue < 0 ||
    bannerColorValue > 0xffffffff ||
    !Number.isFinite(accentColorValue) ||
    accentColorValue < 0 ||
    accentColorValue > 0xffffffff
  ) {
    return { ok: false, error: "Invalid banner or accent color value." };
  }

  const bannerUrlCheck = validateSafeHttpsUrl(
    raw.bannerImageUrl,
    "Banner image URL"
  );
  if (!bannerUrlCheck.ok) return bannerUrlCheck;

  const logoUrlCheck = validateSafeHttpsUrl(
    raw.logoImageUrl,
    "Logo image URL"
  );
  if (!logoUrlCheck.ok) return logoUrlCheck;

  const externalUrlCheck = validateSafeHttpsUrl(
    raw.externalLink,
    "External link URL"
  );
  if (!externalUrlCheck.ok) return externalUrlCheck;

  let partnerName: string | undefined;
  if (
    typeof raw.partnerName === "string" &&
    stripControlChars(raw.partnerName).length > 0
  ) {
    partnerName = stripControlChars(raw.partnerName);
    if (partnerName.length > 80) {
      return { ok: false, error: "Partner name cannot exceed 80 characters." };
    }
  }

  const rawModalKind =
    typeof raw.modalKind === "string" ? raw.modalKind.trim() : "event";
  if (!ALLOWED_MODAL_KINDS.has(rawModalKind as EventModalKind)) {
    return { ok: false, error: "Unsupported modal kind." };
  }
  const modalKind = rawModalKind as EventModalKind;

  let infoBullets: string[] = [];
  if (raw.infoBullets !== undefined && raw.infoBullets !== null) {
    if (!Array.isArray(raw.infoBullets)) {
      return { ok: false, error: "Info bullets must be a list of strings." };
    }
    const cleanedBullets = raw.infoBullets
      .map((item) => (typeof item === "string" ? stripControlChars(item) : ""))
      .filter((item) => item.length > 0);
    if (cleanedBullets.length > 8) {
      return {
        ok: false,
        error: "Info bullets cannot exceed 8 items.",
      };
    }
    for (const bullet of cleanedBullets) {
      if (bullet.length > 160) {
        return {
          ok: false,
          error: "Each info bullet cannot exceed 160 characters.",
        };
      }
    }
    infoBullets = cleanedBullets;
  }

  const ctaLabelRaw =
    typeof raw.ctaLabel === "string" && stripControlChars(raw.ctaLabel).length > 0
      ? stripControlChars(raw.ctaLabel)
      : "Got It";
  if (ctaLabelRaw.length > 32) {
    return { ok: false, error: "CTA label cannot exceed 32 characters." };
  }

  const isNonTransactionalInfo =
    modalKind === "donation_info"
      ? true
      : Boolean(raw.isNonTransactionalInfo);

  return {
    ok: true,
    data: {
      ...(validatedId ? { id: validatedId } : {}),
      title,
      subtitle,
      description,
      eventType: raw.eventType as EventType,
      multiplier: Math.round(multiplierNum * 100) / 100,
      priority: priorityNum,
      startDate: new Date(startMs).toISOString(),
      endDate: new Date(endMs).toISOString(),
      isActive: Boolean(raw.isActive),
      isFeaturedInCarousel:
        raw.isFeaturedInCarousel !== undefined
          ? Boolean(raw.isFeaturedInCarousel)
          : true,
      showPopupOnLaunch: Boolean(raw.showPopupOnLaunch),
      modalKind,
      infoBullets,
      ctaLabel: ctaLabelRaw,
      isNonTransactionalInfo,
      currencyName,
      currencyCode,
      bannerColorValue: bannerColorValue >>> 0,
      accentColorValue: accentColorValue >>> 0,
      bannerImageUrl: bannerUrlCheck.data,
      logoImageUrl: logoUrlCheck.data,
      partnerName,
      externalLink: externalUrlCheck.data || undefined,
    },
  };
}

export function validateAppConfigUpdates(
  raw: unknown
): ValidationResult<Partial<GlobalAppConfig>> {
  if (!isPlainObject(raw)) {
    return { ok: false, error: "Malformed configuration payload." };
  }

  const sanitized: Partial<GlobalAppConfig> = {};

  if (raw.maintenanceMode !== undefined) {
    if (typeof raw.maintenanceMode !== "boolean") {
      return { ok: false, error: "maintenanceMode must be a boolean." };
    }
    sanitized.maintenanceMode = raw.maintenanceMode;
  }

  if (raw.maintenanceMessage !== undefined) {
    if (typeof raw.maintenanceMessage !== "string") {
      return { ok: false, error: "maintenanceMessage must be a string." };
    }
    const msg = stripControlChars(raw.maintenanceMessage);
    if (msg.length > 300) {
      return {
        ok: false,
        error: "Maintenance message cannot exceed 300 characters.",
      };
    }
    sanitized.maintenanceMessage = msg;
  }

  if (raw.minAppVersion !== undefined) {
    if (typeof raw.minAppVersion !== "string") {
      return { ok: false, error: "minAppVersion must be a string." };
    }
    const ver = raw.minAppVersion.trim();
    if (!SEMVER_PATTERN.test(ver)) {
      return {
        ok: false,
        error: "Minimum app version must follow semver format (e.g. 3.0.0).",
      };
    }
    sanitized.minAppVersion = ver;
  }

  if (raw.broadcastBanner !== undefined) {
    if (typeof raw.broadcastBanner !== "string") {
      return { ok: false, error: "broadcastBanner must be a string." };
    }
    const banner = stripControlChars(raw.broadcastBanner);
    if (banner.length > 240) {
      return {
        ok: false,
        error: "Broadcast banner cannot exceed 240 characters.",
      };
    }
    sanitized.broadcastBanner = banner;
  }

  if (raw.isBroadcastActive !== undefined) {
    if (typeof raw.isBroadcastActive !== "boolean") {
      return { ok: false, error: "isBroadcastActive must be a boolean." };
    }
    sanitized.isBroadcastActive = raw.isBroadcastActive;
  }

  if (raw.doublePointsGlobal !== undefined) {
    if (typeof raw.doublePointsGlobal !== "boolean") {
      return { ok: false, error: "doublePointsGlobal must be a boolean." };
    }
    sanitized.doublePointsGlobal = raw.doublePointsGlobal;
  }

  if (raw.showcaseEnabled !== undefined) {
    if (typeof raw.showcaseEnabled !== "boolean") {
      return { ok: false, error: "showcaseEnabled must be a boolean." };
    }
    sanitized.showcaseEnabled = raw.showcaseEnabled;
  }

  if (raw.notificationsEnabled !== undefined) {
    if (typeof raw.notificationsEnabled !== "boolean") {
      return { ok: false, error: "notificationsEnabled must be a boolean." };
    }
    sanitized.notificationsEnabled = raw.notificationsEnabled;
  }

  if (raw.capturePaused !== undefined) {
    if (typeof raw.capturePaused !== "boolean") {
      return { ok: false, error: "capturePaused must be a boolean." };
    }
    sanitized.capturePaused = raw.capturePaused;
  }

  if (raw.capturePausedMessage !== undefined) {
    if (typeof raw.capturePausedMessage !== "string") {
      return { ok: false, error: "capturePausedMessage must be a string." };
    }
    const pauseMsg = stripControlChars(raw.capturePausedMessage);
    if (pauseMsg.length > 300) {
      return {
        ok: false,
        error: "Capture paused message cannot exceed 300 characters.",
      };
    }
    sanitized.capturePausedMessage = pauseMsg;
  }

  return { ok: true, data: sanitized };
}

function detectImageSignature(bytes: Uint8Array): VerifiedImageFile | null {
  if (bytes.length < 12) return null;

  if (
    bytes[0] === 0x89 &&
    bytes[1] === 0x50 &&
    bytes[2] === 0x4e &&
    bytes[3] === 0x47 &&
    bytes[4] === 0x0d &&
    bytes[5] === 0x0a &&
    bytes[6] === 0x1a &&
    bytes[7] === 0x0a
  ) {
    return { mimeType: "image/png", extension: "png" };
  }

  if (bytes[0] === 0xff && bytes[1] === 0xd8 && bytes[2] === 0xff) {
    return { mimeType: "image/jpeg", extension: "jpg" };
  }

  if (
    bytes[0] === 0x52 &&
    bytes[1] === 0x49 &&
    bytes[2] === 0x46 &&
    bytes[3] === 0x46 &&
    bytes[8] === 0x57 &&
    bytes[9] === 0x45 &&
    bytes[10] === 0x42 &&
    bytes[11] === 0x50
  ) {
    return { mimeType: "image/webp", extension: "webp" };
  }

  return null;
}

export function validateEventImageBinary(
  bytes: Uint8Array,
  declaredMime: string,
  kind: EventMediaKind
): ValidationResult<VerifiedImageFile> {
  const maxBytes = kind === "banner" ? 5 * 1024 * 1024 : 2 * 1024 * 1024;
  const maxLabel = kind === "banner" ? "5 MB" : "2 MB";

  if (bytes.byteLength < 32) {
    return { ok: false, error: "Uploaded image file is empty or corrupted." };
  }
  if (bytes.byteLength > maxBytes) {
    return {
      ok: false,
      error: `${kind === "banner" ? "Banner" : "Logo"} exceeds the ${maxLabel} limit.`,
    };
  }

  const detected = detectImageSignature(bytes);
  if (!detected) {
    return {
      ok: false,
      error: "Unsupported image format. Only PNG, JPG, and WebP are accepted.",
    };
  }

  const normalizedDeclared = declaredMime.toLowerCase().trim();
  if (
    normalizedDeclared &&
    normalizedDeclared !== detected.mimeType &&
    !(normalizedDeclared === "image/jpg" && detected.mimeType === "image/jpeg")
  ) {
    return {
      ok: false,
      error: "File signature does not match declared MIME type.",
    };
  }

  return { ok: true, data: detected };
}
