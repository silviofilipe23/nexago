import type {Timestamp} from "firebase-admin/firestore";
import {HttpsError} from "firebase-functions/v2/https";
import {appendPrizeLog, prizeDrawGenesisHash, type PrizeLogDraft} from "./prize-draw-log";
import type {PrizeInput, ResolveInput} from "./prize-draw-input";
import {
  DEFAULT_PRIZE_DRAW_RULES,
  findPrize,
  holdsUnit,
  remainingUnits,
  statusForPrizes,
  type Prize,
  type PrizeAward,
  type PrizeDrawDoc,
  type PrizeRequirement,
} from "./prize-draw-model";

/**
 * Sorteio de brindes — toda a decisão, sem Firestore.
 *
 * A callable fica com a transação e a fonte de acaso (`crypto.randomInt`);
 * aqui mora o resto: quem é elegível, idempotência, unidades, log encadeado.
 * Tudo devolve cópias — nada muta o documento recebido.
 */

/** `random(max)` devolve um inteiro em [0, max). */
export type RandomIndex = (max: number) => number;

const precondition = (message: string, reason: string): HttpsError =>
  new HttpsError("failed-precondition", message, {reason});

export function newPrizeDrawDoc(tournamentId: string, now: Timestamp): PrizeDrawDoc {
  const genesis = prizeDrawGenesisHash(tournamentId);
  return {
    tournamentId,
    status: "draft",
    rules: {...DEFAULT_PRIZE_DRAW_RULES},
    drawAt: null,
    prizes: [],
    entrantCounts: {},
    nextLuckyNumber: 1,
    log: [],
    genesisHash: genesis,
    headHash: genesis,
    createdAt: now,
    updatedAt: now,
  };
}

/** Log + cabeça da cadeia depois de anexar uma entrada. */
export function withLogEntry(doc: PrizeDrawDoc, draft: PrizeLogDraft): Pick<PrizeDrawDoc, "log" | "headHash"> {
  const entry = appendPrizeLog(doc.log, doc.genesisHash, draft);
  return {log: [...doc.log, entry], headHash: entry.hash};
}

function replacePrize(prizes: readonly Prize[], next: Prize): Prize[] {
  return prizes.map((p) => (p.id === next.id ? next : p));
}

function requirePrize(doc: PrizeDrawDoc, prizeId: string): Prize {
  const prize = findPrize(doc, prizeId);
  if (!prize) throw new HttpsError("not-found", "Brinde não encontrado.");
  return prize;
}

// ── código de retirada ──────────────────────────────────────────────────────

/** Sem 0/O, 1/I/L: o código é lido em voz alta e digitado no balcão. */
const PICKUP_ALPHABET = "ABCDEFGHJKMNPQRSTUVWXYZ23456789";
const PICKUP_LENGTH = 4;

export function pickupCode(random: RandomIndex): string {
  let code = "";
  for (let i = 0; i < PICKUP_LENGTH; i++) code += PICKUP_ALPHABET[random(PICKUP_ALPHABET.length)];
  return `BR-${code}`;
}

// ── cadastro de brindes ─────────────────────────────────────────────────────

function buildRequirements(input: PrizeInput, newId: () => string): PrizeRequirement[] {
  return input.requirements.map((r) => ({
    id: r.id ?? newId(),
    type: r.type,
    handle: r.handle,
    url: r.url,
    text: r.text,
  }));
}

/** Requisitos iguais em conteúdo (id informado precisa bater). */
function sameRequirements(current: readonly PrizeRequirement[], input: PrizeInput): boolean {
  if (current.length !== input.requirements.length) return false;
  return current.every((c, i) => {
    const r = input.requirements[i]!;
    return (r.id === null || r.id === c.id) && r.type === c.type && r.handle === c.handle &&
      r.url === c.url && r.text === c.text;
  });
}

function assertLockedFieldsKept(current: Prize, input: PrizeInput): void {
  if (input.quantity < current.quantity) {
    throw precondition("Com ganhador sorteado, a quantidade só pode aumentar.", "prize_locked");
  }
  if (input.eligibility !== current.eligibility || input.status !== current.status ||
      !sameRequirements(current.requirements, input)) {
    throw precondition(
      "Este brinde já tem ganhador: só dá para mudar nome, foto, apoiador e aumentar a quantidade.",
      "prize_locked",
    );
  }
}

export interface UpsertResult {
  prizeId: string;
  prizes: Prize[];
  status: PrizeDrawDoc["status"];
}

