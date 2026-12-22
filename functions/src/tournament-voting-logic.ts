import {isFinalMatchType} from "./tournament-completion";
import {isMatchCompleted, normalizeMatchType} from "./match-status";

export type VotingPhase =
  | "waiting" | "open" | "final_stretch" | "closed" | "announced" | "cancelled";

export const ATHLETE_VOTE_WEIGHT = 3;
export const PUBLIC_VOTE_WEIGHT = 1;
export const AUTO_ANNOUNCE_MS = 2 * 60 * 60 * 1000;
const UNPLACED = 5;
const PUBLIC_LEADERS_TOP = 3;

export type Candidate = {
  uid: string;
  teamId: string;
  name: string;
  photoUrl: string | null;
  teamLabel: string;
};

export type BallotLike = {
  voterUid: string;
  candidateUid: string;
  weight: 1 | 3;
  pendingPhone: boolean;
};

export type TallyRow = {
  uid: string;
  name: string;
  teamLabel: string;
  placement: number;
  points: number;
  athleteVotes: number;
  publicVotes: number;
  pct: number;
};

export function voteWeight(voterUid: string, candidates: readonly Candidate[]): 1 | 3 {
  return candidates.some((c) => c.uid === voterUid) ? ATHLETE_VOTE_WEIGHT : PUBLIC_VOTE_WEIGHT;
}

export function checkVoteTarget(
  voterUid: string,
  candidateUid: string,
  candidates: readonly Candidate[],
): {ok: true} | {ok: false; reason: "not_candidate" | "self_vote" | "teammate_vote"} {
  const target = candidates.find((c) => c.uid === candidateUid);
  if (!target) return {ok: false, reason: "not_candidate"};
  if (voterUid === candidateUid) return {ok: false, reason: "self_vote"};
  const voter = candidates.find((c) => c.uid === voterUid);
  if (voter && voter.teamId === target.teamId) return {ok: false, reason: "teammate_vote"};
  return {ok: true};
}

export function voterGate(input: {
  accountCreatedMs: number | null;
  firstOpenedAtMs: number | null;
  phoneVerified: boolean;
}): "ok" | "needs_phone" {
  if (input.phoneVerified) return "ok";
  if (input.firstOpenedAtMs === null) return "ok";
  if (input.accountCreatedMs === null) return "needs_phone";
  return input.accountCreatedMs < input.firstOpenedAtMs ? "ok" : "needs_phone";
}

export function resolvePhoneLock(
  existing: {voterUid: string; verified: boolean} | null,
  incoming: {voterUid: string; verified: boolean},
): "free" | "same" | "reject" | "takeover" {
  if (!existing) return "free";
  if (existing.voterUid === incoming.voterUid) return "same";
  if (!existing.verified && incoming.verified) return "takeover";
  return "reject";
}

/** Largest-remainder rounding: integer percentages that sum to 100 (or all 0). */
export function percentages(points: readonly number[]): number[] {
  const total = points.reduce((s, p) => s + p, 0);
  if (total <= 0) return points.map(() => 0);
  const exact = points.map((p) => (p * 100) / total);
  const result = exact.map(Math.floor);
  let missing = 100 - result.reduce((s, n) => s + n, 0);
  const order = exact
    .map((value, index) => ({index, remainder: value - Math.floor(value)}))
    .sort((a, b) => b.remainder - a.remainder || a.index - b.index);
  for (const {index} of order) {
    if (missing <= 0) break;
    result[index] += 1;
    missing -= 1;
  }
  return result;
}

function compareRows(a: TallyRow, b: TallyRow): number {
  return b.points - a.points || b.athleteVotes - a.athleteVotes || a.placement - b.placement;
}

export function tallyBallots(
  ballots: readonly BallotLike[],
  candidates: readonly Candidate[],
  placement: ReadonlyMap<string, number>,
): TallyRow[] {
  const byUid = new Map<string, TallyRow>(candidates.map((c) => [c.uid, {
    uid: c.uid,
    name: c.name,
    teamLabel: c.teamLabel,
    placement: placement.get(c.uid) ?? UNPLACED,
    points: 0,
    athleteVotes: 0,
    publicVotes: 0,
    pct: 0,
  }]));
  for (const b of ballots) {
    const current = byUid.get(b.candidateUid);
    if (!current || b.pendingPhone) continue;
    const isAthlete = b.weight === ATHLETE_VOTE_WEIGHT;
    byUid.set(b.candidateUid, {
      ...current,
      points: current.points + b.weight,
      athleteVotes: current.athleteVotes + (isAthlete ? 1 : 0),
      publicVotes: current.publicVotes + (isAthlete ? 0 : 1),
    });
  }
  const sorted = [...byUid.values()].sort(compareRows);
  const pcts = percentages(sorted.map((r) => r.points));
  return sorted.map((r, i) => ({...r, pct: pcts[i]}));
}

export function pickWinners(rows: readonly TallyRow[]): {winnerUids: string[]; sharedPrize: boolean} {
  const sorted = [...rows].sort(compareRows);
  if (sorted.length === 0 || sorted[0].points <= 0) return {winnerUids: [], sharedPrize: false};
  const winners = sorted.filter((r) => compareRows(r, sorted[0]) === 0);
  return {winnerUids: winners.map((r) => r.uid), sharedPrize: winners.length > 1};
}

/**
 * Parcial pública e "Como ficou": top 3 + "Outros N". Só entra quem tem voto:
 * candidato com 0 ponto não aparece como "na frente" nem conta em "Outros".
 */
