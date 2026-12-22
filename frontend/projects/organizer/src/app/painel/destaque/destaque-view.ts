import { friendlyPrizeDrawError } from '../data/prize-draw-errors';
import { spTimeLabel } from '../data/schedule-format';
import type { VotingConfig, VotingPhase, VotingStandings, VotingTally, VotingTallyRow } from '../data/tournament-voting';

/** Regras de exibição do Destaque no painel (O2 acompanhar, O3 categoria). Puras: os
 *  componentes só desenham o que sai daqui. Números de voto vêm SEMPRE do `votingTallies`
 *  (gestão); o `voterCount` do standings só existe em `open` e nunca é lido aqui. */

export type SituationTone = 'open' | 'hidden' | 'done' | 'wait';

export interface Situation {
  text: string;
  tone: SituationTone;
}

const SITUATIONS: Record<VotingPhase, Situation> = {
  waiting: { text: 'AGUARDANDO A CHAVE', tone: 'wait' },
  open: { text: 'ABERTA', tone: 'open' },
  final_stretch: { text: 'PLACAR ESCONDIDO', tone: 'hidden' },
  closed: { text: 'ENCERRADA · FALTA ANUNCIAR', tone: 'done' },
  announced: { text: 'ANUNCIADA', tone: 'done' },
  cancelled: { text: 'CANCELADA', tone: 'wait' },
};

export function situationLabel(phase: VotingPhase): Situation {
  return SITUATIONS[phase];
}

/** Sem doc de config ou com a chave geral desligada: o O2 vira a entrada do O1. */
export function isVotingOff(config: VotingConfig | null | undefined): boolean {
  return !config?.enabled;
}

export interface OverviewKpis {
  votes: number;
  athleteVoters: number;
  athleteTotal: number;
  publicVoters: number;
  newAccountsSms: number;
}

/** KPIs do torneio. Conta as categorias com votação viva (standings presente e não cancelada);
 *  o total de atletas de quem ainda não tem apuração sai do `candidateCount`. */
export function overviewKpis(tallies: Record<string, VotingTally>, standings: Record<string, VotingStandings>): OverviewKpis {
  const kpis: OverviewKpis = { votes: 0, athleteVoters: 0, athleteTotal: 0, publicVoters: 0, newAccountsSms: 0 };
  return Object.entries(standings)
    .filter(([, s]) => s.phase !== 'cancelled')
    .reduce((acc, [id, s]) => {
      const t = tallies[id];
      return {
        votes: acc.votes + (t ? t.athleteVoters + t.publicVoters : 0),
        athleteVoters: acc.athleteVoters + (t?.athleteVoters ?? 0),
        athleteTotal: acc.athleteTotal + (t ? t.athleteTotal : s.candidateCount),
        publicVoters: acc.publicVoters + (t?.publicVoters ?? 0),
        newAccountsSms: acc.newAccountsSms + (t?.newAccountVoters ?? 0),
      };
    }, kpis);
}

export interface OverviewCategory {
  id: string;
  name: string;
}

export interface OverviewRow {
  categoryId: string;
  name: string;
  phase: VotingPhase;
  situation: Situation;
  athletes: string;
  public: string;
  leader: { name: string; pct: string } | null;
  note: string | null;
  linkLabel: 'Ver parcial' | 'Ver destaque' | null;
}

const DASH = '—';

export function pctLabel(pct: number): string {
  return `${Math.round(pct)}%`;
}

function linkLabelOf(phase: VotingPhase): OverviewRow['linkLabel'] {
  if (phase === 'open' || phase === 'final_stretch') return 'Ver parcial';
  if (phase === 'closed' || phase === 'announced') return 'Ver destaque';
  return null;
}

