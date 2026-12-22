/**
 * Ranking Escada: calendário da rodada no fuso do ranking.
 *
 * A rodada começa às 00:00 de segunda (dia 1) e dura `durationDays` dias. A
 * apuração vai até as 12:00 da segunda seguinte, quando a rodada fecha. As
 * funções rodam em outra região, então toda data local passa pelo fuso
 * explícito (nada de `new Date()` sem fuso).
 */

export const DEFAULT_LADDER_TIMEZONE = "America/Sao_Paulo";
export const DEFAULT_ROUND_DURATION_DAYS = 21;
const CLOSE_HOUR = 12;
const PENDING_NOTICE_HOUR = 20;

const DATE_KEY = /^(\d{4})-(\d{2})-(\d{2})$/;

export function parseDateKey(key: string): {y: number; m: number; d: number} | null {
  const match = DATE_KEY.exec(key);
  if (!match) return null;
  const y = Number(match[1]);
  const m = Number(match[2]);
  const d = Number(match[3]);
  const probe = new Date(Date.UTC(y, m - 1, d));
  if (probe.getUTCFullYear() !== y || probe.getUTCMonth() !== m - 1 || probe.getUTCDate() !== d) return null;
  return {y, m, d};
}

export function addDays(key: string, days: number): string {
  const p = parseDateKey(key);
  if (!p) throw new Error(`Data inválida: ${key}`);
  const at = new Date(Date.UTC(p.y, p.m - 1, p.d + days));
  return at.toISOString().slice(0, 10);
}

export function isMonday(key: string): boolean {
  const p = parseDateKey(key);
  return p != null && new Date(Date.UTC(p.y, p.m - 1, p.d)).getUTCDay() === 1;
}

const WEEKDAY_SHORT_PT = ["dom", "seg", "ter", "qua", "qui", "sex", "sáb"];

/** "sex, 08/01": dia para o texto dos avisos. */
export function shortDayLabel(key: string): string {
  const p = parseDateKey(key);
  if (!p) throw new Error(`Data inválida: ${key}`);
  const weekday = WEEKDAY_SHORT_PT[new Date(Date.UTC(p.y, p.m - 1, p.d)).getUTCDay()];
  return `${weekday}, ${key.slice(8, 10)}/${key.slice(5, 7)}`;
}

/** Diferença (ms) entre o relógio local do fuso e o UTC no instante dado. */
function offsetMs(utcMs: number, timeZone: string): number {
  const parts = new Intl.DateTimeFormat("en-US", {
    timeZone,
    hourCycle: "h23",
    year: "numeric",
    month: "2-digit",
    day: "2-digit",
    hour: "2-digit",
    minute: "2-digit",
    second: "2-digit",
  }).formatToParts(new Date(utcMs));
  const get = (type: string) => Number(parts.find((p) => p.type === type)?.value ?? 0);
  const asUtc = Date.UTC(get("year"), get("month") - 1, get("day"), get("hour"), get("minute"), get("second"));
  return asUtc - Math.floor(utcMs / 1000) * 1000;
}

/** Instante UTC (ms) de `key` às `hour`:00 no fuso. */
export function zonedTimeMs(key: string, hour: number, timeZone: string): number {
  const p = parseDateKey(key);
  if (!p) throw new Error(`Data inválida: ${key}`);
  const guess = Date.UTC(p.y, p.m - 1, p.d, hour);
  const first = guess - offsetMs(guess, timeZone);
  const second = guess - offsetMs(first, timeZone);
  return second;
}

/** Data local (AAAA-MM-DD) de um instante no fuso. */
export function localDateKey(utcMs: number, timeZone: string): string {
  return new Date(utcMs + offsetMs(utcMs, timeZone)).toISOString().slice(0, 10);
}

export interface RoundWindow {
  /** Segunda-feira de início (AAAA-MM-DD, local). */
  readonly startDate: string;
  readonly durationDays: number;
  readonly startsAtMs: number;
  /** Fim do último dia (00:00 da segunda seguinte). */
  readonly endsAtMs: number;
  /** Fechamento automático: 12:00 da segunda seguinte. */
  readonly closesAtMs: number;
  /** Aviso ao organizador dos grupos sem placar: último dia, 20:00. */
  readonly pendingNoticeAtMs: number;
  /** Início do dia 3: lembrete ao responsável. */
  readonly reminderAtMs: number;
  /** Fim do dia 5: W.O. do responsável sem proposta. */
  readonly proposalDeadlineMs: number;
  /** Início do dia 6: o 1º do grupo já pode fixar a data. */
  readonly fixOpensAtMs: number;
  /** Fim do dia 7 / início do dia 8: W.O. de quem não respondeu e data fixada pelo servidor. */
  readonly scheduleDeadlineMs: number;
}

/** Início (00:00 local) do dia `day` da rodada, com dia 1 = `startDate`. */
function dayStartMs(startDate: string, day: number, timeZone: string): number {
  return zonedTimeMs(addDays(startDate, day - 1), 0, timeZone);
}

export function roundWindow(startDate: string, durationDays: number, timeZone: string): RoundWindow {
  if (!isMonday(startDate)) throw new Error("A rodada começa numa segunda-feira.");
  const endDate = addDays(startDate, durationDays);
  return {
    startDate,
    durationDays,
    startsAtMs: dayStartMs(startDate, 1, timeZone),
    endsAtMs: zonedTimeMs(endDate, 0, timeZone),
    closesAtMs: zonedTimeMs(endDate, CLOSE_HOUR, timeZone),
    pendingNoticeAtMs: zonedTimeMs(addDays(startDate, durationDays - 1), PENDING_NOTICE_HOUR, timeZone),
    reminderAtMs: dayStartMs(startDate, 3, timeZone),
    proposalDeadlineMs: dayStartMs(startDate, 6, timeZone),
    fixOpensAtMs: dayStartMs(startDate, 6, timeZone),
    scheduleDeadlineMs: dayStartMs(startDate, 8, timeZone),
  };
}

/** Segunda de início da rodada `n` (1-based) a partir da 1ª rodada. */
export function roundStartDate(firstRoundStartsOn: string, round: number, durationDays: number): string {
  return addDays(firstRoundStartsOn, (round - 1) * durationDays);
}
