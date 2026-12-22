import { kobStageName, type KobRow } from '@nexago/king-of-beach';
import { kobErrorDetails, kobGroupLabel, kobWhereText } from '../data/kob';
import { kobWords, type KobWordGender } from '../data/kob-words';
import type { TournamentMatch } from '../data/matches-repository';
import { friendlyPrizeDrawError } from '../data/prize-draw-errors';
import { formatCourtLabel, spDayLabel } from '../data/schedule-format';
import { kobDecisive, kobLevelRanking, kobMatchStarted, kobStageOf, type KobCategoryView, type KobPlacement, type KobStageView, type KobTableRowView } from './kob-fases';
import { balancePerGame, bestPlaceText, cutShape, joinNames, kobGroupName, nameIn, numberWord, percentText, pick, plural, recordText, tiedGroups, whenText, type CutShape, type KobNames } from './kob-fases-format';
import { kobShortSideLabel } from './kob-match-view';

/** Os textos das tabelas e dos jogos do Rei/Rainha da Praia, no gênero da categoria. Puro. */

export interface KobNote {
  text: string;
  tone: 'win' | 'warn' | 'muted';
}

const isDecisive = (view: KobCategoryView, phase: KobStageView): boolean => phase === kobDecisive(view);

function decisiveNote(view: KobCategoryView, phase: KobStageView, row: KobTableRowView): KobNote | null {
  if (row.qualifying) {
    const text = !phase.complete ? 'Iria à final' : `Finalista, escolhe ${phase.qualified[0] === row.teamId ? 'primeiro' : 'depois'}`;
    return { text, tone: 'win' };
  }
  return view.third === row.teamId ? { text: '3º lugar no pódio', tone: 'muted' } : null;
}

/** "1ª do Grupo A": de onde a atleta veio, enquanto a fase nova não tem jogo encerrado. */
function originNote(view: KobCategoryView, phase: KobStageView, row: KobTableRowView, gender: KobWordGender): KobNote | null {
  const previous = kobStageOf(view, phase.stage - 1);
  const origin = previous && rowsOf(previous).find((entry) => entry.row.teamId === row.teamId);
  if (!origin) return null;
  const where = previous.stage === 1 ? `do ${kobGroupName(origin.groupId, previous.tables.length)}` : kobWhereText(previous.stage, origin.groupId);
  return { text: `${kobWords(gender).ordinal(origin.row.place)} ${where}`, tone: 'muted' };
}

/** O que a linha da tabela diz embaixo do nome. */
export function kobRowNote(view: KobCategoryView, stage: number, row: KobTableRowView, gender: KobWordGender): KobNote | null {
  const phase = kobStageOf(view, stage);
  if (!phase) return null;
  if (row.tied) return { text: pick(gender, 'Empatada em tudo', 'Empatado em tudo'), tone: 'warn' };
  if (stage > 1 && !rowsOf(phase).some((entry) => entry.row.played > 0)) return originNote(view, phase, row, gender);

  const { direct, extra } = cutShape(phase);
  if (isDecisive(view, phase) && (row.qualifying || phase.complete || extra === 0)) return decisiveNote(view, phase, row);
  const hasPassed = phase.complete && !phase.drift;
  if (row.qualifying) {
    const as = row.place > direct ? bestPlaceText(row.place, extra, gender) : kobWords(gender).ordinal(row.place);
    return { text: `${hasPassed ? 'Passou' : 'Passaria'} como ${as}`, tone: 'win' };
  }
  const isGroupLive = row.played > 0 && !phase.complete;
  if (extra === 0 || row.place !== direct + 1 || !isGroupLive) return null;
  const ordinal = kobWords(gender).ordinal(row.place);
  const text = extra === 1 ? `Disputa a vaga ${pick(gender, 'da', 'do')} melhor ${ordinal}` : `Disputa uma vaga ${pick(gender, 'das', 'dos')} melhores ${ordinal}s`;
  return { text, tone: 'muted' };
}

function directText(groupCount: number, direct: number, gender: KobWordGender): string {
  const ordinal = kobWords(gender).ordinal;
  const as = pick(gender, 'As', 'Os');
  const where = groupCount === 1 ? 'do grupo' : 'de cada grupo';
  if (direct === 1) return `${as} ${ordinal(1)}s ${where} passam direto.`;
  return `${as} ${numberWord(direct, gender).toLowerCase()} ${pick(gender, 'primeiras', 'primeiros')} ${where} passam${groupCount === 1 ? '' : ' direto'}.`;
}

