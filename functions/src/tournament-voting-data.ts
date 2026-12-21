import type {Firestore, Timestamp} from "firebase-admin/firestore";
import {FieldValue} from "firebase-admin/firestore";
import {artifactsMatchesPath, artifactsTeamsPath} from "./firebase-paths";
import {extractTeamMemberUids} from "./tournament-team-category";
import {isFinalMatchType} from "./tournament-completion";
import {isMatchCompleted} from "./match-status";
import {
  ATHLETE_VOTE_WEIGHT,
  type BallotLike,
  type Candidate,
  placementFromMatches,
  publicLeaders,
  type TallyRow,
  tallyBallots,
  type VotingPhase,
  pickWinners,
} from "./tournament-voting-logic";

const ROOT = "tournamentVoting";
const PROFILE_CHUNK = 30;

export function votingPaths(tournamentId: string) {
  const base = `${ROOT}/${tournamentId}`;
  return {
    config: base,
    standings: (cat: string) => `${base}/votingStandings/${cat}`,
    tallies: (cat: string) => `${base}/votingTallies/${cat}`,
    ballot: (cat: string, uid: string) => `${base}/votingBallots/${cat}_${uid}`,
    phoneLock: (cat: string, key: string) => `${base}/votingPhoneLocks/${cat}_${key}`,
    award: (cat: string, uid: string) => `votingAwards/${tournamentId}_${cat}_${uid}`,
  };
}

function str(v: unknown): string {
  return typeof v === "string" ? v.trim() : "";
}

function teamsOf(db: Firestore, projectId: string, tournamentId: string, categoryId: string) {
  return db.collection(artifactsTeamsPath(projectId))
    .where("tournamentId", "==", tournamentId)
    .where("categoryId", "==", categoryId);
}

async function loadProfiles(db: Firestore, uids: string[]): Promise<Map<string, Record<string, unknown>>> {
  const result = new Map<string, Record<string, unknown>>();
  for (let i = 0; i < uids.length; i += PROFILE_CHUNK) {
    const refs = uids.slice(i, i + PROFILE_CHUNK).map((uid) => db.doc(`public_profiles/${uid}`));
    const snaps = await db.getAll(...refs);
    for (const snap of snaps) {
      if (snap.exists) result.set(snap.id, snap.data() as Record<string, unknown>);
    }
  }
  return result;
}

function teamLabelFor(mates: string[]): string {
  if (mates.length === 0) return "";
  if (mates.length === 1) return `dupla com ${mates[0]}`;
  return `equipe com ${mates.slice(0, -1).join(", ")} e ${mates[mates.length - 1]}`;
}

export async function loadCategoryCandidates(
  db: Firestore,
  projectId: string,
  tournamentId: string,
  categoryId: string,
): Promise<Candidate[]> {
  const teams = await teamsOf(db, projectId, tournamentId, categoryId)
    .where("registrationPaid", "==", true).get();
  const rosters = teams.docs.map((doc) => ({
    teamId: doc.id,
    uids: extractTeamMemberUids(doc.data() as Record<string, unknown>),
  }));
  const allUids = [...new Set(rosters.flatMap((r) => r.uids))];
  const profiles = await loadProfiles(db, allUids);
  const nameOf = (uid: string) => {
    const p = profiles.get(uid);
    return str(p?.nickname) || str(p?.fullName) || "Atleta";
  };
  const seen = new Set<string>();
  const out: Candidate[] = [];
  for (const {teamId, uids} of rosters) {
    for (const uid of uids) {
      if (seen.has(uid)) continue;
      seen.add(uid);
      const p = profiles.get(uid);
      out.push({
        uid,
        teamId,
        name: nameOf(uid),
        photoUrl: str(p?.photoURL) || str(p?.avatarUrl) || null,
        teamLabel: teamLabelFor(uids.filter((u) => u !== uid).map(nameOf)),
      });
    }
  }
  return out;
}

type MatchData = {matchType: string; status: unknown; teamAId: string; teamBId: string; winnerId: string};

async function loadCategoryMatches(
  db: Firestore,
  projectId: string,
  tournamentId: string,
  categoryId: string,
): Promise<MatchData[]> {
  const snap = await db.collection(artifactsMatchesPath(projectId))
    .where("tournamentId", "==", tournamentId)
    .where("categoryId", "==", categoryId).get();
  return snap.docs.map((d) => {
    const m = d.data();
    return {
      matchType: str(m.matchType),
      status: m.status,
      teamAId: str(m.teamAId),
      teamBId: str(m.teamBId),
      winnerId: str(m.winnerId),
    };
  });
}

/** Candidate uid → placement (1–4). `placementFromMatches` keys by teamId; translated here. */
export async function loadCategoryPlacement(
  db: Firestore,
  projectId: string,
  tournamentId: string,
  categoryId: string,
): Promise<Map<string, number>> {
  const [matches, candidates] = await Promise.all([
    loadCategoryMatches(db, projectId, tournamentId, categoryId),
    loadCategoryCandidates(db, projectId, tournamentId, categoryId),
  ]);
  return placementByCandidateUid(placementFromMatches(matches), candidates);
}

function placementByCandidateUid(
  byTeam: ReadonlyMap<string, number>,
  candidates: readonly Candidate[],
): Map<string, number> {
  const result = new Map<string, number>();
  for (const c of candidates) {
    const placement = byTeam.get(c.teamId);
    if (placement !== undefined) result.set(c.uid, placement);
  }
  return result;
}

