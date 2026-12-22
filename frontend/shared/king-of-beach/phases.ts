/**
 * Rei/Rainha da Praia como o ATLETA vê: as fases de grupos (a classificatória e as seguintes, em
 * número variável), a final e o pódio, a partir das partidas da categoria. Puro e só de leitura:
 * sem empates a confirmar, divergências nem a próxima ação do organizador, que vivem em
 * `organizer/.../chaveamento/kob-fases.ts`.
 *
 * As partidas mandam: chegam ao vivo, enquanto o documento do torneio (grupos sorteados, retrato
 * das fases montadas e da final) é lido uma vez. Ele entra só como apoio.
 *
 * A mesma letra de grupo existe em fases diferentes: um grupo só se identifica com a fase junto.
 */

import type { KobBuiltStage, KobFinalSnapshot, KobGroupRoster } from './category';
import type { KobMatchState } from './match-state';
import { kobLaterStages, kobStageQualifiers, type KobConfig } from './plan';
import { DOUBLES_ROTATION_SIZES, doublesRotation } from './rotation';
import { kobQualifiers, rankKobGroup, tallyKobGroup, type KobGame, type KobGroupTable, type KobRow } from './standings';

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
  /** 1 = classificatória. */
  stage: number;
  /** Quantos passam desta fase; na última, os 2 finalistas. */
  cutSize: number;
  /** Os grupos sorteados, na classificatória (0 antes do sorteio); os do plano, nas seguintes. */
  groupCount: number;
  /** Vazio enquanto a fase são só vagas. */
  groups: KobGroupView<M>[];
  /** Jogos ainda sem elenco, na ordem de disputa. */
  pending: M[];
  /** Todos os atletas da fase na ordem do corte: os 1ºs do melhor para o pior, os 2ºs… */
  ranking: string[];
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
  /** A classificatória e cada fase planejada depois dela, em ordem, mesmo que ainda só com vagas. */
  stages: KobStageView<M>[];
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
  /** Retratos das fases já montadas, da segunda em diante. */
  builtStages: readonly KobBuiltStage[];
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

function stageMatches<M extends KobPhaseMatch>(matches: readonly M[], stage: number): M[] {
  return matches.filter((m) => !m.kob.isFinal && m.kob.stage === stage).sort(byPlayOrder);
}

/** Os grupos de uma fase lidos dos jogos dela; vale para a classificatória quando o torneio em
 *  memória ainda não tem o sorteio. */
export function kobGroupsFromMatches(matches: readonly KobPhaseMatch[], stage = 1): KobGroupRoster[] {
  const games = stageMatches(matches, stage).filter((m) => !m.kob.isPlaceholder);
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
  stage: number;
  matches: readonly M[];
  groups: readonly KobGroupRoster[];
  groupCount: number;
  cutSize: number;
  pointsPerWin: number;
  /** Quem a fase seguinte recebeu de fato, na ordem do corte; `null` enquanto ela não foi montada. */
  snapshot: readonly string[] | null;
}

