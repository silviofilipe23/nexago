import { callableErrorMessage } from '../../data/callable-error';

/**
 * Brindes de aniversário no backoffice: o contrato das callables de
 * `functions/src/birthday-gifts.ts` e os cálculos puros da tela.
 */

export type GiftType = 'store_coupon' | 'none';
export type CapAction = 'greeting' | 'hold';
export type ValidityDays = 7 | 15 | 30;
export const VALIDITY_OPTIONS: readonly ValidityDays[] = [7, 15, 30];
export const PERCENT_MIN = 5;
export const PERCENT_MAX = 50;
export const TITLE_MAX = 80;
export const BODY_MAX = 240;

export interface BirthdayGiftConfig {
  enabled: boolean;
  audience: { activeWithinDays: number | null; minAccountAgeDays: number | null; requireApp: boolean };
  gift: { type: GiftType; percent: number; minOrderCents: number | null; validityDays: ValidityDays };
  message: { title: string; body: string; greetingBody: string };
  reminder: boolean;
  budget: { monthlyCapCents: number | null; onCap: CapAction };
}

export type RowStatus = 'sent' | 'greeting' | 'held' | 'scheduled' | 'out';

export interface OverviewRow {
  uid: string;
  name: string;
  dateKey: string;
  age: number | null;
  status: RowStatus;
  reason: string | null;
  grantId: string | null;
}

export interface BirthdayOverview {
  generatedAtMs: number;
  today: string;
  month: string;
  config: BirthdayGiftConfig;
  version: number;
  kpis: {
    birthdaysMonth: number;
    birthdaysWeek: number;
    birthdaysToday: number;
    sent: number;
    opened: number;
    redeemed: number;
  };
  budget: { spentCents: number; capCents: number | null; forecastCents: number | null };
  audience: { monthCelebrants: number; monthEligible: number; excluded: Record<string, number> };
  upcoming: OverviewRow[];
  held: OverviewRow[];
  missingBirthDate: number;
}

const BRL = new Intl.NumberFormat('pt-BR', { style: 'currency', currency: 'BRL', maximumFractionDigits: 0 });

export function brl(cents: number): string {
  return BRL.format(Math.round(cents / 100)).replace(/ /g, ' ');
}

/** Reais digitados ("1.200", "80") → centavos; vazio = sem valor; inválido = NaN. */
export function centsFromReais(text: string): number | null {
  const clean = text.trim().replace(/\./g, '').replace(',', '.');
  if (clean === '') return null;
  const n = Number(clean);
  return Number.isFinite(n) && n > 0 ? Math.round(n * 100) : Number.NaN;
}

export function reaisFromCents(cents: number | null): string {
  return cents === null ? '' : String(Math.round(cents / 100));
}

/** Dias digitados; vazio = filtro desligado (`null`). */
export function daysFromText(text: string): number | null {
  const clean = text.trim();
  if (clean === '') return null;
  const n = Number(clean);
  return Number.isInteger(n) && n > 0 && n <= 3650 ? n : Number.NaN;
}

/** Campos inválidos (mesmo contrato do servidor). */
export function configProblems(c: BirthdayGiftConfig): string[] {
  const out: string[] = [];
  const badDays = (v: number | null) => v !== null && (!Number.isInteger(v) || v <= 0);
  if (badDays(c.audience.activeWithinDays)) out.push('audience.activeWithinDays');
  if (badDays(c.audience.minAccountAgeDays)) out.push('audience.minAccountAgeDays');
  if (!Number.isInteger(c.gift.percent) || c.gift.percent < PERCENT_MIN || c.gift.percent > PERCENT_MAX) {
    out.push('gift.percent');
  }
  if (c.gift.minOrderCents !== null && !(c.gift.minOrderCents > 0)) out.push('gift.minOrderCents');
  const text = (v: string, max: number) => v.trim().length > 0 && v.trim().length <= max;
  if (!text(c.message.title, TITLE_MAX)) out.push('message.title');
  if (!text(c.message.body, BODY_MAX)) out.push('message.body');
  if (!text(c.message.greetingBody, BODY_MAX)) out.push('message.greetingBody');
  if (c.budget.monthlyCapCents !== null && !(c.budget.monthlyCapCents > 0)) out.push('budget.monthlyCapCents');
  return out;
}

export function sameConfig(a: BirthdayGiftConfig, b: BirthdayGiftConfig): boolean {
  return JSON.stringify(a) === JSON.stringify(b);
}