function overviewRow(c: OverviewCategory, phase: VotingPhase, tally: VotingTally | undefined): OverviewRow {
  const counted = phase !== 'waiting' && phase !== 'cancelled' && tally != null;
  const top = counted ? tally.rows[0] : undefined;
  const leader = top && top.points > 0 ? { name: top.name, pct: pctLabel(top.pct) } : null;
  const finished = phase === 'closed' || phase === 'announced';
  return {
    categoryId: c.id,
    name: c.name,
    phase,
    situation: situationLabel(phase),
    athletes: counted ? `${tally.athleteVoters} de ${tally.athleteTotal}` : DASH,
    public: counted ? String(tally.publicVoters) : DASH,
    leader,
    note: phase === 'waiting' ? 'Abre quando a chave for publicada' : finished && !leader ? 'Ninguém votou' : null,
    linkLabel: linkLabelOf(phase),
  };
}

/** Linhas da tabela do O2, na ordem das categorias do torneio. Entra quem tem standings ou está
 *  ligada na config (ligada sem standings ainda = aguardando a chave). */
export function overviewRows(
  categories: readonly OverviewCategory[],
  standings: Record<string, VotingStandings>,
  tallies: Record<string, VotingTally>,
  config: VotingConfig | null,
): OverviewRow[] {
  return categories
    .filter((c) => standings[c.id] != null || config?.categories[c.id]?.enabled === true)
    .map((c) => overviewRow(c, standings[c.id]?.phase ?? 'waiting', tallies[c.id]));
}

/** Colocação na categoria (1–4; 5 = fora do pódio). */
export function placementLabel(placement: number, female: boolean): string {
  if (placement === 1) return female ? 'Campeã' : 'Campeão';
  if (placement === 2) return female ? 'Vice-campeã' : 'Vice-campeão';
  if (placement === 3 || placement === 4) return `${placement}º lugar`;
  return DASH;
}

export interface CategoryTableRow {
  rank: string;
  name: string;
  placement: string;
  points: number;
  pct: string;
  aggregate: boolean;
}

const TABLE_TOP = 4;

/** Tabela do O3: os quatro primeiros e uma linha "Outros N" com o resto somado. */
export function categoryTableRows(tally: VotingTally, female: boolean): CategoryTableRow[] {
  const top = tally.rows.slice(0, TABLE_TOP).map((r, i) => ({
    rank: String(i + 1),
    name: r.name,
    placement: placementLabel(r.placement, female),
    points: r.points,
    pct: pctLabel(r.pct),
    aggregate: false,
  }));
  const rest = tally.rows.slice(TABLE_TOP);
  if (rest.length === 0) return top;
  const aggregate = {
    rank: DASH,
    name: `${female ? 'Outras' : 'Outros'} ${rest.length}`,
    placement: '',
    points: rest.reduce((sum, r) => sum + r.points, 0),
    pct: pctLabel(rest.reduce((sum, r) => sum + r.pct, 0)),
    aggregate: true,
  };
  return [...top, aggregate];
}

export interface DestaqueWinner {
  uid: string;
  name: string;
  teamLabel: string;
  photoUrl: string | null;
}

/** Vencedor(es): o `winnerUids` da apuração (já existe em `closed`); sem apuração, os
 *  `winners` do standings anunciado. Foto vem dos candidatos. */
export function winnersOf(tally: VotingTally | null, standing: VotingStandings | null): DestaqueWinner[] {
  const photos = new Map((standing?.candidates ?? []).map((c) => [c.uid, c.photoUrl]));
  if (tally && tally.winnerUids.length > 0) {
    const rows = new Map(tally.rows.map((r) => [r.uid, r]));
    return tally.winnerUids.map((uid) => ({
      uid,
      name: rows.get(uid)?.name ?? '',
      teamLabel: rows.get(uid)?.teamLabel ?? '',
      photoUrl: photos.get(uid) ?? null,
    }));
  }
  return (standing?.winners ?? []).map((w) => ({ uid: w.uid, name: w.name, teamLabel: w.teamLabel, photoUrl: w.photoUrl ?? photos.get(w.uid) ?? null }));
}