export function publicLeaders(
  rows: readonly TallyRow[],
  top = PUBLIC_LEADERS_TOP,
): {leaders: TallyRow[]; othersCount: number; othersPct: number} {
  const voted = rows.filter((r) => r.points > 0);
  const leaders = voted.slice(0, top);
  const others = voted.slice(top);
  return {
    leaders,
    othersCount: others.length,
    othersPct: others.reduce((s, r) => s + r.pct, 0),
  };
}

export function nextPhase(input: {
  phase: VotingPhase;
  bracketPublished: boolean;
  finalHasBothTeams: boolean;
  finalCompleted: boolean;
  nowMs: number;
  overAtMs: number | null;
  closedAtMs: number | null;
}): VotingPhase {
  const {phase, nowMs} = input;
  switch (phase) {
    case "waiting":
      return input.bracketPublished ? "open" : "waiting";
    case "open":
    case "final_stretch": {
      const overdue = input.overAtMs !== null && nowMs >= input.overAtMs;
      if (input.finalCompleted || overdue) return "closed";
      if (input.finalHasBothTeams) return "final_stretch";
      return phase;
    }
    case "closed":
      return input.closedAtMs !== null && nowMs >= input.closedAtMs + AUTO_ANNOUNCE_MS ?
        "announced" : "closed";
    default:
      return phase;
  }
}

function stableJson(value: unknown): string {
  if (value === undefined) return "undefined";
  if (value === null || typeof value !== "object") return JSON.stringify(value);
  if (Array.isArray(value)) return `[${value.map(stableJson).join(",")}]`;
  const obj = value as Record<string, unknown>;
  return `{${Object.keys(obj).sort().map((k) => `${JSON.stringify(k)}:${stableJson(obj[k])}`).join(",")}}`;
}

/** Same content in `fields` (key order ignored): lets the recount skip writes that change nothing. */
export function sameFields(
  current: Record<string, unknown> | undefined,
  next: Record<string, unknown>,
  fields: readonly string[],
): boolean {
  if (!current) return false;
  return fields.every((f) => stableJson(current[f]) === stableJson(next[f]));
}

/**
 * Tudo o que muda a apuração de uma categoria ativa, menos candidatos (elenco e
 * perfis), que a recontagem relê pelo refresh periódico. Chave igual = nada a recontar.
 */
export function recountKey(input: {
  phase: VotingPhase;
  latestBallotMs: number | null;
  ballotCount: number;
  placement: ReadonlyMap<string, number>;
}): string {
  const placement = [...input.placement.entries()].sort(([a], [b]) => a.localeCompare(b));
  return stableJson([input.phase, input.latestBallotMs, input.ballotCount, placement]);
}

function joinNames(names: readonly string[]): string {
  if (names.length <= 1) return names[0] ?? "";
  return `${names.slice(0, -1).join(", ")} e ${names[names.length - 1]}`;
}

/** Push `tournament_voting_closed` para a gestão. */
export function votingClosedMessage(input: {
  awardLabel: string;
  categoryName: string;
  winnerNames: readonly string[];
  sharedPrize: boolean;
}): {title: string; body: string} {
  const title = `Votação encerrada: ${input.awardLabel}`;
  const auto = "Anuncie o resultado quando quiser: ele sai sozinho em 2 horas.";
  if (input.winnerNames.length === 0) {
    return {title, body: `A votação da categoria ${input.categoryName} fechou sem votos.`};
  }
  if (input.sharedPrize) {
    return {
      title,
      body: `Na categoria ${input.categoryName} deu empate entre ${joinNames(input.winnerNames)}: ` +
        `o prêmio será dividido. ${auto}`,
    };
  }
  return {
    title,
    body: `Na categoria ${input.categoryName}, quem levou mais votos foi ${input.winnerNames[0]}. ${auto}`,
  };
}

export function awardLabel(
  awardName: string,
  genderBucket: "M" | "F" | null,
  customAwardName: string | null,
): string {
  if (genderBucket === "F") return awardName.replace(/\bjogador\b/i, (m) => (m[0] === "J" ? "Jogadora" : "jogadora"));
  if (genderBucket === "M") return awardName;
  const custom = customAwardName?.trim();
  return custom ? custom : awardName;
}

type VotingMatch = {
  matchType: string;
  status: unknown;
  teamAId: string;
  teamBId: string;
  winnerId: string;
  /** 3º lugar decidido fora de um jogo de 3º lugar (Rei/Rainha da Praia); só na final. */
  thirdTeamId?: string;
};

function loserOf(m: VotingMatch): string | null {
  if (!m.winnerId) return null;
  if (m.winnerId === m.teamAId) return m.teamBId || null;
  if (m.winnerId === m.teamBId) return m.teamAId || null;
  return null;
}

/** teamId → colocação (1–4); teams below the podium are absent (treated as 5). */
export function placementFromMatches(matches: readonly VotingMatch[]): Map<string, number> {
  const result = new Map<string, number>();
  const done = matches.filter((m) => isMatchCompleted(m.status) && m.winnerId);
  const final = done.find((m) => isFinalMatchType(m.matchType));
  const third = done.find((m) => normalizeMatchType(m.matchType) === "third place");

  if (final) {
    result.set(final.winnerId, 1);
    const runnerUp = loserOf(final);
    if (runnerUp) result.set(runnerUp, 2);
  }
  if (third) {
    result.set(third.winnerId, 3);
    const fourth = loserOf(third);
    if (fourth) result.set(fourth, 4);
  } else if (final?.thirdTeamId) {
    result.set(final.thirdTeamId, 3);
  } else if (final) {
    const finalists = new Set([final.teamAId, final.teamBId]);
    for (const m of done) {
      if (!normalizeMatchType(m.matchType).includes("semi")) continue;
      const loser = loserOf(m);
      if (loser && finalists.has(m.winnerId)) result.set(loser, 3);
    }
  }
  return result;
}
