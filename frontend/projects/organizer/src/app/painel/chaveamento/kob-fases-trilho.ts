import { kobStageName, kobStageTitle } from '@nexago/king-of-beach';
import { kobWords, type KobWordGender } from '../data/kob-words';
import type { TournamentMatch } from '../data/matches-repository';
import { kobCanRedoGroups, kobChampion, kobDecisive, kobMatchStarted, kobReviewableTie, kobStageOf, type KobCategoryView, type KobGameCount, type KobStageView } from './kob-fases';
import { FALLBACK_NAME, firstScheduled, joinNames, kobGroupName, nameIn, numberWord, pick, placeAndTime, plural, tiedGroups, whenText, type KobNames } from './kob-fases-format';
import type { OgIconName } from '../ui/icon.component';
import { kobSideLabel } from './kob-match-view';

/** O trilho das fases do Rei/Rainha da Praia e a próxima ação do organizador. Puro. */

export type KobTrailTone = 'active' | 'ready' | 'done' | 'waiting';
export type KobFooterAction = 'open_games' | 'build_stage' | 'build_final' | 'swap_partners' | 'podium';

export interface KobTrailPhase {
  /** "stage1", "stage2"… e "final". */
  key: string;
  title: string;
  status: { label: string; tone: KobTrailTone };
  number: number;
  caption: string;
  /** Um por jogo: encerrados, ao vivo, a jogar. */
  dashes: ('done' | 'live' | 'todo')[];
  line: string;
  isCurrent: boolean;
}

function dashesOf(count: KobGameCount): KobTrailPhase['dashes'] {
  const todo = Math.max(0, count.total - count.done - count.live);
  return [...Array<'done'>(count.done).fill('done'), ...Array<'live'>(count.live).fill('live'), ...Array<'todo'>(todo).fill('todo')];
}

function progressLine(matches: readonly TournamentMatch[], count: KobGameCount): string {
  const games = `${count.total} ${plural(count.total, 'jogo', 'jogos')}`;
  if (count.total > 0 && count.done === count.total) return `${games} ${plural(count.total, 'encerrado', 'encerrados')}`;
  if (count.done + count.live > 0) {
    return `${count.done} de ${games} ${plural(count.done, 'encerrado', 'encerrados')}${count.live > 0 ? `, ${count.live} ao vivo` : ''}`;
  }
  const first = firstScheduled(matches);
  if (!first) return `${games}, sem horário na agenda`;
  return count.total === 1 ? `${games}${placeAndTime(first)}` : `${games}, a partir das ${whenText(first)}`;
}

const DONE = { label: 'Concluída', tone: 'done' } as const;
const RUNNING = { label: 'Em andamento', tone: 'active' } as const;
const WAITING = { label: 'Aguardando', tone: 'waiting' } as const;
const readyTo = (verb: string): KobTrailPhase['status'] => ({ label: `Pronta para ${verb}`, tone: 'ready' });

function stageStatus(view: KobCategoryView, phase: KobStageView): KobTrailPhase['status'] {
  if (!phase.roster) return view.nextAction === 'build_stage' && view.nextStage === phase.stage ? readyTo('gerar') : WAITING;
  if (phase.complete) return DONE;
  return phase.started ? RUNNING : readyTo('começar');
}

function stageCaption({ stage, groupCount, roster }: KobStageView, gender: KobWordGender): string {
  const groups = `em ${groupCount} ${plural(groupCount, 'grupo', 'grupos')}`;
  if (stage === 1) return `atletas ${groups}`;
  const who = roster ? kobWords(gender).qualifiedPlural : 'passam para cá';
  return groupCount > 1 ? `${who}, ${groups}` : who;
}

