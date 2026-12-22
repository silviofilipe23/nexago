/**
 * Rei/Rainha da Praia como o ATLETA vê: classificatória, segunda fase, final e pódio, a partir
 * das partidas da categoria. Puro e só de leitura — sem empates a confirmar, divergências nem a
 * próxima ação do organizador, que vivem em `organizer/.../chaveamento/kob-fases.ts`.
 *
 * As partidas mandam: chegam ao vivo, enquanto o documento do torneio (grupos sorteados, retrato
 * da segunda fase e da final) é lido uma vez. Ele entra só como apoio.
 */

import type { KobConfig, KobFinalSnapshot, KobGroupRoster } from './category';
import type { KobMatchState } from './match-state';
import { DOUBLES_ROTATION_SIZES, doublesRotation } from './rotation';
import { kobQualifiers, rankKobGroup, tallyKobGroup, type KobGame, type KobGroupTable, type KobRow } from './standings';

const SECOND_STAGE_GROUP_ID = '2';
const FINALIST_COUNT = 2;

/** O mínimo que a leitura das fases precisa de uma partida do formato. */
export interface KobPhaseMatch {
  matchNumber: number;
  round: number;
  kob: KobMatchState;
  completed: boolean;
  /** Lado vencedor de partida encerrada; `null` sem resultado. */
  winner: 'A' | 'B' | null;
  /** Soma dos pontos dos sets de cada lado (W.O. sem sets = 0). */
  pointsA: number;
  pointsB: number;
}

export interface KobStandingRow extends KobRow {
  /** Colocação no grupo, a partir de 1. */
  place: number;
  /** Dentro do corte: o retrato da fase seguinte quando ela já foi montada, senão o corte de
   *  agora. Sempre falso enquanto o grupo não tem jogo encerrado. */
  qualifying: boolean;
}

export interface KobRoundView<M> {
  round: number;
  matches: M[];
  /** Quem folga nesta rodada. */
  sitsOut: string[];
}

export interface KobGroupView<M> {
  groupId: string;
  rows: KobStandingRow[];
  /** A linha de corte vem depois desta colocação; `null` = sem linha. */
  cutAfter: number | null;
  rounds: KobRoundView<M>[];
  total: number;
  done: number;
  complete: boolean;
}

export interface KobStageView<M> {
  /** Vazio enquanto a fase são só vagas. */
  groups: KobGroupView<M>[];
  /** Jogos ainda sem elenco, na ordem de disputa. */
  pending: M[];
  total: number;
  done: number;
  complete: boolean;
}

export interface KobFinalView<M> {
  match: M | null;
  /** `null` enquanto a final é vaga. */
  finalists: [string, string] | null;
  /** Na ordem dos finalistas. */
  partners: [string, string] | null;
}

export interface KobPodium {
  champion: string;
  championPartner: string;
  runnerUp: string;
  runnerUpPartner: string;
  third: string | null;
}

export interface KobPhasesView<M> {
  hasSecondStage: boolean;
  stage1: KobStageView<M>;
  /** `null` quando o plano não tem segunda fase. */
  stage2: KobStageView<M> | null;
  final: KobFinalView<M>;
  /** `null` enquanto a final não termina. */
  podium: KobPodium | null;
}

export interface KobPhasesInput<M> {
  config: KobConfig;
  /** Grupos sorteados (`groupsPreview`); vazio = lidos dos jogos. */
  groups: readonly KobGroupRoster[];
  /** Só as partidas do formato desta categoria. */
  matches: readonly M[];
  stage2Snapshot: readonly string[] | null;
  finalSnapshot: KobFinalSnapshot | null;
}

/** Só jogo encerrado e com elenco entra na tabela. W.O. sem sets vale a vitória, sem pontos. */
export function kobGameOf(match: KobPhaseMatch): KobGame | null {
  if (match.kob.isPlaceholder || !match.completed) return null;
  return { sideA: match.kob.sideA, sideB: match.kob.sideB, winner: match.winner, pointsA: match.pointsA, pointsB: match.pointsB };
}

function rotationOf(size: number): ReturnType<typeof doublesRotation> {
  return DOUBLES_ROTATION_SIZES.includes(size) ? doublesRotation(size) : [];
}

