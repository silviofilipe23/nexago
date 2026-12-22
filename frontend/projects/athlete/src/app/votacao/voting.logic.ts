/** Votação do destaque no portal do atleta — tipos, parsers e regras de tela (puras). Parsers espelham
 *  os do painel (`functions/src/tournament-voting-data.ts`). Os campos variam por fase: tudo que falta vira
 *  vazio/`null`, nunca erro. */

export type VotingPhase = 'waiting' | 'open' | 'final_stretch' | 'closed' | 'announced' | 'cancelled';

const PHASES: readonly VotingPhase[] = ['waiting', 'open', 'final_stretch', 'closed', 'announced', 'cancelled'];

export interface VotingCategoryConfig {
  enabled: boolean;
  prizeText: string;
  customAwardName: string | null;
}

export interface VotingConfig {
  enabled: boolean;
  awardName: string;
  categories: Record<string, VotingCategoryConfig>;
}

export interface VotingCandidate {
  uid: string;
  teamId: string;
  name: string;
  photoUrl: string | null;
  teamLabel: string;
}

export interface VotingLeader {
  uid: string;
  name: string;
  photoUrl: string | null;
  teamLabel: string;
  pct: number;
}

/** Linha de "Como ficou"; `uid` vazio = linha agregada "Outros N". */
export interface VotingFinalRow {
  uid: string;
  name: string;
  pct: number;
}

export interface VotingStandings {
  tournamentId: string;
  categoryId: string;
  phase: VotingPhase;
  awardLabel: string;
  prizeText: string;
  candidateCount: number;
  candidates: VotingCandidate[];
  /** Só em `open`. */
  voterCount: number | null;
  leaders: VotingLeader[];
  othersCount: number | null;
  othersPct: number | null;
  /** Só em `announced`. */
  winners: VotingLeader[];
  sharedPrize: boolean;
  finalRows: VotingFinalRow[];
  athleteVoters: number | null;
  athleteTotal: number | null;
  publicVoters: number | null;
  openedAtMs: number | null;
  closedAtMs: number | null;
  announcedAtMs: number | null;
}

function asRecord(raw: unknown): Record<string, unknown> | null {
  return raw != null && typeof raw === 'object' && !Array.isArray(raw) ? (raw as Record<string, unknown>) : null;
}

function text(v: unknown): string {
  return typeof v === 'string' ? v : '';
}

function numOrNull(v: unknown): number | null {
  return typeof v === 'number' && Number.isFinite(v) ? v : null;
}

/** Firestore Timestamp (`toMillis`), `{seconds, nanoseconds}` or a number → ms; else null. */
function millis(v: unknown): number | null {
  if (typeof v === 'number' && Number.isFinite(v)) return v;
  const r = asRecord(v);
  if (r == null) return null;
  if (typeof r['toMillis'] === 'function') {
    const ms = (r['toMillis'] as () => unknown).call(r);
    return typeof ms === 'number' && Number.isFinite(ms) ? ms : null;
  }
  if (typeof r['seconds'] === 'number') {
    const nanos = typeof r['nanoseconds'] === 'number' ? r['nanoseconds'] : 0;
    return r['seconds'] * 1000 + Math.floor(nanos / 1e6);
  }
  return null;
}

function num(v: unknown): number {
  return numOrNull(v) ?? 0;
}

function list(v: unknown): Record<string, unknown>[] {
  return Array.isArray(v) ? v.map(asRecord).filter((r): r is Record<string, unknown> => r != null) : [];
}

function photo(v: unknown): string | null {
  return typeof v === 'string' && v !== '' ? v : null;
}

function leaderFromRaw(r: Record<string, unknown>): VotingLeader {
  return {
    uid: text(r['uid']),
    name: text(r['name']),
    photoUrl: photo(r['photoUrl']),
    teamLabel: text(r['teamLabel']),
    pct: num(r['pct']),
  };
}

export function votingConfigFromRaw(raw: unknown): VotingConfig | null {
  const d = asRecord(raw);
  if (d == null) return null;
  const categories: Record<string, VotingCategoryConfig> = {};
  for (const [id, value] of Object.entries(asRecord(d['categories']) ?? {})) {
    const c = asRecord(value);
    if (c == null) continue;
    categories[id] = {
      enabled: c['enabled'] === true,
      prizeText: text(c['prizeText']),
      customAwardName: text(c['customAwardName']).trim() || null,
    };
  }
  return { enabled: d['enabled'] === true, awardName: text(d['awardName']), categories };
}

export function votingStandingsFromRaw(raw: unknown): VotingStandings | null {
  const d = asRecord(raw);
  if (d == null) return null;
  const phase = PHASES.find((p) => p === d['phase']) ?? 'waiting';
  return {
    tournamentId: text(d['tournamentId']),
    categoryId: text(d['categoryId']),
    phase,
    awardLabel: text(d['awardLabel']),
    prizeText: text(d['prizeText']),
    candidateCount: num(d['candidateCount']),
    candidates: list(d['candidates']).map((c) => ({
      uid: text(c['uid']),
      teamId: text(c['teamId']),
      name: text(c['name']),
      photoUrl: photo(c['photoUrl']),
      teamLabel: text(c['teamLabel']),
    })),
    voterCount: numOrNull(d['voterCount']),
    leaders: list(d['leaders']).map(leaderFromRaw),
    othersCount: numOrNull(d['othersCount']),
    othersPct: numOrNull(d['othersPct']),
    winners: list(d['winners']).map(leaderFromRaw),
    sharedPrize: d['sharedPrize'] === true,
    finalRows: list(d['finalRows']).map((r) => ({ uid: text(r['uid']), name: text(r['name']), pct: num(r['pct']) })),
    athleteVoters: numOrNull(d['athleteVoters']),
    athleteTotal: numOrNull(d['athleteTotal']),
    publicVoters: numOrNull(d['publicVoters']),
    openedAtMs: millis(d['openedAt']),
    closedAtMs: millis(d['closedAt']),
    announcedAtMs: millis(d['announcedAt']),
  };
}

