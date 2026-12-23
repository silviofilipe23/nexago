import {
  kobGroupLabel,
  kobStageName,
  kobStageTitle,
  kobWords,
  type KobGroupView,
  type KobPhasesView,
  type KobStageView,
  type KobWordGender,
} from '@nexago/king-of-beach';
import type { TournamentMatch } from '../../data/matches-repository';
import type { DuoPlayer } from '../duo-identity';
import { MATCH_ROW_STATE_LABEL, matchRowStateOf, type MatchRowState } from '../match-row-state';
import { courtLabelOf, matchNumberLabelOf, timeLabelOf } from '../tournament-format';
import { displaySetsOf, type MatchSide } from '../tournament-live.selectors';
import type { KobAthleteMatch } from './kob-category';

/**
 * A sub-visão "Fases" do Rei/Rainha da Praia já em texto de tela: tabelas individuais, jogos por
 * rodada, final e pódio. Pura — recebe as fases prontas (`kobPhasesOf`) e o que o store sabe de
 * nomes e fotos — para ser testável sem `TestBed`.
 */

/** O que a tela precisa saber de quem joga. É o `TournamentLiveStore`, reduzido ao necessário. */
export interface KobScreenDeps {
  gender: KobWordGender;
  /** As inscrições solo do atleta logado (o id dele neste formato). */
  myAthleteIds: ReadonlySet<string>;
  athleteNameOf(soloTeamId: string): string;
  athletePlayerOf(soloTeamId: string): DuoPlayer;
  sideNameOf(m: TournamentMatch, side: MatchSide): string;
}

export interface KobAthleteView {
  id: string;
  name: string;
  player: DuoPlayer;
  isMe: boolean;
}

export interface KobTableRowView extends KobAthleteView {
  place: number;
  played: number;
  wins: number;
  points: number;
  /** "+12", "-3", "0". */
  balance: string;
  qualifying: boolean;
  /** A linha de corte passa logo abaixo desta colocação. */
  isCutLine: boolean;
}

export interface KobGameSideView {
  name: string;
  mine: boolean;
  /** Lado ainda sem elenco. */
  tbd: boolean;
  won: boolean;
  lost: boolean;
  /** Pontos do set único, sets vencidos quando há mais de um; "—" sem placar. */
  score: string;
}

export interface KobGameView {
  matchId: string;
  number: string | null;
  /** "17:30 · Quadra 1"; `null` sem horário nem quadra. */
  meta: string | null;
  state: MatchRowState;
  stateLabel: string;
  sideA: KobGameSideView;
  sideB: KobGameSideView;
  isMine: boolean;
  /** Vaga não tem partida para abrir. */
  clickable: boolean;
}

export interface KobRoundRowsView {
  round: number;
  label: string;
  games: KobGameView[];
  /** "Folga: Ana"; `null` quando todos jogam a rodada. */
  sitsOutLabel: string | null;
}

export interface KobGroupCardView {
  id: string;
  title: string;
  progressLabel: string;
  rows: KobTableRowView[];
  /** A tabela tem linha de corte desenhada — a legenda só aparece com ela. */
  hasCutLine: boolean;
  rounds: KobRoundRowsView[];
}

/** Os jogos em vaga de um grupo da fase. */
export interface KobPendingGroupView {
  id: string;
  /** "Jogos a definir"; com vários grupos, "Grupo A · Jogos a definir". */
  label: string;
  games: KobGameView[];
}

export interface KobStageCardView {
  /** 1 = classificatória. */
  stage: number;
  title: string;
  /** "Em andamento", "Encerrada" ou "A definir". */
  statusLabel: string;
  /** O que a fase decide: quantos passam e para onde. */
  note: string;
  groups: KobGroupCardView[];
  /** Jogos ainda em vaga, com o rótulo de cada lado no gênero da categoria. */
  pendingGroups: KobPendingGroupView[];
  /** Texto do estado vazio; `null` quando há o que mostrar. */
  emptyText: string | null;
}

export interface KobFinalistView extends KobAthleteView {
  /** "com Bia". */
  partnerLine: string;
}

export interface KobFinalCardView {
  game: KobGameView | null;
  /** `null` enquanto a final é vaga. */
  finalists: [KobFinalistView, KobFinalistView] | null;
  emptyText: string | null;
}

export interface KobPodiumStepView extends KobAthleteView {
  /** "Rainha da Praia", "Vice", "3º lugar". */
  label: string;
  /** "com Bia" para quem jogou a final; `null` no 3º lugar. */
  partnerLine: string | null;
}

export interface KobPhasesScreenView {
  podium: KobPodiumStepView[] | null;
  /** Um cartão por fase de grupos, da classificatória à que decide os finalistas. */
  stages: KobStageCardView[];
  final: KobFinalCardView;
}

