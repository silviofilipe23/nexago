import type {Timestamp} from "firebase-admin/firestore";

/**
 * Sorteio nexaGO para atletas — forma dos documentos.
 *
 * Contrato: `docs/superpowers/specs/2026-12-08-sorteio-nexago-atletas-design.md`.
 * Backoffice, portal do atleta e app leem estes mesmos campos.
 *
 * `raffles/{raffleId}` é público fora de rascunho (o link abre sem login), então nada
 * de contato do atleta mora nele: telefone e Instagram ficam só em `entries/{uid}`.
 */

export const RAFFLE_STATUSES = ["draft", "open", "closed", "drawn", "cancelled"] as const;
export type RaffleStatus = (typeof RAFFLE_STATUSES)[number];

/**
 * Como os participantes entram. `signup`: o atleta se inscreve (`joinRaffle`).
 * `everyone`: vale para toda a base ativa, sem inscrição; a lista sai na hora do
 * sorteio. `selected`: a equipe escolhe os atletas no backoffice; cada escolhido vira
 * uma entrada (`entries/{uid}`) com número da sorte e 1 chance, sem inscrição.
 * Sorteio sem o campo (criado antes da opção) é `signup`.
 */
export const ENTRY_MODES = ["signup", "everyone", "selected"] as const;
export type EntryMode = (typeof ENTRY_MODES)[number];

export const entryModeOf = (doc: {entryMode?: unknown}): EntryMode =>
  doc.entryMode === "everyone" || doc.entryMode === "selected" ? doc.entryMode : "signup";

/** Sem inscrição pelo atleta: não há como declarar requisito nem indicar amigo. */
export const isNoSignupMode = (mode: EntryMode): boolean => mode !== "signup";

/**
 * Requisito implícito do sorteio `everyone`: ter o app instalado. Não é configurável;
 * `getRaffleEligibility` devolve um check com este id para as telas mostrarem.
 */
export const APP_INSTALLED_CHECK_ID = "app_installed";

/** Requisitos que dá para conferir só com o perfil e a conta, sem consulta extra. */
export const PROFILE_ONLY_REQUIREMENT_KINDS = [
  "profile_complete",
  "phone_verified",
  "sport",
  "location",
  "account_before",
  "gender",
] as const;

export const AUTO_REQUIREMENT_KINDS = [
  "profile_complete",
  "phone_verified",
  "sport",
  "location",
  "min_tournaments",
  "min_bookings",
  "account_before",
  "gender",
] as const;
export const DECLARED_REQUIREMENT_KINDS = ["follow", "post_tag", "comment", "custom"] as const;
export type AutoRequirementKind = (typeof AUTO_REQUIREMENT_KINDS)[number];
export type DeclaredRequirementKind = (typeof DECLARED_REQUIREMENT_KINDS)[number];
export type RequirementKind = AutoRequirementKind | DeclaredRequirementKind;

/** Declarados que dependem do Instagram do atleta para a equipe conferir. */
export const INSTAGRAM_REQUIREMENT_KINDS: readonly DeclaredRequirementKind[] = ["follow", "post_tag", "comment"];

export const RAFFLE_LIMITS = {
  titleMax: 80,
  titleMin: 3,
  descriptionMax: 1000,
  prizesMax: 10,
  prizeNameMax: 80,
  prizeQuantityMax: 20,
  requirementsMax: 10,
  requirementTextMax: 280,
  minCountMax: 50,
  alternatesMax: 10,
  ticketsPerReferralMax: 5,
  maxBonusTicketsMax: 50,
  sportsMax: 10,
  cancelReasonMax: 280,
  /** Atletas escolhidos num sorteio `selected`. */
  participantsMax: 2000,
} as const;

export interface RafflePrize {
  id: string;
  name: string;
  quantity: number;
  sponsorName: string | null;
  imageUrl: string | null;
}

/** Gênero do requisito `gender`: "M" ou "F", na régua de `users/{uid}.gender` (ver `normalizeAthleteGenderBucket`). */
export const RAFFLE_GENDERS = ["M", "F"] as const;
export type RaffleGender = (typeof RAFFLE_GENDERS)[number];

