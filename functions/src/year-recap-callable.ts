/**
 * Callable `getYearRecap({year})` — carrega os dados do ano do atleta logado,
 * monta a retrospectiva (`year-recap.ts`) e guarda em
 * `users/{uid}/yearRecap/{ano}`.
 *
 * Partidas vêm do caminho atleta → times → partidas (o mesmo de
 * `head-to-head.ts`): cobre todos os esportes, W.O. e equipes com
 * `memberUids`. O ledger `ratingEvents` só entra para a evolução do rating
 * (existe apenas nos esportes avaliados).
 *
 * Sem índice composto novo: as consultas filtram um campo só (ou usam índice
 * que já existe) e o recorte do ano é feito em memória.
 */
import {onCall, HttpsError} from "firebase-functions/v2/https";
import {FieldValue, Timestamp, getFirestore, type Firestore} from "firebase-admin/firestore";
import {CLIENT_FACING_REGIONS} from "./function-regions";
import {getFirebaseProjectId, artifactsInscriptionsPath} from "./firebase-paths";
import {loadAthleteTeams, loadMatchesForTeams, type MatchRecord, type TeamRecord} from "./head-to-head";
import {isMatchCompleted} from "./match-status";
import {extractTeamMemberUids} from "./tournament-team-category";
import {tournamentSportToLevelSportCode, ATHLETE_SPORT_CODES} from "./category-level-eligibility";
import {ratingEventsPath} from "./rating-engine";
import {RATED_SPORT_CODES} from "./rating-config";
import {RANK_PROMOTION_EVENT_TYPE} from "./sand-rank-sync";
import {SAND_RANK_TRACK, sandRankLabel} from "./sand-rank-engine";
import {bookingPlayableStatusError, resultPlayerName, resultPlayerPhoto} from "./booking-result";
import {
  buildYearRecap,
  saoPauloDateKey,
  type RecapBookingInput,
  type RecapInput,
  type RecapLevelChangeInput,
  type RecapMatchInput,
  type RecapTournamentInput,
  type YearRecap,
} from "./year-recap";

type Data = Record<string, unknown>;

/** Primeiro ano com retrospectiva. */
export const YEAR_RECAP_FIRST_YEAR = 2026;
/** Enquanto o ano corre, a retrospectiva guardada vale por este tempo. */
const RECAP_CACHE_MS = 12 * 60 * 60 * 1000;
const SAO_PAULO_OFFSET_HOURS = 3;

export interface RecapRating {
  pre: number;
  post: number;
}

export interface RecapTournamentDoc {
  id: string;
  name: string;
  city: string;
  startAtMs: number | null;
  sport: unknown;
  championTeamIds: string[];
}

export interface YearRecapPerson {
  uid: string;
  name: string;
  photoUrl: string | null;
  city: string;
}

function str(v: unknown): string {
  return typeof v === "string" ? v.trim() : "";
}

/** Timestamp, `{seconds}`, epoch ou ISO → millis. */
export function millisOf(v: unknown): number | null {
  if (v == null) return null;
  if (typeof v === "number") return Number.isFinite(v) ? v : null;
  if (typeof v === "string") {
    const ms = Date.parse(v);
    return Number.isNaN(ms) ? null : ms;
  }
  const maybe = v as {toMillis?: () => number; seconds?: number};
  if (typeof maybe.toMillis === "function") return maybe.toMillis();
  if (typeof maybe.seconds === "number") return maybe.seconds * 1000;
  return null;
}

/** Ano pedido: inteiro entre o primeiro ano da retrospectiva e o ano corrente (São Paulo). */
export function parseRecapYear(raw: unknown, now: Date): number | null {
  const year = typeof raw === "number" ? raw : Number(raw);
  const currentYear = Number(saoPauloDateKey(now.getTime()).slice(0, 4));
  if (!Number.isInteger(year) || year < YEAR_RECAP_FIRST_YEAR || year > currentYear) return null;
  return year;
}

/** `[início, fim)` do ano na parede de São Paulo. */
export function recapYearRange(year: number): {startMs: number; endMs: number} {
  return {
    startMs: Date.UTC(year, 0, 1, SAO_PAULO_OFFSET_HOURS),
    endMs: Date.UTC(year + 1, 0, 1, SAO_PAULO_OFFSET_HOURS),
  };
}