/** Frases que concordam com o gênero da categoria e não cabem numa palavra de `kobWords`. */
function finalNoteOf(gender: KobWordGender, groupCount: number): string {
  const isFemale = gender === 'female';
  if (groupCount === 2) {
    return isFemale
      ? 'As primeiras colocadas dos dois grupos fazem a final, cada uma com uma parceira.'
      : 'Os primeiros colocados dos dois grupos fazem a final, cada um com um parceiro.';
  }
  if (groupCount > 2) {
    return isFemale
      ? 'As duas melhores entre as primeiras colocadas dos grupos fazem a final, cada uma com uma parceira.'
      : 'Os dois melhores entre os primeiros colocados dos grupos fazem a final, cada um com um parceiro.';
  }
  return isFemale
    ? 'As duas melhores fazem a final, cada uma com uma parceira.'
    : 'Os dois melhores fazem a final, cada um com um parceiro.';
}

function cutNoteOf(gender: KobWordGender, { stage, cutSize, groupCount }: KobStageView<KobAthleteMatch>): string {
  const next = kobStageName(stage + 1);
  if (groupCount === 1) {
    return gender === 'female'
      ? `As ${cutSize} primeiras colocadas passam para a ${next}.`
      : `Os ${cutSize} primeiros colocados passam para a ${next}.`;
  }
  return `${cutSize} ${kobWords(gender).athletes} passam para a ${next} pela colocação no grupo; entre grupos, vale a melhor campanha por jogo.`;
}

/** O que a fase decide. Da segunda em diante, lembra antes como ela se joga. */
function stageNoteOf(gender: KobWordGender, view: KobStageView<KobAthleteMatch>, isDecisive: boolean): string {
  const outcome = isDecisive ? finalNoteOf(gender, view.groupCount) : cutNoteOf(gender, view);
  return view.stage === 1 ? outcome : `Todos contra todos em duplas que mudam a cada rodada. ${outcome}`;
}

/** `entrants` é quantos a fase anterior classifica; `null` na classificatória, que nasce do sorteio. */
export function emptyTextOf(gender: KobWordGender, stage: number, entrants: number | null): string {
  if (entrants === null) return 'Os grupos aparecem assim que o organizador faz o sorteio.';
  return `A ${kobStageName(stage)} é montada quando a ${kobStageName(stage - 1)} termina, com ${entrants} ${kobWords(gender).athletes}.`;
}

function groupTitleOf({ stage, groupCount }: KobStageView<KobAthleteMatch>, groupId: string): string {
  if (stage === 1) return groupCount === 1 ? 'Grupo único' : `Grupo ${groupId}`;
  return kobGroupLabel(groupId) ?? 'Classificação';
}

function athleteViewOf(deps: KobScreenDeps, id: string): KobAthleteView {
  return { id, name: deps.athleteNameOf(id), player: deps.athletePlayerOf(id), isMe: deps.myAthleteIds.has(id) };
}

function balanceLabelOf(balance: number): string {
  return balance > 0 ? `+${balance}` : String(balance);
}

/** Jogo de um set mostra os pontos; com mais sets, quantos cada lado venceu. */
function scoresOf(game: KobAthleteMatch, state: MatchRowState): [string, string] {
  if (state !== 'done' && state !== 'live') return ['—', '—'];
  const sets = displaySetsOf(game.match);
  if (sets.length === 0) return ['—', '—'];
  if (sets.length === 1) return [String(sets[0]!.a), String(sets[0]!.b)];
  const closed = sets.filter((set) => !set.inProgress);
  return [String(closed.filter((set) => set.a > set.b).length), String(closed.filter((set) => set.b > set.a).length)];
}

export function kobGameViewOf(deps: KobScreenDeps, game: KobAthleteMatch): KobGameView {
  const m = game.match;
  const state = matchRowStateOf(m);
  const [scoreA, scoreB] = scoresOf(game, state);
  const sideOf = (side: MatchSide, score: string): KobGameSideView => {
    const ids = side === 'A' ? game.kob.sideA : game.kob.sideB;
    return {
      name: deps.sideNameOf(m, side),
      mine: ids.some((id) => deps.myAthleteIds.has(id)),
      tbd: game.kob.isPlaceholder,
      won: game.winner === side,
      lost: game.winner != null && game.winner !== side,
      score,
    };
  };
  const sideA = sideOf('A', scoreA);
  const sideB = sideOf('B', scoreB);
  const meta = [m.scheduleTime ? timeLabelOf(m.scheduleTime) : null, courtLabelOf(m.courtName)].filter((part): part is string => part != null);
  return {
    matchId: m.id,
    number: matchNumberLabelOf(m),
    meta: meta.length > 0 ? meta.join(' · ') : null,
    state,
    stateLabel: MATCH_ROW_STATE_LABEL[state],
    sideA,
    sideB,
    isMine: sideA.mine || sideB.mine,
    clickable: !game.kob.isPlaceholder,
  };
}

