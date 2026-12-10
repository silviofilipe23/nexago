/**
 * Brindes de aniversário: a parte pura (regra, datas, quem recebe o quê, textos).
 * A leitura/escrita no Firestore e as callables ficam em `birthday-gifts.ts`.
 * Contrato: docs/superpowers/specs/2026-12-10-brindes-de-aniversario-design.md.
 */
import type {AthleteBaseStatus} from "./athlete-base-model";

export const BIRTHDAY_CONFIG_PATH = "appAdminConfig/birthdayGifts";
export const BIRTHDAY_GRANTS = "birthdayGiftGrants";
export const BIRTHDAY_INDEX = "birthdayGiftBirthdays";
export const BIRTHDAY_NOTIFICATION_TYPE = "birthday_gift";

const DAY_MS = 86_400_000;
/** Quem mudou a data de nascimento há menos que isso fica segurado para revisão. */
export const BIRTH_DATE_CHANGE_HOLD_DAYS = 30;
/** O lembrete sai quando faltam estes dias para o cupom vencer. */
export const REMINDER_DAYS_BEFORE = 3;
/** "Só parabéns" fica na Início por estes dias. */
export const GREETING_VISIBLE_DAYS = 3;

export type GiftType = "store_coupon" | "none";
export type CapAction = "greeting" | "hold";
export const VALIDITY_OPTIONS = [7, 15, 30] as const;
export type ValidityDays = typeof VALIDITY_OPTIONS[number];
export const PERCENT_MIN = 5;
export const PERCENT_MAX = 50;
const TEXT_MAX = {title: 80, body: 240};

export interface BirthdayGiftConfig {
  enabled: boolean;
  audience: {
    /** Visto (app ou portal) nos últimos N dias; `null` = sem filtro. */
    activeWithinDays: number | null;
    /** Conta com N dias ou mais; `null` = sem filtro. */
    minAccountAgeDays: number | null;
    requireApp: boolean;
  };
  gift: {
    type: GiftType;
    percent: number;
    minOrderCents: number | null;
    validityDays: ValidityDays;
  };
  message: {title: string; body: string; greetingBody: string};
  reminder: boolean;
  budget: {monthlyCapCents: number | null; onCap: CapAction};
}

export const DEFAULT_BIRTHDAY_CONFIG: BirthdayGiftConfig = {
  enabled: false,
  audience: {activeWithinDays: 90, minAccountAgeDays: 30, requireApp: false},
  gift: {type: "store_coupon", percent: 15, minOrderCents: 8000, validityDays: 30},
  message: {
    title: "Parabéns, [primeiro nome]!",
    body: "Seu presente de aniversário chegou: [brinde]. Vale até [validade].",
    greetingBody: "Feliz aniversário! A equipe nexaGO deseja um ano cheio de jogos na areia.",
  },
  reminder: true,
  budget: {monthlyCapCents: 120000, onCap: "greeting"},
};

type Data = Record<string, unknown>;

function obj(v: unknown): Data {
  return v !== null && typeof v === "object" && !Array.isArray(v) ? (v as Data) : {};
}

function positiveIntOrNull(v: unknown, fallback: number | null): number | null {
  if (v === null) return null;
  return typeof v === "number" && Number.isInteger(v) && v > 0 ? v : fallback;
}

function text(v: unknown, fallback: string): string {
  return typeof v === "string" && v.trim().length > 0 ? v.trim() : fallback;
}