function byPlayOrder(a: KobPhaseMatch, b: KobPhaseMatch): number {
  return a.round - b.round || a.matchNumber - b.matchNumber;
}

function athletesOf(match: KobPhaseMatch): string[] {
  return [...match.kob.sideA, ...match.kob.sideB, ...match.kob.sitsOut];
}

/** O elenco na ordem de semeadura, lido do rodízio: a posição de cada um no jogo N é fixa. */
function rosterFromGames(games: readonly KobPhaseMatch[]): string[] {
  const ordered = [...games].sort((a, b) => a.matchNumber - b.matchNumber);
  const athletes = [...new Set(ordered.flatMap(athletesOf))];
  const positions = new Map<string, number>();
  rotationOf(athletes.length).forEach((game, index) => {
    const kob = ordered[index]?.kob;
    game.sideA.forEach((position, i) => positions.set(kob?.sideA[i] ?? '', position));
    game.sideB.forEach((position, i) => positions.set(kob?.sideB[i] ?? '', position));
  });
  const rankOf = (id: string): number => positions.get(id) ?? athletes.length;
  return [...athletes].sort((a, b) => rankOf(a) - rankOf(b));
}

function stageMatches<M extends KobPhaseMatch>(matches: readonly M[], stage: 1 | 2): M[] {
  return matches.filter((m) => !m.kob.isFinal && m.kob.stage === stage).sort(byPlayOrder);
}

/** Grupos da classificatória lidos dos jogos, para quando o torneio em memória ainda não os tem. */
export function kobGroupsFromMatches(matches: readonly KobPhaseMatch[]): KobGroupRoster[] {
  const games = stageMatches(matches, 1).filter((m) => !m.kob.isPlaceholder);
  const ids = [...new Set(games.map((m) => m.kob.groupId))].sort();
  return ids.map((id) => ({ id, teamIds: rosterFromGames(games.filter((m) => m.kob.groupId === id)) }));
}

function roundsOf<M extends KobPhaseMatch>(games: readonly M[]): KobRoundView<M>[] {
  const rounds = [...new Set(games.map((m) => m.round))].sort((a, b) => a - b);
  return rounds.map((round) => {
    const matches = games.filter((m) => m.round === round);
    return { round, matches, sitsOut: [...new Set(matches.flatMap((m) => m.kob.sitsOut))] };
  });
}

interface StageInput<M> {
  matches: readonly M[];
  groups: readonly KobGroupRoster[];
  /** Quantos passam desta fase. */
  count: number;
  pointsPerWin: number;
  /** Quem a fase seguinte recebeu de fato; `null` enquanto ela não foi montada. */
  snapshot: readonly string[] | null;
}

function buildStage<M extends KobPhaseMatch>({ matches, groups, count, pointsPerWin, snapshot }: StageInput<M>): KobStageView<M> {
  const playable = matches.filter((m) => !m.kob.isPlaceholder);
  const isSingleGroup = groups.length === 1;
  const perGroup = groups.map((group) => {
    const games = isSingleGroup ? playable : playable.filter((m) => m.kob.groupId === group.id);
    const results = games.map(kobGameOf).filter((game): game is KobGame => game !== null);
    const rows = tallyKobGroup(group.teamIds, results, pointsPerWin);
    const table: KobGroupTable = { groupId: group.id, order: rankKobGroup(rows, group.teamIds), rows };
    return { table, games, decided: results.filter((game) => game.winner !== null).length };
  });
  const qualified = snapshot ?? kobQualifiers(perGroup.map((entry) => entry.table), count).qualified;
  const directPerGroup = groups.length > 0 ? Math.floor(count / groups.length) : 0;

  const groupViews = perGroup.map(({ table, games, decided }): KobGroupView<M> => {
    const isIn = (id: string): boolean => qualified.includes(id);
    const hasCut = snapshot !== null || decided > 0;
    // Com a fase seguinte montada, quem passou sobe: um empate que o organizador decidiu
    // aparece na ordem em que ele decidiu.
    const order = snapshot ? [...table.order.filter(isIn), ...table.order.filter((id) => !isIn(id))] : table.order;
    const rows = order.map((id, index): KobStandingRow => ({
      ...table.rows.find((row) => row.teamId === id)!,
      place: index + 1,
      qualifying: hasCut && isIn(id),
    }));
    const passing = hasCut ? rows.filter((row) => row.qualifying).length : directPerGroup;
    const expected = rotationOf(table.order.length).length;
    return {
      groupId: table.groupId,
      rows,
      cutAfter: passing > 0 && passing < rows.length ? passing : null,
      rounds: roundsOf(games),
      total: games.length,
      done: games.filter((m) => m.completed).length,
      complete: expected > 0 && decided === expected,
    };
  });

  return {
    groups: groupViews,
    pending: matches.filter((m) => m.kob.isPlaceholder),
    total: matches.length,
    done: playable.filter((m) => m.completed).length,
    complete: groupViews.length > 0 && groupViews.every((group) => group.complete),
  };
}