export function applyPrizeUpsert(doc: PrizeDrawDoc, input: PrizeInput, newId: () => string): UpsertResult {
  if (doc.status === "closed") throw precondition("O sorteio já foi encerrado.", "closed");
  const current = input.id ? findPrize(doc, input.id) : undefined;

  if (current && current.awards.length > 0) assertLockedFieldsKept(current, input);

  const next: Prize = {
    id: current?.id ?? input.id ?? newId(),
    name: input.name,
    quantity: input.quantity,
    sponsorName: input.sponsorName,
    imageUrl: input.imageUrl,
    eligibility: input.eligibility,
    requirements: current && current.awards.length > 0 ? current.requirements : buildRequirements(input, newId),
    status: input.status,
    awards: current?.awards ?? [],
  };
  const prizes = current ? replacePrize(doc.prizes, next) : [...doc.prizes, next];
  return {prizeId: next.id, prizes, status: statusForPrizes(doc.status, prizes)};
}

export function removePrize(doc: PrizeDrawDoc, prizeId: string): Pick<UpsertResult, "prizes" | "status"> {
  const prize = requirePrize(doc, prizeId);
  if (prize.awards.length > 0) {
    throw precondition("Este brinde já tem ganhador sorteado e não pode ser excluído.", "prize_locked");
  }
  const prizes = doc.prizes.filter((p) => p.id !== prizeId);
  return {prizes, status: statusForPrizes(doc.status, prizes)};
}

// ── sorteio ─────────────────────────────────────────────────────────────────

/** O que o sorteio precisa saber de cada entrada. */
export interface DrawEntrant {
  uid: string;
  displayName: string;
  photoUrl: string | null;
  luckyNumber: number;
  prizeIds: readonly string[];
}

/**
 * Elegíveis para o brinde: na lista dele, sem award nele (qualquer status) e —
 * com `onePrizePerAthlete` — sem award `pending|delivered` em outro brinde.
 * Em brinde `registered`, só quem está em `paidUids` (inscrição paga reconferida
 * na hora). Ordenados pelo número da sorte para o índice sorteado ser estável.
 */
export function eligibleEntrants(
  doc: PrizeDrawDoc,
  prizeId: string,
  entrants: readonly DrawEntrant[],
  paidUids: ReadonlySet<string> | null,
): DrawEntrant[] {
  const prize = requirePrize(doc, prizeId);
  const inThisPrize = new Set(prize.awards.map((a) => a.uid));
  const alreadyWon = new Set(
    doc.rules.onePrizePerAthlete ? doc.prizes.flatMap((p) => p.awards.filter(holdsUnit).map((a) => a.uid)) : [],
  );
  const needsPaid = prize.eligibility === "registered";
  return entrants
    .filter((e) => e.prizeIds.includes(prizeId))
    .filter((e) => !inThisPrize.has(e.uid) && !alreadyWon.has(e.uid))
    .filter((e) => !needsPaid || (paidUids?.has(e.uid) ?? false))
    .sort((a, b) => a.luckyNumber - b.luckyNumber);
}

export interface NextAwardInput {
  doc: PrizeDrawDoc;
  prizeId: string;
  expectedAwardIndex: number;
  entrants: readonly DrawEntrant[];
  paidUids: ReadonlySet<string> | null;
  random: RandomIndex;
  now: Timestamp;
}

export type NextAwardOutcome =
  | {kind: "stale"; currentIndex: number}
  | {kind: "exhausted"}
  | {kind: "no_eligible"}
  | {kind: "drawn"; award: PrizeAward; pickupCode: string; doc: PrizeDrawDoc};

/**
 * Próximo ganhador. `expectedAwardIndex` é quantos awards o console acredita
 * existir: se não bater, nada é sorteado (`stale`) — clique duplo e retry de
 * rede terminam sem efeito.
 */
