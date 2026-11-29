import type { AutoScheduleSlot } from './organizer-ops.service';

/** Bloco posicionado na grade de agendamento: minutos contados a partir da
 *  meia-noite do dia selecionado na parede America/Sao_Paulo. Pode passar de
 *  1440 — o auto-agendamento do servidor não consulta `matchOps.dayEnd`, então
 *  uma grade cheia transborda pro dia seguinte e a tela precisa poder dizer
 *  isso em vez de desenhar o bloco de volta no topo. */
export interface AgendaBlock {
  matchId: string;
  courtId: string;
  startMin: number;
  durMin: number;
}

/** "HH:mm" → minutos do dia. */
export function parseHHMM(value: string): number {
  const [h, m] = value.split(':').map(Number);
  return (h ?? 0) * 60 + (m ?? 0);
}

/** Minutos do dia → "HH:mm" (aceita > 1440, seguindo pra 24:30, 25:00…). */
export function formatHHMM(min: number): string {
  const safe = Math.max(0, Math.round(min));
  return `${String(Math.floor(safe / 60)).padStart(2, '0')}:${String(safe % 60).padStart(2, '0')}`;
}

/** dayKey (YYYY-MM-DD) + minutos na parede SP → instante UTC. SP é UTC-3 fixo desde 2019
 *  (sem horário de verão) — mesmo pressuposto do `eventDateFromDayKeyAndTime` do servidor.
 *  Somar minutos à meia-noite em vez de montar "HH:mm" aceita 1440+ (o `dayEnd` padrão é
 *  `24:00`, e a grade pode transbordar pro dia seguinte). */
export function spWallToDate(dayKey: string, minOfDay: number): Date {
  const midnight = new Date(`${dayKey}T00:00:00-03:00`);
  return new Date(midnight.getTime() + Math.round(minOfDay) * 60000);
}

/** Minutos do dia na parede America/Sao_Paulo pra um instante UTC. */
export function spWallMinutes(date: Date): number {
  const parts = new Intl.DateTimeFormat('pt-BR', { timeZone: 'America/Sao_Paulo', hour: '2-digit', minute: '2-digit', hour12: false }).format(date);
  return parseHHMM(parts);
}

/** Minutos entre a meia-noite SP de `dayKey` e `date`. Diferente de
 *  `spWallMinutes`, não volta pra zero na virada do dia: um jogo às 00:30 do dia
 *  seguinte vira 1470, e continua depois de tudo na grade. */
export function minutesFromDayStart(date: Date, dayKey: string): number {
  return Math.round((date.getTime() - spWallToDate(dayKey, 0).getTime()) / 60000);
}

/** Instante UTC → dayKey (YYYY-MM-DD) do dia de calendário na parede SP. Fonte única
 *  do `dayKeyFromDate` de `organizer-ops.service` (que só delega, pra este módulo
 *  seguir sem depender do Firebase e continuar testável sozinho). */
export function spDayKey(date: Date): string {
  return date.toLocaleDateString('en-CA', { timeZone: 'America/Sao_Paulo' });
}

/** Soma dias civis a um dayKey SP sem passar pelo fuso local do browser
 *  (`Date#setDate` quebrava a lista quando o operador não está em UTC−3). */
export function addSpDayKey(dayKey: string, days: number): string {
  const noon = spWallToDate(dayKey, 12 * 60);
  return spDayKey(new Date(noon.getTime() + Math.round(days) * 86400000));
}

/**
 * Dias do torneio no calendário SP (`startAt` → `endAt` inclusive), máx. `maxDays`.
 * Espelho de `ScheduleLogic.tournamentDayKeys` no app — itera dayKey, não
 * `Date#setDate` no fuso da máquina.
 */
export function tournamentDayKeys(
  startAt: Date | null | undefined,
  endAt: Date | null | undefined,
  maxDays = 14,
): string[] {
  if (!startAt) return [];
  const startKey = spDayKey(startAt);
  const endKey = spDayKey(endAt ?? startAt);
  const lastKey = endKey < startKey ? startKey : endKey;
  const keys: string[] = [];
  let cursor = startKey;
  for (let i = 0; i < maxDays; i++) {
    keys.push(cursor);
    if (cursor >= lastKey) break;
    cursor = addSpDayKey(cursor, 1);
  }
  return keys;
}

/** Fallback quando o doc não tem `startAt` — hoje + dayKeys / horários das partidas. */
export function tournamentDayKeysFromMatches(
  matches: readonly { dayKey: string; scheduledAt: Date | null }[],
  todayKey: string,
): string[] {
  const keys = new Set<string>([todayKey]);
  for (const match of matches) {
    const stored = match.dayKey.trim();
    if (stored) {
      keys.add(stored);
      continue;
    }
    if (match.scheduledAt) keys.add(spDayKey(match.scheduledAt));
  }
  return [...keys].sort();
}

