/**
 * Ranking Escada: fechamento de uma divisão na rodada (puro).
 *
 * Junta classificação dos grupos, W.O. seguidos, exclusão, novatos, sobe e
 * desce, corte da próxima rodada e promoção de categoria. A callable e o
 * sweeper só leem os docs, chamam isto e gravam o resultado.
 */
import type {ScoringProfile} from "../sports/scoring";
import {cutIntoGroups} from "./ladder-groups";
import {nextLadderOrder, orderWithinGroup, type MovedAthlete} from "./ladder-movement";
import {
  groupOutcome,
  type AthleteOutcome,
  type GroupOutcomeKind,
  type LadderGame,
} from "./ladder-standings";

/** W.O. seguidos que excluem o atleta (regulamento, item 6). */
export const MAX_CONSECUTIVE_WALKOVERS = 3;

export interface ClosingGroup {
  readonly athleteIds: readonly string[];
  readonly games: readonly LadderGame[];
  readonly walkovers: readonly string[];
  readonly hasResult: boolean;
  readonly tiebreak?: readonly string[];
  readonly manualOrder?: readonly string[];
}

export interface ClosingEntry {
  readonly category: string;
  readonly consecutiveWalkovers: number;
}

export interface CloseDivisionInput {
  readonly round: number;
  readonly profile: ScoringProfile;
  /** Categorias da divisão, da mais forte para a mais fraca. */
  readonly categories: readonly string[];
  readonly groups: readonly ClosingGroup[];
  readonly idle: readonly string[];
  readonly entries: ReadonlyMap<string, ClosingEntry>;
  /** Saíram durante a rodada (desistência, remoção pelo organizador). */
  readonly withdrawn?: ReadonlySet<string>;
  /** Novatos aceitos, na ordem de inscrição. */
  readonly newcomers?: readonly string[];
}

export interface HistoryItem {
  readonly round: number;
  /** Grupo da rodada que fechou, 1-based; `null` se ficou sem grupo. */
  readonly group: number | null;
  readonly place: number | null;
  readonly delta: number | null;
  /** Posição na lista depois do fechamento; `null` se saiu. */
  readonly position: number | null;
  readonly walkover: boolean;
  readonly outcome: GroupOutcomeKind | "idle";
}

export interface EntryUpdate {
  readonly uid: string;
  readonly consecutiveWalkovers: number;
  readonly category: string;
  readonly excluded: boolean;
  /** Posição nova, 1-based; `null` para quem saiu. */
  readonly position: number | null;
  readonly history: HistoryItem | null;
}

export interface CloseDivisionResult {
  readonly outcomes: readonly {kind: GroupOutcomeKind; athletes: AthleteOutcome[]}[];
  readonly nextOrder: readonly string[];
  readonly nextGroups: readonly string[][];
  readonly nextIdle: readonly string[];
  readonly updates: readonly EntryUpdate[];
  readonly excluded: readonly string[];
  readonly promoted: readonly string[];
}

function nextWalkoverCount(previous: number, outcome: AthleteOutcome, kind: GroupOutcomeKind): number {
  if (outcome.walkover) return previous + 1;
  // Jogou a rodada: zera. Grupo não jogado (sem culpa conhecida): mantém.
  return kind === "played" ? 0 : previous;
}

export function closeDivision(input: CloseDivisionInput): CloseDivisionResult {
  const outcomes = input.groups.map((g) => groupOutcome({
    athleteIds: g.athleteIds,
    games: g.games,
    profile: input.profile,
    tiebreak: g.tiebreak,
    manualOrder: g.manualOrder,
    walkovers: g.walkovers,
    hasResult: g.hasResult,
  }));

  const walkoverCounts = new Map<string, number>();
  const excluded: string[] = [];
  outcomes.forEach(({kind, athletes}) => {
    for (const athlete of athletes) {
      const previous = input.entries.get(athlete.uid)?.consecutiveWalkovers ?? 0;
      const count = nextWalkoverCount(previous, athlete, kind);
      walkoverCounts.set(athlete.uid, count);
      if (count >= MAX_CONSECUTIVE_WALKOVERS) excluded.push(athlete.uid);
    }
  });

  const removed = new Set<string>([...excluded, ...(input.withdrawn ?? [])]);
  const moved = nextLadderOrder({
    groups: outcomes.map((o) => o.athletes),
    idle: input.idle,
    removed,
    newcomers: input.newcomers,
  });
  const cut = cutIntoGroups(moved);
  const nextGroupsMoved: MovedAthlete[][] = cut.groups.map(orderWithinGroup);
  const nextGroups = nextGroupsMoved.map((g) => g.map((m) => m.uid));
  const nextIdle = cut.idle.map((m) => m.uid);
  const nextOrder = [...nextGroups.flat(), ...nextIdle];
  const positionOf = new Map(nextOrder.map((uid, i) => [uid, i + 1]));

  const topCategory = input.categories[0];
  const firstGroup = new Set(nextGroups[0] ?? []);
  const promoted: string[] = [];
  const categoryOf = (uid: string): string => {
    const current = input.entries.get(uid)?.category ?? input.categories[input.categories.length - 1] ?? "";
    if (topCategory && firstGroup.has(uid) && current !== topCategory) {
      promoted.push(uid);
      return topCategory;
    }
    return current;
  };

  const updates: EntryUpdate[] = [];
  const touched = new Set<string>();
  outcomes.forEach(({kind, athletes}, groupIndex) => {
    for (const athlete of athletes) {
      touched.add(athlete.uid);
      const position = positionOf.get(athlete.uid) ?? null;
      updates.push({
        uid: athlete.uid,
        consecutiveWalkovers: walkoverCounts.get(athlete.uid) ?? 0,
        category: categoryOf(athlete.uid),
        excluded: excluded.includes(athlete.uid),
        position,
        history: {
          round: input.round,
          group: groupIndex + 1,
          place: athlete.place,
          delta: athlete.delta,
          position,
          walkover: athlete.walkover,
          outcome: kind,
        },
      });
    }
  });
  for (const uid of [...input.idle, ...(input.newcomers ?? [])]) {
    if (touched.has(uid)) continue;
    touched.add(uid);
    const position = positionOf.get(uid) ?? null;
    const isIdle = input.idle.includes(uid);
    updates.push({
      uid,
      consecutiveWalkovers: input.entries.get(uid)?.consecutiveWalkovers ?? 0,
      category: categoryOf(uid),
      excluded: false,
      position,
      history: isIdle ?
        {round: input.round, group: null, place: null, delta: null, position, walkover: false, outcome: "idle"} :
        null,
    });
  }

  return {outcomes, nextOrder, nextGroups, nextIdle, updates, excluded, promoted};
}

/** Primeira rodada: corta a lista inicial, sem movimento. */
export function firstRoundGroups(order: readonly string[]): {groups: string[][]; idle: string[]} {
  return cutIntoGroups(order);
}