export interface RaffleRequirement {
  id: string;
  kind: RequirementKind;
  sports: string[] | null;
  state: string | null;
  city: string | null;
  min: number | null;
  before: Timestamp | null;
  handle: string | null;
  url: string | null;
  text: string | null;
  /** Só no `gender`. Opcional: sorteio salvo antes do requisito não tem o campo. */
  gender?: RaffleGender | null;
}

export interface RaffleReferral {
  enabled: boolean;
  ticketsPerReferral: number;
  maxBonusTickets: number;
}

export const DEFAULT_REFERRAL: RaffleReferral = {enabled: false, ticketsPerReferral: 1, maxBonusTickets: 10};

export type WinnerStatus = "pending" | "delivered" | "disqualified";

export interface RaffleWinner {
  slot: number;
  prizeId: string;
  uid: string;
  publicName: string;
  photoUrl: string | null;
  /** `null` em sorteio `everyone`: sem inscrição não há número da sorte. */
  luckyNumber: number | null;
  tickets: number;
  status: WinnerStatus;
  fromAlternate: boolean;
  reason: string | null;
  resolvedAt: Timestamp | null;
}

export interface RaffleAlternate {
  uid: string;
  publicName: string;
  photoUrl: string | null;
  luckyNumber: number | null;
  tickets: number;
  promoted: boolean;
}

export type RaffleLogKind =
  "published" | "closed" | "drawn" | "skipped" | "delivered" | "disqualified" | "promoted" | "cancelled";

export interface RaffleLogEntry {
  index: number;
  at: Timestamp;
  kind: RaffleLogKind;
  uid: string | null;
  prizeId: string | null;
  detail: string | null;
  hash: string;
}

export interface RaffleDrawProof {
  entriesDigest: string;
  entrantCount: number;
  ticketCount: number;
}

export interface RaffleDoc {
  id: string;
  title: string;
  description: string;
  coverUrl: string | null;
  status: RaffleStatus;
  /** Ausente em sorteio antigo: ler com `entryModeOf`. */
  entryMode?: EntryMode;
  closesAt: Timestamp;
  drawAt: Timestamp | null;
  prizes: RafflePrize[];
  requirements: RaffleRequirement[];
  referral: RaffleReferral;
  alternates: number;
  entrantCount: number;
  ticketCount: number;
  nextLuckyNumber: number;
  winners: RaffleWinner[];
  alternatesList: RaffleAlternate[];
  drawProof: RaffleDrawProof | null;
  log: RaffleLogEntry[];
  genesisHash: string;
  headHash: string;
  publishedAt: Timestamp | null;
  closedAt: Timestamp | null;
  drawnAt: Timestamp | null;
  cancelledAt: Timestamp | null;
  cancelReason: string | null;
  createdAt: Timestamp;
  updatedAt: Timestamp;
}

export interface RaffleEntry {
  uid: string;
  displayName: string;
  publicName: string;
  photoUrl: string | null;
  luckyNumber: number;
  tickets: number;
  refCode: string;
  referredBy: string | null;
  referralCount: number;
  instagramHandle: string | null;
  declarations: Record<string, Timestamp>;
  /** Sorteio `selected`: uid de quem da equipe escolheu o atleta. Ausente na inscrição. */
  addedBy?: string;
  createdAt: Timestamp;
  updatedAt: Timestamp;
}

export const isAutoRequirement = (kind: RequirementKind): kind is AutoRequirementKind =>
  (AUTO_REQUIREMENT_KINDS as readonly string[]).includes(kind);

/** Chances de quem indicou `referralCount` amigos, com o teto do sorteio. */
export function ticketsFor(referral: RaffleReferral, referralCount: number): number {
  if (!referral.enabled) return 1;
  const bonus = Math.min(referralCount * referral.ticketsPerReferral, referral.maxBonusTickets);
  return 1 + Math.max(0, bonus);
}

/** "Mariana Souza Lima" → "Mariana L." — o resultado é público. */
export function publicNameOf(fullName: string): string {
  const parts = fullName.trim().split(/\s+/).filter(Boolean);
  if (parts.length === 0) return "Atleta";
  if (parts.length === 1) return parts[0]!;
  const last = parts[parts.length - 1]!;
  return `${parts[0]} ${last.charAt(0).toUpperCase()}.`;
}