export async function finalMatchState(
  db: Firestore,
  projectId: string,
  tournamentId: string,
  categoryId: string,
): Promise<{hasBothTeams: boolean; completed: boolean}> {
  const matches = await loadCategoryMatches(db, projectId, tournamentId, categoryId);
  const finals = matches.filter((m) => isFinalMatchType(m.matchType));
  return {
    hasBothTeams: finals.some((m) => m.teamAId !== "" && m.teamBId !== ""),
    completed: finals.some((m) => isMatchCompleted(m.status) && m.winnerId !== ""),
  };
}

export type VotingTally = {
  rows: TallyRow[];
  ballots: BallotLike[];
  candidates: Candidate[];
  athleteVoters: number;
  publicVoters: number;
  newAccountVoters: number;
};

export async function computeTally(
  db: Firestore,
  projectId: string,
  tournamentId: string,
  categoryId: string,
): Promise<VotingTally> {
  const [candidates, matches, ballotSnap] = await Promise.all([
    loadCategoryCandidates(db, projectId, tournamentId, categoryId),
    loadCategoryMatches(db, projectId, tournamentId, categoryId),
    db.collection(`${votingPaths(tournamentId).config}/votingBallots`)
      .where("categoryId", "==", categoryId).get(),
  ]);
  const placement = placementByCandidateUid(placementFromMatches(matches), candidates);
  const candidateUids = new Set(candidates.map((c) => c.uid));
  const ballots: BallotLike[] = [];
  let athleteVoters = 0;
  let publicVoters = 0;
  let newAccountVoters = 0;
  for (const doc of ballotSnap.docs) {
    const d = doc.data();
    const ballot: BallotLike = {
      voterUid: str(d.voterUid),
      candidateUid: str(d.candidateUid),
      weight: d.weight === ATHLETE_VOTE_WEIGHT ? 3 : 1,
      pendingPhone: d.pendingPhone === true,
    };
    ballots.push(ballot);
    if (ballot.pendingPhone || !candidateUids.has(ballot.candidateUid)) continue;
    if (ballot.weight === ATHLETE_VOTE_WEIGHT) athleteVoters += 1;
    else publicVoters += 1;
    if (d.newAccount === true) newAccountVoters += 1;
  }
  return {
    rows: tallyBallots(ballots, candidates, placement),
    ballots,
    candidates,
    athleteVoters,
    publicVoters,
    newAccountVoters,
  };
}

export type StandingsBase = {
  phase: VotingPhase;
  awardLabel: string;
  prizeText: string;
  openedAt: Timestamp | null;
  closedAt: Timestamp | null;
  announcedAt: Timestamp | null;
};

const publicRow = (r: TallyRow, byUid: ReadonlyMap<string, Candidate>) => ({
  uid: r.uid,
  name: r.name,
  photoUrl: byUid.get(r.uid)?.photoUrl ?? null,
  teamLabel: r.teamLabel,
  pct: r.pct,
});

/**
 * Public standings doc for a full `set` (no merge): numeric fields exist only in
 * `open`, so numbers from a previous `open` write never survive into other phases.
 */
export function buildStandingsDoc(
  tournamentId: string,
  categoryId: string,
  tally: VotingTally,
  base: StandingsBase,
): Record<string, unknown> {
  const byUid = new Map(tally.candidates.map((c) => [c.uid, c]));
  const doc: Record<string, unknown> = {
    tournamentId,
    categoryId,
    phase: base.phase,
    awardLabel: base.awardLabel,
    prizeText: base.prizeText,
    candidateCount: tally.candidates.length,
    voterCount: tally.athleteVoters + tally.publicVoters,
    candidates: tally.candidates,
    openedAt: base.openedAt,
    closedAt: base.closedAt,
    announcedAt: base.announcedAt,
    updatedAt: FieldValue.serverTimestamp(),
  };
  if (base.phase === "open") {
    const {leaders, othersCount, othersPct} = publicLeaders(tally.rows);
    doc.leaders = leaders.map((r) => publicRow(r, byUid));
    doc.othersCount = othersCount;
    doc.othersPct = othersPct;
  }
  return doc;
}

export async function writeOpenStandings(
  db: Firestore,
  tournamentId: string,
  categoryId: string,
  tally: VotingTally,
  base: StandingsBase,
): Promise<void> {
  await db.doc(votingPaths(tournamentId).standings(categoryId))
    .set(buildStandingsDoc(tournamentId, categoryId, tally, base));
}

export type TallyExtra = {
  closedBy: "final" | "deadline" | null;
  closedAt: Timestamp | null;
};

export function buildTallyDoc(tally: VotingTally, extra: TallyExtra): Record<string, unknown> {
  const {winnerUids, sharedPrize} = pickWinners(tally.rows);
  return {
    rows: tally.rows,
    totalPoints: tally.rows.reduce((s, r) => s + r.points, 0),
    athleteVoters: tally.athleteVoters,
    athleteTotal: tally.candidates.length,
    publicVoters: tally.publicVoters,
    newAccountVoters: tally.newAccountVoters,
    winnerUids,
    sharedPrize,
    closedBy: extra.closedBy,
    closedAt: extra.closedAt,
    updatedAt: FieldValue.serverTimestamp(),
  };
}

export async function writeTally(
  db: Firestore,
  tournamentId: string,
  categoryId: string,
  tally: VotingTally,
  extra: TallyExtra,
): Promise<void> {
  await db.doc(votingPaths(tournamentId).tallies(categoryId)).set(buildTallyDoc(tally, extra));
}
