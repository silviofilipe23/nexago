/** Votação do destaque no portal — o que as telas mostram, em funções puras (nomes, linhas, textos). */
import { candidateRowState, viewerTeamMateUids, type VotingLeader, type VotingPhase, type VotingStandings } from './voting.logic';

/** Nome do torneio e das categorias, do doc público `tournaments/{tid}` (RC3). */
export interface VotingTournamentInfo {
  name: string;
  categoryNames: Record<string, string>;
  categoryOrder: string[];
}

const CATEGORY_FALLBACK = 'Categoria';

function str(v: unknown): string {
  return typeof v === 'string' ? v.trim() : '';
}

function asRecord(raw: unknown): Record<string, unknown> | null {
  return raw != null && typeof raw === 'object' && !Array.isArray(raw) ? (raw as Record<string, unknown>) : null;
}

export function votingTournamentInfoFromRaw(raw: unknown): VotingTournamentInfo | null {
  const d = asRecord(raw);
  if (d == null) return null;
  const categoryNames: Record<string, string> = {};
  const categoryOrder: string[] = [];
  for (const item of Array.isArray(d['categories']) ? d['categories'] : []) {
    const c = asRecord(item);
    if (c == null) continue;
    // Mesma ordem de id do app e do servidor: id → categoryId → categoryName → name.
    const id = str(c['id']) || str(c['categoryId']) || str(c['categoryName']) || str(c['name']);
    if (!id || id in categoryNames) continue;
    categoryNames[id] = str(c['categoryName']) || str(c['name']) || id;
    categoryOrder.push(id);
  }
  return { name: str(d['name']), categoryNames, categoryOrder };
}

/** Nunca o `categoryId` cru: sem nome no torneio, "Categoria". */
export function votingCategoryName(info: VotingTournamentInfo | null | undefined, categoryId: string): string {
  return info?.categoryNames[categoryId] || CATEGORY_FALLBACK;
}

export function votingReturnPath(tournamentId: string, categoryId?: string): string {
  const base = `/votacao/${encodeURIComponent(tournamentId)}`;
  return categoryId ? `${base}/${encodeURIComponent(categoryId)}` : base;
}

export function votingInitials(name: string): string {
  const parts = name.trim().split(/\s+/).filter(Boolean);
  if (parts.length === 0) return '?';
  const first = parts[0][0] ?? '';
  const last = parts.length > 1 ? (parts[parts.length - 1][0] ?? '') : '';
  return `${first}${last}`.toUpperCase();
}

function normalize(value: string): string {
  return value.normalize('NFD').replace(/\p{Diacritic}/gu, '').toLowerCase().trim();
}

const byName = (a: { name: string }, b: { name: string }) => a.name.localeCompare(b.name, 'pt-BR');

export interface VotingCandidateRow {
  uid: string;
  name: string;
  initials: string;
  photoUrl: string | null;
  teamLabel: string;
  /** `null` = sem número (fora dos líderes, ou placar escondido). */
  pct: number | null;
  state: 'enabled' | 'self' | 'teammate';
}

export interface VotingCandidateRowsInput {
  standings: VotingStandings;
  viewerUid: string | null;
  query: string;
  showPct: boolean;
}

/** Lista para escolher: votáveis primeiro (por % e nome), você e o parceiro no fim. */
export function votingCandidateRows(input: VotingCandidateRowsInput): VotingCandidateRow[] {
  const { standings, viewerUid, showPct } = input;
  const mates = viewerTeamMateUids(viewerUid, standings.candidates);
  const pctByUid = new Map(showPct ? standings.leaders.map((l) => [l.uid, l.pct]) : []);
  const query = normalize(input.query);
  const rows: VotingCandidateRow[] = standings.candidates
    .filter((c) => query === '' || normalize(c.name).includes(query))
    .map((c) => ({
      uid: c.uid,
      name: c.name,
      initials: votingInitials(c.name),
      photoUrl: c.photoUrl,
      teamLabel: c.teamLabel,
      pct: pctByUid.get(c.uid) ?? null,
      state: candidateRowState(viewerUid, mates, c.uid),
    }));
  const rank = (r: VotingCandidateRow) => (r.state === 'enabled' ? 0 : r.state === 'self' ? 1 : 2);
  return [...rows].sort((a, b) => rank(a) - rank(b) || (b.pct ?? -1) - (a.pct ?? -1) || byName(a, b));
}

/** Barra de "Parcial agora" / "Como ficou". */
export interface VotingBarRow {
  key: string;
  name: string;
  pct: number;
  aggregate: boolean;
  highlight: boolean;
}