function groupCardOf(deps: KobScreenDeps, group: KobGroupView<KobAthleteMatch>, title: string): KobGroupCardView {
  return {
    id: group.groupId,
    title,
    progressLabel: `${group.done}/${group.total} jogos`,
    rows: group.rows.map((row) => ({
      ...athleteViewOf(deps, row.teamId),
      place: row.place,
      played: row.played,
      wins: row.wins,
      points: row.points,
      balance: balanceLabelOf(row.balance),
      qualifying: row.qualifying,
      isCutLine: group.cutAfter === row.place,
    })),
    hasCutLine: group.cutAfter != null,
    rounds: group.rounds.map((round) => ({
      round: round.round,
      label: `Rodada ${round.round}`,
      games: round.matches.map((game) => kobGameViewOf(deps, game)),
      sitsOutLabel: round.sitsOut.length > 0 ? `Folga: ${round.sitsOut.map((id) => deps.athleteNameOf(id)).join(', ')}` : null,
    })),
  };
}

function statusLabelOf(stage: KobStageView<KobAthleteMatch>): string {
  if (stage.complete) return 'Encerrada';
  return stage.groups.length > 0 ? 'Em andamento' : 'A definir';
}

function pendingGroupsOf(deps: KobScreenDeps, pending: readonly KobAthleteMatch[]): KobPendingGroupView[] {
  const groupIds = [...new Set(pending.map((game) => game.kob.groupId))].sort();
  return groupIds.map((id) => ({
    id,
    label: [groupIds.length > 1 ? kobGroupLabel(id) : null, 'Jogos a definir'].filter(Boolean).join(' · '),
    games: pending.filter((game) => game.kob.groupId === id).map((game) => kobGameViewOf(deps, game)),
  }));
}

function stageCardsOf(deps: KobScreenDeps, stages: readonly KobStageView<KobAthleteMatch>[]): KobStageCardView[] {
  return stages.map((view, index) => ({
    stage: view.stage,
    title: kobStageTitle(view.stage),
    statusLabel: statusLabelOf(view),
    note: stageNoteOf(deps.gender, view, index === stages.length - 1),
    groups: view.groups.map((group) => groupCardOf(deps, group, groupTitleOf(view, group.groupId))),
    pendingGroups: pendingGroupsOf(deps, view.pending),
    emptyText: view.groups.length === 0 && view.pending.length === 0 ? emptyTextOf(deps.gender, view.stage, stages[index - 1]?.cutSize ?? null) : null,
  }));
}

function finalCardOf(deps: KobScreenDeps, phases: KobPhasesView<KobAthleteMatch>): KobFinalCardView {
  const { match, finalists, partners } = phases.final;
  const finalistOf = (index: 0 | 1): KobFinalistView => ({
    ...athleteViewOf(deps, finalists![index]),
    partnerLine: `com ${deps.athleteNameOf(partners![index])}`,
  });
  return {
    game: match ? kobGameViewOf(deps, match) : null,
    finalists: finalists && partners ? [finalistOf(0), finalistOf(1)] : null,
    emptyText: match ? null : 'A final é montada quando a fase anterior termina.',
  };
}

function podiumOf(deps: KobScreenDeps, phases: KobPhasesView<KobAthleteMatch>): KobPodiumStepView[] | null {
  const podium = phases.podium;
  if (!podium) return null;
  const words = kobWords(deps.gender);
  const title = deps.gender === 'female' || deps.gender === 'male' ? words.fullTitle : 'Rei/Rainha da Praia';
  const steps: KobPodiumStepView[] = [
    { ...athleteViewOf(deps, podium.champion), label: title, partnerLine: `com ${deps.athleteNameOf(podium.championPartner)}` },
    { ...athleteViewOf(deps, podium.runnerUp), label: 'Vice', partnerLine: `com ${deps.athleteNameOf(podium.runnerUpPartner)}` },
  ];
  return podium.third ? [...steps, { ...athleteViewOf(deps, podium.third), label: '3º lugar', partnerLine: null }] : steps;
}

export function kobPhasesScreenOf(deps: KobScreenDeps, phases: KobPhasesView<KobAthleteMatch>): KobPhasesScreenView {
  return {
    podium: podiumOf(deps, phases),
    stages: stageCardsOf(deps, phases.stages),
    final: finalCardOf(deps, phases),
  };
}