function extraText(place: number, { direct, extra }: CutShape, gender: KobWordGender): string {
  const ordinal = kobWords(gender).ordinal(place);
  if (direct === 0) return `As ${numberWord(extra, 'female').toLowerCase()} vagas são ${pick(gender, 'das', 'dos')} melhores ${ordinal}s.`;
  if (extra === 1) return `A última vaga é ${pick(gender, 'da', 'do')} melhor ${ordinal}.`;
  return `As outras ${numberWord(extra, 'female').toLowerCase()} vagas são ${pick(gender, 'das', 'dos')} melhores ${ordinal}s.`;
}

/** Quem vai à final, na fase que decide isso. */
function finalistsText(phase: KobStageView, gender: KobWordGender): string {
  const { direct, extra } = cutShape(phase);
  const ordinal = kobWords(gender).ordinal(1);
  if (phase.groupCount === 1) return `${pick(gender, 'As duas primeiras', 'Os dois primeiros')}${phase.stage === 1 ? ' do grupo' : ''}`;
  if (extra === 0 && direct === 1) return `${pick(gender, 'As', 'Os')} ${ordinal}s de cada grupo`;
  return `${pick(gender, 'As duas melhores', 'Os dois melhores')} ${ordinal}s`;
}

/** O texto debaixo do nome da fase: quem passa e o que a marcação da tabela quer dizer. */
export function kobStageLead(view: KobCategoryView, stage: number, gender: KobWordGender): string {
  const phase = kobStageOf(view, stage)!;
  const isLast = isDecisive(view, phase);
  if (phase.complete) {
    if (stage === 1) return 'Tabelas finais por grupo.';
    const title = phase.groupCount > 1 ? 'Tabelas finais por grupo.' : 'Tabela final.';
    return isLast ? `${title} ${finalistsText(phase, gender)} estão na final.` : title;
  }
  const reset = stage === 1 ? null : `Tabela zerada: nada ${stage === 2 ? 'da classificatória' : 'das fases anteriores'} conta aqui.`;
  if (isLast) {
    const direct = finalistsText(phase, gender);
    if (stage > 1) return `${reset} ${direct} vão à final.`;
    return `${direct} vão direto à final. A marcação mostra quem iria se a fase terminasse agora.`;
  }
  const shape = cutShape(phase);
  return [
    reset,
    shape.direct > 0 ? directText(phase.groupCount, shape.direct, gender) : null,
    shape.extra > 0 ? extraText(shape.direct + 1, shape, gender) : null,
    'A marcação mostra quem passaria se a fase terminasse agora.',
  ].filter(Boolean).join(' ');
}

export interface KobBestPlaceRow {
  id: string;
  name: string;
  isIn: boolean;
  note: string;
  percent: string;
  detail: string;
}

export interface KobBestPlaceCard {
  title: string;
  description: string;
  rows: KobBestPlaceRow[];
}

/** A disputa da vaga que sobra; `null` quando os grupos fecham o corte sozinhos ou a fase acabou. */
export function kobBestPlaceCard(phase: KobStageView, gender: KobWordGender): KobBestPlaceCard | null {
  const { direct, extra } = cutShape(phase);
  if (extra === 0 || phase.complete || phase.tables.length === 0) return null;
  const place = direct + 1;
  const ordinal = kobWords(gender).ordinal(place);
  const { tables } = phase;
  const rows = tables.flatMap((t) => t.rows.filter((r) => r.place === place && r.played > 0).map((row) => ({ row, groupId: t.groupId })));
  const ranking = kobLevelRanking(tables, place).filter((id) => rows.some(({ row }) => row.teamId === id));
  const isUneven = new Set(tables.map((t) => t.rows.length)).size > 1;
  return {
    title: extra === 1 ? `A vaga ${pick(gender, 'da', 'do')} melhor ${ordinal}` : `As vagas ${pick(gender, 'das', 'dos')} melhores ${ordinal}s`,
    description: `${isUneven ? 'Os grupos têm tamanhos diferentes, então a' : 'A'} comparação é por jogo: aproveitamento, depois saldo, depois pontos marcados.`,
    rows: ranking.map((id, index) => {
      const { row, groupId } = rows.find((entry) => entry.row.teamId === id)!;
      const isIn = index < extra;
      return { id, name: row.name, isIn, note: isIn ? 'Ficaria com a vaga' : `${ordinal} do Grupo ${groupId}`, percent: percentText(row), detail: recordText(row) };
    }),
  };
}

export interface KobQualifiedRow {
  id: string;
  position: number;
  name: string;
  reason: string;
  needsOrder: boolean;
  percent: string;
  detail: string;
}

export function rowsOf({ tables }: Pick<KobStageView, 'tables'>): { row: KobTableRowView; groupId: string }[] {
  return tables.flatMap((t) => t.rows.map((row) => ({ row, groupId: t.groupId })));
}

