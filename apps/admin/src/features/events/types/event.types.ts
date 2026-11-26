import type {
  EventModalKind,
  EventType,
  GameEventInput,
} from "@/lib/security/validators";

export type { EventModalKind, EventType, GameEventInput };

export interface GameEvent {
  id: string;
  title: string;
  subtitle: string;
  description: string;
  multiplier: number;
  eventType: EventType;
  startDate: string;
  endDate: string;
  isActive: boolean;
  isFeaturedInCarousel: boolean;
  showPopupOnLaunch: boolean;
  modalKind: EventModalKind;
  infoBullets: string[];
  ctaLabel: string;
  isNonTransactionalInfo: boolean;
  priority: number;
  currencyName: string;
  currencyCode: string;
  bannerColorValue: number;
  accentColorValue: number;
  bannerImageUrl?: string;
  logoImageUrl?: string;
  partnerName?: string;
  externalLink?: string;
  createdAt: string;
  updatedAt: string;
}
