/**
 * Agenda do Rei/Rainha da Praia. Três regras próprias do formato:
 * - cada fase só começa depois do fim da anterior;
 * - ninguém joga duas partidas ao mesmo tempo, e a vaga usa os rótulos
 *   ("1º classificado") como elenco virtual enquanto os atletas não são conhecidos;
 * - o rodízio é contínuo: entre jogos da mesma categoria não há descanso mínimo.
 */

import {KOB_PARTNER_LABEL} from "./king-of-beach-builder";
import {
  KobMatchType,
  isKingOfBeachMatch,
  isMatchCanceled,
  isMatchCompleted,
  normalizeMatchType,
} from "./match-status";

type MatchData = Record<string, unknown>;

/** Depois de qualquer fase de grupos, seja qual for a quantidade delas. */
const FINAL_PHASE = Number.MAX_SAFE_INTEGER;
const MINUTE_MS = 60 * 1000;

export interface KobInterval {
  start: Date;
  end: Date;
}

/** Acumulador da alocação, como `courtBusyUntil`: é MUTADO a cada jogo registrado. */
export interface KobScheduleState {
  /** Atleta (ou vaga) → categoria → jogos de Rei marcados, sem descanso. */
  busy: Map<string, Map<string, KobInterval[]>>;
  /** Categoria → fase → fim do último jogo agendado. */
  phaseEnds: Map<string, Map<number, Date>>;
}

export function newKobScheduleState(): KobScheduleState {
  return {busy: new Map(), phaseEnds: new Map()};
}

const categoryOf = (data: MatchData): string => String(data.categoryId ?? "").trim();

/** 1 = classificatória, 2 em diante = fases seguintes; a final é sempre a última. */
function kobPhase(data: MatchData): number {
  if (normalizeMatchType(data.matchType) === normalizeMatchType(KobMatchType.final)) return FINAL_PHASE;
  const stage = Number(data.kobStage);
  return Number.isInteger(stage) && stage > 1 ? stage : 1;
}

export function isSameKobCategory(a: MatchData, b: MatchData): boolean {
  return isKingOfBeachMatch(a.matchType) && isKingOfBeachMatch(b.matchType) &&
    categoryOf(a) === categoryOf(b);
}

/**
 * Elenco virtual da vaga, só para o cálculo de conflito. O prefixo não colide
 * com id de equipe, e estes ids nunca chegam a quem avisa pessoas. O parceiro da
 * final fica de fora: não se sabe quem é, e o rótulo se repete nos dois lados.
 */
export function kobVacancyIds(data: MatchData): string[] {
  const slots = (data.kobSlots ?? {}) as Record<string, unknown>;
  const labels = [slots.A, slots.B]
    .flatMap((side) => (Array.isArray(side) ? side : []))
    .map((label) => String(label ?? "").trim())
    .filter((label) => label && label !== KOB_PARTNER_LABEL);
  return [...new Set(labels)].map((label) => `kobslot:${categoryOf(data)}:${kobPhase(data)}:${label}`);
}

function keepLatest<K>(ends: Map<K, Date>, key: K, end: Date): void {
  const previous = ends.get(key);
  if (!previous || end > previous) ends.set(key, end);
}

function innerMap<K, V>(outer: Map<string, Map<K, V>>, key: string): Map<K, V> {
  const inner = outer.get(key) ?? new Map<K, V>();
  outer.set(key, inner);
  return inner;
}

/** Registra um jogo de Rei já alocado. `ids` = elenco, real ou virtual. */
export function recordKobGame(
  state: KobScheduleState,
  data: MatchData,
  ids: readonly string[],
  game: KobInterval,
): void {
  const category = categoryOf(data);
  for (const id of ids) {
    const games = innerMap(state.busy, id);
    games.set(category, [...(games.get(category) ?? []), game]);
  }
  keepLatest(innerMap(state.phaseEnds, category), kobPhase(data), game.end);
}

/**
 * Primeiro horário a partir de `from` em que ninguém de `ids` está em jogo de Rei.
 *
 * Partida de Rei compara INTERVALOS: um jogo posterior do atleta em outra quadra
 * só atrapalha se os dois se sobrepõem. Contar "ocupado até o último jogo"
 * empurrava a fila em horas na cascata, que recalcula uma quadra só. Contra outra
 * categoria, o descanso mínimo vale antes e depois.
 *
 * As demais modalidades seguem na regra de `teamBusyUntil`: depois do último jogo.
 */
export function kobFreeAt(
  state: KobScheduleState,
  ids: readonly string[],
  data: MatchData,
  from: Date,
  options: {durationMin: number; minRestMin: number},
): Date {
  const isKob = isKingOfBeachMatch(data.matchType);
  const restMs = options.minRestMin * MINUTE_MS;
  const durationMs = options.durationMin * MINUTE_MS;
  // Início proibido no intervalo aberto (after, until).
  const blocked = ids.flatMap((id) => [...(state.busy.get(id) ?? [])].flatMap(([category, games]) => {
    const rest = isKob && category === categoryOf(data) ? 0 : restMs;
    return games.map(({start, end}) => ({
      after: isKob ? start.getTime() - rest - durationMs : -Infinity,
      until: end.getTime() + rest,
    }));
  })).sort((a, b) => a.after - b.after);

  // Em ordem de `after`, uma passada basta: o início só avança, então quem já
  // ficou para trás (`until` <= início) não volta a conflitar.
  const start = blocked.reduce(
    (current, {after, until}) => (current > after && current < until ? until : current),
    from.getTime(),
  );
  return new Date(start);
}

/** Fim do último jogo das fases anteriores da categoria; `null` se não há piso. */
export function kobPhaseFloor(state: KobScheduleState, data: MatchData): Date | null {
  if (!isKingOfBeachMatch(data.matchType)) return null;
  const phase = kobPhase(data);
  const ends = [...(state.phaseEnds.get(categoryOf(data)) ?? [])]
    .filter(([earlier]) => earlier < phase)
    .map(([, end]) => end.getTime());
  return ends.length > 0 ? new Date(Math.max(...ends)) : null;
}

/**
 * Alguma fase anterior da categoria ainda tem jogo marcado para uma jornada
 * depois de `dayKey`? Então esta partida não cabe neste dia.
 */
export function kobWaitsForLaterDay(
  data: MatchData,
  allMatches: readonly MatchData[],
  dayKey: string,
): boolean {
  if (!isKingOfBeachMatch(data.matchType)) return false;
  return allMatches.some((other) =>
    isSameKobCategory(data, other) &&
    kobPhase(other) < kobPhase(data) &&
    !isMatchCompleted(other.status) &&
    !isMatchCanceled(other.status) &&
    String(other.dayKey ?? "").trim() > dayKey);
}
