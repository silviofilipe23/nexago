import {HttpsError} from "firebase-functions/v2/https";
import {isObj, normalizeInstagramHandle, parseId} from "./prize-draw-input";
import {
  AUTO_REQUIREMENT_KINDS,
  DECLARED_REQUIREMENT_KINDS,
  ENTRY_MODES,
  isAutoRequirement,
  isNoSignupMode,
  type EntryMode,
  RAFFLE_GENDERS,
  type RaffleGender,
  RAFFLE_LIMITS as L,
  type RaffleReferral,
  type RequirementKind,
} from "./raffle-model";

/**
 * Validação da entrada das callables do sorteio nexaGO. Nada aqui confia no cliente:
 * o que não confere vira `invalid-argument` com mensagem em português.
 * Datas chegam em milissegundos; viram `Timestamp` na callable.
 */

type Raw = Record<string, unknown>;

const RAFFLE_ID_PATTERN = /^[A-Za-z0-9]{10}$/;
const REF_CODE_PATTERN = /^[A-Z0-9]{6}$/;
const URL_MAX = 1000;
const SPORT_CODE_PATTERN = /^[A-Za-z]{2,40}$/;
const UF_PATTERN = /^[A-Z]{2}$/;
const CITY_MAX = 80;
// Uid do Firebase Auth (28 alfanuméricos no Auth real; contas de seed/teste usam outros formatos).
const UID_PATTERN = /^[A-Za-z0-9_-]{1,128}$/;

const invalid = (message: string): HttpsError => new HttpsError("invalid-argument", message);
const str = (v: unknown): string => (typeof v === "string" ? v.trim() : "");

export function parseRaffleId(raw: unknown): string {
  const id = str(raw);
  if (!RAFFLE_ID_PATTERN.test(id)) throw invalid("Sorteio inválido.");
  return id;
}

/** `ref` do link de indicação. Inválido vira `null` (um link mal colado não barra a entrada). */
export function parseRefCode(raw: unknown): string | null {
  const code = str(raw).toUpperCase();
  return REF_CODE_PATTERN.test(code) ? code : null;
}

function requiredText(raw: unknown, min: number, max: number, label: string): string {
  const value = str(raw);
  if (value.length < min) throw invalid(`${label} precisa ter pelo menos ${min} caracteres.`);
  if (value.length > max) throw invalid(`${label} pode ter no máximo ${max} caracteres.`);
  return value;
}

function optionalText(raw: unknown, max: number, label: string): string | null {
  if (raw == null || raw === "") return null;
  if (typeof raw !== "string") throw invalid(`${label} inválido.`);
  const value = raw.trim();
  if (!value) return null;
  if (value.length > max) throw invalid(`${label} pode ter no máximo ${max} caracteres.`);
  return value;
}

function optionalHttpsUrl(raw: unknown, label: string): string | null {
  const value = optionalText(raw, URL_MAX, label);
  if (value === null) return null;
  if (!/^https:\/\/\S+$/i.test(value)) throw invalid(`${label} precisa ser um link https.`);
  return value;
}

function intInRange(raw: unknown, min: number, max: number, label: string): number {
  const n = Number(raw);
  if (!Number.isInteger(n) || n < min || n > max) {
    throw invalid(`${label} precisa ser um número inteiro entre ${min} e ${max}.`);
  }
  return n;
}

function millis(raw: unknown, label: string): number {
  const n = Number(raw);
  if (!Number.isFinite(n) || n <= 0) throw invalid(`${label} inválida.`);
  return Math.trunc(n);
}

function optionalMillis(raw: unknown, label: string): number | null {
  return raw == null || raw === "" ? null : millis(raw, label);
}

const ALL_KINDS: readonly string[] = [...AUTO_REQUIREMENT_KINDS, ...DECLARED_REQUIREMENT_KINDS];

export interface RequirementInput {
  id: string | null;
  kind: RequirementKind;
  sports: string[] | null;
  state: string | null;
  city: string | null;
  min: number | null;
  beforeMs: number | null;
  handle: string | null;
  url: string | null;
  text: string | null;
  gender: RaffleGender | null;
}

function parseSports(raw: unknown): string[] {
  if (!Array.isArray(raw)) throw invalid("Escolha ao menos um esporte.");
  const codes = [...new Set(raw.map(str).filter(Boolean))];
  if (codes.length === 0) throw invalid("Escolha ao menos um esporte.");
  if (codes.length > L.sportsMax) throw invalid(`No máximo ${L.sportsMax} esportes.`);
  for (const code of codes) if (!SPORT_CODE_PATTERN.test(code)) throw invalid("Esporte inválido.");
  return codes;
}