/** Retrospectiva guardada ainda serve? Ano fechado gerado depois da virada nunca vence. */
export function isRecapFresh(year: number, generatedAtMs: number | null, now: Date): boolean {
  if (generatedAtMs == null) return false;
  const {endMs} = recapYearRange(year);
  if (generatedAtMs >= endMs) return true;
  return now.getTime() - generatedAtMs < RECAP_CACHE_MS;
}

/** Reserva garantida e que já aconteceu vira entrada da retrospectiva. */
export function recapBookingFromDoc(data: Data, todayKey: string): RecapBookingInput | null {
  if (bookingPlayableStatusError(data) != null) return null;
  const dateKey = (str(data["date"]) || str(data["dateKey"])).slice(0, 10);
  if (!/^\d{4}-\d{2}-\d{2}$/.test(dateKey) || dateKey > todayKey) return null;
  return {
    arenaId: str(data["arenaId"]),
    arenaName: str(data["arenaName"]),
    dateKey,
    startTime: str(data["startTime"]),
    endTime: str(data["endTime"]),
  };
}

/** Partidas concluídas do atleta, do ponto de vista dele. */
export function recapMatchesFromRecords(
  uid: string,
  matches: Iterable<MatchRecord>,
  teamsById: Map<string, TeamRecord>,
  myTeamIds: ReadonlySet<string>,
  sportByTournament: Map<string, string>,
  ratingByMatch: Map<string, RecapRating>,
): RecapMatchInput[] {
  const membersOf = (teamId: string): string[] => {
    const team = teamsById.get(teamId);
    return team ? extractTeamMemberUids(team as unknown as Data) : [];
  };
  const out: RecapMatchInput[] = [];
  for (const match of matches) {
    if (!isMatchCompleted(match.status) || match.matchEndedAt == null || !match.winnerId) continue;
    const onA = myTeamIds.has(match.teamAId);
    const onB = myTeamIds.has(match.teamBId);
    // Nos dois lados (ou em nenhum) não dá para dizer de que lado o atleta jogou.
    if (onA === onB) continue;
    const myTeamId = onA ? match.teamAId : match.teamBId;
    const otherTeamId = onA ? match.teamBId : match.teamAId;
    const rating = ratingByMatch.get(match.id);
    const walkover = `${match.resultA ?? ""}${match.resultB ?? ""}`.toUpperCase().includes("W.O");
    out.push({
      matchId: match.id,
      sportCode: sportByTournament.get(match.tournamentId) ?? "",
      tournamentId: match.tournamentId,
      endedAtMs: match.matchEndedAt,
      won: match.winnerId === myTeamId,
      walkover,
      partnerUids: membersOf(myTeamId).filter((id) => id !== uid),
      opponentUids: membersOf(otherTeamId).filter((id) => id !== uid),
      ratingPre: rating ? rating.pre : null,
      ratingPost: rating ? rating.post : null,
      sets: walkover ? [] : (match.sets ?? []).map((s) => (onA ? {mine: s.a, theirs: s.b} : {mine: s.b, theirs: s.a})),
    });
  }
  return out;
}

/** Colocação do atleta: campeão pelo `categoryOps`, o resto pelo ranking (melhor do torneio). */
export function recapTournamentsFromDocs(
  docs: RecapTournamentDoc[],
  year: number,
  myTeamIds: ReadonlySet<string>,
  placementByTournament: Map<string, number>,
  tournamentIdsWithMatches: ReadonlySet<string>,
): RecapTournamentInput[] {
  const out: RecapTournamentInput[] = [];
  for (const doc of docs) {
    const inYear = doc.startAtMs != null ?
      saoPauloDateKey(doc.startAtMs).startsWith(`${year}-`) :
      tournamentIdsWithMatches.has(doc.id);
    if (!inYear) continue;
    const champion = doc.championTeamIds.some((id) => myTeamIds.has(id));
    const ranked = placementByTournament.get(doc.id);
    out.push({
      id: doc.id,
      name: doc.name,
      city: doc.city,
      startAtMs: doc.startAtMs,
      sportCode: tournamentSportToLevelSportCode(doc.sport),
      placement: champion ? 1 : ranked == null ? null : ranked,
    });
  }
  return out;
}