export function computeNextAward(input: NextAwardInput): NextAwardOutcome {
  const {doc, prizeId, random, now} = input;
  if (doc.status !== "live") throw precondition("O sorteio não está no ar.", "not_live");
  const prize = requirePrize(doc, prizeId);
  if (prize.status !== "published") throw precondition("Este brinde não está publicado.", "not_published");

  if (prize.awards.length !== input.expectedAwardIndex) {
    return {kind: "stale", currentIndex: prize.awards.length};
  }
  if (remainingUnits(prize) <= 0) return {kind: "exhausted"};

  const pool = eligibleEntrants(doc, prizeId, input.entrants, input.paidUids);
  if (pool.length === 0) return {kind: "no_eligible"};

  const winner = pool[pool.length === 1 ? 0 : random(pool.length)]!;
  const award: PrizeAward = {
    index: prize.awards.length,
    uid: winner.uid,
    displayName: winner.displayName,
    photoUrl: winner.photoUrl,
    luckyNumber: winner.luckyNumber,
    drawnAt: now,
    status: "pending",
    resolvedAt: null,
    unmetRequirementId: null,
    checkedRequirementIds: [],
  };
  const prizes = replacePrize(doc.prizes, {...prize, awards: [...prize.awards, award]});
  const log = withLogEntry(doc, {
    kind: "drawn", at: now, prizeId, awardIndex: award.index, uid: award.uid, eligibleCount: pool.length,
  });
  return {kind: "drawn", award, pickupCode: pickupCode(random), doc: {...doc, prizes, ...log, updatedAt: now}};
}

// ── entrega ─────────────────────────────────────────────────────────────────

export type ResolutionInput = Omit<ResolveInput, "tournamentId">;

export function applyResolution(
  doc: PrizeDrawDoc,
  input: ResolutionInput,
  now: Timestamp,
): Pick<PrizeDrawDoc, "prizes" | "log" | "headHash"> {
  if (doc.status !== "live" && doc.status !== "closed") {
    throw precondition("O sorteio ainda não começou.", "not_live");
  }
  const prize = requirePrize(doc, input.prizeId);
  const current = prize.awards[input.awardIndex];
  if (!current) throw new HttpsError("not-found", "Ganhador não encontrado.");
  if (current.status !== "pending") {
    throw precondition("Este ganhador já foi resolvido.", "already_resolved");
  }
  const requirementIds = new Set(prize.requirements.map((r) => r.id));
  if (input.outcome === "unmet" && (!input.unmetRequirementId || !requirementIds.has(input.unmetRequirementId))) {
    throw new HttpsError("invalid-argument", "Informe qual requisito não foi cumprido.");
  }
  if (input.checkedRequirementIds.some((id) => !requirementIds.has(id))) {
    throw new HttpsError("invalid-argument", "Requisito conferido não pertence ao brinde.");
  }

  const resolved: PrizeAward = {
    ...current,
    status: input.outcome,
    resolvedAt: now,
    unmetRequirementId: input.outcome === "unmet" ? input.unmetRequirementId : null,
    checkedRequirementIds: input.checkedRequirementIds,
  };
  const awards = prize.awards.map((a) => (a.index === resolved.index ? resolved : a));
  return {
    prizes: replacePrize(doc.prizes, {...prize, awards}),
    ...withLogEntry(doc, {
      kind: input.outcome, at: now, prizeId: prize.id, awardIndex: resolved.index, uid: resolved.uid, eligibleCount: null,
    }),
  };
}

// ── entrada do atleta ───────────────────────────────────────────────────────

export type JoinRejectReason =
  | "not_registered"
  | "missing_requirements"
  | "missing_instagram"
  | "not_published"
  | "closed";

export interface JoinEvaluationInput {
  doc: PrizeDrawDoc;
  prizeIds: readonly string[];
  declared: Readonly<Record<string, readonly string[]>>;
  instagramHandle: string | null;
  isRegistered: boolean;
}

export interface JoinEvaluation {
  joined: string[];
  rejected: Array<{prizeId: string; reason: JoinRejectReason}>;
}

function rejectReason(input: JoinEvaluationInput, prizeId: string): JoinRejectReason | null {
  if (input.doc.status === "closed") return "closed";
  const prize = findPrize(input.doc, prizeId);
  if (!prize || prize.status !== "published") return "not_published";
  if (prize.eligibility === "registered" && !input.isRegistered) return "not_registered";
  const declared = new Set(input.declared[prizeId] ?? []);
  if (!prize.requirements.every((r) => declared.has(r.id))) return "missing_requirements";
  if (prize.requirements.length > 0 && !input.instagramHandle) return "missing_instagram";
  return null;
}

/** Por brinde: publicado, sorteio aberto, elegível e com todos os requisitos declarados. */
export function evaluateJoin(input: JoinEvaluationInput): JoinEvaluation {
  const joined: string[] = [];
  const rejected: JoinEvaluation["rejected"] = [];
  for (const prizeId of input.prizeIds) {
    const reason = rejectReason(input, prizeId);
    if (reason) rejected.push({prizeId, reason});
    else joined.push(prizeId);
  }
  return {joined, rejected};
}