/** Lê o doc da regra tolerando campo ausente ou estragado (vale o padrão daquele campo). */
export function withBirthdayDefaults(raw: unknown): BirthdayGiftConfig {
  const d = obj(raw);
  const a = obj(d["audience"]);
  const g = obj(d["gift"]);
  const m = obj(d["message"]);
  const b = obj(d["budget"]);
  const def = DEFAULT_BIRTHDAY_CONFIG;
  const percent = g["percent"];
  const validity = g["validityDays"];
  return {
    enabled: d["enabled"] === true,
    audience: {
      activeWithinDays: positiveIntOrNull(a["activeWithinDays"], def.audience.activeWithinDays),
      minAccountAgeDays: positiveIntOrNull(a["minAccountAgeDays"], def.audience.minAccountAgeDays),
      requireApp: typeof a["requireApp"] === "boolean" ? a["requireApp"] : def.audience.requireApp,
    },
    gift: {
      type: g["type"] === "none" ? "none" : "store_coupon",
      percent: typeof percent === "number" && Number.isInteger(percent) &&
        percent >= PERCENT_MIN && percent <= PERCENT_MAX ? percent : def.gift.percent,
      minOrderCents: positiveIntOrNull(g["minOrderCents"], def.gift.minOrderCents),
      validityDays: (VALIDITY_OPTIONS as readonly unknown[]).includes(validity) ?
        validity as ValidityDays : def.gift.validityDays,
    },
    message: {
      title: text(m["title"], def.message.title),
      body: text(m["body"], def.message.body),
      greetingBody: text(m["greetingBody"], def.message.greetingBody),
    },
    reminder: typeof d["reminder"] === "boolean" ? d["reminder"] : def.reminder,
    budget: {
      monthlyCapCents: positiveIntOrNull(b["monthlyCapCents"], def.budget.monthlyCapCents),
      onCap: b["onCap"] === "hold" ? "hold" : "greeting",
    },
  };
}

function isPositiveIntOrNull(v: unknown): boolean {
  return v === null || (typeof v === "number" && Number.isInteger(v) && v > 0);
}

function validText(v: unknown, max: number): boolean {
  return typeof v === "string" && v.trim().length > 0 && v.trim().length <= max;
}

/** Campos inválidos da regra enviada pelo backoffice (vazio = ok). */
export function birthdayConfigErrors(input: unknown): string[] {
  const d = obj(input);
  const a = obj(d["audience"]);
  const g = obj(d["gift"]);
  const m = obj(d["message"]);
  const b = obj(d["budget"]);
  const fields: string[] = [];
  if (typeof d["enabled"] !== "boolean") fields.push("enabled");
  if (!isPositiveIntOrNull(a["activeWithinDays"]) || (a["activeWithinDays"] as number) > 3650) {
    fields.push("audience.activeWithinDays");
  }
  if (!isPositiveIntOrNull(a["minAccountAgeDays"]) || (a["minAccountAgeDays"] as number) > 3650) {
    fields.push("audience.minAccountAgeDays");
  }
  if (typeof a["requireApp"] !== "boolean") fields.push("audience.requireApp");
  if (g["type"] !== "store_coupon" && g["type"] !== "none") fields.push("gift.type");
  const percent = g["percent"];
  if (typeof percent !== "number" || !Number.isInteger(percent) || percent < PERCENT_MIN || percent > PERCENT_MAX) {
    fields.push("gift.percent");
  }
  if (!isPositiveIntOrNull(g["minOrderCents"])) fields.push("gift.minOrderCents");
  if (!(VALIDITY_OPTIONS as readonly unknown[]).includes(g["validityDays"])) fields.push("gift.validityDays");
  if (!validText(m["title"], TEXT_MAX.title)) fields.push("message.title");
  if (!validText(m["body"], TEXT_MAX.body)) fields.push("message.body");
  if (!validText(m["greetingBody"], TEXT_MAX.body)) fields.push("message.greetingBody");
  if (typeof d["reminder"] !== "boolean") fields.push("reminder");
  if (!isPositiveIntOrNull(b["monthlyCapCents"])) fields.push("budget.monthlyCapCents");
  if (b["onCap"] !== "greeting" && b["onCap"] !== "hold") fields.push("budget.onCap");
  return fields;
}

// ---------------------------------------------------------------- datas (civis, São Paulo)

const SP_DAY = new Intl.DateTimeFormat("en-CA", {
  timeZone: "America/Sao_Paulo", year: "numeric", month: "2-digit", day: "2-digit",
});

/** `AAAA-MM-DD` do dia em São Paulo. */
export function spDateKey(at: Date): string {
  return SP_DAY.format(at);
}

export function addDays(dateKey: string, days: number): string {
  const ms = Date.parse(`${dateKey}T12:00:00Z`) + days * DAY_MS;
  return new Date(ms).toISOString().slice(0, 10);
}

export function isLeapYear(year: number): boolean {
  return (year % 4 === 0 && year % 100 !== 0) || year % 400 === 0;
}

/**
 * Dia em que o aniversário é comemorado em `year` (`AAAA-MM-DD`); "" sem data de nascimento.
 * Quem nasceu em 29/02 comemora em 28/02 nos anos comuns.
 */