export function parseRequirement(raw: unknown): RequirementInput {
  if (!isObj(raw)) throw invalid("Requisito inválido.");
  const kind = str(raw["kind"]);
  if (!ALL_KINDS.includes(kind)) throw invalid("Tipo de requisito inválido.");
  const base: RequirementInput = {
    id: raw["id"] == null || raw["id"] === "" ? null : parseId(raw["id"], "Id do requisito"),
    kind: kind as RequirementKind,
    sports: null,
    state: null,
    city: null,
    min: null,
    beforeMs: null,
    handle: null,
    url: null,
    text: optionalText(raw["text"], L.requirementTextMax, "Texto do requisito"),
    gender: null,
  };
  switch (base.kind) {
  case "sport":
    return {...base, sports: parseSports(raw["sports"])};
  case "location": {
    const state = str(raw["state"]).toUpperCase();
    if (!UF_PATTERN.test(state)) throw invalid("Informe a UF com 2 letras.");
    return {...base, state, city: optionalText(raw["city"], CITY_MAX, "Cidade")};
  }
  case "min_tournaments":
  case "min_bookings":
    return {...base, min: intInRange(raw["min"], 1, L.minCountMax, "Mínimo")};
  case "account_before":
    return {...base, beforeMs: millis(raw["beforeMs"] ?? raw["before"], "Data limite da conta")};
  case "gender": {
    const gender = str(raw["gender"]).toUpperCase();
    if (!(RAFFLE_GENDERS as readonly string[]).includes(gender)) throw invalid("Escolha o gênero: masculino ou feminino.");
    return {...base, gender: gender as RaffleGender};
  }
  case "follow":
  case "post_tag": {
    const handle = normalizeInstagramHandle(raw["handle"]);
    if (!handle) throw invalid("Informe o @ do perfil.");
    return {...base, handle};
  }
  case "comment": {
    const url = optionalHttpsUrl(raw["url"], "Link do post");
    if (!url) throw invalid("Informe o link do post para comentar.");
    return {...base, url};
  }
  case "custom":
    if (!base.text) throw invalid("Requisito personalizado precisa de texto.");
    return base;
  default:
    return base;
  }
}

export interface PrizeInput {
  id: string | null;
  name: string;
  quantity: number;
  sponsorName: string | null;
  imageUrl: string | null;
}

function parsePrize(raw: unknown): PrizeInput {
  if (!isObj(raw)) throw invalid("Prêmio inválido.");
  return {
    id: raw["id"] == null || raw["id"] === "" ? null : parseId(raw["id"], "Id do prêmio"),
    name: requiredText(raw["name"], 1, L.prizeNameMax, "Nome do prêmio"),
    quantity: intInRange(raw["quantity"], 1, L.prizeQuantityMax, "Quantidade"),
    sponsorName: optionalText(raw["sponsorName"], L.prizeNameMax, "Apoiador"),
    imageUrl: optionalHttpsUrl(raw["imageUrl"], "Foto do prêmio"),
  };
}

function parseReferral(raw: unknown): RaffleReferral {
  if (!isObj(raw) || raw["enabled"] !== true) {
    return {enabled: false, ticketsPerReferral: 1, maxBonusTickets: 10};
  }
  return {
    enabled: true,
    ticketsPerReferral: intInRange(raw["ticketsPerReferral"], 1, L.ticketsPerReferralMax, "Chances por amigo"),
    maxBonusTickets: intInRange(raw["maxBonusTickets"], 1, L.maxBonusTicketsMax, "Teto de chances extras"),
  };
}

export interface RaffleInput {
  raffleId: string | null;
  entryMode: EntryMode;
  title: string;
  description: string;
  coverUrl: string | null;
  closesAtMs: number;
  drawAtMs: number | null;
  prizes: PrizeInput[];
  requirements: RequirementInput[];
  referral: RaffleReferral;
  alternates: number;
  /** Só no `selected`: os atletas escolhidos (sem repetição). `null` nas outras modalidades. */
  participantUids: string[] | null;
}

/** Atletas escolhidos de um sorteio `selected`. Lista vazia vale (rascunho ainda sem escolha). */
export function parseParticipantUids(raw: unknown): string[] {
  if (raw == null) return [];
  if (!Array.isArray(raw)) throw invalid("Lista de atletas inválida.");
  const uids = [...new Set(raw.map(str).filter(Boolean))];
  if (uids.length > L.participantsMax) throw invalid(`No máximo ${L.participantsMax} atletas escolhidos.`);
  for (const uid of uids) if (!UID_PATTERN.test(uid)) throw invalid("Atleta inválido na lista.");
  return uids;
}

