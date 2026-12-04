import {HttpsError} from "firebase-functions/v2/https";
import {
  DEFAULT_PRIZE_DRAW_RULES,
  MAX_REQUIREMENTS_PER_PRIZE,
  PRIZE_ELIGIBILITIES,
  PRIZE_STATUSES,
  REQUIREMENT_TYPES,
  type AwardOutcome,
  type PrizeDrawRules,
  type PrizeEligibility,
  type PrizeStatus,
  type RequirementType,
} from "./prize-draw-model";

/**
 * Validação da entrada das callables do sorteio de brindes. Nada aqui confia no
 * cliente: tudo que não confere vira `invalid-argument` com mensagem em
 * português.
 */

type Raw = Record<string, unknown>;

const ID_PATTERN = /^[A-Za-z0-9_-]{1,100}$/;
const NAME_MAX = 80;
const SPONSOR_MAX = 80;
const URL_MAX = 1000;
const TEXT_MAX = 280;
const QUANTITY_MAX = 1000;
const MAX_PRIZE_IDS_PER_JOIN = 50;
/** Usuário do Instagram: letras, números, ponto e sublinhado, até 30. */
const INSTAGRAM_PATTERN = /^[a-z0-9._]{1,30}$/;

export const isObj = (v: unknown): v is Raw => v !== null && typeof v === "object" && !Array.isArray(v);

const invalid = (message: string): HttpsError => new HttpsError("invalid-argument", message);

const str = (v: unknown): string => (typeof v === "string" ? v.trim() : "");

