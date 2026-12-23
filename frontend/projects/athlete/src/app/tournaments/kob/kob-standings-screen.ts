import { kobWords, type KobGroupView, type KobPhasesView, type KobRoundView, type KobStageView, type KobStandingRow } from '@nexago/king-of-beach';
import { matchRowStateOf } from '../match-row-state';
import { displaySetsOf } from '../tournament-live.selectors';
import type { KobAthleteMatch } from './kob-category';
import {
  emptyTextOf,
  kobPhasesScreenOf,
  type KobAthleteView,
  type KobGroupCardView,
  type KobScreenDeps,
  type KobStageCardView,
  type KobTableRowView,
} from './kob-phases-screen';

/**
 * A sub-visão "Tabela" do Rei/Rainha da Praia: só a pontuação. Cada grupo com o que o atleta fez
 * em cada rodada e, quando a fase tem mais de um grupo, a classificação geral dela, que é onde se
 * vê a disputa pela vaga entre grupos. Os jogos, a final e o pódio ficam em "Fases".
 *
 * Pura e construída por cima da tela de fases, para as duas nunca discordarem da colocação.
 */

export type KobRoundScoreState = 'won' | 'lost' | 'live' | 'rest' | 'pending';

export interface KobRoundScoreView {
  round: number;
  state: KobRoundScoreState;
  /** Pontos feitos no jogo; "W.O.", "Folga" ou "–" quando não há pontos. */
  label: string;
  /** Para leitor de tela: "Rodada 1: vitória, 21 pontos". */
  description: string;
}

export interface KobStandingsRowView extends KobTableRowView {
  scored: number;
  conceded: number;
  scores: KobRoundScoreView[];
}

export interface KobStandingsGroupView {
  id: string;
  title: string;
  progressLabel: string;
  hasCutLine: boolean;
  rows: KobStandingsRowView[];
}

export interface KobOverallRowView extends KobAthleteView {
  place: number;
  /** "2º do Grupo B". */
  groupPlace: string;
  /** Os grupos podem ter tamanhos diferentes: entre eles vale a campanha por jogo. */
  pointsPerGame: string;
  balancePerGame: string;
  qualifying: boolean;
  isCutLine: boolean;
}

export interface KobOverallView {
  title: string;
  rows: KobOverallRowView[];
}

export interface KobStandingsStageView extends Pick<KobStageCardView, 'stage' | 'title' | 'statusLabel' | 'note'> {
  groups: KobStandingsGroupView[];
  /** `null` com um grupo só ou antes do primeiro resultado. */
  overall: KobOverallView | null;
  /** Há jogo em andamento, que ainda não conta na tabela. */
  hasLive: boolean;
  /** Fase ainda sem atletas; `null` quando há tabela. */
  emptyText: string | null;
}

export interface KobStandingsScreenView {
  stages: KobStandingsStageView[];
  /** A última fase montada: é por ela que a tela abre. */
  currentStage: number;
  /** A final já tem elenco. */
  isFinalSet: boolean;
}

type Stage = KobStageView<KobAthleteMatch>;

const NO_SCORE = '–';

function perGameLabelOf(total: number, played: number, signed: boolean): string {
  const text = (played === 0 ? 0 : total / played).toFixed(1).replace('.', ',').replace(/^-(0,0)$/, '$1');
  return signed && total > 0 ? `+${text}` : text;
}

function livePointsOf(game: KobAthleteMatch, onA: boolean): number {
  return displaySetsOf(game.match).reduce((total, set) => total + (onA ? set.a : set.b), 0);
}

function roundScoreOf({ round, matches, sitsOut }: KobRoundView<KobAthleteMatch>, athleteId: string): KobRoundScoreView {
  const viewOf = (state: KobRoundScoreState, label: string, text: string): KobRoundScoreView => ({
    round,
    state,
    label,
    description: `Rodada ${round}: ${text}`,
  });
  const game = matches.find(({ kob }) => kob.sideA.includes(athleteId) || kob.sideB.includes(athleteId));
  if (!game) return sitsOut.includes(athleteId) ? viewOf('rest', 'Folga', 'folga') : viewOf('pending', NO_SCORE, 'sem jogo');

  const onA = game.kob.sideA.includes(athleteId);
  if (game.completed && game.winner !== null) {
    const hasWon = game.winner === (onA ? 'A' : 'B');
    const isWalkover = game.pointsA + game.pointsB === 0;
    const points = onA ? game.pointsA : game.pointsB;
    const outcome = hasWon ? 'vitória' : 'derrota';
    return viewOf(hasWon ? 'won' : 'lost', isWalkover ? 'W.O.' : String(points), isWalkover ? `${outcome} por W.O.` : `${outcome}, ${points} pontos`);
  }
  if (matchRowStateOf(game.match) === 'live') {
    const points = livePointsOf(game, onA);
    return viewOf('live', String(points), `ao vivo, ${points} pontos`);
  }
  return viewOf('pending', NO_SCORE, 'a jogar');
}