/** Meu voto (`votingBallots/{cat}_{uid}`). `pendingPhone` = ainda não conta, falta confirmar o SMS. */
export interface VotingMyBallot {
  candidateUid: string;
  weight: 1 | 3;
  pendingPhone?: boolean;
}

export function votingBallotFromRaw(raw: unknown): VotingMyBallot | null {
  const d = asRecord(raw);
  const candidateUid = d ? text(d['candidateUid']) : '';
  if (d == null || candidateUid === '') return null;
  return { candidateUid, weight: d['weight'] === 3 ? 3 : 1, pendingPhone: d['pendingPhone'] === true };
}

export type VotingScreenState =
  | 'unavailable'
  | 'login'
  | 'choose'
  | 'voted'
  | 'final_stretch'
  | 'closed_waiting'
  | 'result';

export interface VotingScreenInput {
  signedIn: boolean;
  /** `false` = o torneio não existe (RC4). Omitido = existe. */
  tournamentFound?: boolean;
  standings: VotingStandings | null;
  myBallot: VotingMyBallot | null;
  candidateUids: readonly string[];
}

export interface VotingBallotView {
  /** Candidato pré-selecionado: meu voto, se ele ainda é candidato. */
  preselectedUid: string | null;
  /** Voto pendente de SMS: mostrar "Confirme seu celular para o voto contar". */
  pending: boolean;
  /** Voto contado em candidato válido. */
  voted: boolean;
}

export function votingBallotView(myBallot: VotingMyBallot | null, candidateUids: readonly string[]): VotingBallotView {
  if (myBallot == null || !candidateUids.includes(myBallot.candidateUid)) {
    return { preselectedUid: null, pending: false, voted: false };
  }
  const pending = myBallot.pendingPhone === true;
  return { preselectedUid: myBallot.candidateUid, pending, voted: !pending };
}

/**
 * Qual tela mostrar. Em `final_stretch` (RC5) quem está logado sempre vê `final_stretch` (placar
 * escondido; o voto atual vem de `votingBallotView` e ainda pode ser trocado).
 */
export function votingScreenState(input: VotingScreenInput): VotingScreenState {
  const { standings } = input;
  if (standings == null || input.tournamentFound === false) return 'unavailable';
  if (standings.phase === 'waiting' || standings.phase === 'cancelled') return 'unavailable';
  if (standings.phase === 'announced') return 'result';
  if (standings.phase === 'closed') return 'closed_waiting';
  if (!input.signedIn) return 'login';
  if (standings.phase === 'final_stretch') return 'final_stretch';
  if (votingBallotView(input.myBallot, input.candidateUids).voted) return 'voted';
  return 'choose';
}

/** Colegas de equipe do visitante: candidatos com o mesmo `teamId` do candidato dele (RC2). */
export function viewerTeamMateUids(viewerUid: string | null, candidates: readonly VotingCandidate[]): string[] {
  if (viewerUid == null) return [];
  const me = candidates.find((c) => c.uid === viewerUid);
  if (me == null || me.teamId === '') return [];
  return candidates.filter((c) => c.teamId === me.teamId && c.uid !== viewerUid).map((c) => c.uid);
}

export function candidateRowState(
  viewerUid: string | null,
  viewerTeamMateUids: readonly string[],
  candidateUid: string,
): 'enabled' | 'self' | 'teammate' {
  if (viewerUid != null && candidateUid === viewerUid) return 'self';
  return viewerTeamMateUids.includes(candidateUid) ? 'teammate' : 'enabled';
}

const REASON_MESSAGES: Record<string, string> = {
  voting_closed: 'A votação já fechou.',
  self_vote: 'Não dá para votar em si mesmo.',
  teammate_vote: 'Não dá para votar no parceiro.',
  phone_taken: 'Este celular já votou nesta categoria.',
  not_candidate: 'Esse atleta não está mais na categoria.',
  voting_disabled: 'Esta votação não está disponível.',
};

const RETRY_MESSAGE = 'Sem conexão com o servidor. Confira sua internet e tente de novo.';

function reasonOf(error: unknown, depth = 0): string | null {
  const e = asRecord(error);
  if (e == null || depth > 3) return null;
  for (const key of ['details', 'customData']) {
    const v = e[key];
    if (typeof v === 'string' && v in REASON_MESSAGES) return v;
    const r = asRecord(v);
    if (r == null) continue;
    if (typeof r['reason'] === 'string') return r['reason'];
    const nested = reasonOf(r, depth + 1);
    if (nested) return nested;
  }
  return null;
}

/** Erro da callable de voto para a tela: frase pronta, nunca o erro cru. */
export function votingErrorMessage(error: unknown, fallback: string): string {
  const reason = reasonOf(error);
  if (reason && reason in REASON_MESSAGES) return REASON_MESSAGES[reason];
  const code = text(asRecord(error)?.['code']).replace(/^functions\//, '');
  if (code === 'unavailable' || code === 'deadline-exceeded') return RETRY_MESSAGE;
  return fallback;
}
