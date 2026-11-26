"use client";

import { useState } from "react";
import { HeartHandshake, Palette, Plus, X } from "lucide-react";
import type {
  EventModalKind,
  EventType,
  GameEvent,
  GameEventInput,
} from "../types/event.types";
import { EventImageUploader } from "./event-image-uploader";
import {
  CALICO_EVENT_PRESETS,
  EventMobilePreview,
} from "./event-mobile-preview";
import {
  Dialog,
  DialogContent,
  DialogDescription,
  DialogFooter,
  DialogHeader,
  DialogTitle,
} from "@/components/ui/dialog";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Switch } from "@/components/ui/switch";

interface EventDialogProps {
  initialEvent?: GameEvent | null;
  isOpen: boolean;
  onClose: () => void;
  onSaved: () => void;
}

function toLocalDateTimeInput(
  isoString?: string,
  fallbackOffsetDays = 0
): string {
  const parsed = isoString
    ? new Date(isoString)
    : new Date(Date.now() + fallbackOffsetDays * 86400000);
  const validDate = Number.isNaN(parsed.getTime()) ? new Date() : parsed;
  const tzOffsetMs = validDate.getTimezoneOffset() * 60000;
  return new Date(validDate.getTime() - tzOffsetMs).toISOString().slice(0, 16);
}

function argbIntToHex(argb: number, fallbackHex: string): string {
  if (!Number.isFinite(argb)) return fallbackHex;
  const rgb = (argb >>> 0) & 0xffffff;
  return `#${rgb.toString(16).padStart(6, "0")}`;
}

function hexToArgbInt(hex: string, fallbackArgb: number): number {
  const cleaned = hex.replace("#", "").trim();
  if (!/^[0-9a-fA-F]{6}$/.test(cleaned)) return fallbackArgb;
  return (0xff000000 | parseInt(cleaned, 16)) >>> 0;
}