function stagePhase(view: KobCategoryView, phase: KobStageView, gender: KobWordGender): KobTrailPhase {
  const isStageAction = view.nextAction === 'wait_stage' || view.nextAction === 'build_stage';
  return {
    key: `stage${phase.stage}`,
    title: kobStageTitle(phase.stage),
    status: stageStatus(view, phase),
    number: phase.entrants,
    caption: stageCaption(phase, gender),
    dashes: dashesOf(phase.count),
    line: progressLine(phase.matches, phase.count),
    isCurrent: isStageAction && view.nextStage === phase.stage,
  };
}

function finalPhase(view: KobCategoryView, gender: KobWordGender): KobTrailPhase {
  const words = kobWords(gender);
  const matches = view.final ? [view.final] : [];
  const live = view.final?.status === 'in_progress' && kobMatchStarted(view.final) ? 1 : 0;
  const isDone = view.nextAction === 'done';
  const count = { total: 1, done: isDone ? 1 : 0, live };
  const each = `cada ${pick(gender, 'uma', 'um')}`;
  const status = {
    done: DONE,
    wait_final: live ? RUNNING : readyTo('começar'),
    build_final: readyTo('montar'),
  }[view.nextAction as 'done' | 'wait_final' | 'build_final'];
  return {
    key: 'final',
    title: 'Final',
    status: status ?? WAITING,
    number: isDone ? 1 : 2,
    caption: isDone ? words.fullTitle : view.nextAction === 'build_final' ? `${words.finalists}, falta a dupla de ${each}` : `${words.finalists}, ${each} com ${pick(gender, 'a parceira', 'o parceiro')}`,
    dashes: dashesOf(count),
    line: progressLine(matches, count),
    isCurrent: ['build_final', 'wait_final', 'done'].includes(view.nextAction),
  };
}

export function kobTrail(view: KobCategoryView, gender: KobWordGender): KobTrailPhase[] {
  return [...view.stages.map((phase) => stagePhase(view, phase, gender)), finalPhase(view, gender)];
}

/** A ação discreta ao lado da principal. */
export interface KobFooterSecondary {
  action: 'redo_groups' | 'review_tie';
  label: string;
  icon: OgIconName;
}

export interface KobFooter {
  title: string;
  text: string;
  action: KobFooterAction;
  label: string;
  icon: OgIconName;
  /** Algo ficou para trás e precisa de atenção antes de seguir. */
  isWarning?: true;
  secondary?: KobFooterSecondary;
}

const OPEN_GAMES = { action: 'open_games', label: 'Abrir jogos e placares', icon: 'whistle' } as const;

function waitingFooter(count: KobGameCount, goal: string, phase: string): KobFooter {
  const left = count.total - count.done;
  return {
    title: `${plural(left, 'Falta', 'Faltam')} ${left} ${plural(left, 'jogo', 'jogos')} para ${goal}`,
    text: `Quando o último placar da ${phase} entrar, o botão aparece aqui.`,
    ...OPEN_GAMES,
  };
}

function buildStageFooter(view: KobCategoryView, gender: KobWordGender): KobFooter {
  const source = kobStageOf(view, view.nextStage - 1)!;
  const groups = tiedGroups(source);
  const tieText = groups?.length === 1
    ? `Antes de gerar, confirme a ordem do ${kobGroupName(groups[0]!, source.tables.length)}, que terminou empatado.`
    : 'Antes de gerar, confirme a ordem de quem empatou na linha de corte.';
  return {
    title: `A ${kobStageName(source.stage)} acabou. ${numberWord(source.cutSize, gender)} atletas passam.`,
    text: source.openTies.length > 0 ? tieText : 'Confira abaixo quem passa e por quê. Os horários da agenda ficam.',
    action: 'build_stage',
    label: `Gerar ${kobStageName(view.nextStage)}`,
    icon: 'arrowRight',
  };
}

