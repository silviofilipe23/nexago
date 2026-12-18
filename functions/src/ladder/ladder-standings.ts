/**
 * Ranking Escada: placar de um jogo e classificação do grupo.
 *
 * Funções puras. Os atletas são identificados pelo uid; `athleteIds` vem na
 * ordem da lista no início da rodada (p1 primeiro), que é o último critério de
 * desempate.
 */
import {
  matchWinnerSide,
  validateScoreSets,
  type ScoreSet,
  type ScoringProfile,
} from "../sports/scoring";
import {placeDeltas, WALKOVER_DELTA} from "./ladder-groups";

export interface LadderGame {
  readonly sideA: readonly [string, string];
  readonly sideB: readonly [string, string];
  readonly sets: readonly ScoreSet[];
  /** Set interrompido (acabou o horário): vale o placar parcial. */
  readonly interrupted?: boolean;
}

export type GameWinner = "A" | "B" | null;

/** Total de games de cada lado (o tie-break não soma games). */
export function gamesTotal(sets: readonly ScoreSet[]): {a: number; b: number} {
  return sets.reduce((acc, s) => ({a: acc.a + s.a, b: acc.b + s.b}), {a: 0, b: 0});
}

/**
 * Vencedor do jogo. Interrompido: quem fez mais games; empate não dá vitória
 * (decisão 9 do documento de dúvidas).
 */
export function gameWinner(game: LadderGame, profile: ScoringProfile): GameWinner {
  if (game.interrupted) {
    const {a, b} = gamesTotal(game.sets);
    if (a === b) return null;
    return a > b ? "A" : "B";
  }
  return matchWinnerSide(game.sets, profile);
}

/** Mensagens de erro do placar de um jogo (vazio = válido). */
export function validateLadderGame(game: LadderGame, profile: ScoringProfile): string[] {
  if (game.interrupted) {
    if (game.sets.length !== 1) return ["Jogo interrompido: informe o placar parcial do set."];
    const s = game.sets[0]!;
    const max = profile.kind === "sets_games" ? profile.gamesPerSet + 1 : 99;
    if (!Number.isInteger(s.a) || !Number.isInteger(s.b) || s.a < 0 || s.b < 0 || s.a > max || s.b > max) {
      return ["Jogo interrompido: placar parcial fora do intervalo."];
    }
    return [];
  }
  return validateScoreSets(game.sets, profile).map((issue) => issue.message);
}

export interface AthleteTally {
  readonly uid: string;
  readonly wins: number;
  readonly gamesFor: number;
  readonly gamesAgainst: number;
  readonly balance: number;
  readonly played: number;
}

export function tallyGroup(
  athleteIds: readonly string[],
  games: readonly LadderGame[],
  profile: ScoringProfile,
): AthleteTally[] {
  const base = new Map(athleteIds.map((uid) => [uid, {wins: 0, gamesFor: 0, gamesAgainst: 0, played: 0}]));
  for (const game of games) {
    const winner = gameWinner(game, profile);
    const {a, b} = gamesTotal(game.sets);
    const credit = (uids: readonly string[], won: boolean, gf: number, ga: number) => {
      for (const uid of uids) {
        const prev = base.get(uid);
        if (!prev) continue;
        base.set(uid, {
          wins: prev.wins + (won ? 1 : 0),
          gamesFor: prev.gamesFor + gf,
          gamesAgainst: prev.gamesAgainst + ga,
          played: prev.played + 1,
        });
      }
    };
    credit(game.sideA, winner === "A", a, b);
    credit(game.sideB, winner === "B", b, a);
  }
  return athleteIds.map((uid) => {
    const t = base.get(uid)!;
    return {uid, ...t, balance: t.gamesFor - t.gamesAgainst};
  });
}

export interface StandingsInput {
  readonly athleteIds: readonly string[];
  readonly games: readonly LadderGame[];
  readonly profile: ScoringProfile;
  /** Desempate registrado pelos empatados: uids na ordem decidida. */
  readonly tiebreak?: readonly string[];
  /** Ordem imposta pelo organizador (permutação completa de `athleteIds`). */
  readonly manualOrder?: readonly string[];
}