/** A partida pertence à JORNADA de `dayKey` — que não é o mesmo que o dia de calendário
 *  do horário dela. O servidor grava em `dayKey` o dia pedido no agendamento, inclusive
 *  quando a grade transborda a meia-noite (`scheduleMatch`/`autoScheduleTournamentDay`),
 *  e o reagendamento dinâmico se apoia nesse campo. Por isso o campo gravado manda: só
 *  doc antigo, sem ele, cai no dia do próprio horário. Mesma regra do app
 *  (`MatchOpsLogic._matchBelongsToDay`). */
export function matchBelongsToDay(
  match: { dayKey: string; scheduledAt: Date | null },
  dayKey: string,
): boolean {
  const stored = match.dayKey.trim();
  if (stored) return stored === dayKey;
  return match.scheduledAt != null && spDayKey(match.scheduledAt) === dayKey;
}

/** Minutos do dia → "HH:mm" de relógio de parede: passada a meia-noite o relógio vira
 *  (1440 → `00:00`), em vez de seguir pra `24:00` como o `formatHHMM`. Este é o rótulo
 *  da TELA; `formatHHMM` continua sendo o formato do fio (o `dayStart` mandado pra Cloud
 *  Function) e o do fim nominal da jornada, onde `24:00` é o que significa. */
export function wallClockLabel(min: number): string {
  const wrapped = ((Math.round(min) % 1440) + 1440) % 1440;
  return formatHHMM(wrapped);
}

/** Teto do eixo: a grade cobre UMA jornada, contada da abertura. */
export const GRID_MAX_SPAN_MIN = 1440;

/** Fim do eixo da grade, em minutos do dia. Cresce além do fim da jornada pra caber o que
 *  transbordou pra madrugada (o auto-agendamento não consulta `matchOps.dayEnd`) e pra
 *  cobrir o que o organizador esticou à mão. Teto de 24h a partir da abertura: a grade é
 *  de UMA jornada, e além disso ela colidiria com o dia seguinte. */
export function gridEndMin(opts: {
  dayStartMin: number;
  dayEndMin: number;
  lastBlockEndMin: number;
  extraMin: number;
  slotMin: number;
}): number {
  const slot = Math.max(1, opts.slotMin);
  const content = Math.ceil(Math.max(opts.dayEndMin, opts.lastBlockEndMin) / slot) * slot;
  return Math.min(
    opts.dayStartMin + GRID_MAX_SPAN_MIN,
    Math.max(opts.dayStartMin + slot, content + Math.max(0, opts.extraMin)),
  );
}

/** Horários oferecidos em "começar a partir das": passo de `slotMin` da abertura
 *  até o último slot que ainda cabe antes do fim da jornada. */
export function startTimeOptions(dayStartMin: number, dayEndMin: number, slotMin: number): number[] {
  if (slotMin <= 0) return [dayStartMin];
  const options: number[] = [];
  for (let min = dayStartMin; min < dayEndMin; min += slotMin) options.push(min);
  return options.length > 0 ? options : [dayStartMin];
}

/** Slots devolvidos pelo servidor → blocos por quadra, prontos pra desenhar.
 *  `fallbackDurMin` cobre slot sem `end` válido. */
export function previewBlocksByCourt(
  slots: readonly AutoScheduleSlot[],
  opts: { dayKey: string; fallbackDurMin: number },
): Record<string, AgendaBlock[]> {
  const byCourt: Record<string, AgendaBlock[]> = {};
  for (const slot of slots) {
    const courtId = slot.courtId?.trim();
    if (!courtId) continue;
    const start = new Date(slot.start);
    if (Number.isNaN(start.getTime())) continue;
    const end = new Date(slot.end);
    const durMin = Number.isNaN(end.getTime())
      ? opts.fallbackDurMin
      : Math.max(1, Math.round((end.getTime() - start.getTime()) / 60000));
    const list = byCourt[courtId] ?? [];
    list.push({ matchId: slot.matchId, courtId, startMin: minutesFromDayStart(start, opts.dayKey), durMin });
    byCourt[courtId] = list;
  }
  for (const list of Object.values(byCourt)) list.sort((a, b) => a.startMin - b.startMin);
  return byCourt;
}

/** Antes da abertura da jornada, quanto ainda conta como "o mesmo dia" pra uma partida
 *  que começou sem horário agendado (mesa que abriu mais cedo). Abaixo disso, a partida
 *  é da madrugada da jornada anterior. */