function buildFinalFooter(view: KobCategoryView, gender: KobWordGender, names: KobNames): KobFooter {
  const button = { action: 'build_final', label: 'Montar a final', icon: 'users' } as const;
  const tie = kobDecisive(view).openTies[0];
  if (tie) {
    return {
      title: 'A vaga na final terminou empatada',
      text: `Confirme a ordem de ${joinNames(tie.map((id) => nameIn(names, id)))} antes de registrar ${pick(gender, 'as parceiras', 'os parceiros')}.`,
      ...button,
    };
  }
  const finalists = (view.finalists ?? []).map((id) => nameIn(names, id));
  return {
    title: `${joinNames(finalists)} estão na final`,
    text: `Falta registrar ${pick(gender, 'a parceira que cada uma escolheu', 'o parceiro que cada um escolheu')}. ${finalists[0] ?? FALLBACK_NAME} escolhe primeiro.`,
    ...button,
  };
}

/** "Ana / Bia × Cris / Duda, às 16:00 na Quadra 1." */
export function kobFinalLine(final: TournamentMatch, gender: KobWordGender): string {
  return `${kobSideLabel(final, 'A', gender)} × ${kobSideLabel(final, 'B', gender)}${placeAndTime(final)}.`;
}

/** Final montada e jogo reaberto na fase que a define: antes de mexer nas duplas, falta encerrar. */
function reopenedFooter(view: KobCategoryView, final: TournamentMatch, gender: KobWordGender): KobFooter {
  const phase = kobDecisive(view);
  const open = Math.max(1, phase.matches.filter((m) => m.status !== 'completed' || m.winnerSide === null).length);
  const same = pick(gender, 'as finalistas continuam as mesmas', 'os finalistas continuam os mesmos');
  return {
    title: `Há ${open} ${plural(open, 'jogo', 'jogos')} em aberto na ${kobStageName(phase.stage)}`,
    text: kobMatchStarted(final)
      ? 'A final já começou, então as duplas ficam como estão.'
      : `A final já está montada. Encerre ${plural(open, 'o jogo', 'os jogos')} para conferir se ${same}.`,
    isWarning: true,
    ...OPEN_GAMES,
  };
}

function secondaryAction(view: KobCategoryView): KobFooterSecondary | null {
  if (kobCanRedoGroups(view)) return { action: 'redo_groups', label: 'Refazer grupos', icon: 'shuffle' };
  return kobReviewableTie(view) ? { action: 'review_tie', label: 'Rever desempate', icon: 'review' } : null;
}

export function kobFooter(view: KobCategoryView, gender: KobWordGender, names: KobNames): KobFooter | null {
  const footer = primaryFooter(view, gender, names);
  const secondary = secondaryAction(view);
  return footer && secondary ? { ...footer, secondary } : footer;
}

function primaryFooter(view: KobCategoryView, gender: KobWordGender, names: KobNames): KobFooter | null {
  const { final } = view;
  switch (view.nextAction) {
    case 'wait_stage': {
      const phase = kobStageOf(view, view.nextStage)!;
      const goal = phase === kobDecisive(view) ? 'montar a final' : `gerar a ${kobStageName(phase.stage + 1)}`;
      return waitingFooter(phase.count, goal, kobStageName(phase.stage));
    }
    case 'build_stage':
      return buildStageFooter(view, gender);
    case 'build_final':
      return buildFinalFooter(view, gender, names);
    case 'wait_final': {
      if (!final) return null;
      if (!kobDecisive(view).complete) return reopenedFooter(view, final, gender);
      if (kobMatchStarted(final)) return { title: 'A final está em andamento', text: kobFinalLine(final, gender), ...OPEN_GAMES };
      return { title: 'A final está montada', text: kobFinalLine(final, gender), action: 'swap_partners', label: 'Trocar duplas da final', icon: 'users' };
    }
    case 'done': {
      const champion = kobChampion(final);
      if (!champion) return null;
      return {
        title: `${nameIn(names, champion.winner)} é ${pick(gender, 'a', 'o')} ${kobWords(gender).fullTitle}`,
        text: `Venceu a final com ${nameIn(names, champion.partner)}.`,
        action: 'podium',
        label: 'Ver pódio',
        icon: 'trophy',
      };
    }
  }
}