/** Quem está na frente agora: todos os empatados com mais pontos; sem voto, ninguém. */
export function liveLeaders(tally: VotingTally | null): VotingTallyRow[] {
  const top = tally?.rows.reduce((max, r) => Math.max(max, r.points), 0) ?? 0;
  return top > 0 ? tally!.rows.filter((r) => r.points === top) : [];
}

/** "Apuração parcial · atualizada às 15:42" (a recontagem roda a cada minuto). */
export function partialTallyLabel(updatedAtMs: number | null): string {
  return updatedAtMs == null ? 'Apuração parcial' : `Apuração parcial · atualizada às ${spTimeLabel(new Date(updatedAtMs))}`;
}

export function announcedAtLabel(ms: number): string {
  return `Anunciado às ${spTimeLabel(new Date(ms))}`;
}

/** "Fechou às 18:42, …" — pela final ou pelo prazo (meia-noite do último dia). */
export function closedNote(tally: VotingTally | null): string | null {
  if (!tally?.closedAtMs || !tally.closedBy) return null;
  const time = spTimeLabel(new Date(tally.closedAtMs));
  return tally.closedBy === 'final'
    ? `Fechou às ${time}, quando o placar da final foi lançado`
    : `Fechou às ${time}, sem o placar da final`;
}

const ANNOUNCE_FALLBACK = 'Não foi possível marcar como anunciado. Tente de novo em instantes.';

const ANNOUNCE_BY_REASON: Record<string, string> = {
  not_closed: 'A votação desta categoria ainda não fechou.',
  flag_off: 'A votação do destaque ainda não está disponível.',
  voting_disabled: 'A votação do destaque está desligada neste torneio.',
};

/** Erro do `announceTournamentVoting` em texto amigável; nunca o erro cru. */
export function friendlyAnnounceError(error: unknown): string {
  const details = (error as { details?: { reason?: unknown } } | null)?.details;
  const reason = typeof details?.reason === 'string' ? details.reason : '';
  return ANNOUNCE_BY_REASON[reason] ?? friendlyPrizeDrawError(error, ANNOUNCE_FALLBACK);
}

/** Nome de arquivo sem acento nem espaço ("Intermediário Feminino" → "intermediario-feminino"). */
export function fileSlug(name: string): string {
  const slug = name
    .normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '')
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, '-')
    .replace(/^-|-$/g, '');
  return slug || 'categoria';
}

const CATEGORY_TITLES: Record<VotingPhase, string> = {
  waiting: 'Aguardando a chave',
  open: 'Votação em andamento',
  final_stretch: 'Votação em andamento',
  closed: 'Votação encerrada',
  announced: 'Votação encerrada',
  cancelled: 'Votação cancelada',
};

/** Título do O3 por fase. */
export function categoryTitle(phase: VotingPhase): string {
  return CATEGORY_TITLES[phase];
}

/** Selo do cabeçalho do O3: aberta (verde); reta final esconde o placar do público (laranja);
 *  encerrada ainda não é pública (laranja); anunciada mostra a hora (verde, já é pública). */
export function categoryHeaderTag(standing: Pick<VotingStandings, 'phase' | 'announcedAtMs'>): Situation {
  if (standing.phase === 'open') return { text: 'Aberta', tone: 'open' };
  if (standing.phase === 'final_stretch') return { text: 'Placar escondido para o público', tone: 'hidden' };
  if (standing.phase === 'closed') return { text: 'Resultado ainda não é público', tone: 'hidden' };
  if (standing.phase === 'announced' && standing.announcedAtMs != null) return { text: announcedAtLabel(standing.announcedAtMs), tone: 'open' };
  return situationLabel(standing.phase);
}

const YEAR = new Intl.DateTimeFormat('en-CA', { year: 'numeric', timeZone: 'America/Sao_Paulo' });

/** Linha do topo do card: "Copa Areia Dourada · 2027" (sem o ano se o torneio não tem data). */
export function cardEventLabel(tournamentName: string, startAt: Date | null): string {
  return startAt ? `${tournamentName} · ${YEAR.format(startAt)}` : tournamentName;
}
