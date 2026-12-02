import { qualifyLinkOfMain, qualifyLinkOfQualifier, type QualifyLink } from '../data/qualify-link';
import { compareTeamLevelDesc, teamScoreLabel, type TeamLevelScore } from '../data/team-level-score';
import type { OrganizerTournament } from '../data/tournament.model';
import { feeNotice, type QualifySide } from '../inscricoes/qualify-side-move';

/**
 * Remanejamento principal ↔ qualify na tela Equipes, visto pelo portal: com quem uma dupla pode
 * trocar, o texto da troca (que AVISA quando contraria a pontuação de nível, sem bloquear —
 * decisão de 02/12/2026) e a prévia da "Distribuir por nível", que vem do servidor.
 */

/** O que o remanejamento precisa de uma inscrição (subconjunto de `TournamentInscription`). */
export interface RebalanceInscription {
  id: string;
  categoryId: string | null;
  teamName: string;
  viaQualify: boolean;
  paymentStatus: string;
  /** Já pago, em reais. */
  paidAmount: number;
  /** Na fila de espera (doc cru — dupla paga na fila também conta). */
  onWaitlist: boolean;
}

type TournamentLike = Pick<OrganizerTournament, 'qualifyLinks' | 'categories'>;

const PUBLISHED_BRACKET_STATUSES = new Set(['published', 'completed']);

/** Vínculo da categoria (principal ou qualify) enquanto nenhuma das duas chaves saiu. */
export function rebalanceLinkOf(tournament: TournamentLike | null, categoryId: string): QualifyLink | null {
  if (!tournament || !categoryId) return null;
  const link = qualifyLinkOfMain(tournament, categoryId) ?? qualifyLinkOfQualifier(tournament, categoryId);
  if (!link) return null;
  const published = tournament.categories.some(
    (c) =>
      (c.id === link.mainCategoryId || c.id === link.qualifyCategoryId) &&
      PUBLISHED_BRACKET_STATUSES.has(c.bracketStatus ?? ''),
  );
  return published ? null : link;
}

/** Entra no remanejamento: fora da lista de espera e não é vaga conquistada no qualify. */
export function movable(i: RebalanceInscription): boolean {
  return !i.viaQualify && !i.onWaitlist && i.paymentStatus !== 'waitlist';
}

/** Id canônico da categoria: inscrição legada grava o NOME no lugar do id (mesma tolerância de
 *  `resolveCategoryMatchKeys` no servidor). `null` quando não casa com nenhuma. */
export function canonicalCategoryId(tournament: TournamentLike | null, raw: string | null): string | null {
  const key = raw?.trim() ?? '';
  if (!tournament || !key) return null;
  return tournament.categories.find((c) => c.id === key)?.id ?? tournament.categories.find((c) => c.name === key)?.id ?? null;
}

function sideOf(link: QualifyLink, categoryId: string | null): QualifySide | null {
  if (categoryId === link.mainCategoryId) return 'main';
  if (categoryId === link.qualifyCategoryId) return 'qualify';
  return null;
}

export interface SwapCandidate {
  id: string;
  name: string;
  scoreLabel: string;
}

/** Duplas do outro lado com quem `from` pode trocar — mais fortes primeiro. */
export function swapCandidates(
  from: RebalanceInscription,
  all: readonly RebalanceInscription[],
  tournament: TournamentLike | null,
  scores: ReadonlyMap<string, TeamLevelScore>,
): SwapCandidate[] {
  const link = rebalanceLinkOf(tournament, from.categoryId ?? '');
  const fromSide = link ? sideOf(link, from.categoryId) : null;
  if (!link || !fromSide || !movable(from)) return [];
  const otherId = fromSide === 'main' ? link.qualifyCategoryId : link.mainCategoryId;
  const empty: TeamLevelScore = { points: null, rating: null, members: [] };
  return all
    .filter((i) => i.categoryId === otherId && movable(i))
    .sort((a, b) => compareTeamLevelDesc(scores.get(a.id) ?? empty, scores.get(b.id) ?? empty))
    .map((i) => ({ id: i.id, name: i.teamName, scoreLabel: teamScoreLabel(scores.get(i.id) ?? empty) }));
}