function campaignText(row: KobRow): string {
  if (row.played > 0 && row.wins === row.played) return row.played === 1 ? 'venceu o jogo' : `venceu os ${row.played} jogos`;
  return `${row.wins} ${plural(row.wins, 'vitória', 'vitórias')} em ${row.played} ${plural(row.played, 'jogo', 'jogos')}`;
}

function bestPlaceReason(phase: KobStageView, row: KobTableRowView, extra: number, gender: KobWordGender): string {
  const rivals = rowsOf(phase).filter((entry) => entry.row.place === row.place && !phase.qualified.includes(entry.row.teamId));
  const isClose = rivals.some((rival) => percentText(rival.row) === percentText(row));
  const own = isClose ? `${percentText(row)} e saldo ${balancePerGame(row)} por jogo` : percentText(row);
  const others = rivals.map((r) => `${percentText(r.row)}${isClose ? ` e ${balancePerGame(r.row)}` : ''} de ${r.row.name} (${r.groupId})`);
  const label = extra === 1 ? `Melhor ${kobWords(gender).ordinal(row.place)}` : `Entre ${pick(gender, 'as', 'os')} melhores ${kobWords(gender).ordinal(row.place)}s`;
  return others.length > 0 ? `${label}: ${own}, contra ${joinNames(others)}` : `${label}: ${own}`;
}

/** "Quem passa e por quê", na ordem em que entram na fase seguinte. */
export function kobQualifiedList(phase: KobStageView, gender: KobWordGender, names: KobNames): KobQualifiedRow[] {
  const { direct, extra } = cutShape(phase);
  const rows = rowsOf(phase);
  return phase.qualified.flatMap((id, index) => {
    const entry = rows.find(({ row }) => row.teamId === id);
    if (!entry) return [];
    const { row, groupId } = entry;
    const tie = phase.openTies.find((ids) => ids.includes(id)) ?? null;
    const where = `${kobWords(gender).ordinal(row.place)} do ${kobGroupName(groupId, phase.tables.length)}`;
    const reason = tie
      ? `${where}, ${pick(gender, 'empatada', 'empatado')} em tudo com ${joinNames(tie.filter((other) => other !== id).map((other) => nameIn(names, other)))}`
      : row.place > direct ? bestPlaceReason(phase, row, extra, gender) : `${where}, ${campaignText(row)}`;
    return [{ id, position: index + 1, name: row.name, reason, needsOrder: tie !== null, percent: percentText(row), detail: recordText(row) }];
  });
}

export function kobQualifiedLead(phase: KobStageView, gender: KobWordGender): string {
  const { direct, extra } = cutShape(phase);
  if (direct === 0) return `São ${pick(gender, 'as', 'os')} ${extra} melhores ${kobWords(gender).ordinal(1)}s, da melhor média para a pior.`;
  const ordinal = kobWords(gender).ordinal;
  const as = pick(gender, 'as', 'os');
  const levels = Array.from({ length: direct }, (_, i) => `${as} ${ordinal(i + 1)}s`);
  const base = levels.length > 0 ? `Primeiro ${levels.join(', depois ')} de cada grupo, sempre da melhor média para a pior.` : '';
  const last = extra === 1 ? ` Por último, ${pick(gender, 'a', 'o')} melhor ${ordinal(direct + 1)}.` : extra > 1 ? ` Por último, ${as} melhores ${ordinal(direct + 1)}s.` : '';
  return `${base}${last}`.trim();
}

// Mudança depois de gerada

export interface KobDriftRow {
  id: string;
  name: string;
  where: string;
  percent: string;
  balance: string;
}

export function kobDriftSide(ids: readonly string[], phase: KobStageView, gender: KobWordGender, names: KobNames): KobDriftRow[] {
  return ids.flatMap((id) => {
    const entry = rowsOf(phase).find(({ row }) => row.teamId === id);
    if (!entry) return [];
    const placement = { stage: phase.stage, groupId: entry.groupId, place: entry.row.place };
    return [{ id, name: nameIn(names, id), where: kobPlacementText(placement, gender, phase.tables.length > 1), percent: percentText(entry.row), balance: `saldo ${balancePerGame(entry.row)} por jogo` }];
  });
}

/** O rodapé do aviso de que a fase `source` mudou depois de a seguinte ser gerada. */
export function kobStageDriftText(source: KobStageView, next: KobStageView): string {
  const name = kobStageName(next.stage);
  if (next.started) return `A ${name} já começou, então não dá mais para regerar. Os confrontos ficam como estão.`;
  const groups = tiedGroups(source);
  const tie = source.openTies.length === 0
    ? ''
    : groups?.length === 1
      ? ` O ${kobGroupName(groups[0]!, source.tables.length)} está empatado, então vamos pedir a ordem dele de novo.`
      : ' Há empate na linha de corte, então vamos pedir a ordem de novo.';
  return `Dá para regerar até o primeiro jogo da ${name} começar.${tie} Os horários da agenda ficam.`;
}