export function parseId(raw: unknown, label: string): string {
  const id = str(raw);
  if (!ID_PATTERN.test(id)) throw invalid(`${label} inválido.`);
  return id;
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

function oneOf<T extends string>(raw: unknown, allowed: readonly T[], label: string): T {
  if (typeof raw !== "string" || !(allowed as readonly string[]).includes(raw)) {
    throw invalid(`${label} inválido.`);
  }
  return raw as T;
}

/**
 * "@Ana.Silva", "ana.silva" → "@ana.silva". Vazio → `null`. Link, espaço ou
 * caractere fora do padrão do Instagram → erro.
 */
export function normalizeInstagramHandle(raw: unknown): string | null {
  if (raw == null) return null;
  if (typeof raw !== "string") throw invalid("Instagram inválido.");
  const bare = raw.trim().replace(/^@/, "").toLowerCase();
  if (!bare) return null;
  if (!INSTAGRAM_PATTERN.test(bare)) {
    throw invalid("Informe só o seu @ do Instagram, sem link (ex.: @seuperfil).");
  }
  return `@${bare}`;
}

export interface RequirementInput {
  id: string | null;
  type: RequirementType;
  handle: string | null;
  url: string | null;
  text: string | null;
}

export interface PrizeInput {
  id: string | null;
  name: string;
  quantity: number;
  sponsorName: string | null;
  imageUrl: string | null;
  eligibility: PrizeEligibility;
  requirements: RequirementInput[];
  status: PrizeStatus;
}

function parseRequirement(raw: unknown): RequirementInput {
  if (!isObj(raw)) throw invalid("Requisito inválido.");
  const type = oneOf(raw["type"], REQUIREMENT_TYPES, "Tipo de requisito");
  const text = optionalText(raw["text"], TEXT_MAX, "Texto do requisito");
  if (type === "custom" && !text) throw invalid("Requisito personalizado precisa de texto.");
  const handleRaw = raw["handle"];
  const handle = handleRaw == null || handleRaw === "" ? null : normalizeInstagramHandle(handleRaw);
  return {
    id: raw["id"] == null || raw["id"] === "" ? null : parseId(raw["id"], "Id do requisito"),
    type,
    handle,
    url: optionalHttpsUrl(raw["url"], "Link do post"),
    text,
  };
}

function parseQuantity(raw: unknown): number {
  const n = Number(raw);
  if (!Number.isInteger(n) || n < 1 || n > QUANTITY_MAX) {
    throw invalid(`Quantidade precisa ser um número inteiro entre 1 e ${QUANTITY_MAX}.`);
  }
  return n;
}

export function parsePrizeInput(raw: unknown): PrizeInput {
  if (!isObj(raw)) throw invalid("Brinde inválido.");
  const name = str(raw["name"]);
  if (!name) throw invalid("Dê um nome ao brinde.");
  if (name.length > NAME_MAX) throw invalid(`Nome do brinde pode ter no máximo ${NAME_MAX} caracteres.`);
  const reqsRaw = raw["requirements"] ?? [];
  if (!Array.isArray(reqsRaw)) throw invalid("Requisitos inválidos.");
  if (reqsRaw.length > MAX_REQUIREMENTS_PER_PRIZE) {
    throw invalid(`Cada brinde aceita no máximo ${MAX_REQUIREMENTS_PER_PRIZE} requisitos.`);
  }
  const requirements = reqsRaw.map(parseRequirement);
  const ids = requirements.map((r) => r.id).filter((id): id is string => id !== null);
  if (new Set(ids).size !== ids.length) throw invalid("Requisitos com id repetido.");
  return {
    id: raw["id"] == null || raw["id"] === "" ? null : parseId(raw["id"], "Id do brinde"),
    name,
    quantity: parseQuantity(raw["quantity"]),
    sponsorName: optionalText(raw["sponsorName"], SPONSOR_MAX, "Nome do apoiador"),
    imageUrl: optionalHttpsUrl(raw["imageUrl"], "Foto do brinde"),
    eligibility: oneOf(raw["eligibility"], PRIZE_ELIGIBILITIES, "Elegibilidade"),
    requirements,
    status: oneOf(raw["status"], PRIZE_STATUSES, "Status do brinde"),
  };
}

export function parseRules(raw: unknown): PrizeDrawRules {
  if (!isObj(raw)) throw invalid("Regras inválidas.");
  const pick = (key: keyof PrizeDrawRules): boolean => {
    const v = raw[key];
    if (v == null) return DEFAULT_PRIZE_DRAW_RULES[key];
    if (typeof v !== "boolean") throw invalid(`Regra ${key} inválida.`);
    return v;
  };
  return {onePrizePerAthlete: pick("onePrizePerAthlete"), requirePresence: pick("requirePresence")};
}

/**
 * `drawAt`: ausente = não mexe (`undefined`); `null` = limpa; número (ms) ou
 * texto ISO = horário.
 */
export function parseDrawAt(raw: unknown): number | null | undefined {
  if (raw === undefined) return undefined;
  if (raw === null || raw === "") return null;
  const ms = typeof raw === "number" ? raw : typeof raw === "string" ? Date.parse(raw) : NaN;
  if (!Number.isFinite(ms) || ms <= 0) throw invalid("Horário do sorteio inválido.");
  return ms;
}

export interface JoinInput {
  tournamentId: string;
  prizeIds: string[];
  declared: Record<string, string[]>;
  instagramHandle: string | null;
}

export function parseJoinInput(raw: unknown): JoinInput {
  const data = isObj(raw) ? raw : {};
  const tournamentId = parseId(data["tournamentId"], "Torneio");
  const idsRaw = data["prizeIds"];
  if (!Array.isArray(idsRaw) || idsRaw.length === 0 || idsRaw.length > MAX_PRIZE_IDS_PER_JOIN) {
    throw invalid("Escolha ao menos um brinde.");
  }
  const prizeIds = [...new Set(idsRaw.map((id) => parseId(id, "Brinde")))];
  const declaredRaw = isObj(data["declaredRequirementIds"]) ? data["declaredRequirementIds"] : {};
  const declared: Record<string, string[]> = {};
  for (const prizeId of prizeIds) {
    const list = declaredRaw[prizeId];
    if (list == null) continue;
    if (!Array.isArray(list) || list.length > MAX_REQUIREMENTS_PER_PRIZE) {
      throw invalid("Requisitos declarados inválidos.");
    }
    declared[prizeId] = [...new Set(list.map((id) => parseId(id, "Requisito")))];
  }
  return {tournamentId, prizeIds, declared, instagramHandle: normalizeInstagramHandle(data["instagramHandle"])};
}

export interface ResolveInput {
  tournamentId: string;
  prizeId: string;
  awardIndex: number;
  outcome: AwardOutcome;
  unmetRequirementId: string | null;
  checkedRequirementIds: string[];
}

export function parseResolveInput(raw: unknown): ResolveInput {
  const data = isObj(raw) ? raw : {};
  const awardIndex = Number(data["awardIndex"]);
  if (!Number.isInteger(awardIndex) || awardIndex < 0) throw invalid("awardIndex inválido.");
  const checkedRaw = data["checkedRequirementIds"] ?? [];
  if (!Array.isArray(checkedRaw) || checkedRaw.length > MAX_REQUIREMENTS_PER_PRIZE) {
    throw invalid("Requisitos conferidos inválidos.");
  }
  const unmetRaw = data["unmetRequirementId"];
  return {
    tournamentId: parseId(data["tournamentId"], "Torneio"),
    prizeId: parseId(data["prizeId"], "Brinde"),
    awardIndex,
    outcome: oneOf(data["outcome"], ["delivered", "absent", "unmet"] as const, "Resultado"),
    unmetRequirementId: unmetRaw == null || unmetRaw === "" ? null : parseId(unmetRaw, "Requisito"),
    checkedRequirementIds: [...new Set(checkedRaw.map((id) => parseId(id, "Requisito")))],
  };
}

export function parseExpectedAwardIndex(raw: unknown): number {
  const n = Number(raw);
  if (raw == null || !Number.isInteger(n) || n < 0) throw invalid("expectedAwardIndex obrigatório.");
  return n;
}