/** Elo antes da primeira promoção do ano e depois da última. */
export function sandRankSpan(promotedTrackIndexes: number[]): {from: string | null; to: string | null} {
  if (promotedTrackIndexes.length === 0) return {from: null, to: null};
  const first = Math.min(...promotedTrackIndexes);
  const last = Math.max(...promotedTrackIndexes);
  const before = SAND_RANK_TRACK[first - 1];
  const after = SAND_RANK_TRACK[last];
  return {
    from: before ? sandRankLabel(before) : null,
    to: after ? sandRankLabel(after) : null,
  };
}

function tournamentDocFrom(id: string, data: Data): RecapTournamentDoc {
  const ops = (data["categoryOps"] ?? {}) as Record<string, Data | null>;
  const championTeamIds = Object.values(ops)
    .map((op) => str(op?.["championTeamId"]))
    .filter(Boolean);
  return {
    id,
    name: str(data["name"]) || "Torneio",
    city: str(data["city"]),
    startAtMs: millisOf(data["startAt"]) ?? millisOf(data["startDate"]),
    sport: data["sport"],
    championTeamIds,
  };
}

async function loadBookings(db: Firestore, uid: string, todayKey: string): Promise<{
  bookings: RecapBookingInput[];
}> {
  const ref = db.collection("arenaBookings");
  const [owned, invited] = await Promise.all([
    ref.where("athleteId", "==", uid).get(),
    ref.where("participantUids", "array-contains", uid).get(),
  ]);
  const byId = new Map<string, RecapBookingInput>();
  for (const snap of [owned, invited]) {
    for (const doc of snap.docs) {
      const data = doc.data();
      // Reserva do professor é aula dada, não jogo do atleta.
      if (str(data["bookedAs"]) === "professor") continue;
      const booking = recapBookingFromDoc(data, todayKey);
      if (booking) byId.set(doc.id, booking);
    }
  }
  return {bookings: [...byId.values()]};
}

async function loadPeladas(db: Firestore, uid: string, range: {startMs: number; endMs: number}): Promise<number> {
  const snap = await db.collection("bookingResults")
    .where("playerUids", "array-contains", uid)
    .where("status", "==", "confirmed")
    .get();
  return snap.docs.filter((doc) => {
    const ms = millisOf(doc.data()["startsAt"]);
    return ms != null && ms >= range.startMs && ms < range.endMs;
  }).length;
}

async function loadRatings(
  db: Firestore,
  projectId: string,
  uid: string,
  range: {startMs: number; endMs: number},
): Promise<Map<string, RecapRating>> {
  const snap = await db.collection(ratingEventsPath(projectId))
    .where("athleteIds", "array-contains", uid)
    .where("sportCode", "in", [...RATED_SPORT_CODES])
    .where("endedAt", ">=", Timestamp.fromMillis(range.startMs))
    .where("endedAt", "<", Timestamp.fromMillis(range.endMs))
    .get();
  const out = new Map<string, RecapRating>();
  for (const doc of snap.docs) {
    const data = doc.data();
    if (str(data["status"]) !== "applied") continue;
    const pre = Number((data["pre"] as Record<string, Data> | undefined)?.[uid]?.["r"]);
    const post = Number((data["post"] as Record<string, Data> | undefined)?.[uid]?.["r"]);
    const matchId = str(data["matchId"]);
    if (matchId && Number.isFinite(pre) && Number.isFinite(post)) out.set(matchId, {pre, post});
  }
  return out;
}

async function loadInscribedTournamentIds(db: Firestore, projectId: string, uid: string): Promise<string[]> {
  const snap = await db.collection(artifactsInscriptionsPath(projectId))
    .where("participantUids", "array-contains", uid)
    .get();
  return snap.docs.map((doc) => str(doc.data()["tournamentId"])).filter(Boolean);
}

async function loadTournamentDocs(db: Firestore, ids: string[]): Promise<RecapTournamentDoc[]> {
  if (ids.length === 0) return [];
  const snaps = await db.getAll(...ids.map((id) => db.doc(`tournaments/${id}`)));
  return snaps.filter((s) => s.exists).map((s) => tournamentDocFrom(s.id, s.data() as Data));
}