// Colocações, jogos e fases encerradas

/** "3ª da segunda fase", "2ª do Grupo A" ou, com `hasGroups` falso, "2ª do Grupo único". */
export function kobPlacementText(placement: KobPlacement | undefined, gender: KobWordGender, hasGroups: boolean): string {
  if (!placement) return 'Fora dos grupos';
  const { stage, groupId, place } = placement;
  const where = stage === 1 ? `do ${kobGroupName(groupId, hasGroups ? 2 : 1)}` : kobWhereText(stage, groupId);
  return `${kobWords(gender).ordinal(place)} ${where}`;
}

export interface KobGameRow {
  id: string;
  round: string;
  sideA: string;
  sideB: string;
  winner: 'A' | 'B' | null;
  detail: string;
  /** "21–18", "W.O." ou vazio antes de começar. */
  score: string;
  isLive: boolean;
  /** "10:30 · Quadra 1", só enquanto não começou. */
  when: string;
  canScore: boolean;
}

function gameScore(match: TournamentMatch): string {
  if (match.status === 'completed' && match.sets.length === 0) return match.winnerSide ? 'W.O.' : '';
  if (match.status !== 'completed' && match.status !== 'in_progress') return '';
  return match.sets.map((set) => `${set.a}–${set.b}`).join(' · ');
}

export function kobGameRow(match: TournamentMatch, short: KobNames, gender: KobWordGender, withDay = false): KobGameRow {
  const kob = match.kob!;
  const started = kobMatchStarted(match);
  const [sideA, sideB] = [kobShortSideLabel(match, 'A', gender, short), kobShortSideLabel(match, 'B', gender, short)];
  const winner = !started ? null : match.winnerSide === 1 ? 'A' : match.winnerSide === 2 ? 'B' : null;
  const resting = joinNames(kob.sitsOut.flatMap((id) => short.get(id) ?? []));
  const court = formatCourtLabel(match.court);
  const pending = [started && match.status === 'in_progress' ? court : '', resting ? `folga: ${resting}` : ''].filter(Boolean).join(' · ');
  return {
    id: match.id,
    // Vaga de fase com vários grupos: a lista junta todos, então o grupo vai na linha.
    round: kob.isFinal ? 'Final' : [kob.isPlaceholder ? kobGroupLabel(kob.groupId) : null, `Rodada ${match.roundNumber}`].filter(Boolean).join(' · '),
    sideA,
    sideB,
    winner,
    detail: winner ? `Venceu ${winner === 'A' ? sideA : sideB}` : pending,
    score: started ? gameScore(match) : '',
    isLive: started && match.status === 'in_progress',
    when: !started && match.status !== 'canceled' ? [whenText(match, withDay), court].filter(Boolean).join(' · ') || 'Sem horário' : '',
    canScore: !kob.isPlaceholder,
  };
}

/** Os jogos cruzam a virada de dia? Aí a hora sozinha confunde. */
export function kobSpansDays(matches: readonly TournamentMatch[]): boolean {
  return new Set(matches.flatMap((m) => (m.scheduledAt ? [spDayLabel(m.scheduledAt)] : []))).size > 1;
}

/** A fase encerrada em uma linha. */
export function kobCollapsedLine(phase: KobStageView, short: KobNames): string {
  const ids = phase.tables.map((t) => t.groupId);
  if (phase.stage > 1 && ids.length === 1) return (phase.roster ?? []).map((id) => nameIn(short, id)).join(', ');
  const { total } = phase.count;
  const groups = ids.length > 1 ? `Grupos ${joinNames(ids)}` : kobGroupName(ids[0] ?? '', 1);
  return `${groups} · ${total} ${plural(total, 'jogo', 'jogos')}`;
}

/** Recusa das callables das fases em português de gente; o erro cru nunca aparece. */
export function kobBuildErrorMessage(error: unknown, gender: KobWordGender): string {
  const { reason, ties } = kobErrorDetails(error);
  switch (reason) {
    case 'kob_stage_incomplete':
      return 'Ainda há jogos em aberto nesta fase.';
    case 'kob_next_stage_started':
      return 'A fase seguinte já começou; não dá mais para regerar.';
    case 'kob_invalid_partner':
      return pick(
        gender,
        'Escolha uma atleta da categoria que não seja finalista nem a parceira da outra.',
        'Escolha um atleta da categoria que não seja finalista nem o parceiro do outro.',
      );
    case 'kob_cut_tie':
      if (ties.length === 0) return 'A classificação mudou enquanto você confirmava. Confira quem passa agora e tente de novo.';
      return friendlyPrizeDrawError(error, 'A classificação mudou desde a confirmação. Confira a ordem e tente de novo.');
    default:
      return friendlyPrizeDrawError(error);
  }
}