const OTHERS_KEY = 'others';

/** Parcial em `open`: líderes + "Outros N". */
export function votingPartialRows(standings: VotingStandings): VotingBarRow[] {
  const rows: VotingBarRow[] = standings.leaders.map((l) => ({
    key: l.uid,
    name: l.name,
    pct: l.pct,
    aggregate: false,
    highlight: false,
  }));
  const others = standings.othersCount ?? 0;
  if (others > 0) {
    rows.push({ key: OTHERS_KEY, name: `Outros ${others}`, pct: standings.othersPct ?? 0, aggregate: true, highlight: false });
  }
  return rows;
}

/** "Como ficou" (`announced`): `uid` vazio é a linha agregada; vencedores em destaque. */
export function votingFinalRows(standings: VotingStandings): VotingBarRow[] {
  const winners = new Set(standings.winners.map((w) => w.uid));
  return standings.finalRows.map((r) => ({
    key: r.uid || OTHERS_KEY,
    name: r.name,
    pct: r.pct,
    aggregate: r.uid === '',
    highlight: r.uid !== '' && winners.has(r.uid),
  }));
}

export function votingWinnerNames(winners: readonly VotingLeader[]): string {
  const names = winners.map((w) => w.name);
  if (names.length <= 1) return names[0] ?? '';
  return `${names.slice(0, -1).join(', ')} e ${names[names.length - 1]}`;
}

export function votingCandidateName(standings: VotingStandings, uid: string): string | null {
  return standings.candidates.find((c) => c.uid === uid)?.name ?? null;
}

/** "Como foi decidido". Sem os números (fora de `announced`), vazio. */
export function votingDecidedText(standings: VotingStandings): string {
  const { athleteVoters, athleteTotal, publicVoters } = standings;
  if (athleteVoters == null || athleteTotal == null || publicVoters == null) return '';
  const verb = athleteVoters === 1 ? 'Votou' : 'Votaram';
  const people = publicVoters === 1 ? 'pessoa' : 'pessoas';
  return (
    `${verb} ${athleteVoters} dos ${athleteTotal} atletas da categoria (cada voto vale 3) e ` +
    `${publicVoters} ${people} do público (cada voto vale 1). A votação fechou quando a final terminou.`
  );
}

/** Linha da lista de categorias (`/votacao/:tid`). */
export interface VotingCategoryEntry {
  categoryId: string;
  name: string;
  subtitle: string;
  phase: VotingPhase;
  /** `waiting` ainda não tem página para abrir. */
  linked: boolean;
}

function prizeSubtitle(s: VotingStandings): string {
  return s.prizeText ? `${s.awardLabel} · ${s.prizeText}` : s.awardLabel;
}

/** Categorias com votação, na ordem do torneio; cancelada não entra. */
export function votingCategoryEntries(
  info: VotingTournamentInfo | null,
  byCat: Readonly<Record<string, VotingStandings>>,
): VotingCategoryEntry[] {
  const order = info?.categoryOrder ?? [];
  const position = (id: string) => {
    const i = order.indexOf(id);
    return i === -1 ? order.length : i;
  };
  return Object.entries(byCat)
    .filter(([, s]) => s.phase !== 'cancelled')
    .map(([categoryId, s]) => ({
      categoryId,
      name: votingCategoryName(info, categoryId),
      subtitle: s.phase === 'waiting' ? 'Abre quando a chave for publicada' : prizeSubtitle(s),
      phase: s.phase,
      linked: s.phase !== 'waiting',
    }))
    .sort((a, b) => position(a.categoryId) - position(b.categoryId) || byName(a, b));
}

export interface VotingShareData {
  title: string;
  text: string;
  url: string;
}

export interface VotingShareNavigator {
  share?: (data: VotingShareData) => Promise<void>;
  clipboard?: { writeText(text: string): Promise<void> };
}

export type VotingShareOutcome = 'shared' | 'cancelled' | 'copied' | 'failed';

/** Compartilhar do sistema; sem ele (ou se falhar), copia o link. Cancelar não copia. */
export async function shareVotingLink(nav: VotingShareNavigator, data: VotingShareData): Promise<VotingShareOutcome> {
  if (typeof nav.share === 'function') {
    try {
      await nav.share(data);
      return 'shared';
    } catch (e) {
      if ((e as { name?: unknown } | null)?.name === 'AbortError') return 'cancelled';
    }
  }
  try {
    if (!nav.clipboard) return 'failed';
    await nav.clipboard.writeText(data.url);
    return 'copied';
  } catch {
    return 'failed';
  }
}