export function EventDialog({
  initialEvent,
  isOpen,
  onClose,
  onSaved,
}: EventDialogProps) {
  const isEditing = Boolean(initialEvent);

  const [title, setTitle] = useState(initialEvent?.title || "");
  const [subtitle, setSubtitle] = useState(
    initialEvent?.subtitle || "Limited-Time Event"
  );
  const [description, setDescription] = useState(
    initialEvent?.description || ""
  );
  const [eventType, setEventType] = useState<EventType>(
    initialEvent?.eventType || "festival"
  );
  const [modalKind, setModalKind] = useState<EventModalKind>(
    initialEvent?.modalKind || "event"
  );
  const [infoBullets, setInfoBullets] = useState<string[]>(
    Array.isArray(initialEvent?.infoBullets) ? initialEvent.infoBullets : []
  );
  const [newBulletText, setNewBulletText] = useState("");
  const [ctaLabel, setCtaLabel] = useState(
    initialEvent?.ctaLabel || "Explore Event"
  );
  const [isNonTransactionalInfo, setIsNonTransactionalInfo] = useState(
    Boolean(initialEvent?.isNonTransactionalInfo)
  );
  const [multiplier, setMultiplier] = useState(
    initialEvent?.multiplier?.toString() || "2.0"
  );
  const [priority, setPriority] = useState(
    initialEvent?.priority?.toString() || "10"
  );
  const [startDate, setStartDate] = useState(
    toLocalDateTimeInput(initialEvent?.startDate, 0)
  );
  const [endDate, setEndDate] = useState(
    toLocalDateTimeInput(initialEvent?.endDate, 7)
  );
  const [currencyName, setCurrencyName] = useState(
    initialEvent?.currencyName || "Marmalade Tokens"
  );
  const [currencyCode, setCurrencyCode] = useState(
    initialEvent?.currencyCode || "MRM"
  );
  const [bannerHex, setBannerHex] = useState(
    argbIntToHex(initialEvent?.bannerColorValue ?? 0xff231a16, "#231a16")
  );
  const [accentHex, setAccentHex] = useState(
    argbIntToHex(initialEvent?.accentColorValue ?? 0xffff8c1a, "#ff8c1a")
  );
  const [bannerImageUrl, setBannerImageUrl] = useState(
    initialEvent?.bannerImageUrl || ""
  );
  const [logoImageUrl, setLogoImageUrl] = useState(
    initialEvent?.logoImageUrl || ""
  );
  const [partnerName, setPartnerName] = useState(
    initialEvent?.partnerName || ""
  );
  const [externalLink, setExternalLink] = useState(
    initialEvent?.externalLink || ""
  );
  const [isActive, setIsActive] = useState(
    initialEvent ? initialEvent.isActive : true
  );
  const [isFeaturedInCarousel, setIsFeaturedInCarousel] = useState(
    initialEvent ? initialEvent.isFeaturedInCarousel : true
  );
  const [showPopupOnLaunch, setShowPopupOnLaunch] = useState(
    initialEvent ? initialEvent.showPopupOnLaunch : false
  );

  const [isSubmitting, setIsSubmitting] = useState(false);
  const [errorMessage, setErrorMessage] = useState<string | null>(null);

  function loadCatDonationTemplate() {
    setTitle("Community Cat Care & Food Drive Info");
    setSubtitle("Informational Guide Only");
    setDescription(
      "Learn how local barangay cat feeding stations coordinate volunteer kibble and fresh water drop-offs in person."
    );
    setEventType("charity");
    setPartnerName("Barangay Stray Care Volunteers");
    setMultiplier("1.0");
    setPriority("12");
    setStartDate(toLocalDateTimeInput(undefined, 0));
    setEndDate(toLocalDateTimeInput(undefined, 21));
    setCurrencyName("Care Badges");
    setCurrencyCode("CARE");
    setBannerHex("#231a16");
    setAccentHex("#ff8c1a");
    setIsActive(true);
    setIsFeaturedInCarousel(false);
    setShowPopupOnLaunch(true);
    setModalKind("donation_info");
    setCtaLabel("Understood");
    setIsNonTransactionalInfo(true);
    setInfoBullets([
      "Barangay feeding stations accept sealed dry kibble and clean water bowls in person.",
      "Coordinate directly with verified neighborhood cat caretakers at scheduled dusk feeding hours.",
      "Informational notice only: Poke: Iring does not process payments or in-app financial donations.",
    ]);
  }

  function addBullet() {
    const trimmed = newBulletText.trim();
    if (!trimmed || infoBullets.length >= 8) return;
    setInfoBullets((prev) => [...prev, trimmed.slice(0, 160)]);
    setNewBulletText("");
  }

  async function handleSubmit(e: React.FormEvent) {
    e.preventDefault();
    setErrorMessage(null);

    const parsedStart = new Date(startDate);
    const parsedEnd = new Date(endDate);
    if (
      Number.isNaN(parsedStart.getTime()) ||
      Number.isNaN(parsedEnd.getTime()) ||
      parsedEnd <= parsedStart
    ) {
      setErrorMessage("End time must be after the start time.");
      return;
    }

    setIsSubmitting(true);

    const clampedMultiplier = Math.min(
      5.0,
      Math.max(1.0, parseFloat(multiplier) || 1.0)
    );

    const payload: GameEventInput = {
      ...(initialEvent?.id ? { id: initialEvent.id } : {}),
      title: title.trim(),
      subtitle: subtitle.trim() || "Limited-Time Event",
      description: description.trim(),
      eventType,
      modalKind,
      infoBullets,
      ctaLabel: ctaLabel.trim() || "Got It",
      isNonTransactionalInfo:
        modalKind === "donation_info" ? true : isNonTransactionalInfo,
      multiplier: clampedMultiplier,
      priority: parseInt(priority, 10) || 0,
      startDate: parsedStart.toISOString(),
      endDate: parsedEnd.toISOString(),
      isActive,
      isFeaturedInCarousel,
      showPopupOnLaunch,
      currencyName: currencyName.trim() || "Marmalade Tokens",
      currencyCode: currencyCode.trim().toUpperCase() || "MRM",
      bannerColorValue: hexToArgbInt(bannerHex, 0xff231a16),
      accentColorValue: hexToArgbInt(accentHex, 0xffff8c1a),
      bannerImageUrl: bannerImageUrl.trim(),
      logoImageUrl: logoImageUrl.trim(),
      partnerName: partnerName.trim() || undefined,
      externalLink: externalLink.trim() || undefined,
    };

    try {
      const res = await fetch("/api/admin/actions", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ type: "upsert_event", payload }),
      });
      const json = (await res.json()) as {
        ok?: boolean;
        error?: string;
      };
      if (!res.ok || !json.ok) {
        setErrorMessage(json.error || "Failed to save event.");
        return;
      }
      onSaved();
      onClose();
    } catch {
      setErrorMessage("Network error while saving event.");
    } finally {
      setIsSubmitting(false);
    }
  }

  const parsedStartIso = (() => {
    const d = new Date(startDate);
    return Number.isNaN(d.getTime()) ? "" : d.toISOString();
  })();

  const parsedEndIso = (() => {
    const d = new Date(endDate);
    return Number.isNaN(d.getTime()) ? "" : d.toISOString();
  })();

  return (
    <Dialog open={isOpen} onOpenChange={(open) => !open && onClose()}>
      <DialogContent className="sm:max-w-5xl max-h-[90vh] overflow-y-auto">
        <DialogHeader>
          <div className="flex flex-wrap items-center justify-between gap-2 pr-6">
            <div>
              <DialogTitle>
                {isEditing ? "Edit Game Event Studio" : "Create New Game Event"}
              </DialogTitle>
              <DialogDescription>
                Design festival banners, Calico theme palettes, and Care Drive info modals with 1:1 mobile viewport preview.
              </DialogDescription>
            </div>
            <Button
              type="button"
              variant="outline"
              size="sm"
              onClick={loadCatDonationTemplate}
              className="gap-1.5 text-xs"
            >
              <HeartHandshake className="h-3.5 w-3.5 text-[#FF8C1A]" />
              Load Cat Donation Info Template
            </Button>
          </div>
        </DialogHeader>

        {errorMessage && (
          <div className="rounded-lg border border-red-500/20 bg-red-500/10 p-3 text-xs text-red-400">
            {errorMessage}
          </div>
        )}

        <form onSubmit={handleSubmit} className="pt-2">
          <div className="grid grid-cols-1 gap-6 lg:grid-cols-12">
            {/* Left Column: Event Form */}
            <div className="space-y-4 lg:col-span-7">
              <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
                <div className="space-y-1.5">
                  <Label htmlFor="title">Event Title</Label>
                  <Input
                    id="title"
                    required
                    value={title}
                    onChange={(e) => setTitle(e.target.value)}
                    placeholder="e.g. Calico Dusk Festival"
                  />
                </div>

                <div className="space-y-1.5">
                  <Label htmlFor="subtitle">Subtitle</Label>
                  <Input
                    id="subtitle"
                    required
                    value={subtitle}
                    onChange={(e) => setSubtitle(e.target.value)}
                    placeholder="e.g. Exclusive Seasonal Gathering"
                  />
                </div>
              </div>

              <div className="space-y-1.5">
                <Label htmlFor="description">Description</Label>
                <textarea
                  id="description"
                  rows={2}
                  required
                  value={description}
                  onChange={(e) => setDescription(e.target.value)}
                  placeholder="Displayed inside the mobile carousel card and Event Center sheet"
                  className="flex w-full rounded-md border border-neutral-800 bg-neutral-950 px-3 py-2 text-xs text-neutral-100 placeholder:text-neutral-500 focus-visible:outline-none focus-visible:ring-1 focus-visible:ring-neutral-400"
                />
              </div>

              <div className="grid grid-cols-2 gap-3 sm:grid-cols-4">
                <div className="space-y-1.5">
                  <Label htmlFor="eventType">Event Type</Label>
                  <select
                    id="eventType"
                    value={eventType}
                    onChange={(e) => setEventType(e.target.value as EventType)}
                    className="flex h-9 w-full rounded-md border border-neutral-800 bg-neutral-950 px-3 py-1 text-xs text-neutral-100 focus-visible:outline-none focus-visible:ring-1 focus-visible:ring-neutral-400"
                  >
                    <option value="festival">Festival</option>
                    <option value="partnership">Partnership</option>
                    <option value="charity">Charity Drive</option>
                    <option value="info">Info Notice</option>
                    <option value="announcement">Announcement</option>
                    <option value="spotlight">Species Spotlight</option>
                    <option value="double_points">Double Points</option>
                    <option value="raid">Territory Raid</option>
                    <option value="seasonal">Seasonal Climax</option>
                    <option value="community">Community Day</option>
                    <option value="general">General</option>
                  </select>
                </div>

                <div className="space-y-1.5">
                  <Label htmlFor="modalKind">Modal Kind</Label>
                  <select
                    id="modalKind"
                    value={modalKind}
                    onChange={(e) => {
                      const next = e.target.value as EventModalKind;
                      setModalKind(next);
                      if (next === "donation_info") {
                        setIsNonTransactionalInfo(true);
                      }
                    }}
                    className="flex h-9 w-full rounded-md border border-neutral-800 bg-neutral-950 px-3 py-1 text-xs text-neutral-100 focus-visible:outline-none focus-visible:ring-1 focus-visible:ring-neutral-400"
                  >
                    <option value="event">event</option>
                    <option value="info">info</option>
                    <option value="donation_info">donation_info</option>
                  </select>
                </div>

                <div className="space-y-1.5">
                  <Label htmlFor="multiplier">Multiplier (1x-5x)</Label>
                  <Input
                    id="multiplier"
                    type="number"
                    step="0.1"
                    min="1.0"
                    max="5.0"
                    value={multiplier}
                    onChange={(e) => setMultiplier(e.target.value)}
                  />
                </div>

                <div className="space-y-1.5">
                  <Label htmlFor="priority">Priority</Label>
                  <Input
                    id="priority"
                    type="number"
                    step="1"
                    min="0"
                    max="100"
                    value={priority}
                    onChange={(e) => setPriority(e.target.value)}
                  />
                </div>
              </div>

              <div className="grid grid-cols-2 gap-3">
                <div className="space-y-1.5">
                  <Label htmlFor="startDate">Start Time (Local)</Label>
                  <Input
                    id="startDate"
                    type="datetime-local"
                    required
                    value={startDate}
                    onChange={(e) => setStartDate(e.target.value)}
                    className="text-xs"
                  />
                </div>

                <div className="space-y-1.5">
                  <Label htmlFor="endDate">End Time (Local)</Label>
                  <Input
                    id="endDate"
                    type="datetime-local"
                    required
                    value={endDate}
                    onChange={(e) => setEndDate(e.target.value)}
                    className="text-xs"
                  />
                </div>
              </div>

              <div className="grid grid-cols-3 gap-3">
                <div className="space-y-1.5">
                  <Label htmlFor="currencyName">Currency Name</Label>
                  <Input
                    id="currencyName"
                    value={currencyName}
                    onChange={(e) => setCurrencyName(e.target.value)}
                    placeholder="Marmalade Tokens"
                  />
                </div>

                <div className="space-y-1.5">
                  <Label htmlFor="currencyCode">Code</Label>
                  <Input
                    id="currencyCode"
                    maxLength={6}
                    value={currencyCode}
                    onChange={(e) =>
                      setCurrencyCode(e.target.value.toUpperCase())
                    }
                    placeholder="MRM"
                  />
                </div>

                <div className="space-y-1.5">
                  <Label htmlFor="ctaLabel">Modal CTA Label</Label>
                  <Input
                    id="ctaLabel"
                    maxLength={32}
                    value={ctaLabel}
                    onChange={(e) => setCtaLabel(e.target.value)}
                    placeholder="Got It"
                  />
                </div>
              </div>

              {/* Info Bullets */}
              <div className="rounded-lg border border-neutral-800 bg-neutral-950/60 p-3 space-y-2.5">
                <div className="flex items-center justify-between">
                  <Label className="text-xs text-neutral-200">
                    Modal Info Bullets ({infoBullets.length}/8)
                  </Label>
                  <span className="text-[10px] text-neutral-400">
                    Max 160 chars each
                  </span>
                </div>
                <div className="flex gap-2">
                  <Input
                    type="text"
                    maxLength={160}
                    value={newBulletText}
                    onChange={(e) => setNewBulletText(e.target.value)}
                    onKeyDown={(e) => {
                      if (e.key === "Enter") {
                        e.preventDefault();
                        addBullet();
                      }
                    }}
                    placeholder="Add bullet point for mobile modal..."
                    className="h-8 text-xs"
                  />
                  <Button
                    type="button"
                    variant="outline"
                    size="sm"
                    disabled={infoBullets.length >= 8 || !newBulletText.trim()}
                    onClick={addBullet}
                    className="h-8 gap-1 text-xs"
                  >
                    <Plus className="h-3.5 w-3.5" />
                    Add
                  </Button>
                </div>
                {infoBullets.length > 0 && (
                  <div className="space-y-1.5">
                    {infoBullets.map((bullet, idx) => (
                      <div key={idx} className="flex items-center gap-2">
                        <Input
                          type="text"
                          maxLength={160}
                          value={bullet}
                          onChange={(e) =>
                            setInfoBullets((prev) =>
                              prev.map((item, i) =>
                                i === idx ? e.target.value : item
                              )
                            )
                          }
                          className="h-8 text-xs"
                        />
                        <Button
                          type="button"
                          variant="ghost"
                          size="icon"
                          onClick={() =>
                            setInfoBullets((prev) =>
                              prev.filter((_, i) => i !== idx)
                            )
                          }
                          className="h-8 w-8 text-neutral-400 hover:text-red-400"
                        >
                          <X className="h-3.5 w-3.5" />
                        </Button>
                      </div>
                    ))}
                  </div>
                )}
              </div>

              {/* Curated Calico Theme Presets */}
              <div className="rounded-lg border border-neutral-800 bg-neutral-950/60 p-3 space-y-2.5">
                <div className="flex items-center justify-between">
                  <span className="inline-flex items-center gap-1.5 text-xs font-medium text-neutral-200">
                    <Palette className="h-3.5 w-3.5 text-[#FF8C1A]" />
                    Calico Cohesive Theme Presets
                  </span>
                  <span className="text-[10px] text-neutral-400">
                    Tuned for #FFF9F2 mobile shell
                  </span>
                </div>

                <div className="grid grid-cols-2 gap-2 sm:grid-cols-5">
                  {CALICO_EVENT_PRESETS.map((preset) => {
                    const isSelected =
                      bannerHex.toLowerCase() ===
                        preset.bannerHex.toLowerCase() &&
                      accentHex.toLowerCase() ===
                        preset.accentHex.toLowerCase();
                    return (
                      <button
                        key={preset.id}
                        type="button"
                        title={preset.tagline}
                        onClick={() => {
                          setBannerHex(preset.bannerHex);
                          setAccentHex(preset.accentHex);
                        }}
                        className={`flex items-center gap-2 rounded-md border px-2 py-1.5 text-left text-[11px] transition-colors ${
                          isSelected
                            ? "border-[#FF8C1A] bg-[#FF8C1A]/15 text-white"
                            : "border-neutral-800 bg-neutral-900/70 text-neutral-300 hover:border-neutral-700"
                        }`}
                      >
                        <span className="flex shrink-0 -space-x-1">
                          <span
                            className="h-3.5 w-3.5 rounded-full border border-white/25"
                            style={{ backgroundColor: preset.bannerHex }}
                          />
                          <span
                            className="h-3.5 w-3.5 rounded-full border border-black/40"
                            style={{ backgroundColor: preset.accentHex }}
                          />
                        </span>
                        <span className="truncate font-medium">
                          {preset.name}
                        </span>
                      </button>
                    );
                  })}
                </div>

                <div className="grid grid-cols-2 gap-3 pt-1">
                  <div className="space-y-1.5">
                    <Label htmlFor="bannerHex">Banner Theme Color</Label>
                    <div className="flex items-center gap-2">
                      <input
                        id="bannerHex"
                        type="color"
                        value={bannerHex}
                        onChange={(e) => setBannerHex(e.target.value)}
                        className="h-9 w-11 cursor-pointer rounded border border-neutral-800 bg-neutral-950 p-1"
                      />
                      <Input
                        value={bannerHex}
                        onChange={(e) => setBannerHex(e.target.value)}
                        className="font-mono text-xs"
                      />
                    </div>
                  </div>

                  <div className="space-y-1.5">
                    <Label htmlFor="accentHex">Accent Badge Color</Label>
                    <div className="flex items-center gap-2">
                      <input
                        id="accentHex"
                        type="color"
                        value={accentHex}
                        onChange={(e) => setAccentHex(e.target.value)}
                        className="h-9 w-11 cursor-pointer rounded border border-neutral-800 bg-neutral-950 p-1"
                      />
                      <Input
                        value={accentHex}
                        onChange={(e) => setAccentHex(e.target.value)}
                        className="font-mono text-xs"
                      />
                    </div>
                  </div>
                </div>
              </div>

              <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
                <div className="space-y-1.5">
                  <Label htmlFor="partnerName">
                    Partner Organization (Optional)
                  </Label>
                  <Input
                    id="partnerName"
                    value={partnerName}
                    onChange={(e) => setPartnerName(e.target.value)}
                    placeholder="e.g. Island Rescue Org (IRO)"
                  />
                </div>

                <div className="space-y-1.5">
                  <Label htmlFor="externalLink">
                    External Link URL (Optional)
                  </Label>
                  <Input
                    id="externalLink"
                    type="url"
                    value={externalLink}
                    onChange={(e) => setExternalLink(e.target.value)}
                    placeholder="https://..."
                  />
                </div>
              </div>

              <div className="space-y-3">
                <EventImageUploader
                  id="logoImageUrl"
                  kind="logo"
                  label="Event / Partner Logo (Optional)"
                  hint="Square emblem uploaded to v3/events/logos/ (PNG, JPG, WebP up to 2 MB)."
                  value={logoImageUrl}
                  onChange={setLogoImageUrl}
                />

                <EventImageUploader
                  id="bannerImageUrl"
                  kind="banner"
                  label="Hero Banner Artwork (Optional)"
                  hint="Wide cover backdrop uploaded to v3/events/banners/ (PNG, JPG, WebP up to 5 MB)."
                  value={bannerImageUrl}
                  onChange={setBannerImageUrl}
                />
              </div>

              <div className="space-y-2">
                <div className="flex items-center justify-between rounded-lg border border-neutral-800 bg-neutral-950/60 p-3">
                  <div>
                    <div className="text-xs font-medium text-neutral-200">
                      Active State
                    </div>
                    <div className="text-[11px] text-neutral-400">
                      Immediately visible and applying multipliers on connected mobile clients.
                    </div>
                  </div>
                  <Switch checked={isActive} onCheckedChange={setIsActive} />
                </div>

                <div className="flex items-center justify-between rounded-lg border border-neutral-800 bg-neutral-950/60 p-3">
                  <div>
                    <div className="text-xs font-medium text-neutral-200">
                      Feature in Home Carousel
                    </div>
                    <div className="text-[11px] text-neutral-400">
                      Display this event inside the Explorer Home sliding banner.
                    </div>
                  </div>
                  <Switch
                    checked={isFeaturedInCarousel}
                    onCheckedChange={setIsFeaturedInCarousel}
                  />
                </div>

                <div className="flex items-center justify-between rounded-lg border border-neutral-800 bg-neutral-950/60 p-3">
                  <div>
                    <div className="text-xs font-medium text-neutral-200">
                      Show Launch Announcement Popup
                    </div>
                    <div className="text-[11px] text-neutral-400">
                      Prompt explorers with an announcement modal after territory setup.
                    </div>
                  </div>
                  <Switch
                    checked={showPopupOnLaunch}
                    onCheckedChange={setShowPopupOnLaunch}
                  />
                </div>

                <div className="flex items-center justify-between rounded-lg border border-neutral-800 bg-neutral-950/60 p-3">
                  <div>
                    <div className="text-xs font-medium text-neutral-200">
                      Non-Transactional Info Only
                    </div>
                    <div className="text-[11px] text-neutral-400">
                      Displays Care Drive / informational notice without payment actions.
                    </div>
                  </div>
                  <Switch
                    checked={
                      modalKind === "donation_info"
                        ? true
                        : isNonTransactionalInfo
                    }
                    onCheckedChange={setIsNonTransactionalInfo}
                  />
                </div>
              </div>
            </div>

            {/* Right Column: Live 1:1 Mobile Preview */}
            <div className="lg:col-span-5">
              <div className="lg:sticky lg:top-0">
                <EventMobilePreview
                  title={title}
                  subtitle={subtitle}
                  description={description}
                  eventType={eventType}
                  modalKind={modalKind}
                  infoBullets={infoBullets}
                  ctaLabel={ctaLabel}
                  isNonTransactionalInfo={isNonTransactionalInfo}
                  multiplier={parseFloat(multiplier) || 1.0}
                  startDate={parsedStartIso}
                  endDate={parsedEndIso}
                  currencyName={currencyName}
                  currencyCode={currencyCode}
                  bannerHex={bannerHex}
                  accentHex={accentHex}
                  bannerImageUrl={bannerImageUrl}
                  logoImageUrl={logoImageUrl}
                  partnerName={partnerName}
                  isActive={isActive}
                  isFeaturedInCarousel={isFeaturedInCarousel}
                  showPopupOnLaunch={showPopupOnLaunch}
                />
              </div>
            </div>
          </div>

          <DialogFooter className="pt-5 mt-4 border-t border-neutral-800/80">
            <Button
              type="button"
              variant="outline"
              size="sm"
              onClick={onClose}
              disabled={isSubmitting}
            >
              Cancel
            </Button>
            <Button
              type="submit"
              size="sm"
              disabled={isSubmitting}
              className="gap-1.5 bg-[#FF8C1A] text-white hover:bg-[#E06D00]"
            >
              <Plus className="h-3.5 w-3.5" />
              {isSubmitting
                ? "Saving..."
                : isEditing
                  ? "Save Changes"
                  : "Create Event"}
            </Button>
          </DialogFooter>
        </form>
      </DialogContent>
    </Dialog>
  );
}