function parseEntryMode(raw: unknown): EntryMode {
  if (raw == null) return "signup";
  if (!(ENTRY_MODES as readonly unknown[]).includes(raw)) throw invalid("Modalidade de participação inválida.");
  return raw as EntryMode;
}

export function parseRaffleInput(raw: unknown): RaffleInput {
  if (!isObj(raw)) throw invalid("Dados do sorteio inválidos.");
  const prizesRaw = raw["prizes"];
  if (!Array.isArray(prizesRaw) || prizesRaw.length === 0) throw invalid("Cadastre ao menos um prêmio.");
  if (prizesRaw.length > L.prizesMax) throw invalid(`No máximo ${L.prizesMax} prêmios.`);
  const reqRaw = raw["requirements"] ?? [];
  if (!Array.isArray(reqRaw)) throw invalid("Requisitos inválidos.");
  if (reqRaw.length > L.requirementsMax) throw invalid(`No máximo ${L.requirementsMax} requisitos.`);
  const entryMode = parseEntryMode(raw["entryMode"]);
  const noSignup = isNoSignupMode(entryMode);
  const requirements = reqRaw.map(parseRequirement);
  if (noSignup && requirements.some((r) => !isAutoRequirement(r.kind))) {
    throw invalid(entryMode === "everyone" ?
      "Sorteio para todo mundo não aceita requisitos que o atleta declara: ninguém passa pela inscrição para confirmar." :
      "Sorteio com atletas escolhidos não aceita requisitos que o atleta declara: ninguém passa pela inscrição para confirmar.");
  }
  const closesAtMs = millis(raw["closesAt"], "Data de encerramento");
  const drawAtMs = optionalMillis(raw["drawAt"], "Data do sorteio");
  if (drawAtMs !== null && drawAtMs < closesAtMs) {
    throw invalid("O sorteio precisa ser depois do fim das inscrições.");
  }
  return {
    raffleId: raw["raffleId"] == null || raw["raffleId"] === "" ? null : parseRaffleId(raw["raffleId"]),
    entryMode,
    title: requiredText(raw["title"], L.titleMin, L.titleMax, "Título"),
    description: optionalText(raw["description"], L.descriptionMax, "Descrição") ?? "",
    coverUrl: optionalHttpsUrl(raw["coverUrl"], "Capa"),
    closesAtMs,
    drawAtMs,
    prizes: prizesRaw.map(parsePrize),
    requirements,
    // Sem inscrição não há link de entrada: indicação não se aplica.
    referral: noSignup ? parseReferral(null) : parseReferral(raw["referral"]),
    alternates: intInRange(raw["alternates"] ?? 0, 0, L.alternatesMax, "Suplentes"),
    participantUids: entryMode === "selected" ? parseParticipantUids(raw["participantUids"]) : null,
  };
}

export interface JoinInput {
  raffleId: string;
  declaredRequirementIds: string[];
  instagramHandle: string | null;
  ref: string | null;
}

export function parseJoinInput(raw: unknown): JoinInput {
  const data: Raw = isObj(raw) ? raw : {};
  const declaredRaw = data["declaredRequirementIds"] ?? [];
  if (!Array.isArray(declaredRaw) || declaredRaw.length > L.requirementsMax) {
    throw invalid("Confirmações inválidas.");
  }
  return {
    raffleId: parseRaffleId(data["raffleId"]),
    declaredRequirementIds: [...new Set(declaredRaw.map((v) => parseId(v, "Requisito")))],
    instagramHandle: normalizeInstagramHandle(data["instagramHandle"]),
    ref: parseRefCode(data["ref"]),
  };
}

export type WinnerOutcome = "delivered" | "disqualified";

export interface ResolveWinnerInput {
  raffleId: string;
  slot: number;
  outcome: WinnerOutcome;
  reason: string | null;
}

export function parseResolveWinnerInput(raw: unknown): ResolveWinnerInput {
  const data: Raw = isObj(raw) ? raw : {};
  const outcome = str(data["outcome"]);
  if (outcome !== "delivered" && outcome !== "disqualified") throw invalid("Resultado inválido.");
  const reason = optionalText(data["reason"], L.cancelReasonMax, "Motivo");
  if (outcome === "disqualified" && !reason) throw invalid("Informe o motivo da desclassificação.");
  return {
    raffleId: parseRaffleId(data["raffleId"]),
    slot: intInRange(data["slot"], 0, 10_000, "Posição"),
    outcome,
    reason,
  };
}

export function parseCancelReason(raw: unknown): string {
  return requiredText(raw, 3, L.cancelReasonMax, "Motivo do cancelamento");
}
