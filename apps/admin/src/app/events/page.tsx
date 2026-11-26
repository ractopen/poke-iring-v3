import { EventsView } from "@/features/events/components/events-view";
import type { GameEvent } from "@/features/events/types/event.types";
import { getEventsWorkspaceData } from "@/lib/admin/v3-store";

export const dynamic = "force-dynamic";

export default async function EventsPage() {
  const data = await getEventsWorkspaceData();
  const normalizedEvents: GameEvent[] = data.events.map((ev) => ({
    id: String(ev.id || ""),
    title: String(ev.title || "Untitled Event"),
    subtitle: String(ev.subtitle || "Limited-Time Event"),
    description: String(ev.description || ""),
    multiplier: Number(ev.multiplier ?? 1.0),
    eventType: String(ev.eventType || "festival") as GameEvent["eventType"],
    startDate: String(ev.startDate ?? ev.startAt ?? ev.startsAt ?? ""),
    endDate: String(ev.endDate ?? ev.endAt ?? ev.endsAt ?? ""),
    isActive: Boolean(ev.isActive),
    isFeaturedInCarousel:
      ev.isFeaturedInCarousel !== undefined
        ? Boolean(ev.isFeaturedInCarousel)
        : true,
    showPopupOnLaunch: Boolean(ev.showPopupOnLaunch),
    modalKind:
      ev.modalKind === "info" || ev.modalKind === "donation_info"
        ? ev.modalKind
        : "event",
    infoBullets: Array.isArray(ev.infoBullets)
      ? ev.infoBullets.map(String).filter(Boolean)
      : [],
    ctaLabel: String(ev.ctaLabel || "Got It"),
    isNonTransactionalInfo: Boolean(ev.isNonTransactionalInfo),
    priority: Number(ev.priority ?? 0),
    currencyName: String(ev.currencyName || "Marmalade Tokens"),
    currencyCode: String(ev.currencyCode || "MRM"),
    bannerColorValue: Number(ev.bannerColorValue ?? 0xff231a16),
    accentColorValue: Number(ev.accentColorValue ?? 0xffff8c1a),
    bannerImageUrl:
      typeof ev.bannerImageUrl === "string" ? ev.bannerImageUrl : "",
    logoImageUrl: typeof ev.logoImageUrl === "string" ? ev.logoImageUrl : "",
    partnerName: typeof ev.partnerName === "string" ? ev.partnerName : "",
    externalLink: typeof ev.externalLink === "string" ? ev.externalLink : "",
    createdAt: String(ev.createdAt || ""),
    updatedAt: String(ev.updatedAt || ""),
  }));

  return (
    <EventsView
      initialEvents={normalizedEvents}
      isConfigured={!data.dryRun}
    />
  );
}