async function loadTeams(db: Firestore, projectId: string, ids: string[]): Promise<Map<string, TeamRecord>> {
  const out = new Map<string, TeamRecord>();
  if (ids.length === 0) return out;
  const base = `artifacts/${projectId}/public/data/teams`;
  const snaps = await db.getAll(...ids.map((id) => db.doc(`${base}/${id}`)));
  for (const snap of snaps) {
    if (!snap.exists) continue;
    const data = snap.data() as Data;
    out.set(snap.id, {
      id: snap.id,
      player1Id: str(data["player1Id"]),
      player2Id: str(data["player2Id"]),
      memberUids: extractTeamMemberUids(data),
    });
  }
  return out;
}

async function loadRanking(db: Firestore, uid: string, year: number): Promise<{
  placementByTournament: Map<string, number>;
  pointsBySport: Record<string, number>;
}> {
  const snaps = await db.getAll(
    ...ATHLETE_SPORT_CODES.map((code) => db.doc(`athleteRankingsBySport/${uid}_${code}`)),
  );
  const placementByTournament = new Map<string, number>();
  const pointsBySport: Record<string, number> = {};
  snaps.forEach((snap, index) => {
    if (!snap.exists) return;
    const data = snap.data() as Data;
    const points = Number((data["pointsByYear"] as Record<string, unknown> | undefined)?.[String(year)]);
    if (Number.isFinite(points) && points > 0) pointsBySport[ATHLETE_SPORT_CODES[index]] = points;
    const results = Array.isArray(data["results"]) ? data["results"] as Data[] : [];
    for (const result of results) {
      if (Number(result["year"]) !== year) continue;
      const tournamentId = str(result["tournamentId"]);
      const place = Number(result["finalPlace"]);
      if (!tournamentId || !Number.isInteger(place) || place < 1) continue;
      const best = placementByTournament.get(tournamentId);
      if (best == null || place < best) placementByTournament.set(tournamentId, place);
    }
  });
  return {placementByTournament, pointsBySport};
}

async function loadLevelChanges(
  db: Firestore,
  uid: string,
  range: {startMs: number; endMs: number},
): Promise<RecapLevelChangeInput[]> {
  const snap = await db.collection(`users/${uid}/levelHistory`)
    .where("createdAt", ">=", Timestamp.fromMillis(range.startMs))
    .where("createdAt", "<", Timestamp.fromMillis(range.endMs))
    .get();
  const out: RecapLevelChangeInput[] = [];
  for (const doc of snap.docs) {
    const data = doc.data();
    const atMs = millisOf(data["createdAt"]);
    const fromLevel = str(data["fromLevel"]);
    const toLevel = str(data["toLevel"]);
    if (atMs == null || !fromLevel || !toLevel) continue;
    out.push({sportCode: str(data["sportCode"]), fromLevel, toLevel, atMs});
  }
  return out;
}

async function loadSandRank(
  db: Firestore,
  uid: string,
  range: {startMs: number; endMs: number},
): Promise<{from: string | null; to: string | null}> {
  const snap = await db.collection(`users/${uid}/gamification_events`)
    .where("type", "==", RANK_PROMOTION_EVENT_TYPE)
    .get();
  const indexes = snap.docs
    .filter((doc) => {
      const ms = millisOf(doc.data()["createdAt"]);
      return ms != null && ms >= range.startMs && ms < range.endMs;
    })
    .map((doc) => Number(doc.data()["trackIndex"]))
    .filter((i) => Number.isInteger(i));
  return sandRankSpan(indexes);
}

async function loadPeople(db: Firestore, uids: string[]): Promise<Record<string, YearRecapPerson>> {
  const ids = [...new Set(uids.filter(Boolean))];
  const out: Record<string, YearRecapPerson> = {};
  if (ids.length === 0) return out;
  const snaps = await db.getAll(...ids.map((id) => db.doc(`public_profiles/${id}`)));
  for (const snap of snaps) {
    const data = snap.exists ? snap.data() as Data : null;
    out[snap.id] = {
      uid: snap.id,
      name: resultPlayerName(data),
      photoUrl: resultPlayerPhoto(data),
      city: str(data?.["city"]),
    };
  }
  return out;
}