function standingsGroupOf(card: KobGroupCardView, group: KobGroupView<KobAthleteMatch>): KobStandingsGroupView {
  return {
    id: card.id,
    title: card.title,
    progressLabel: card.progressLabel,
    hasCutLine: card.hasCutLine,
    rows: card.rows.map((row, index) => ({
      ...row,
      scored: group.rows[index]!.scored,
      conceded: group.rows[index]!.conceded,
      scores: group.rounds.map((round) => roundScoreOf(round, row.id)),
    })),
  };
}

function overallTitleOf(isComplete: boolean, isDecisive: boolean): string {
  if (isDecisive) return isComplete ? 'Quem foi para a final' : 'Quem iria para a final agora';
  return isComplete ? 'Quem passou de fase' : 'Quem passaria de fase agora';
}

/** Todos os atletas da fase na ordem do corte. Com a fase seguinte montada, quem passou fica acima
 *  da linha mesmo que um empate tenha sido decidido pelo organizador. */
function overallOf(deps: KobScreenDeps, card: KobStageCardView, stage: Stage, isDecisive: boolean): KobOverallView | null {
  const standings = new Map<string, KobStandingRow>(stage.groups.flatMap((group) => group.rows.map((row) => [row.teamId, row] as const)));
  const cards = card.groups.flatMap((group) => group.rows.map((row) => ({ row, title: group.title })));
  const hasQualified = cards.some(({ row }) => row.qualifying);
  if (stage.groups.length < 2 || !hasQualified) return null;

  const isIn = (id: string): boolean => standings.get(id)?.qualifying ?? false;
  const order = [...stage.ranking.filter(isIn), ...stage.ranking.filter((id) => !isIn(id))];
  const cutAfter = order.filter(isIn).length;
  const { ordinal } = kobWords(deps.gender);
  const rows = order.flatMap((id, index): KobOverallRowView[] => {
    const entry = cards.find(({ row }) => row.id === id);
    const standing = standings.get(id);
    if (!entry || !standing) return [];
    const { name, player, isMe, qualifying } = entry.row;
    return [
      {
        id,
        name,
        player,
        isMe,
        qualifying,
        place: index + 1,
        groupPlace: `${ordinal(standing.place)} do ${entry.title}`,
        pointsPerGame: perGameLabelOf(standing.points, standing.played, false),
        balancePerGame: perGameLabelOf(standing.balance, standing.played, true),
        isCutLine: index + 1 === cutAfter && cutAfter < order.length,
      },
    ];
  });
  return { title: overallTitleOf(stage.complete, isDecisive), rows };
}

function stageOf(deps: KobScreenDeps, card: KobStageCardView, stages: readonly Stage[], index: number): KobStandingsStageView {
  const stage = stages[index]!;
  return {
    stage: card.stage,
    title: card.title,
    statusLabel: card.statusLabel,
    note: card.note,
    groups: card.groups.map((group, i) => standingsGroupOf(group, stage.groups[i]!)),
    overall: overallOf(deps, card, stage, index === stages.length - 1),
    hasLive: stage.groups.some((group) => group.rounds.some((round) => round.matches.some((game) => matchRowStateOf(game.match) === 'live'))),
    emptyText: stage.groups.length > 0 ? null : emptyTextOf(deps.gender, stage.stage, stages[index - 1]?.cutSize ?? null),
  };
}

export function kobStandingsScreenOf(deps: KobScreenDeps, phases: KobPhasesView<KobAthleteMatch>): KobStandingsScreenView {
  const cards = kobPhasesScreenOf(deps, phases).stages;
  return {
    stages: cards.map((card, index) => stageOf(deps, card, phases.stages, index)),
    currentStage: phases.stages.filter((stage) => stage.groups.length > 0).at(-1)?.stage ?? 1,
    isFinalSet: phases.final.finalists !== null,
  };
}