/** `DD/MM` de uma data `AAAA-MM-DD`. */
export function dayMonth(dateKey: string): string {
  return dateKey.length >= 10 ? `${dateKey.slice(8, 10)}/${dateKey.slice(5, 7)}` : '';
}

const WEEKDAYS = ['dom', 'seg', 'ter', 'qua', 'qui', 'sex', 'sáb'];

/** "Hoje", "Amanhã" ou "sáb 12/12". */
export function dayLabel(dateKey: string, today: string): string {
  if (dateKey === today) return 'Hoje';
  const ms = Date.parse(`${dateKey}T12:00:00Z`);
  if (ms - Date.parse(`${today}T12:00:00Z`) === 86_400_000) return 'Amanhã';
  return `${WEEKDAYS[new Date(ms).getUTCDay()]} ${dayMonth(dateKey)}`;
}

/** Dia + validade do cupom dado hoje, como o atleta vai ler. */
export function expiresLabel(today: string, validityDays: number): string {
  const ms = Date.parse(`${today}T12:00:00Z`) + (validityDays - 1) * 86_400_000;
  return dayMonth(new Date(ms).toISOString().slice(0, 10));
}

export function giftLabel(c: BirthdayGiftConfig): string {
  return c.gift.type === 'store_coupon' ? `${c.gift.percent}% na Loja nexaGO` : 'só os parabéns';
}

/** Mesma troca de marcadores do servidor. */
export function renderText(template: string, values: { firstName: string; gift: string; expires: string }): string {
  return template
    .replace(/\[primeiro nome\]/gi, values.firstName)
    .replace(/\[brinde\]/gi, values.gift)
    .replace(/\[validade\]/gi, values.expires)
    .replace(/\s{2,}/g, ' ')
    .trim();
}

export interface PreviewText {
  title: string;
  body: string;
}

export function previewText(c: BirthdayGiftConfig, firstName: string, today: string): PreviewText {
  const hasGift = c.gift.type === 'store_coupon';
  const values = {
    firstName,
    gift: hasGift ? giftLabel(c) : '',
    expires: hasGift ? expiresLabel(today, c.gift.validityDays) : '',
  };
  return {
    title: renderText(c.message.title, values),
    body: renderText(hasGift ? c.message.body : c.message.greetingBody, values),
  };
}

export const STATUS_LABELS: Record<RowStatus, string> = {
  sent: 'Enviado',
  greeting: 'Só parabéns',
  held: 'Revisar',
  scheduled: 'Agendado',
  out: 'Fora da regra',
};

export const REASON_LABELS: Record<string, string> = {
  not_active: 'cadastro incompleto ou conta inativa',
  inactive_recent: 'não abre o app há muito tempo',
  new_account: 'conta nova',
  no_app: 'sem o app instalado',
  twin: 'conta repetida da mesma pessoa',
  birth_date_changed: 'mudou a data de nascimento há pouco',
  budget: 'teto do mês atingido',
};

export function reasonLabel(reason: string | null): string {
  return reason ? (REASON_LABELS[reason] ?? reason) : '';
}

/** Barra de custo: parte gasta e parte prevista, em % do teto (máx. 100). */
export function budgetBar(b: BirthdayOverview['budget']): { spentPct: number; forecastPct: number } {
  if (!b.capCents) return { spentPct: 0, forecastPct: 0 };
  const pct = (v: number) => Math.max(0, Math.min(100, Math.round((v / b.capCents!) * 100)));
  const spentPct = pct(b.spentCents);
  return { spentPct, forecastPct: b.forecastCents === null ? spentPct : Math.max(spentPct, pct(b.forecastCents)) };
}

/** "32% abriram" e afins; sem base, traço. */
export function rate(part: number, total: number): string {
  return total > 0 ? `${Math.round((part / total) * 100)}%` : '—';
}

/** Códigos em que a callable já responde em português dizendo o que fazer. */
const SERVER_MESSAGE_CODES = ['functions/failed-precondition', 'functions/invalid-argument', 'functions/aborted'];

export function birthdayErrorMessage(error: unknown): string {
  const code = typeof (error as { code?: unknown })?.code === 'string' ? (error as { code: string }).code : '';
  const message =
    typeof (error as { message?: unknown })?.message === 'string' ? (error as { message: string }).message : '';
  if (message && SERVER_MESSAGE_CODES.includes(code)) return message;
  // `not-found` cru = callable ainda não publicada (ou presente apagado).
  if (code === 'functions/not-found') return message && message !== 'NOT FOUND' ? message : 'Função não publicada neste ambiente.';
  return callableErrorMessage(error);
}