export function celebrationDay(birthDay: string, year: number): string {
  const m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(birthDay);
  if (!m) return "";
  const monthDay = m[2] === "02" && m[3] === "29" && !isLeapYear(year) ? "02-28" : `${m[2]}-${m[3]}`;
  return `${year}-${monthDay}`;
}

/** Idade completada no dia comemorado; `null` quando não dá para calcular. */
export function ageOn(birthDay: string, dateKey: string): number | null {
  const by = Number(birthDay.slice(0, 4));
  const y = Number(dateKey.slice(0, 4));
  if (!by || !y || y < by) return null;
  return y - by;
}

/** `DD/MM` para o texto do atleta. */
export function dayMonthLabel(dateKey: string): string {
  return `${dateKey.slice(8, 10)}/${dateKey.slice(5, 7)}`;
}

/** Último dia (inclusivo) do cupom dado em `dateKey`. */
export function couponExpiresOn(dateKey: string, validityDays: number): string {
  return addDays(dateKey, validityDays - 1);
}

// ---------------------------------------------------------------- quem recebe

export interface BirthdayCandidate {
  uid: string;
  firstName: string;
  name: string;
  /** `AAAA-MM-DD`; "" sem data de nascimento. */
  birthDay: string;
  /** WhatsApp normalizado ("" quando não identifica ninguém). */
  phoneKey: string;
  status: AthleteBaseStatus;
  isAthlete: boolean;
  profileComplete: boolean;
  lastSeenMs: number | null;
  createdAtMs: number | null;
  hasApp: boolean;
  /** Quando a data de nascimento mudou pela última vez; `null` = nunca mudou desde que a vimos. */
  birthDayChangedAtMs: number | null;
}

export type OutReason = "not_active" | "inactive_recent" | "new_account" | "no_app";
export type HoldReason = "birth_date_changed" | "budget";
export type Verdict =
  | {kind: "eligible"}
  | {kind: "held"; reason: HoldReason}
  | {kind: "out"; reason: OutReason | "twin"};

/** A regra aplicada a um atleta, sem olhar a data nem o orçamento. */
export function classifyCandidate(c: BirthdayCandidate, config: BirthdayGiftConfig, nowMs: number): Verdict {
  if (c.status !== "active" || !c.isAthlete) return {kind: "out", reason: "not_active"};
  const {activeWithinDays, minAccountAgeDays, requireApp} = config.audience;
  if (activeWithinDays !== null && (c.lastSeenMs === null || nowMs - c.lastSeenMs > activeWithinDays * DAY_MS)) {
    return {kind: "out", reason: "inactive_recent"};
  }
  if (minAccountAgeDays !== null && (c.createdAtMs === null || nowMs - c.createdAtMs < minAccountAgeDays * DAY_MS)) {
    return {kind: "out", reason: "new_account"};
  }
  if (requireApp && !c.hasApp) return {kind: "out", reason: "no_app"};
  if (c.birthDayChangedAtMs !== null && nowMs - c.birthDayChangedAtMs < BIRTH_DATE_CHANGE_HOLD_DAYS * DAY_MS) {
    return {kind: "held", reason: "birth_date_changed"};
  }
  return {kind: "eligible"};
}

/** Quem comemora no dia `dateKey`. */
export function celebrantsOn(candidates: readonly BirthdayCandidate[], dateKey: string): BirthdayCandidate[] {
  const year = Number(dateKey.slice(0, 4));
  return candidates.filter((c) => c.birthDay !== "" && celebrationDay(c.birthDay, year) === dateKey);
}

/**
 * Classifica os aniversariantes de um dia e tira as contas gêmeas (mesmo WhatsApp: só a vista
 * por último fica). Gêmeas comemoram no mesmo dia porque o aniversário faz parte da identidade.
 */
export function verdictsForDay(
  celebrants: readonly BirthdayCandidate[],
  config: BirthdayGiftConfig,
  nowMs: number,
): Map<string, Verdict> {
  const out = new Map<string, Verdict>();
  for (const c of celebrants) out.set(c.uid, classifyCandidate(c, config, nowMs));
  const byPhone = new Map<string, BirthdayCandidate[]>();
  for (const c of celebrants) {
    if (!c.phoneKey || out.get(c.uid)?.kind === "out") continue;
    byPhone.set(c.phoneKey, [...(byPhone.get(c.phoneKey) ?? []), c]);
  }
  for (const group of byPhone.values()) {
    if (group.length < 2) continue;
    const keep = [...group].sort((a, b) => (b.lastSeenMs ?? 0) - (a.lastSeenMs ?? 0) || a.uid.localeCompare(b.uid))[0];
    for (const c of group) if (c.uid !== keep.uid) out.set(c.uid, {kind: "out", reason: "twin"});
  }
  return out;
}