function feeOf(tournament: TournamentLike, categoryId: string): number {
  return tournament.categories.find((c) => c.id === categoryId)?.entryFee ?? 0;
}

/** Confirmação da troca: quem vai para onde, diferença de taxa e o AVISO de nível invertido. */
export function swapConfirm(params: {
  from: RebalanceInscription;
  to: RebalanceInscription;
  fromScore: TeamLevelScore;
  toScore: TeamLevelScore;
  tournament: TournamentLike;
}): { title: string; message: string; warning: string | null } {
  const { from, to, fromScore, toScore, tournament } = params;
  const link = rebalanceLinkOf(tournament, from.categoryId ?? '');
  const fromSide = link ? sideOf(link, from.categoryId) : null;
  const toMain = fromSide === 'main' ? { insc: to, score: toScore } : { insc: from, score: fromScore };
  const toQualify = fromSide === 'main' ? { insc: from, score: fromScore } : { insc: to, score: toScore };
  const mainName = tournament.categories.find((c) => c.id === link?.mainCategoryId)?.name ?? '';

  const fees = [
    { insc: toMain.insc, side: 'main' as const, fee: feeOf(tournament, link?.mainCategoryId ?? '') },
    { insc: toQualify.insc, side: 'qualify' as const, fee: feeOf(tournament, link?.qualifyCategoryId ?? '') },
  ]
    .map(({ insc, side, fee }) => {
      const notice = feeNotice(side, insc.paidAmount, fee);
      return notice ? ` ${insc.teamName}:${notice}` : '';
    })
    .join('');

  // > 0: a dupla que vai para a principal é MAIS FRACA que a que desce.
  const inverted = compareTeamLevelDesc(toMain.score, toQualify.score) > 0;
  const warning = inverted
    ? `${toMain.insc.teamName} (${teamScoreLabel(toMain.score)}) entra na principal e ` +
      `${toQualify.insc.teamName} (${teamScoreLabel(toQualify.score)}) vai para o qualify: ` +
      'a troca contraria a pontuação de nível.'
    : null;

  return {
    title: 'Trocar de lado',
    message:
      `${toQualify.insc.teamName} vai para o qualify e ${toMain.insc.teamName} entra direto na chave ` +
      `principal de ${mainName}.` + fees + ' Os atletas são avisados.',
    warning,
  };
}

/** Movimento da prévia devolvido por `organizerDistributeQualifyByLevel`. */
export interface DistributionMove {
  registrationId: string;
  toSide: QualifySide;
  points: number | null;
  rating: number | null;
}

export interface DistributionRow {
  id: string;
  name: string;
  scoreLabel: string;
  /** Diferença de taxa de quem já pagou; `''` sem diferença. */
  feeLine: string;
}

/** Prévia em duas listas: quem sobe para a principal e quem desce para o qualify. */
export function distributionRows(
  moves: readonly DistributionMove[],
  byId: ReadonlyMap<string, RebalanceInscription>,
  tournament: TournamentLike,
): { up: DistributionRow[]; down: DistributionRow[] } {
  const link = tournament.qualifyLinks.find((l) =>
    moves.some((m) => [l.mainCategoryId, l.qualifyCategoryId].includes(byId.get(m.registrationId)?.categoryId ?? '')),
  );
  const row = (m: DistributionMove): DistributionRow => {
    const insc = byId.get(m.registrationId);
    const targetId = m.toSide === 'main' ? link?.mainCategoryId : link?.qualifyCategoryId;
    return {
      id: m.registrationId,
      name: insc?.teamName ?? 'Dupla',
      scoreLabel: teamScoreLabel({ points: m.points, rating: m.rating, members: [] }),
      feeLine: insc ? feeNotice(m.toSide, insc.paidAmount, feeOf(tournament, targetId ?? '')).trim() : '',
    };
  };
  return {
    up: moves.filter((m) => m.toSide === 'main').map(row),
    down: moves.filter((m) => m.toSide === 'qualify').map(row),
  };
}
