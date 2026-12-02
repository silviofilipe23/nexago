/**
 * Retrospectiva anual do atleta ("Seu ano na areia") — a conta pura.
 *
 * Recebe os dados brutos já carregados (reservas, partidas avaliadas, torneios)
 * e devolve o doc `users/{uid}/yearRecap/{ano}` que o app desenha tela a tela.
 * Sem Firestore aqui: quem lê o banco é `year-recap-callable.ts`.
 *
 * Cada seção é `null` quando o atleta não tem dado suficiente para ela — o app
 * pula a tela em vez de mostrar zero.
 */

const MIN_ARENA_VISITS = 3;
const MIN_PARTNER_MATCHES = 3;
const MIN_RIVAL_MATCHES = 2;
const MIN_RATED_MATCHES = 3;
const MAX_TOURNAMENT_HIGHLIGHTS = 3;
const MAX_RATING_SERIES_POINTS = 12;
const PODIUM_LAST_PLACE = 3;
const FULL_TIER_MIN_SECTIONS = 3;
const SAO_PAULO_OFFSET_MS = 3 * 60 * 60 * 1000;
const MINUTES_PER_DAY = 24 * 60;

export type YearRecapTier = "empty" | "light" | "full";

export type YearRecapStyleCode =
  | "colecionador_de_podios"
  | "maquina_de_vitorias"
  | "pe_na_estrada"
  | "rato_de_quadra"
  | "dupla_fiel"
  | "alma_da_resenha";

export interface RecapBookingInput {
  arenaId: string;
  arenaName: string;
  /** `YYYY-MM-DD` na parede de São Paulo. */
  dateKey: string;
  /** `HH:mm`. */
  startTime: string;
  endTime: string;
}

export interface RecapSetInput {
  mine: number;
  theirs: number;
}

export interface RecapMatchInput {
  matchId: string;
  sportCode: string;
  tournamentId: string;
  endedAtMs: number;
  won: boolean;
  walkover: boolean;
  partnerUids: string[];
  opponentUids: string[];
  /** Rating antes/depois da partida; `null` em W.O. (não mexe no rating). */
  ratingPre: number | null;
  ratingPost: number | null;
  sets: RecapSetInput[];
}

export interface RecapTournamentInput {
  id: string;
  name: string;
  city: string;
  startAtMs: number | null;
  sportCode: string | null;
  /** 1 = título. `null` quando o torneio não grava colocação. */
  placement: number | null;
}

export interface RecapLevelChangeInput {
  sportCode: string;
  fromLevel: string;
  toLevel: string;
  atMs: number;
}

export interface RecapInput {
  year: number;
  bookings: RecapBookingInput[];
  peladas: number;
  classes: number;
  matches: RecapMatchInput[];
  tournaments: RecapTournamentInput[];
  levelChanges: RecapLevelChangeInput[];
  sandRankFrom: string | null;
  sandRankTo: string | null;
  /** Pontos de ranking do ano por esporte (`pointsByYear`). */
  rankingPointsBySport: Record<string, number>;
}

export interface YearRecapTime {
  hours: number;
  daysPlayed: number;
  bookings: number;
  peladas: number;
  classes: number;
  /** Horas por mês, janeiro primeiro. */
  hoursByMonth: number[];
  /** 0 = janeiro; `null` sem horas no ano. */
  peakMonth: number | null;
}

export interface YearRecapArena {
  arenaId: string;
  name: string;
  visits: number;
  /** Reservas por dia da semana, segunda primeiro. */
  weekdayCounts: number[];
  /** 0 = segunda. */
  topWeekday: number;
  /** Hora cheia de início mais comum (0–23). */
  topHour: number;
  otherArenas: number;
}

export interface YearRecapTournamentHighlight {
  id: string;
  name: string;
  city: string;
  /** 0 = janeiro; `null` sem data. */
  month: number | null;
  placement: number | null;
}

export interface YearRecapTournaments {
  count: number;
  cities: number;
  titles: number;
  podiums: number;
  sportCodes: string[];
  highlights: YearRecapTournamentHighlight[];
}

export interface YearRecapMatches {
  played: number;
  wins: number;
  losses: number;
  /** 0–100, arredondado. */
  winRate: number;
  bestStreak: number;
  setsWon: number;
  pointsFor: number;
  tightestSet: RecapSetInput | null;
}

export interface YearRecapPartner {
  uid: string;
  matches: number;
  wins: number;
  tournaments: number;
}

export interface YearRecapRival {
  uid: string;
  matches: number;
  wins: number;
  losses: number;
  /** Do mais antigo ao mais recente; `true` = vitória do atleta. */
  results: boolean[];
}

