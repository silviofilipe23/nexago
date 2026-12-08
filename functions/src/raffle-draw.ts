import type {Timestamp} from "firebase-admin/firestore";
import type {RaffleAlternate, RafflePrize, RaffleWinner} from "./raffle-model";

/**
 * Sorteio ponderado sem reposição — puro. O acaso entra por `randomIndex(max)`
 * (`crypto.randomInt` na callable; sequência fixa no teste).
 *
 * Cada candidato sorteado passa por `isStillEligible` (requisitos automáticos
 * conferidos de novo). Quem não passa é pulado e sai do pote: fica em `skipped`
 * para o registro.
 */

export interface DrawCandidate {
  uid: string;
  publicName: string;
  photoUrl: string | null;
  luckyNumber: number | null;
  tickets: number;
}

export interface DrawOutcome {
  winners: RaffleWinner[];
  alternates: RaffleAlternate[];
  skipped: DrawCandidate[];
}

/** Índice do candidato que contém o bilhete `ticket` (0-based) na soma acumulada. */
export function pickByTicket(pool: readonly DrawCandidate[], ticket: number): number {
  let acc = 0;
  for (let i = 0; i < pool.length; i++) {
    acc += pool[i]!.tickets;
    if (ticket < acc) return i;
  }
  return pool.length - 1;
}

/** Vagas de ganhador na ordem dos prêmios: [p1, p1, p2] para p1×2 e p2×1. */
export function prizeSlots(prizes: readonly RafflePrize[]): string[] {
  return prizes.flatMap((p) => Array.from({length: p.quantity}, () => p.id));
}

function byStableOrder(a: DrawCandidate, b: DrawCandidate): number {
  const byNumber = (a.luckyNumber ?? 0) - (b.luckyNumber ?? 0);
  if (byNumber !== 0) return byNumber;
  return a.uid < b.uid ? -1 : a.uid > b.uid ? 1 : 0;
}

export async function runWeightedDraw(params: {
  candidates: readonly DrawCandidate[];
  prizes: readonly RafflePrize[];
  alternates: number;
  randomIndex: (max: number) => number;
  isStillEligible: (candidate: DrawCandidate) => Promise<boolean>;
}): Promise<DrawOutcome> {
  // Ordem estável (número da sorte; sem número, o uid) para que a mesma sequência de
  // acaso dê o mesmo resultado.
  const pool = [...params.candidates]
    .filter((c) => c.tickets > 0)
    .sort(byStableOrder);
  const slots = prizeSlots(params.prizes);
  const wanted = slots.length + params.alternates;
  const picked: DrawCandidate[] = [];
  const skipped: DrawCandidate[] = [];

  while (picked.length < wanted && pool.length > 0) {
    const total = pool.reduce((sum, c) => sum + c.tickets, 0);
    const index = pickByTicket(pool, params.randomIndex(total));
    const [candidate] = pool.splice(index, 1);
    if (await params.isStillEligible(candidate!)) picked.push(candidate!);
    else skipped.push(candidate!);
  }

  const winners: RaffleWinner[] = slots
    .map((prizeId, slot) => ({prizeId, slot, c: picked[slot]}))
    .filter((w): w is {prizeId: string; slot: number; c: DrawCandidate} => w.c != null)
    .map(({prizeId, slot, c}) => ({
      slot,
      prizeId,
      uid: c.uid,
      publicName: c.publicName,
      photoUrl: c.photoUrl,
      luckyNumber: c.luckyNumber,
      tickets: c.tickets,
      status: "pending",
      fromAlternate: false,
      reason: null,
      resolvedAt: null,
    }));
  const alternates: RaffleAlternate[] = picked.slice(slots.length).map((c) => ({
    uid: c.uid,
    publicName: c.publicName,
    photoUrl: c.photoUrl,
    luckyNumber: c.luckyNumber,
    tickets: c.tickets,
    promoted: false,
  }));
  return {winners, alternates, skipped};
}

export type ResolveResult =
  | {ok: true; winners: RaffleWinner[]; alternatesList: RaffleAlternate[]; promoted: RaffleWinner | null}
  | {ok: false; reason: "not_found" | "not_pending"};

/**
 * Entrega ou desclassificação de um ganhador. Desclassificar promove o próximo
 * suplente não usado para o mesmo prêmio (nova vaga no fim de `winners`).
 */
export function resolveWinner(params: {
  winners: readonly RaffleWinner[];
  alternatesList: readonly RaffleAlternate[];
  slot: number;
  outcome: "delivered" | "disqualified";
  reason: string | null;
  now: Timestamp;
}): ResolveResult {
  const current = params.winners.find((w) => w.slot === params.slot);
  if (!current) return {ok: false, reason: "not_found"};
  if (current.status !== "pending") return {ok: false, reason: "not_pending"};

  const resolved: RaffleWinner = {
    ...current,
    status: params.outcome,
    reason: params.outcome === "disqualified" ? params.reason : null,
    resolvedAt: params.now,
  };
  const winners = params.winners.map((w) => (w.slot === params.slot ? resolved : w));
  if (params.outcome === "delivered") {
    return {ok: true, winners, alternatesList: [...params.alternatesList], promoted: null};
  }

  const nextIndex = params.alternatesList.findIndex((a) => !a.promoted);
  if (nextIndex < 0) return {ok: true, winners, alternatesList: [...params.alternatesList], promoted: null};
  const next = params.alternatesList[nextIndex]!;
  const promoted: RaffleWinner = {
    slot: winners.reduce((max, w) => Math.max(max, w.slot), -1) + 1,
    prizeId: current.prizeId,
    uid: next.uid,
    publicName: next.publicName,
    photoUrl: next.photoUrl,
    luckyNumber: next.luckyNumber,
    tickets: next.tickets,
    status: "pending",
    fromAlternate: true,
    reason: null,
    resolvedAt: null,
  };
  const alternatesList = params.alternatesList.map((a, i) => (i === nextIndex ? {...a, promoted: true} : a));
  return {ok: true, winners: [...winners, promoted], alternatesList, promoted};
}