function isPermutationOf(candidate: readonly string[] | undefined, of: readonly string[]): boolean {
  if (!candidate || candidate.length !== of.length) return false;
  const set = new Set(candidate);
  return set.size === of.length && of.every((uid) => set.has(uid));
}

/**
 * Ordem final do grupo: vitórias, saldo de games, desempate registrado e, por
 * último, a posição no início da rodada (decisão 8). A ordem manual do
 * organizador vence tudo.
 */
export function rankGroup(input: StandingsInput): string[] {
  const {athleteIds} = input;
  if (isPermutationOf(input.manualOrder, athleteIds)) return [...input.manualOrder!];
  const tallies = tallyGroup(athleteIds, input.games, input.profile);
  const tiebreak = input.tiebreak ?? [];
  const tbIndex = (uid: string) => {
    const i = tiebreak.indexOf(uid);
    return i < 0 ? Number.MAX_SAFE_INTEGER : i;
  };
  const startIndex = (uid: string) => athleteIds.indexOf(uid);
  return [...tallies]
    .sort((x, y) =>
      y.wins - x.wins ||
      y.balance - x.balance ||
      tbIndex(x.uid) - tbIndex(y.uid) ||
      startIndex(x.uid) - startIndex(y.uid))
    .map((t) => t.uid);
}

/** Grupos de atletas empatados em vitórias e saldo (cada um com 2+ atletas). */
export function tiedClusters(
  athleteIds: readonly string[],
  games: readonly LadderGame[],
  profile: ScoringProfile,
): string[][] {
  const tallies = tallyGroup(athleteIds, games, profile);
  const byKey = new Map<string, string[]>();
  for (const t of tallies) {
    const key = `${t.wins}|${t.balance}`;
    byKey.set(key, [...(byKey.get(key) ?? []), t.uid]);
  }
  return [...byKey.values()].filter((uids) => uids.length > 1);
}

export type GroupOutcomeKind = "played" | "walkover" | "not_played";

export interface AthleteOutcome {
  readonly uid: string;
  /** Colocação no grupo, 1-based. No grupo não jogado, a ordem de entrada. */
  readonly place: number;
  /** Deslocamento em grupos; negativo sobe. */
  readonly delta: number;
  readonly walkover: boolean;
}

export interface GroupOutcomeInput extends StandingsInput {
  /** uids que levaram W.O. na rodada. */
  readonly walkovers: readonly string[];
  /** Placar lançado (reportado, confirmado ou contestado). */
  readonly hasResult: boolean;
}

/**
 * Resultado do grupo no fechamento.
 * - Com W.O. (Fase 1, sem coringa): ninguém joga. Quem levou W.O. desce 2;
 *   os demais ficam (deslocamento 0), na ordem de entrada.
 * - Sem placar: grupo não jogado, todos ficam e ninguém leva W.O.
 * - Com placar: classificação e deslocamento por colocação.
 */
export function groupOutcome(input: GroupOutcomeInput): {kind: GroupOutcomeKind; athletes: AthleteOutcome[]} {
  const {athleteIds} = input;
  const walkovers = new Set(input.walkovers.filter((uid) => athleteIds.includes(uid)));
  if (walkovers.size > 0) {
    return {
      kind: "walkover",
      athletes: athleteIds.map((uid, i) => ({
        uid,
        place: i + 1,
        delta: walkovers.has(uid) ? WALKOVER_DELTA : 0,
        walkover: walkovers.has(uid),
      })),
    };
  }
  if (!input.hasResult) {
    return {
      kind: "not_played",
      athletes: athleteIds.map((uid, i) => ({uid, place: i + 1, delta: 0, walkover: false})),
    };
  }
  const deltas = placeDeltas(athleteIds.length);
  return {
    kind: "played",
    athletes: rankGroup(input).map((uid, i) => ({uid, place: i + 1, delta: deltas[i]!, walkover: false})),
  };
}
