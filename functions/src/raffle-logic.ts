import {Timestamp} from "firebase-admin/firestore";
import type {RaffleInput, RequirementInput} from "./raffle-input";
import {raffleGenesisHash} from "./raffle-log";
import {entryModeOf, type RaffleDoc, type RafflePrize, type RaffleReferral, type RaffleRequirement} from "./raffle-model";

/**
 * Regras de edição do sorteio nexaGO — puras. A callable só lê, chama aqui e grava.
 * Erros voltam como `{error}` com a mensagem para a tela; a callable converte em
 * `failed-precondition`.
 */

export type UpsertResult = {doc: RaffleDoc} | {error: string};

function toRequirement(input: RequirementInput, newId: () => string): RaffleRequirement {
  return {
    id: input.id ?? newId(),
    kind: input.kind,
    sports: input.sports,
    state: input.state,
    city: input.city,
    min: input.min,
    before: input.beforeMs === null ? null : Timestamp.fromMillis(input.beforeMs),
    handle: input.handle,
    url: input.url,
    text: input.text,
    gender: input.gender,
  };
}

function toPrize(input: RaffleInput["prizes"][number], newId: () => string): RafflePrize {
  return {
    id: input.id ?? newId(),
    name: input.name,
    quantity: input.quantity,
    sponsorName: input.sponsorName,
    imageUrl: input.imageUrl,
  };
}

/** Forma comparável de um requisito (sem id, `before` em ms). */
function requirementKey(r: RaffleRequirement | RequirementInput): string {
  const beforeMs = "beforeMs" in r ? r.beforeMs : r.before?.toMillis() ?? null;
  return JSON.stringify([r.kind, r.sports, r.state, r.city, r.min, beforeMs, r.handle, r.url, r.text, r.gender ?? null]);
}

export function newRaffleDoc(id: string, input: RaffleInput, now: Timestamp, newId: () => string): RaffleDoc {
  const genesis = raffleGenesisHash(id);
  return {
    id,
    title: input.title,
    description: input.description,
    coverUrl: input.coverUrl,
    status: "draft",
    entryMode: input.entryMode,
    closesAt: Timestamp.fromMillis(input.closesAtMs),
    drawAt: input.drawAtMs === null ? null : Timestamp.fromMillis(input.drawAtMs),
    prizes: input.prizes.map((p) => toPrize(p, newId)),
    requirements: input.requirements.map((r) => toRequirement(r, newId)),
    referral: input.referral,
    alternates: input.alternates,
    entrantCount: 0,
    ticketCount: 0,
    nextLuckyNumber: 1,
    winners: [],
    alternatesList: [],
    drawProof: null,
    log: [],
    genesisHash: genesis,
    headHash: genesis,
    publishedAt: null,
    closedAt: null,
    drawnAt: null,
    cancelledAt: null,
    cancelReason: null,
    createdAt: now,
    updatedAt: now,
  };
}

/** Campo a campo: o Firestore devolve mapas com as chaves em outra ordem. */
function sameReferral(a: RaffleReferral, b: RaffleReferral): boolean {
  return a.enabled === b.enabled &&
    a.ticketsPerReferral === b.ticketsPerReferral &&
    a.maxBonusTickets === b.maxBonusTickets;
}

function lockedRulesChanged(doc: RaffleDoc, input: RaffleInput): boolean {
  const before = doc.requirements.map(requirementKey);
  const after = input.requirements.map(requirementKey);
  return (
    JSON.stringify(before) !== JSON.stringify(after) ||
    !sameReferral(doc.referral, input.referral) ||
    doc.alternates !== input.alternates
  );
}

function prizesError(doc: RaffleDoc, input: RaffleInput): string | null {
  if (input.prizes.length !== doc.prizes.length) return "Com o sorteio aberto não dá para incluir ou remover prêmios.";
  for (const p of input.prizes) {
    const current = doc.prizes.find((c) => c.id === p.id);
    if (!current) return "Com o sorteio aberto não dá para incluir ou remover prêmios.";
    if (p.quantity < current.quantity) return "Com o sorteio aberto a quantidade de um prêmio só pode aumentar.";
  }
  return null;
}

export function applyRaffleEdit(
  doc: RaffleDoc,
  input: RaffleInput,
  now: Timestamp,
  newId: () => string,
): UpsertResult {
  if (doc.status === "draft") {
    const fresh = newRaffleDoc(doc.id, input, now, newId);
    // Os contadores acompanham as entradas: no rascunho só existem as de atletas escolhidos
    // (`selected`), que a callable acerta depois de gravar o doc.
    return {
      doc: {
        ...fresh,
        createdAt: doc.createdAt,
        log: doc.log,
        headHash: doc.headHash,
        entrantCount: doc.entrantCount,
        ticketCount: doc.ticketCount,
        nextLuckyNumber: doc.nextLuckyNumber,
      },
    };
  }
  if (doc.status !== "open") return {error: "Este sorteio não pode mais ser editado."};
  if (input.entryMode !== entryModeOf(doc)) {
    return {error: "A modalidade de participação só muda enquanto o sorteio é rascunho."};
  }
  if (input.closesAtMs < doc.closesAt.toMillis()) {
    return {error: "Com o sorteio aberto o prazo de inscrição só pode ser estendido."};
  }
  if (doc.entrantCount > 0 && lockedRulesChanged(doc, input)) {
    return {error: "Requisitos, indicação e suplentes ficam travados depois do primeiro participante."};
  }
  const prizeProblem = prizesError(doc, input);
  if (prizeProblem) return {error: prizeProblem};
  const requirements = doc.entrantCount > 0 ?
    doc.requirements :
    input.requirements.map((r) => toRequirement(r, newId));
  return {
    doc: {
      ...doc,
      title: input.title,
      description: input.description,
      coverUrl: input.coverUrl,
      closesAt: Timestamp.fromMillis(input.closesAtMs),
      drawAt: input.drawAtMs === null ? null : Timestamp.fromMillis(input.drawAtMs),
      prizes: input.prizes.map((p) => toPrize(p, newId)),
      requirements,
      referral: input.referral,
      alternates: input.alternates,
      updatedAt: now,
    },
  };
}

export type JoinGate =
  | {ok: true}
  | {ok: false; reason: "not_open" | "closed" | "no_signup_needed" | "invite_only"};

/**
 * Aceita entrada? `draft`/`cancelled` → not_open; fora do prazo ou depois → closed;
 * sorteio para todo mundo → no_signup_needed (não há inscrição); atletas escolhidos →
 * invite_only (só a equipe inclui, pelo backoffice).
 */
export function joinGate(doc: Pick<RaffleDoc, "status" | "closesAt" | "entryMode">, nowMs: number): JoinGate {
  const mode = entryModeOf(doc);
  if (mode === "everyone") return {ok: false, reason: "no_signup_needed"};
  if (mode === "selected") return {ok: false, reason: "invite_only"};
  if (doc.status === "draft" || doc.status === "cancelled") return {ok: false, reason: "not_open"};
  if (doc.status !== "open" || nowMs >= doc.closesAt.toMillis()) return {ok: false, reason: "closed"};
  return {ok: true};
}

/** Pode sortear? Aberto com prazo vencido, ou encerrado. */
export function canDraw(doc: Pick<RaffleDoc, "status" | "closesAt">, nowMs: number): boolean {
  return doc.status === "closed" || (doc.status === "open" && nowMs >= doc.closesAt.toMillis());
}