export interface YearRecapEvolution {
  sportCode: string;
  ratingStart: number;
  ratingEnd: number;
  delta: number;
  /** Rating ao longo do ano, já reduzido para caber no gráfico. */
  series: number[];
  levelFrom: string | null;
  levelTo: string | null;
  sandRankFrom: string | null;
  sandRankTo: string | null;
  rankingPoints: number | null;
}

export interface YearRecapStyle {
  code: YearRecapStyleCode;
  /** 0–100 cada. */
  consistency: number;
  competition: number;
  social: number;
}

export interface YearRecap {
  year: number;
  tier: YearRecapTier;
  time: YearRecapTime;
  arena: YearRecapArena | null;
  tournaments: YearRecapTournaments | null;
  matches: YearRecapMatches | null;
  partner: YearRecapPartner | null;
  rival: YearRecapRival | null;
  evolution: YearRecapEvolution | null;
  style: YearRecapStyle;
}

function minutesOf(hhmm: string): number | null {
  const m = /^(\d{2}):(\d{2})/.exec(hhmm);
  if (!m) return null;
  return Number(m[1]) * 60 + Number(m[2]);
}

/** Duração em minutos; fim antes do início = passou da meia-noite. */
export function bookingMinutes(booking: RecapBookingInput): number {
  const start = minutesOf(booking.startTime);
  const end = minutesOf(booking.endTime);
  if (start == null || end == null) return 0;
  return end > start ? end - start : end + MINUTES_PER_DAY - start;
}

/** Instante → `YYYY-MM-DD` na parede de São Paulo. */
export function saoPauloDateKey(ms: number): string {
  return new Date(ms - SAO_PAULO_OFFSET_MS).toISOString().slice(0, 10);
}

function monthOf(dateKey: string): number {
  return Number(dateKey.slice(5, 7)) - 1;
}

/** 0 = segunda … 6 = domingo. */
function weekdayOf(dateKey: string): number {
  const day = new Date(`${dateKey}T00:00:00Z`).getUTCDay();
  return (day + 6) % 7;
}

function inYear(dateKey: string, year: number): boolean {
  return dateKey.startsWith(`${year}-`);
}

function clampPercent(value: number): number {
  return Math.max(0, Math.min(100, Math.round(value)));
}

/** Índice do maior valor; empate fica com o primeiro. */
function indexOfMax(values: number[]): number {
  let best = 0;
  values.forEach((v, i) => {
    if (v > values[best]) best = i;
  });
  return best;
}

function buildTime(input: RecapInput, bookings: RecapBookingInput[], matches: RecapMatchInput[]): YearRecapTime {
  const minutesByMonth = new Array<number>(12).fill(0);
  const days = new Set<string>();
  let minutes = 0;
  for (const b of bookings) {
    const m = bookingMinutes(b);
    minutes += m;
    minutesByMonth[monthOf(b.dateKey)] += m;
    days.add(b.dateKey);
  }
  for (const match of matches) days.add(saoPauloDateKey(match.endedAtMs));
  const hoursByMonth = minutesByMonth.map((m) => Math.round(m / 60));
  return {
    hours: Math.round(minutes / 60),
    daysPlayed: days.size,
    bookings: bookings.length,
    peladas: input.peladas,
    classes: input.classes,
    hoursByMonth,
    peakMonth: minutes > 0 ? indexOfMax(minutesByMonth) : null,
  };
}

function buildArena(bookings: RecapBookingInput[]): YearRecapArena | null {
  const visitsByArena = new Map<string, {name: string; visits: number}>();
  const weekdayCounts = new Array<number>(7).fill(0);
  const hourCounts = new Array<number>(24).fill(0);
  for (const b of bookings) {
    if (!b.arenaId) continue;
    const entry = visitsByArena.get(b.arenaId) ?? {name: b.arenaName, visits: 0};
    visitsByArena.set(b.arenaId, {name: b.arenaName || entry.name, visits: entry.visits + 1});
    weekdayCounts[weekdayOf(b.dateKey)] += 1;
    const start = minutesOf(b.startTime);
    if (start != null) hourCounts[Math.floor(start / 60)] += 1;
  }
  let top: {arenaId: string; name: string; visits: number} | null = null;
  for (const [arenaId, entry] of visitsByArena) {
    if (!top || entry.visits > top.visits) top = {arenaId, ...entry};
  }
  if (!top || top.visits < MIN_ARENA_VISITS) return null;
  return {
    arenaId: top.arenaId,
    name: top.name,
    visits: top.visits,
    weekdayCounts,
    topWeekday: indexOfMax(weekdayCounts),
    topHour: indexOfMax(hourCounts),
    otherArenas: visitsByArena.size - 1,
  };
}

