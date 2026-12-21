import type {DocumentReference, DocumentSnapshot, Firestore, Transaction} from "firebase-admin/firestore";
import {FieldValue} from "firebase-admin/firestore";
import {athleteFingerprint, type AthleteFingerprint, isSameAthlete} from "./athlete-twin-accounts";
import {checkVoteTarget, resolvePhoneLock, voterGate, voteWeight} from "./tournament-voting-logic";
import {loadCategoryCandidates, votingPaths} from "./tournament-voting-data";
import {isActivePhase, parseVotingConfig, votingError} from "./tournament-voting-ops";

/**
 * Voto do destaque: um ballot por conta e categoria, trocável até fechar; um
 * voto por celular (`phoneIdentityKey`) por categoria. Ballot e trava gravados
 * numa transação que relê a fase: voto depois de `closed` não entra.
 */

export type CastVoteInput = {
  voterUid: string;
  tournamentId: string;
  categoryId: string;
  candidateUid: string;
};

const TARGET_MESSAGES = {
  not_candidate: "Este atleta não concorre nesta categoria.",
  self_vote: "Você não pode votar em si mesmo.",
  teammate_vote: "Você não pode votar em quem joga na sua equipe.",
} as const;

function assertVotingOpen(snap: DocumentSnapshot): void {
  const phase = snap.get("phase");
  if (!snap.exists || phase === "cancelled") {
    throw votingError("voting_disabled", "Esta categoria não tem votação.");
  }
  if (!isActivePhase(phase)) throw votingError("voting_closed", "A votação não está aberta.");
}

type LockPlan =
  | {kind: "none"}
  | {kind: "claim"; lockRef: DocumentReference}
  | {kind: "takeover"; lockRef: DocumentReference; previousBallotRef: DocumentReference | null};

/**
 * Sem telefone: vota pela conta, sem trava. Trava de outra conta com nascimento
 * diferente (pai e filho no mesmo número): vota sem tocar na trava (ruling T4-c).
 * O "confirmado" de quem segura a trava considera o SMS confirmado depois do voto.
 * No takeover, o ballot do antigo dono só é apagado se ainda for deste celular:
 * se ele votou de novo por outro número, só a trava muda de dono.
 */
async function planPhoneLock(
  tx: Transaction,
  db: Firestore,
  input: CastVoteInput,
  voter: AthleteFingerprint,
  verified: boolean,
): Promise<LockPlan> {
  const {phoneKey} = voter;
  if (!phoneKey) return {kind: "none"};
  const paths = votingPaths(input.tournamentId);
  const lockRef = db.doc(paths.phoneLock(input.categoryId, phoneKey));
  const lockSnap = await tx.get(lockRef);
  const holderUid = lockSnap.exists ? String(lockSnap.get("voterUid") ?? "") : "";
  if (!holderUid || holderUid === input.voterUid) return {kind: "claim", lockRef};

  const holderData = (await tx.get(db.doc(`users/${holderUid}`))).data();
  const holder = {...athleteFingerprint(holderData), phoneKey};
  if (!isSameAthlete(voter, holder)) return {kind: "none"};

  const decision = resolvePhoneLock(
    {voterUid: holderUid, verified: lockSnap.get("verified") === true || holderData?.phoneVerified === true},
    {voterUid: input.voterUid, verified},
  );
  if (decision === "reject") throw votingError("phone_taken", "Este celular já votou nesta categoria.");
  if (decision === "takeover") {
    const previousBallotRef = db.doc(paths.ballot(input.categoryId, holderUid));
    const previous = await tx.get(previousBallotRef);
    const samePhone = previous.exists && previous.get("phoneKey") === phoneKey;
    return {kind: "takeover", lockRef, previousBallotRef: samePhone ? previousBallotRef : null};
  }
  return {kind: "claim", lockRef};
}

