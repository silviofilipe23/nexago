/**
 * Ranking Escada: endpoints.
 *
 * Duas callables com `action` (organizador e atleta) e um agendado, em vez de
 * ~20 callables: menos endpoints para deployar e para a cota de CPU do deploy
 * completo. Os `*Core` ficam testáveis com o Firestore fake.
 */
import {onCall, HttpsError} from "firebase-functions/v2/https";
import {onSchedule} from "firebase-functions/v2/scheduler";
import {getFirestore, type Firestore} from "firebase-admin/firestore";
import {hasRoleInClaims, isSuperAdminClaim} from "../auth-roles";
import {CLIENT_FACING_REGIONS} from "../function-regions";
import {
  answerProposalCore,
  contestResultCore,
  fixDateCore,
  groupContactsCore,
  joinLadderCore,
  proposeDateCore,
  reportResultCore,
  reportTiebreakCore,
} from "./ladder-athlete";
import {DEFAULT_LADDER_TIMEZONE} from "./ladder-calendar";
import type {Data} from "./ladder-model";
import {deliverLadderNotifications, type LadderNotification} from "./ladder-notify";
import {
  closeRoundAction,
  createLadderCore,
  importEntriesCore,
  listInvitesCore,
  markPaidCore,
  organizerFixDateCore,
  organizerSetResultCore,
  publishFirstRoundAction,
  remindSchedulerCore,
  removeEntryCore,
  setCategoryCore,
  setManualOrderCore,
  setWalkoverCore,
  updateLadderCore,
  type Claims,
} from "./ladder-organizer";
import {sweepAllLadders} from "./ladder-sweeper";

interface ActionOutcome {
  readonly result: Data;
  readonly notifications: readonly LadderNotification[];
}

type OrganizerHandler = (db: Firestore, uid: string, claims: Claims, input: Data, nowMs: number) => Promise<ActionOutcome>;
type AthleteHandler = (db: Firestore, uid: string, claims: Claims, input: Data, nowMs: number) => Promise<ActionOutcome>;

export const ORGANIZER_ACTIONS: Readonly<Record<string, OrganizerHandler>> = {
  create: createLadderCore,
  update: updateLadderCore,
  importEntries: importEntriesCore,
  listInvites: (db, uid, claims, input) => listInvitesCore(db, uid, claims, input),
  setCategory: (db, uid, claims, input) => setCategoryCore(db, uid, claims, input),
  markPaid: markPaidCore,
  removeEntry: removeEntryCore,
  publishFirstRound: publishFirstRoundAction,
  closeRound: closeRoundAction,
  setResult: organizerSetResultCore,
  setManualOrder: (db, uid, claims, input) => setManualOrderCore(db, uid, claims, input),
  setWalkover: (db, uid, claims, input) => setWalkoverCore(db, uid, claims, input),
  fixDate: (db, uid, claims, input) => organizerFixDateCore(db, uid, claims, input),
  remindScheduler: remindSchedulerCore,
};

export const ATHLETE_ACTIONS: Readonly<Record<string, AthleteHandler>> = {
  join: (db, uid, _claims, input, nowMs) => joinLadderCore(db, uid, input, nowMs),
  proposeDate: (db, uid, _claims, input, nowMs) => proposeDateCore(db, uid, input, nowMs),
  answerProposal: (db, uid, _claims, input) => answerProposalCore(db, uid, input),
  fixDate: (db, uid, _claims, input, nowMs) => fixDateCore(db, uid, input, nowMs),
  reportResult: (db, uid, _claims, input, nowMs) => reportResultCore(db, uid, input, nowMs),
  contestResult: (db, uid, _claims, input, nowMs) => contestResultCore(db, uid, input, nowMs),
  reportTiebreak: (db, uid, _claims, input) => reportTiebreakCore(db, uid, input),
  groupContacts: (db, uid, claims, input) => groupContactsCore(db, uid, input,
    (ladder) => ladder.managerId === uid || isSuperAdminClaim(claims) || hasRoleInClaims(claims, "admin")),
};

export async function dispatchLadderAction(
  table: Readonly<Record<string, OrganizerHandler | AthleteHandler>>,
  db: Firestore,
  uid: string | undefined,
  claims: Claims,
  raw: unknown,
  nowMs: number,
): Promise<ActionOutcome> {
  if (!uid) throw new HttpsError("unauthenticated", "Faça login para continuar.");
  const input = (raw && typeof raw === "object" ? raw : {}) as Data;
  const action = typeof input.action === "string" ? input.action : "";
  const handler = Object.prototype.hasOwnProperty.call(table, action) ? table[action] : undefined;
  if (!handler) throw new HttpsError("invalid-argument", "Ação desconhecida.");
  return handler(db, uid, claims, input, nowMs);
}

export const ladderOrganizerAction = onCall({region: CLIENT_FACING_REGIONS}, async (request) => {
  const outcome = await dispatchLadderAction(ORGANIZER_ACTIONS, getFirestore(), request.auth?.uid,
    request.auth?.token as Claims, request.data, Date.now());
  await deliverLadderNotifications(outcome.notifications);
  return outcome.result;
});

export const ladderAthleteAction = onCall({region: CLIENT_FACING_REGIONS}, async (request) => {
  const outcome = await dispatchLadderAction(ATHLETE_ACTIONS, getFirestore(), request.auth?.uid,
    request.auth?.token as Claims, request.data, Date.now());
  await deliverLadderNotifications(outcome.notifications);
  return outcome.result;
});

export const ladderDeadlineSweeper = onSchedule(
  {schedule: "every 15 minutes", timeZone: DEFAULT_LADDER_TIMEZONE},
  async () => {
    const notifications = await sweepAllLadders(getFirestore(), Date.now());
    await deliverLadderNotifications(notifications);
  },
);