/** Carrega tudo do ano e monta a retrospectiva (sem gravar). */
export async function computeYearRecap(db: Firestore, uid: string, year: number, now: Date): Promise<{
  recap: YearRecap;
  people: Record<string, YearRecapPerson>;
}> {
  const projectId = getFirebaseProjectId();
  const range = recapYearRange(year);
  const todayKey = saoPauloDateKey(now.getTime());

  const [bookingData, peladas, myTeams, ratingByMatch, inscribedIds, ranking, levelChanges, sandRank] =
    await Promise.all([
      loadBookings(db, uid, todayKey),
      loadPeladas(db, uid, range),
      loadAthleteTeams(db, projectId, uid),
      loadRatings(db, projectId, uid, range),
      loadInscribedTournamentIds(db, projectId, uid),
      loadRanking(db, uid, year),
      loadLevelChanges(db, uid, range),
      loadSandRank(db, uid, range),
    ]);

  const myTeamIds = new Set(myTeams.keys());
  const allMatches = [...(await loadMatchesForTeams(db, projectId, myTeamIds)).values()];
  const yearMatches = allMatches.filter((m) =>
    m.matchEndedAt != null && m.matchEndedAt >= range.startMs && m.matchEndedAt < range.endMs);

  const otherTeamIds = new Set<string>();
  for (const match of yearMatches) {
    for (const id of [match.teamAId, match.teamBId]) {
      if (id && !myTeamIds.has(id)) otherTeamIds.add(id);
    }
  }
  const tournamentIdsWithMatches = new Set(yearMatches.map((m) => m.tournamentId).filter(Boolean));
  const tournamentIds = [...new Set([...tournamentIdsWithMatches, ...inscribedIds])];

  const [otherTeams, tournamentDocs] = await Promise.all([
    loadTeams(db, projectId, [...otherTeamIds]),
    loadTournamentDocs(db, tournamentIds),
  ]);
  const teamsById = new Map<string, TeamRecord>([...myTeams, ...otherTeams]);
  const sportByTournament = new Map<string, string>();
  for (const doc of tournamentDocs) {
    sportByTournament.set(doc.id, tournamentSportToLevelSportCode(doc.sport) ?? "");
  }

  const input: RecapInput = {
    year,
    bookings: bookingData.bookings,
    peladas,
    // Aulas ficam fora por enquanto: a presença vive nas sessões da arena, por aluno da turma.
    classes: 0,
    matches: recapMatchesFromRecords(uid, yearMatches, teamsById, myTeamIds, sportByTournament, ratingByMatch),
    tournaments: recapTournamentsFromDocs(
      tournamentDocs, year, myTeamIds, ranking.placementByTournament, tournamentIdsWithMatches,
    ),
    levelChanges,
    sandRankFrom: sandRank.from,
    sandRankTo: sandRank.to,
    rankingPointsBySport: ranking.pointsBySport,
  };
  const recap = buildYearRecap(input);
  // O próprio atleta vai junto: a abertura e o resumo mostram nome, foto e cidade.
  const people = await loadPeople(db, [uid, recap.partner?.uid ?? "", recap.rival?.uid ?? ""]);
  return {recap, people};
}

export const getYearRecap = onCall({
  region: CLIENT_FACING_REGIONS,
}, async (request) => {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError("unauthenticated", "Login necessário");

  const now = new Date();
  const year = parseRecapYear(request.data?.year, now);
  if (year == null) throw new HttpsError("invalid-argument", "Ano inválido para a retrospectiva.");

  const db = getFirestore();
  const ref = db.doc(`users/${uid}/yearRecap/${year}`);
  const cached = await ref.get();
  if (cached.exists && isRecapFresh(year, millisOf(cached.data()?.["generatedAt"]), now)) {
    const data = cached.data() as Data;
    return {recap: data["recap"], people: data["people"] ?? {}};
  }

  const {recap, people} = await computeYearRecap(db, uid, year, now);
  await ref.set({recap, people, generatedAt: FieldValue.serverTimestamp()});
  return {recap, people};
});
