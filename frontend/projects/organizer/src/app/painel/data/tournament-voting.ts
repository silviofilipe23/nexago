/** Votação do destaque da categoria — tipos e parsers dos docs escritos pelo servidor
 *  (`functions/src/tournament-voting-data.ts`). Os campos variam por fase: tudo que falta vira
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

export interface VotingTallyRow {
  uid: string;
  name: string;
  teamLabel: string;
  placement: number;
  points: number;
  athleteVotes: number;
  publicVotes: number;
  pct: number;
}

export interface VotingTally {
  rows: VotingTallyRow[];
  totalPoints: number;
  athleteVoters: number;
  athleteTotal: number;
  publicVoters: number;
  newAccountVoters: number;
  winnerUids: string[];
  sharedPrize: boolean;
  closedBy: 'final' | 'deadline' | null;
  closedAtMs: number | null;
  updatedAtMs: number | null;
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

export function votingTallyFromRaw(raw: unknown): VotingTally | null {
  const d = asRecord(raw);
  if (d == null) return null;
  const closedBy = d['closedBy'];
  return {
    rows: list(d['rows']).map((r) => ({
      uid: text(r['uid']),
      name: text(r['name']),
      teamLabel: text(r['teamLabel']),
      placement: num(r['placement']),
      points: num(r['points']),
      athleteVotes: num(r['athleteVotes']),
      publicVotes: num(r['publicVotes']),
      pct: num(r['pct']),
    })),
    totalPoints: num(d['totalPoints']),
    athleteVoters: num(d['athleteVoters']),
    athleteTotal: num(d['athleteTotal']),
    publicVoters: num(d['publicVoters']),
    newAccountVoters: num(d['newAccountVoters']),
    winnerUids: Array.isArray(d['winnerUids']) ? d['winnerUids'].filter((u): u is string => typeof u === 'string') : [],
    sharedPrize: d['sharedPrize'] === true,
    closedBy: closedBy === 'final' || closedBy === 'deadline' ? closedBy : null,
    closedAtMs: millis(d['closedAt']),
    updatedAtMs: millis(d['updatedAt']),
  };
}

/** Link público da votação (rota do portal do atleta). */
export function votingLink(athleteBaseUrl: string, tid: string, categoryId: string): string {
  return `${athleteBaseUrl.replace(/\/+$/, '')}/votacao/${tid}/${categoryId}`;
}