function buildTournaments(tournaments: RecapTournamentInput[]): YearRecapTournaments | null {
  if (tournaments.length === 0) return null;
  const cities = new Set(tournaments.map((t) => t.city.trim().toLowerCase()).filter(Boolean));
  const sportCodes = [...new Set(tournaments.map((t) => t.sportCode).filter((s): s is string => !!s))];
  const placed = tournaments.filter((t) => t.placement != null && t.placement <= PODIUM_LAST_PLACE);
  const highlights = [...tournaments]
    .sort((a, b) =>
      (a.placement ?? Number.MAX_SAFE_INTEGER) - (b.placement ?? Number.MAX_SAFE_INTEGER) ||
      (a.startAtMs ?? 0) - (b.startAtMs ?? 0))
    .slice(0, MAX_TOURNAMENT_HIGHLIGHTS)
    .map((t) => ({
      id: t.id,
      name: t.name,
      city: t.city,
      month: t.startAtMs == null ? null : monthOf(saoPauloDateKey(t.startAtMs)),
      placement: t.placement,
    }));
  return {
    count: tournaments.length,
    cities: cities.size,
    titles: tournaments.filter((t) => t.placement === 1).length,
    podiums: placed.length,
    sportCodes,
    highlights,
  };
}

function buildMatches(matches: RecapMatchInput[]): YearRecapMatches | null {
  if (matches.length === 0) return null;
  let wins = 0;
  let streak = 0;
  let bestStreak = 0;
  let setsWon = 0;
  let pointsFor = 0;
  let tightestSet: RecapSetInput | null = null;
  for (const match of matches) {
    if (match.won) {
      wins += 1;
      streak += 1;
      bestStreak = Math.max(bestStreak, streak);
    } else {
      streak = 0;
    }
    for (const set of match.sets) {
      if (set.mine > set.theirs) setsWon += 1;
      pointsFor += set.mine;
      if (!tightestSet || set.mine + set.theirs > tightestSet.mine + tightestSet.theirs) tightestSet = set;
    }
  }
  return {
    played: matches.length,
    wins,
    losses: matches.length - wins,
    winRate: clampPercent((wins / matches.length) * 100),
    bestStreak,
    setsWon,
    pointsFor,
    tightestSet,
  };
}

function buildPartner(matches: RecapMatchInput[]): YearRecapPartner | null {
  const byPartner = new Map<string, {matches: number; wins: number; tournaments: Set<string>}>();
  for (const match of matches) {
    for (const uid of match.partnerUids) {
      const entry = byPartner.get(uid) ?? {matches: 0, wins: 0, tournaments: new Set<string>()};
      entry.tournaments.add(match.tournamentId);
      byPartner.set(uid, {
        matches: entry.matches + 1,
        wins: entry.wins + (match.won ? 1 : 0),
        tournaments: entry.tournaments,
      });
    }
  }
  let top: YearRecapPartner | null = null;
  for (const [uid, entry] of byPartner) {
    if (!top || entry.matches > top.matches) {
      top = {uid, matches: entry.matches, wins: entry.wins, tournaments: entry.tournaments.size};
    }
  }
  return top && top.matches >= MIN_PARTNER_MATCHES ? top : null;
}

function buildRival(matches: RecapMatchInput[]): YearRecapRival | null {
  const byRival = new Map<string, boolean[]>();
  for (const match of matches) {
    for (const uid of match.opponentUids) {
      byRival.set(uid, [...(byRival.get(uid) ?? []), match.won]);
    }
  }
  let top: {uid: string; results: boolean[]} | null = null;
  for (const [uid, results] of byRival) {
    if (!top || results.length > top.results.length) top = {uid, results};
  }
  if (!top || top.results.length < MIN_RIVAL_MATCHES) return null;
  const wins = top.results.filter(Boolean).length;
  return {
    uid: top.uid,
    matches: top.results.length,
    wins,
    losses: top.results.length - wins,
    results: top.results,
  };
}

/** Reduz a série para no máximo `max` pontos, mantendo o primeiro e o último. */
export function downsampleSeries(values: number[], max: number): number[] {
  if (values.length <= max) return values;
  const step = (values.length - 1) / (max - 1);
  return Array.from({length: max}, (_, i) => values[Math.round(i * step)]);
}