export type PlannedKind = "gift" | "greeting" | "held";

export interface PlannedGrant {
  uid: string;
  kind: PlannedKind;
  holdReason: HoldReason | null;
}

/** O que cada aniversariante do dia recebe. Quem já tem presente no ano fica de fora. */
export function planBirthdayGifts(params: {
  candidates: readonly BirthdayCandidate[];
  config: BirthdayGiftConfig;
  today: string;
  nowMs: number;
  alreadyGranted: ReadonlySet<string>;
  spentCents: number;
}): PlannedGrant[] {
  const {config, today, nowMs, alreadyGranted, spentCents} = params;
  const celebrants = celebrantsOn(params.candidates, today).filter((c) => !alreadyGranted.has(c.uid));
  const verdicts = verdictsForDay(celebrants, config, nowMs);
  const cap = config.budget.monthlyCapCents;
  const capReached = cap !== null && spentCents >= cap;
  const plan: PlannedGrant[] = [];
  for (const c of celebrants) {
    const v = verdicts.get(c.uid);
    if (!v || v.kind === "out") continue;
    if (v.kind === "held") {
      plan.push({uid: c.uid, kind: "held", holdReason: v.reason});
    } else if (config.gift.type === "none") {
      plan.push({uid: c.uid, kind: "greeting", holdReason: null});
    } else if (capReached && config.budget.onCap === "hold") {
      plan.push({uid: c.uid, kind: "held", holdReason: "budget"});
    } else {
      plan.push({uid: c.uid, kind: capReached ? "greeting" : "gift", holdReason: null});
    }
  }
  return plan;
}

// ---------------------------------------------------------------- textos e cupom

export function giftLabel(gift: {percent: number}): string {
  return `${gift.percent}% na Loja nexaGO`;
}

/** Troca `[primeiro nome]`, `[brinde]` e `[validade]` (sem diferenciar maiúsculas). */
export function renderBirthdayText(
  template: string,
  values: {firstName: string; gift: string; expires: string},
): string {
  return template
    .replace(/\[primeiro nome\]/gi, values.firstName)
    .replace(/\[brinde\]/gi, values.gift)
    .replace(/\[validade\]/gi, values.expires)
    .replace(/\s{2,}/g, " ")
    .trim();
}

/** Primeiro nome para o texto: do nome completo, do Auth ou do apelido; "atleta" sem nenhum. */
export function firstNameOf(nickname: string | null, fullName: string | null, displayName: string | null): string {
  for (const v of [fullName, displayName, nickname]) {
    const first = (v ?? "").trim().split(/\s+/)[0];
    if (first) return first;
  }
  return "atleta";
}

/** Sem 0/O e 1/I/L: o atleta lê o código na tela e digita. */
const CODE_ALPHABET = "ABCDEFGHJKMNPQRSTUVWXYZ23456789";
export const COUPON_PREFIX = "NIVER";

/** Código pessoal (`NIVER` + 6), dentro do formato dos cupons da Loja (`[A-Z0-9]{4,20}`). */
export function birthdayCouponCode(random: () => number = Math.random): string {
  let suffix = "";
  for (let i = 0; i < 6; i++) suffix += CODE_ALPHABET[Math.floor(random() * CODE_ALPHABET.length)];
  return `${COUPON_PREFIX}${suffix}`;
}

// ---------------------------------------------------------------- números do mês

/**
 * Previsão do gasto até o fim do mês: o que já saiu mais os aniversariantes que ainda faltam,
 * pela taxa de resgate e pelo desconto médio do mês. Sem resgate no mês ainda, não há base.
 */
export function forecastMonthCents(params: {
  spentCents: number;
  redeemed: number;
  sent: number;
  remainingEligible: number;
}): number | null {
  const {spentCents, redeemed, sent, remainingEligible} = params;
  if (redeemed === 0 || sent === 0) return null;
  const perRedemption = spentCents / redeemed;
  const rate = redeemed / sent;
  return Math.round(spentCents + remainingEligible * rate * perRedemption);
}