const EARLY_START_TOLERANCE_MIN = 240;

/** Onde a partida entra na grade de UMA jornada, em minutos contados da meia-noite SP
 *  de `dayKey` — ou nulo quando ela não é dessa jornada (ou não tem quadra).
 *
 *  A grade é PLANO pro que ainda não começou e FATO pro que já começou:
 *  - não iniciada: o horário agendado;
 *  - iniciada (com ou sem horário agendado): a hora em que foi pra quadra de verdade e,
 *    encerrada, a hora em que acabou. Misturar o previsto de uma partida com o real da
 *    vizinha é o que faz um jogo "começar antes de o anterior terminar".
 *
 *  `durMin` é a duração REAL (ou a prevista, enquanto não acaba) — sem piso nenhum: quem
 *  desenha decide a altura mínima do card, mas o horário escrito nele sai daqui. Os
 *  instantes são TRUNCADOS no minuto, como um relógio (10:04:54 é 10:04): truncar preserva
 *  a ordem, arredondar não — 10:02:37 e 10:04:54 nunca viram um fim depois do início.
 *
 *  Sem `dayKey` gravado (ele nasce com o horário agendado), a jornada sai do próprio
 *  início, com a madrugada contando pra jornada anterior. */
export function gridPlacement(
  match: {
    courtId: string;
    dayKey: string;
    scheduledAt: Date | null;
    scheduleEndAt: Date | null;
    matchStartedAt: Date | null;
    matchEndedAt: Date | null;
  },
  opts: { dayKey: string; dayStartMin: number; fallbackDurMin: number; slotMin: number },
): { startMin: number; durMin: number; actual: boolean; plannedStartMin: number | null } | null {
  if (!match.courtId) return null;
  const midnight = spWallToDate(opts.dayKey, 0).getTime();
  const minuteOf = (date: Date) => Math.floor((date.getTime() - midnight) / 60000);

  const windowStart = Math.max(0, opts.dayStartMin - EARLY_START_TOLERANCE_MIN);
  const startedMin = match.matchStartedAt ? minuteOf(match.matchStartedAt) : null;
  const startedHere = startedMin != null && startedMin >= windowStart && startedMin < windowStart + 1440;
  const scheduledHere = match.scheduledAt != null && matchBelongsToDay(match, opts.dayKey);
  const plannedDurMin =
    match.scheduledAt && match.scheduleEndAt
      ? Math.max(opts.slotMin, Math.round((match.scheduleEndAt.getTime() - match.scheduledAt.getTime()) / 60000))
      : opts.fallbackDurMin;

  if (startedMin == null) {
    // Ainda não começou (ou foi encerrada só com o placar lançado): vale o plano.
    if (!match.scheduledAt || !scheduledHere) return null;
    return { startMin: minuteOf(match.scheduledAt), durMin: plannedDurMin, actual: false, plannedStartMin: null };
  }
  // Agendada pra uma jornada e jogada em OUTRA (adiada sem reagendar): vale onde ela foi
  // de fato pra quadra.
  if (!startedHere) return null;

  const durMin = match.matchEndedAt ? Math.max(1, minuteOf(match.matchEndedAt) - startedMin) : plannedDurMin;
  return {
    // Começou antes de a jornada abrir: encosta no topo do eixo em vez de sair dele.
    startMin: Math.max(startedMin, opts.dayStartMin),
    durMin,
    actual: true,
    plannedStartMin: scheduledHere && match.scheduledAt ? minuteOf(match.scheduledAt) : null,
  };
}

/** Altura mínima de um card na grade, em minutos — abaixo disso não cabe nem o horário e
 *  um nome. É só DESENHO: o horário escrito no card vem de `gridPlacement`. */
export const MIN_BLOCK_VISUAL_MIN = 15;

/** Quanto o card ocupa na coluna. Partida curta ganha a altura mínima, mas nunca invade o
 *  jogo seguinte da mesma quadra: o card encolhe até o real antes de se sobrepor. */
export function visualDurations(blocks: readonly { startMin: number; durMin: number }[]): number[] {
  const order = blocks.map((_, i) => i).sort((a, b) => blocks[a]!.startMin - blocks[b]!.startMin);
  const out = blocks.map((b) => b.durMin);
  order.forEach((index, position) => {
    const block = blocks[index]!;
    if (block.durMin >= MIN_BLOCK_VISUAL_MIN) return;
    const next = order[position + 1];
    const room = next == null ? MIN_BLOCK_VISUAL_MIN : blocks[next]!.startMin - block.startMin;
    out[index] = Math.max(block.durMin, Math.min(MIN_BLOCK_VISUAL_MIN, room));
  });
  return out;
}
