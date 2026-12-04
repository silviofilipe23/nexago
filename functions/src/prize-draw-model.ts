import type {Timestamp} from "firebase-admin/firestore";

/**
 * Sorteio de brindes — forma dos documentos.
 *
 * Contrato: `docs/superpowers/specs/2026-12-04-sorteio-de-brindes-design.md`.
 * Portal e app leem estes mesmos campos; mudar um nome aqui muda nos três lados.
 *
 * `prizeDraws/{tournamentId}` é público (o telão abre sem login), então o código
 * de retirada NUNCA mora nele: fica só em `entries/{uid}.wins`, que só o próprio
 * atleta e quem gerencia o torneio leem.
 */

export const PRIZE_DRAW_STATUSES = ["draft", "open", "live", "closed"] as const;
export type PrizeDrawStatus = (typeof PRIZE_DRAW_STATUSES)[number];

export const PRIZE_ELIGIBILITIES = ["registered", "all"] as const;
export type PrizeEligibility = (typeof PRIZE_ELIGIBILITIES)[number];

export const PRIZE_STATUSES = ["draft", "published"] as const;
export type PrizeStatus = (typeof PRIZE_STATUSES)[number];

export const REQUIREMENT_TYPES = ["follow", "post_tag", "comment", "custom"] as const;
export type RequirementType = (typeof REQUIREMENT_TYPES)[number];

export type AwardStatus = "pending" | "delivered" | "absent" | "unmet";
export type AwardOutcome = Exclude<AwardStatus, "pending">;
export type PrizeLogKind = "drawn" | "delivered" | "absent" | "unmet" | "started" | "closed";

export const MAX_REQUIREMENTS_PER_PRIZE = 5;

export interface PrizeDrawRules {
  onePrizePerAthlete: boolean;
  requirePresence: boolean;
}

export const DEFAULT_PRIZE_DRAW_RULES: PrizeDrawRules = {
  onePrizePerAthlete: true,
  requirePresence: true,
};

export interface PrizeRequirement {
  id: string;
  type: RequirementType;
  /** "@perfil", sem URL. */
  handle: string | null;
  /** Link do post, para `comment`. */
  url: string | null;
  /** Obrigatório em `custom`; observação nos demais. */
  text: string | null;
}

export interface PrizeAward {
  /** Posição no array `awards` do brinde. */
  index: number;
  uid: string;
  displayName: string;
  photoUrl: string | null;
  luckyNumber: number;
  drawnAt: Timestamp;
  status: AwardStatus;
  resolvedAt: Timestamp | null;
  unmetRequirementId: string | null;
  checkedRequirementIds: string[];
}

export interface Prize {
  id: string;
  name: string;
  quantity: number;
  sponsorName: string | null;
  imageUrl: string | null;
  eligibility: PrizeEligibility;
  requirements: PrizeRequirement[];
  status: PrizeStatus;
  awards: PrizeAward[];
}

export interface PrizeLogEntry {
  /** 1-based: a primeira entrada é 1. */
  index: number;
  at: Timestamp;
  hash: string;
  kind: PrizeLogKind;
  prizeId: string | null;
  awardIndex: number | null;
  uid: string | null;
  /** Só em `drawn`. */
  eligibleCount: number | null;
}

export interface PrizeDrawDoc {
  tournamentId: string;
  status: PrizeDrawStatus;
  rules: PrizeDrawRules;
  drawAt: Timestamp | null;
  prizes: Prize[];
  entrantCounts: Record<string, number>;
  nextLuckyNumber: number;
  log: PrizeLogEntry[];
  genesisHash: string;
  headHash: string;
  createdAt: Timestamp;
  updatedAt: Timestamp;
}

export interface PrizeWin {
  prizeId: string;
  awardIndex: number;
  pickupCode: string;
}

export interface PrizeDrawEntry {
  uid: string;
  displayName: string;
  photoUrl: string | null;
  luckyNumber: number;
  instagramHandle: string | null;
  prizeIds: string[];
  declarations: Record<string, Record<string, Timestamp>>;
  wins: PrizeWin[];
  createdAt: Timestamp;
  updatedAt: Timestamp;
}

/** Award que ocupa a unidade: `absent` e `unmet` a liberam. */
export function holdsUnit(award: PrizeAward): boolean {
  return award.status === "pending" || award.status === "delivered";
}

export function remainingUnits(prize: Prize): number {
  return Math.max(0, prize.quantity - prize.awards.filter(holdsUnit).length);
}

export function findPrize(doc: PrizeDrawDoc, prizeId: string): Prize | undefined {
  return doc.prizes.find((p) => p.id === prizeId);
}

/**
 * Status do sorteio depois de mexer nos brindes: `draft` e `open` seguem a
 * existência de brinde publicado; `live` e `closed` não voltam atrás.
 */
export function statusForPrizes(current: PrizeDrawStatus, prizes: readonly Prize[]): PrizeDrawStatus {
  if (current === "live" || current === "closed") return current;
  return prizes.some((p) => p.status === "published") ? "open" : "draft";
}