function buildStage<M extends KobPhaseMatch>(input: StageInput<M>): KobStageView<M> {
  const { stage, matches, groups, groupCount, cutSize, pointsPerWin, snapshot } = input;
  const playable = matches.filter((m) => !m.kob.isPlaceholder);
  const isSingleGroup = groups.length === 1;
  const perGroup = groups.map((group) => {
    const games = isSingleGroup ? playable : playable.filter((m) => m.kob.groupId === group.id);
    const results = games.map(kobGameOf).filter((game): game is KobGame => game !== null);
    const rows = tallyKobGroup(group.teamIds, results, pointsPerWin);
    const table: KobGroupTable = { groupId: group.id, order: rankKobGroup(rows, group.teamIds), rows };
    return { table, games, decided: results.filter((game) => game.winner !== null).length };
  });
  const athleteCount = groups.reduce((total, group) => total + group.teamIds.length, 0);
  const ranking = kobQualifiers(perGroup.map((entry) => entry.table), athleteCount).qualified;
  const qualified = snapshot ?? ranking.slice(0, cutSize);
  const directPerGroup = groups.length > 0 ? Math.floor(cutSize / groups.length) : 0;

  const groupViews = perGroup.map(({ table, games, decided }): KobGroupView<M> => {
    const isIn = (id: string): boolean => qualified.includes(id);
    const hasCut = snapshot !== null || decided > 0;
    // Com a fase seguinte montada, quem passou sobe, e um empate que o organizador decidiu
    // aparece na ordem em que ele decidiu.
    const decidedOrder = snapshot ? rankKobGroup(table.rows, [...snapshot, ...table.order]) : table.order;
    const order = snapshot ? [...decidedOrder.filter(isIn), ...decidedOrder.filter((id) => !isIn(id))] : table.order;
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
    stage,
    cutSize,
    groupCount,
    groups: groupViews,
    pending: matches.filter((m) => m.kob.isPlaceholder),
    ranking,
    total: matches.length,
    done: playable.filter((m) => m.completed).length,
    complete: groupViews.length > 0 && groupViews.every((group) => group.complete),
  };
}

const rostersKey = (groups: readonly KobGroupRoster[]): string =>
  groups.map((group) => `${group.id}:${group.teamIds.join(',')}`).join('|');

interface StageEntry {
  groups: KobGroupRoster[];
  /** Quem entrou, na ordem do corte da fase anterior; `null` enquanto a fase é vaga. */
  entrants: string[] | null;
}

/** Quem está numa fase depois da classificatória. As partidas mandam: com algum jogo em vaga,
 *  ninguém está confirmado nela. O retrato do torneio dá a ordem do corte, que os jogos de vários
 *  grupos não guardam, e só vale se for da mesma montagem. */
function stageEntryOf(matches: readonly KobPhaseMatch[], stage: number, builtStages: readonly KobBuiltStage[]): StageEntry {
  const built = builtStages.find((entry) => entry.stage === stage);
  const games = stageMatches(matches, stage);
  if (games.length === 0) return { groups: built?.groups ?? [], entrants: built?.qualified ?? null };
  if (games.some((m) => m.kob.isPlaceholder)) return { groups: [], entrants: null };
  const groups = kobGroupsFromMatches(games, stage);
  const isSameBuild = built !== undefined && rostersKey(built.groups) === rostersKey(groups);
  return { groups, entrants: isSameBuild ? built.qualified : groups.flatMap((group) => group.teamIds) };
}

function lineupOf(final: KobPhaseMatch | null): { finalists: [string, string]; partners: [string, string] } | null {
  const kob = final?.kob;
  if (!kob || kob.isPlaceholder || !kob.finalists) return null;
  const { A, B } = kob.finalists;
  const partnerOf = (side: readonly string[], finalist: string): string => side.find((id) => id !== finalist) ?? '';
  return { finalists: [A, B], partners: [partnerOf(kob.sideA, A), partnerOf(kob.sideB, B)] };
}

/** Quem leva o título é o finalista do lado vencedor, nunca o parceiro. */
function podiumOf(final: KobPhaseMatch | null, decisive: KobStageView<KobPhaseMatch> | undefined, snapshot: KobFinalSnapshot | null): KobPodium | null {
  const lineup = lineupOf(final);
  if (!final || !lineup || !final.completed || final.winner === null) return null;
  const won = final.winner === 'A' ? 0 : 1;
  const lost = won === 0 ? 1 : 0;
  // O 3º é gravado quando a final é montada; sem o retrato (torneio lido antes disso), vale a
  // mesma regra do servidor: o melhor da fase decisiva que não é finalista.
  const derivedThird = decisive?.ranking.find((id) => !lineup.finalists.includes(id)) ?? null;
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
  const final = matches.find((m) => m.kob.isFinal) ?? null;
  const lineup = lineupOf(final);
  const firstGroups = input.groups.length > 0 ? input.groups : kobGroupsFromMatches(matches);
  const laterStages = kobLaterStages(config);
  const laterEntries = laterStages.map((_, i) => stageEntryOf(matches, i + 2, input.builtStages));

  const plan = [
    { groups: firstGroups, groupCount: firstGroups.length },
    ...laterStages.map(({ groupCount }, i) => ({ groups: laterEntries[i]!.groups, groupCount })),
  ];
  const stages = plan.map(({ groups, groupCount }, i) => {
    const nextEntry = laterEntries[i];
    return buildStage({
      stage: i + 1,
      matches: stageMatches(matches, i + 1),
      groups,
      groupCount,
      cutSize: kobStageQualifiers(config, i + 1),
      pointsPerWin: config.pointsPerWin,
      snapshot: nextEntry ? nextEntry.entrants : (lineup?.finalists ?? null),
    });
  });

  return {
    stages,
    final: { match: final, finalists: lineup?.finalists ?? null, partners: lineup?.partners ?? null },
    podium: podiumOf(final, stages.at(-1), input.finalSnapshot),
  };
}