function buildEvolution(input: RecapInput, matches: RecapMatchInput[]): YearRecapEvolution | null {
  const ratedBySport = new Map<string, RecapMatchInput[]>();
  for (const match of matches) {
    if (match.ratingPre == null || match.ratingPost == null) continue;
    ratedBySport.set(match.sportCode, [...(ratedBySport.get(match.sportCode) ?? []), match]);
  }
  let sportCode: string | null = null;
  let rated: RecapMatchInput[] = [];
  for (const [code, list] of ratedBySport) {
    if (list.length > rated.length) {
      sportCode = code;
      rated = list;
    }
  }
  if (!sportCode || rated.length < MIN_RATED_MATCHES) return null;
  const ratingStart = Math.round(rated[0].ratingPre as number);
  const ratingEnd = Math.round(rated[rated.length - 1].ratingPost as number);
  const series = [ratingStart, ...rated.map((m) => Math.round(m.ratingPost as number))];
  const levels = input.levelChanges
    .filter((c) => c.sportCode === sportCode)
    .sort((a, b) => a.atMs - b.atMs);
  const points = input.rankingPointsBySport[sportCode];
  return {
    sportCode,
    ratingStart,
    ratingEnd,
    delta: ratingEnd - ratingStart,
    series: downsampleSeries(series, MAX_RATING_SERIES_POINTS),
    levelFrom: levels.length > 0 ? levels[0].fromLevel : null,
    levelTo: levels.length > 0 ? levels[levels.length - 1].toLevel : null,
    sandRankFrom: input.sandRankFrom,
    sandRankTo: input.sandRankTo,
    rankingPoints: points == null ? null : points,
  };
}

const STYLE_PODIUMS = 3;
const STYLE_WIN_RATE = 70;
const STYLE_WIN_RATE_MIN_MATCHES = 10;
const STYLE_CITIES = 4;
const STYLE_DAYS = 60;
const STYLE_PARTNER_SHARE = 0.7;
const STYLE_PARTNER_MIN_MATCHES = 8;
const CONSISTENCY_FULL_DAYS = 100;
const COMPETITION_FULL_MATCHES = 50;
const SOCIAL_PELADA_WEIGHT = 3;
const SOCIAL_PARTNER_WEIGHT = 8;

function buildStyle(
  time: YearRecapTime,
  tournaments: YearRecapTournaments | null,
  matches: YearRecapMatches | null,
  partner: YearRecapPartner | null,
  distinctPartners: number,
): YearRecapStyle {
  const played = matches?.played ?? 0;
  let code: YearRecapStyleCode = "alma_da_resenha";
  if ((tournaments?.podiums ?? 0) >= STYLE_PODIUMS) {
    code = "colecionador_de_podios";
  } else if (played >= STYLE_WIN_RATE_MIN_MATCHES && (matches?.winRate ?? 0) >= STYLE_WIN_RATE) {
    code = "maquina_de_vitorias";
  } else if ((tournaments?.cities ?? 0) >= STYLE_CITIES) {
    code = "pe_na_estrada";
  } else if (time.daysPlayed >= STYLE_DAYS) {
    code = "rato_de_quadra";
  } else if (
    partner && played >= STYLE_PARTNER_MIN_MATCHES && partner.matches / played >= STYLE_PARTNER_SHARE
  ) {
    code = "dupla_fiel";
  }
  return {
    code,
    consistency: clampPercent((time.daysPlayed / CONSISTENCY_FULL_DAYS) * 100),
    competition: clampPercent((played / COMPETITION_FULL_MATCHES) * 100),
    social: clampPercent(time.peladas * SOCIAL_PELADA_WEIGHT + distinctPartners * SOCIAL_PARTNER_WEIGHT),
  };
}

export function buildYearRecap(input: RecapInput): YearRecap {
  const bookings = input.bookings.filter((b) => inYear(b.dateKey, input.year));
  const matches = input.matches
    .filter((m) => inYear(saoPauloDateKey(m.endedAtMs), input.year))
    .sort((a, b) => a.endedAtMs - b.endedAtMs);

  const time = buildTime(input, bookings, matches);
  const arena = buildArena(bookings);
  const tournaments = buildTournaments(input.tournaments);
  const matchStats = buildMatches(matches);
  const partner = buildPartner(matches);
  const rival = buildRival(matches);
  const evolution = buildEvolution(input, matches);
  const distinctPartners = new Set(matches.flatMap((m) => m.partnerUids)).size;
  const style = buildStyle(time, tournaments, matchStats, partner, distinctPartners);

  const sections = [arena, tournaments, matchStats, partner, rival, evolution].filter((s) => s != null).length;
  const hasActivity = time.daysPlayed > 0 || tournaments != null;
  const tier: YearRecapTier = !hasActivity ? "empty" : sections >= FULL_TIER_MIN_SECTIONS ? "full" : "light";

  return {
    year: input.year,
    tier,
    time,
    arena,
    tournaments,
    matches: matchStats,
    partner,
    rival,
    evolution,
    style,
  };
}
