import type {Firestore} from "firebase-admin/firestore";
import {isPaidActiveInscription} from "./benefits-club-eligibility";
import {normalizeCity} from "./blog-push";
import {artifactsInscriptionsPath} from "./firebase-paths";
import {isTournamentProfileReady} from "./athlete-tournament-access";
import {normalizeAthleteGenderBucket} from "./tournament-registration-pix-helpers";
import {isAutoRequirement, type RaffleRequirement} from "./raffle-model";

/**
 * Requisitos automáticos do sorteio nexaGO: o que o servidor sabe do atleta e a
 * régua de cada requisito. Função pura (`evaluateRequirement`) separada do I/O
 * (`loadAthleteFacts`) para o teste não precisar de Firestore.
 */

type Raw = Record<string, unknown>;

export interface AthleteFacts {
  user: Raw | null;
  accountCreatedMs: number | null;
  /** Torneios distintos com inscrição paga e fora da lista de espera. */
  paidTournaments: number;
  /** Reservas de quadra que valeram (sem canceladas, expiradas, recusadas, estornadas). */
  bookings: number;
}

export interface RequirementCheck {
  requirementId: string;
  /** `null` = requisito declarado: quem responde é o atleta. */
  met: boolean | null;
  /** Ex.: "1 de 2 torneios". */
  progress: string | null;
}

/** Status de reserva que não conta como reserva feita. */
const VOID_BOOKING_STATUSES = new Set([
  "canceled",
  "cancelled",
  "expired",
  "rejected",
  "refunded",
  "pending_payment",
]);

const str = (v: unknown): string => (typeof v === "string" ? v.trim() : "");

function sportsOf(user: Raw): string[] {
  const onboarding = user["sportOnboarding"];
  const out = new Set<string>();
  if (onboarding && typeof onboarding === "object") {
    const levels = (onboarding as Raw)["levelsBySport"];
    if (levels && typeof levels === "object") {
      for (const [sport, level] of Object.entries(levels as Raw)) if (str(level)) out.add(sport);
    }
    const primary = str((onboarding as Raw)["primarySportId"]);
    if (primary) out.add(primary);
  }
  return [...out];
}

/** "Goiânia · GO" (legado) ou `city` + `state` separados. */
function locationOf(user: Raw): {city: string; state: string} {
  const cityRaw = str(user["city"]);
  let state = str(user["state"]).toUpperCase();
  let city = cityRaw;
  const dot = cityRaw.indexOf("·");
  if (dot > 0) {
    city = cityRaw.slice(0, dot).trim();
    if (!state) state = cityRaw.slice(dot + 1).trim().toUpperCase();
  }
  return {city, state};
}

const plural = (n: number, one: string, many: string): string => `${n} ${n === 1 ? one : many}`;

function counted(have: number, min: number, one: string, many: string): {met: boolean; progress: string} {
  return {met: have >= min, progress: `${Math.min(have, min)} de ${plural(min, one, many)}`};
}

export function evaluateRequirement(req: RaffleRequirement, facts: AthleteFacts): RequirementCheck {
  const none = {requirementId: req.id, progress: null};
  if (!isAutoRequirement(req.kind)) return {...none, met: null};
  const user = facts.user ?? {};
  switch (req.kind) {
  case "profile_complete":
    return {...none, met: facts.user != null && isTournamentProfileReady(user)};
  case "phone_verified":
    return {...none, met: user["phoneVerified"] === true};
  case "sport": {
    const mine = sportsOf(user);
    return {...none, met: (req.sports ?? []).some((code) => mine.includes(code))};
  }
  case "location": {
    const {city, state} = locationOf(user);
    const stateOk = !!req.state && state === req.state;
    const cityOk = !req.city || normalizeCity(city) === normalizeCity(req.city);
    return {...none, met: stateOk && cityOk};
  }
  case "min_tournaments":
    return {requirementId: req.id, ...counted(facts.paidTournaments, req.min ?? 1, "torneio", "torneios")};
  case "min_bookings":
    return {requirementId: req.id, ...counted(facts.bookings, req.min ?? 1, "reserva", "reservas")};
  case "gender": {
    const gender = normalizeAthleteGenderBucket(str(user["gender"]));
    return {...none, met: req.gender != null && gender === req.gender};
  }
  case "account_before":
    return {
      ...none,
      met: facts.accountCreatedMs != null && req.before != null && facts.accountCreatedMs <= req.before.toMillis(),
    };
  default:
    return {...none, met: null};
  }
}

export function evaluateAll(requirements: readonly RaffleRequirement[], facts: AthleteFacts): RequirementCheck[] {
  return requirements.map((req) => evaluateRequirement(req, facts));
}

/** Ids dos automáticos que não passaram. */
export function unmetAutomatic(checks: readonly RequirementCheck[]): string[] {
  return checks.filter((c) => c.met === false).map((c) => c.requirementId);
}

/** Conta torneios distintos com inscrição paga em que o uid aparece. */
export function countPaidTournaments(inscriptions: readonly Raw[]): number {
  const ids = new Set<string>();
  for (const d of inscriptions) {
    const tournamentId = str(d["tournamentId"]);
    if (tournamentId && isPaidActiveInscription(d)) ids.add(tournamentId);
  }
  return ids.size;
}

export function countValidBookings(bookings: readonly Raw[]): number {
  return bookings.filter((b) => !VOID_BOOKING_STATUSES.has(str(b["status"]))).length;
}

/**
 * Carrega só o que os requisitos pedem: sem requisito de torneio, nenhuma consulta de
 * inscrição; sem requisito de reserva, nenhuma de reserva.
 */
export async function loadAthleteFacts(
  db: Firestore,
  uid: string,
  requirements: readonly RaffleRequirement[],
  accountCreatedMs: number | null,
): Promise<AthleteFacts> {
  const kinds = new Set(requirements.map((r) => r.kind));
  const [userSnap, inscriptions, bookings] = await Promise.all([
    db.collection("users").doc(uid).get(),
    kinds.has("min_tournaments") ?
      db.collection(artifactsInscriptionsPath()).where("participantUids", "array-contains", uid).get() :
      null,
    kinds.has("min_bookings") ?
      db.collection("arenaBookings").where("athleteId", "==", uid).get() :
      null,
  ]);
  return {
    user: userSnap.exists ? (userSnap.data() as Raw) : null,
    accountCreatedMs,
    paidTournaments: inscriptions ? countPaidTournaments(inscriptions.docs.map((d) => d.data())) : 0,
    bookings: bookings ? countValidBookings(bookings.docs.map((d) => d.data())) : 0,
  };
}
