/**
 * Quem o qualify promove para a chave principal — decisão pura, sem Firestore.
 *
 * A sincronização (`qualify-promotion.ts`) lê o estado, pede o plano aqui e aplica. Separar as
 * duas coisas deixa a regra delicada (quem entra, quem sai, quando a principal já não aceita
 * mexida) testável sem dublê de banco.
 */
import type {QualifyLink} from "./qualify-link";
import {isMatchCanceled, isMatchCompleted} from "./match-status";

const PROMOTED_PREFIX = "qualify_";

export interface QualifyPromotionInput {
  link: QualifyLink;
  /** `bracketConfig.rounds`; 0 quando não há chave. */
  lastRound: number;
  /** teamIds classificados sem jogo. */
  directQualifiers: string[];
  matches: Array<{round: number; status: unknown; winnerId: string}>;
  qualifyInscriptions: Array<{
    id: string;
    teamId: string;
    isPaid: boolean;
    waitlist: boolean;
    partnerPending: boolean;
  }>;
  /** Ids `qualify_<...>` já existentes na principal. */
  promotedInscriptionIds: string[];
  mainBracketPublished: boolean;
}

export type QualifyBracketStatus = "published" | "completed";

export interface QualifyPromotionPlan {
  decided: boolean;
  /** Ids de inscrição do QUALIFY a promover. */
  toCreate: string[];
  /** Ids de inscrição promovida a apagar. */
  toRemove: string[];
  /** `toCreate.length - toRemove.length`. */
  capacityDelta: number;
  drift: boolean;
  /** `null` = não mexer. */
  qualifyBracketStatus: QualifyBracketStatus | null;
}

export function promotedInscriptionId(qualifyInscriptionId: string): string {
  return `${PROMOTED_PREFIX}${qualifyInscriptionId}`;
}

/**
 * Id da equipe promovida. Sai do id da INSCRIÇÃO do qualify (único por torneio), nunca do da
 * equipe: o doc de equipe da dupla é reaproveitado entre torneios (`resolvePairTeamTx`), e a mesma
 * dupla classificada em dois torneios apontaria para um doc só.
 */
export function promotedTeamId(qualifyInscriptionId: string): string {
  return `${PROMOTED_PREFIX}${qualifyInscriptionId}`;
}

/** Id da inscrição do qualify de onde a promovida veio. */
function sourceInscriptionId(promotedId: string): string {
  return promotedId.startsWith(PROMOTED_PREFIX) ?
    promotedId.slice(PROMOTED_PREFIX.length) :
    promotedId;
}

function trimmed(value: unknown): string {
  return String(value ?? "").trim();
}

interface Decision {
  decided: boolean;
  winnerTeamIds: Set<string>;
}

/** O qualify já tem os classificados definidos (fora `promoteAll`)? */
function decideByBracket(input: QualifyPromotionInput): Decision {
  const lastRoundMatches = input.matches.filter(
    (m) => m.round === input.lastRound && !isMatchCanceled(m.status),
  );
  const directQualifiers = input.directQualifiers.map(trimmed).filter((id) => id !== "");
  const allDone = lastRoundMatches.every(
    (m) => isMatchCompleted(m.status) && trimmed(m.winnerId) !== "",
  );
  const decided = input.lastRound >= 1 &&
    (lastRoundMatches.length > 0 || directQualifiers.length > 0) &&
    allDone;
  if (!decided) return {decided: false, winnerTeamIds: new Set()};

  return {
    decided: true,
    winnerTeamIds: new Set([
      ...lastRoundMatches.map((m) => trimmed(m.winnerId)),
      ...directQualifiers,
    ]),
  };
}

function isEligibleForPromoteAll(
  inscription: QualifyPromotionInput["qualifyInscriptions"][number],
): boolean {
  return inscription.isPaid && !inscription.waitlist && !inscription.partnerPending &&
    trimmed(inscription.teamId) !== "";
}

/** Ids de inscrição do qualify que DEVEM estar promovidos agora. */
function targetInscriptionIds(input: QualifyPromotionInput): {decided: boolean; target: Set<string>} {
  const withdrawn = new Set(input.link.withdrawn);
  if (input.link.promoteAll) {
    const target = input.qualifyInscriptions
      .filter((i) => isEligibleForPromoteAll(i) && !withdrawn.has(i.id))
      .map((i) => i.id);
    return {decided: true, target: new Set(target)};
  }

  const {decided, winnerTeamIds} = decideByBracket(input);
  const target = input.qualifyInscriptions
    .filter((i) => winnerTeamIds.has(trimmed(i.teamId)) && !withdrawn.has(i.id))
    .map((i) => i.id);
  return {decided, target: new Set(target)};
}

export function planQualifyPromotion(input: QualifyPromotionInput): QualifyPromotionPlan {
  const {decided, target} = targetInscriptionIds(input);
  const withdrawn = new Set(input.link.withdrawn);

  const promotedSources = new Set(input.promotedInscriptionIds.map(sourceInscriptionId));
  const toCreate = [...target].filter((id) => !promotedSources.has(id));
  const toRemove = input.promotedInscriptionIds.filter((promotedId) => {
    const source = sourceInscriptionId(promotedId);
    return !withdrawn.has(source) && !target.has(source);
  });

  if (input.mainBracketPublished && (toCreate.length > 0 || toRemove.length > 0)) {
    return {
      decided,
      toCreate: [],
      toRemove: [],
      capacityDelta: 0,
      drift: true,
      qualifyBracketStatus: null,
    };
  }

  let qualifyBracketStatus: QualifyBracketStatus | null = null;
  if (decided) qualifyBracketStatus = "completed";
  else if (input.lastRound >= 1) qualifyBracketStatus = "published";

  return {
    decided,
    toCreate,
    toRemove,
    capacityDelta: toCreate.length - toRemove.length,
    drift: false,
    qualifyBracketStatus,
  };
}

/** Os três sinais de uma partida que mudam quem o qualify classifica. */
function promotionSignals(match: Record<string, unknown>): [string, boolean, boolean] {
  return [
    trimmed(match.winnerId),
    isMatchCompleted(match.status),
    isMatchCanceled(match.status),
  ];
}

/** O trigger de partida precisa sincronizar a promoção? */
export function shouldSyncQualifyPromotion(
  before: Record<string, unknown> | undefined,
  after: Record<string, unknown> | undefined,
): boolean {
  if (!after || after.qualify !== true) return false;
  const a = promotionSignals(before ?? {});
  const b = promotionSignals(after);
  return a.some((value, i) => value !== b[i]);
}