/** Trava do número antigo, se o voto contado do eleitor mudou de celular e ela ainda é dele. */
async function ownStaleLock(
  tx: Transaction,
  db: Firestore,
  input: CastVoteInput,
  previousKey: string,
  currentKey: string,
): Promise<DocumentReference | null> {
  if (!previousKey || previousKey === currentKey) return null;
  const ref = db.doc(votingPaths(input.tournamentId).phoneLock(input.categoryId, previousKey));
  const snap = await tx.get(ref);
  return snap.exists && snap.get("voterUid") === input.voterUid ? ref : null;
}

export async function castVote(
  db: Firestore,
  projectId: string,
  input: CastVoteInput,
  accountCreatedMs: (uid: string) => Promise<number | null>,
): Promise<{status: "counted" | "pending_phone"; weight: 1 | 3}> {
  const {voterUid, tournamentId, categoryId, candidateUid} = input;
  const paths = votingPaths(tournamentId);
  const standingsRef = db.doc(paths.standings(categoryId));
  const [standingsSnap, configSnap, userSnap] = await Promise.all([
    standingsRef.get(),
    db.doc(paths.config).get(),
    db.doc(`users/${voterUid}`).get(),
  ]);
  assertVotingOpen(standingsSnap);

  const candidates = await loadCategoryCandidates(db, projectId, tournamentId, categoryId);
  const target = checkVoteTarget(voterUid, candidateUid, candidates);
  if (!target.ok) throw votingError(target.reason, TARGET_MESSAGES[target.reason]);
  const weight = voteWeight(voterUid, candidates);

  const user = userSnap.data() ?? {};
  const verified = user.phoneVerified === true;
  const firstOpenedAtMs = parseVotingConfig(configSnap.data()).firstOpenedAt?.toMillis() ?? null;
  const createdMs = await accountCreatedMs(voterUid);
  const pendingPhone = voterGate({accountCreatedMs: createdMs, firstOpenedAtMs, phoneVerified: verified}) === "needs_phone";
  // Ruling T4-d: criação desconhecida conta como conta nova.
  const newAccount = firstOpenedAtMs !== null && (createdMs === null || createdMs > firstOpenedAtMs);
  const fingerprint = athleteFingerprint(user);

  const ballotRef = db.doc(paths.ballot(categoryId, voterUid));
  return db.runTransaction(async (tx) => {
    assertVotingOpen(await tx.get(standingsRef));
    const existing = await tx.get(ballotRef);
    const existingCounted = existing.exists && existing.get("pendingPhone") !== true;
    // Voto que já conta nunca volta a pendente: o re-voto que daria pendente
    // não grava nada (nem a troca de candidato) e devolve o voto atual.
    if (pendingPhone && existingCounted) {
      return {status: "counted" as const, weight: existing.get("weight") === 3 ? 3 as const : 1 as const};
    }
    // Ruling T4-e: voto pendente de SMS não pega nem confere a trava; ela só
    // entra quando o voto conta (inclusive no re-voto depois de confirmar).
    const plan: LockPlan = pendingPhone ?
      {kind: "none"} :
      await planPhoneLock(tx, db, input, fingerprint, verified);
    const staleLockRef = existingCounted ?
      await ownStaleLock(tx, db, input, String(existing.get("phoneKey") ?? ""), fingerprint.phoneKey) : null;

    if (staleLockRef) tx.delete(staleLockRef);
    if (plan.kind === "takeover" && plan.previousBallotRef) tx.delete(plan.previousBallotRef);
    if (plan.kind !== "none") tx.set(plan.lockRef, {voterUid, verified});
    tx.set(ballotRef, {
      categoryId,
      voterUid,
      candidateUid,
      weight,
      phoneKey: fingerprint.phoneKey,
      pendingPhone,
      newAccount,
      createdAt: existing.exists ? existing.get("createdAt") : FieldValue.serverTimestamp(),
      updatedAt: FieldValue.serverTimestamp(),
    });
    return {status: pendingPhone ? "pending_phone" as const : "counted" as const, weight};
  });
}