/** As partidas mandam: com a segunda fase ainda em vagas, ninguém está confirmado nela. */
function rosterOfSecondStage(games: readonly KobPhaseMatch[], snapshot: readonly string[] | null): string[] | null {
  if (games.length === 0) return snapshot ? [...snapshot] : null;
  if (games.some((m) => m.kob.isPlaceholder)) return null;
  return rosterFromGames(games);
}

function lineupOf(final: KobPhaseMatch | null): { finalists: [string, string]; partners: [string, string] } | null {
  const kob = final?.kob;
  if (!kob || kob.isPlaceholder || !kob.finalists) return null;
  const { A, B } = kob.finalists;
  const partnerOf = (side: readonly string[], finalist: string): string => side.find((id) => id !== finalist) ?? '';
  return { finalists: [A, B], partners: [partnerOf(kob.sideA, A), partnerOf(kob.sideB, B)] };
}

/** Quem leva o título é o finalista do lado vencedor, nunca o parceiro. */
function podiumOf(final: KobPhaseMatch | null, decisive: KobStageView<KobPhaseMatch>, snapshot: KobFinalSnapshot | null): KobPodium | null {
  const lineup = lineupOf(final);
  if (!final || !lineup || !final.completed || final.winner === null) return null;
  const won = final.winner === 'A' ? 0 : 1;
  const lost = won === 0 ? 1 : 0;
  // O 3º é gravado quando a final é montada; sem o retrato (torneio lido antes disso), vale a
  // mesma regra do servidor: o melhor da fase decisiva que não é finalista.
  const derivedThird = decisive.groups[0]?.rows.find((row) => !lineup.finalists.includes(row.teamId))?.teamId ?? null;
  return {
    champion: lineup.finalists[won],
    championPartner: lineup.partners[won],
    runnerUp: lineup.finalists[lost],
    runnerUpPartner: lineup.partners[lost],
    third: snapshot?.third ?? derivedThird,
  };
}

export function buildKobPhasesView<M extends KobPhaseMatch>(input: KobPhasesInput<M>): KobPhasesView<M> {
  const { config, matches } = input;
  const hasSecondStage = config.qualifiers > 0;
  const final = matches.find((m) => m.kob.isFinal) ?? null;
  const lineup = lineupOf(final);
  const finalistsSnapshot = lineup?.finalists ?? null;
  const groups = input.groups.length > 0 ? input.groups : kobGroupsFromMatches(matches);
  const games2 = stageMatches(matches, 2);
  const stage2Roster = hasSecondStage ? rosterOfSecondStage(games2, input.stage2Snapshot) : null;

  const stage1 = buildStage({
    matches: stageMatches(matches, 1),
    groups,
    count: hasSecondStage ? config.qualifiers : FINALIST_COUNT,
    pointsPerWin: config.pointsPerWin,
    snapshot: hasSecondStage ? stage2Roster : finalistsSnapshot,
  });
  const stage2 = hasSecondStage
    ? buildStage({
        matches: games2,
        groups: stage2Roster ? [{ id: SECOND_STAGE_GROUP_ID, teamIds: stage2Roster }] : [],
        count: FINALIST_COUNT,
        pointsPerWin: config.pointsPerWin,
        snapshot: finalistsSnapshot,
      })
    : null;

  return {
    hasSecondStage,
    stage1,
    stage2,
    final: { match: final, finalists: lineup?.finalists ?? null, partners: lineup?.partners ?? null },
    podium: podiumOf(final, stage2 ?? stage1, input.finalSnapshot),
  };
}
