import {randomInt} from "node:crypto";
import {getAuth} from "firebase-admin/auth";
import {
  FieldValue,
  getFirestore,
  Timestamp,
  type DocumentReference,
  type Firestore,
  type Transaction,
} from "firebase-admin/firestore";
import {HttpsError, onCall, type CallableRequest} from "firebase-functions/v2/https";
import * as logger from "firebase-functions/logger";
import {callerCanAccessBackoffice} from "./auth-roles";
import {CLIENT_FACING_REGIONS} from "./function-regions";
import {artifactsRafflesPath} from "./firebase-paths";
import {deliverNotificationToUser} from "./notification-delivery";
import {isObj} from "./prize-draw-input";
import {resolveProfilePhotoUrl} from "./profile-completion-shared";
import {runWeightedDraw, resolveWinner, type DrawCandidate} from "./raffle-draw";
import {evaluateAll, loadAthleteFacts, unmetAutomatic, type RequirementCheck} from "./raffle-eligibility";
import {hasAppInstalled, loadEveryoneCandidates} from "./raffle-everyone";
import {isProfileComplete} from "./athlete-base-model";
import {
  parseCancelReason,
  parseJoinInput,
  parseRaffleId,
  parseRaffleInput,
  parseResolveWinnerInput,
} from "./raffle-input";
import {appendRaffleLog, entriesDigest, type RaffleLogDraft} from "./raffle-log";
import {applyRaffleEdit, canDraw, joinGate, newRaffleDoc} from "./raffle-logic";
import {applySelection, planSelection} from "./raffle-selected";
import {
  APP_INSTALLED_CHECK_ID,
  entryModeOf,
  INSTAGRAM_REQUIREMENT_KINDS,
  isAutoRequirement,
  publicNameOf,
  ticketsFor,
  type DeclaredRequirementKind,
  type RaffleDoc,
  type RaffleEntry,
  type RaffleWinner,
} from "./raffle-model";
import {athleteDisplayName} from "./tournament-spot-pass-grant";

/**
 * Sorteio nexaGO para atletas — as callables. Contrato em
 * `docs/superpowers/specs/2026-12-08-sorteio-nexago-atletas-design.md`.
 *
 * Decisões em `raffle-logic.ts`, `raffle-draw.ts` e `raffle-eligibility.ts`; aqui
 * ficam I/O, transações, o acaso (`crypto.randomInt`) e os pushes. O cliente nunca
 * sorteia nem escreve nos documentos do sorteio.
 */

export const RAFFLE_WON_PUSH_TYPE = "raffle_won";

const OPTS = {region: CLIENT_FACING_REGIONS};
const PUSH_BATCH = 20;
// Link divulgado em grupo: muita gente entra ao mesmo tempo e toda entrada mexe no doc.
const JOIN_MAX_ATTEMPTS = 12;
const ID_ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789";
const REF_ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";

type Raw = Record<string, unknown>;

const cryptoIndex = (max: number): number => (max <= 1 ? 0 : randomInt(max));
const randomString = (alphabet: string, length: number): string =>
  Array.from({length}, () => alphabet[randomInt(alphabet.length)]).join("");
const newRaffleId = (): string => randomString(ID_ALPHABET, 10);
const newItemId = (): string => randomString(ID_ALPHABET, 12);

const raffleRef = (db: Firestore, raffleId: string): DocumentReference =>
  db.collection(artifactsRafflesPath()).doc(raffleId);
const entryRef = (db: Firestore, raffleId: string, uid: string): DocumentReference =>
  raffleRef(db, raffleId).collection("entries").doc(uid);

const dataOf = (request: CallableRequest): Raw => (isObj(request.data) ? request.data : {});

function requireUid(request: CallableRequest): string {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError("unauthenticated", "Faça login para continuar.");
  return uid;
}

const precondition = (message: string, details?: Raw): HttpsError =>
  new HttpsError("failed-precondition", message, details);

async function assertRaffleAdmin(request: CallableRequest): Promise<string> {
  const uid = requireUid(request);
  let caller;
  try {
    caller = await getAuth().getUser(uid);
  } catch (err: unknown) {
    if ((err as {code?: string})?.code === "auth/user-not-found") {
      throw new HttpsError("unauthenticated", "Sua sessão expirou. Entre novamente para continuar.");
    }
    throw err;
  }
  if (!callerCanAccessBackoffice(caller)) {
    throw new HttpsError("permission-denied", "Apenas a equipe nexaGO pode gerenciar sorteios.");
  }
  return uid;
}

async function readRaffle(ref: DocumentReference, tx?: Transaction): Promise<RaffleDoc> {
  const snap = tx ? await tx.get(ref) : await ref.get();
  if (!snap.exists) throw new HttpsError("not-found", "Sorteio não encontrado.");
  return snap.data() as RaffleDoc;
}

function withLog(doc: RaffleDoc, drafts: RaffleLogDraft[]): Pick<RaffleDoc, "log" | "headHash"> {
  const log = appendRaffleLog(doc.log, doc.genesisHash, drafts);
  return {log, headHash: log[log.length - 1]?.hash ?? doc.genesisHash};
}

const draft = (kind: RaffleLogDraft["kind"], at: Timestamp, over: Partial<RaffleLogDraft> = {}): RaffleLogDraft => ({
  kind,
  at,
  uid: null,
  prizeId: null,
  detail: null,
  ...over,
});

async function accountCreatedMs(uid: string): Promise<number | null> {
  try {
    const user = await getAuth().getUser(uid);
    const ms = Date.parse(user.metadata.creationTime);
    return Number.isFinite(ms) ? ms : null;
  } catch {
    return null;
  }
}

async function checksFor(db: Firestore, doc: RaffleDoc, uid: string) {
  const needsAuthDate = doc.requirements.some((r) => r.kind === "account_before");
  const createdMs = needsAuthDate ? await accountCreatedMs(uid) : null;
  const facts = await loadAthleteFacts(db, uid, doc.requirements, createdMs);
  return {facts, checks: evaluateAll(doc.requirements, facts)};
}

function entryForClient(entry: RaffleEntry | null): Raw | null {
  if (!entry) return null;
  return {
    ...entry,
    declarations: Object.fromEntries(Object.entries(entry.declarations ?? {}).map(([k, v]) => [k, v.toMillis()])),
    createdAt: entry.createdAt.toMillis(),
    updatedAt: entry.updatedAt.toMillis(),
  };
}

function raffleLinks(raffleId: string): Record<string, string> {
  return {raffleId, url: `/sorteios/${raffleId}`, webUrl: `/sorteios/${raffleId}`};
}

async function notifyWinners(doc: RaffleDoc, winners: readonly RaffleWinner[]): Promise<void> {
  for (let i = 0; i < winners.length; i += PUSH_BATCH) {
    const batch = winners.slice(i, i + PUSH_BATCH);
    await Promise.all(batch.map(async (w) => {
      const prize = doc.prizes.find((p) => p.id === w.prizeId)?.name ?? "o prêmio";
      try {
        await deliverNotificationToUser({
          userId: w.uid,
          title: "Você ganhou o sorteio nexaGO!",
          body: (w.luckyNumber == null ?
            `Você foi sorteado e levou ${prize}. ` :
            `Seu número ${String(w.luckyNumber).padStart(4, "0")} levou ${prize}. `) +
            "A equipe vai chamar você no WhatsApp para combinar a entrega.",
          type: RAFFLE_WON_PUSH_TYPE,
          data: raffleLinks(doc.id),
        });
      } catch (err: unknown) {
        logger.error("raffle_won push falhou", {raffleId: doc.id, uid: w.uid, err});
      }
    }));
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Equipe nexaGO (backoffice)
// ─────────────────────────────────────────────────────────────────────────────

export const upsertRaffle = onCall(OPTS, async (request) => {
  const adminUid = await assertRaffleAdmin(request);
  const input = parseRaffleInput(request.data);
  const db = getFirestore();
  const now = Timestamp.now();
  const newRefCode = () => randomString(REF_ALPHABET, 6);
  if (input.raffleId === null) {
    const id = newRaffleId();
    if (input.closesAtMs <= now.toMillis()) throw precondition("O fim das inscrições precisa ser no futuro.");
    const ref = raffleRef(db, id);
    const plan = input.participantUids ? await planSelection(ref, input.participantUids) : null;
    await ref.create(newRaffleDoc(id, input, now, newItemId));
    if (plan) await applySelection({db, raffleRef: ref, plan, addedBy: adminUid, newRefCode});
    return {raffleId: id};
  }
  const ref = raffleRef(db, input.raffleId);
  // Atletas escolhidos: a lista inteira chega a cada save. Rascunho que deixa de ser `selected`
  // apaga as entradas da escolha (no rascunho não há inscrição de atleta).
  const before = await readRaffle(ref);
  const wanted = input.participantUids ?? (entryModeOf(before) === "selected" ? [] : null);
  const plan = wanted ? await planSelection(ref, wanted) : null;
  await db.runTransaction(async (tx) => {
    const doc = await readRaffle(ref, tx);
    const result = applyRaffleEdit(doc, input, now, newItemId);
    if ("error" in result) throw precondition(result.error);
    tx.set(ref, result.doc);
  });
  if (plan) await applySelection({db, raffleRef: ref, plan, addedBy: adminUid, newRefCode});
  return {raffleId: input.raffleId};
});

export const publishRaffle = onCall(OPTS, async (request) => {
  await assertRaffleAdmin(request);
  const raffleId = parseRaffleId(dataOf(request)["raffleId"]);
  const db = getFirestore();
  const ref = raffleRef(db, raffleId);
  return db.runTransaction(async (tx) => {
    const doc = await readRaffle(ref, tx);
    const now = Timestamp.now();
    if (doc.status !== "draft") throw precondition("Só rascunho pode ser publicado.");
    if (doc.closesAt.toMillis() <= now.toMillis()) throw precondition("O fim das inscrições já passou. Ajuste a data.");
    if (doc.prizes.length === 0) throw precondition("Cadastre ao menos um prêmio.");
    if (entryModeOf(doc) === "selected" && doc.entrantCount === 0) {
      throw precondition("Escolha ao menos um atleta para participar.");
    }
    tx.update(ref, {status: "open", publishedAt: now, updatedAt: now, ...withLog(doc, [draft("published", now)])});
    return {ok: true};
  });
});

export const closeRaffle = onCall(OPTS, async (request) => {
  await assertRaffleAdmin(request);
  const raffleId = parseRaffleId(dataOf(request)["raffleId"]);
  const db = getFirestore();
  const ref = raffleRef(db, raffleId);
  return db.runTransaction(async (tx) => {
    const doc = await readRaffle(ref, tx);
    if (doc.status !== "open") throw precondition("Só um sorteio aberto pode ser encerrado.");
    const now = Timestamp.now();
    tx.update(ref, {status: "closed", closedAt: now, updatedAt: now, ...withLog(doc, [draft("closed", now)])});
    return {ok: true};
  });
});

export const cancelRaffle = onCall(OPTS, async (request) => {
  await assertRaffleAdmin(request);
  const data = dataOf(request);
  const raffleId = parseRaffleId(data["raffleId"]);
  const reason = parseCancelReason(data["reason"]);
  const db = getFirestore();
  const ref = raffleRef(db, raffleId);
  return db.runTransaction(async (tx) => {
    const doc = await readRaffle(ref, tx);
    if (doc.status === "drawn" || doc.status === "cancelled") {
      throw precondition("Este sorteio não pode mais ser cancelado.");
    }
    const now = Timestamp.now();
    tx.update(ref, {
      status: "cancelled",
      cancelledAt: now,
      cancelReason: reason,
      updatedAt: now,
      ...withLog(doc, [draft("cancelled", now, {detail: reason})]),
    });
    return {ok: true};
  });
});

export const drawRaffle = onCall({...OPTS, timeoutSeconds: 300, memory: "512MiB"}, async (request) => {
  await assertRaffleAdmin(request);
  const raffleId = parseRaffleId(dataOf(request)["raffleId"]);
  const db = getFirestore();
  const ref = raffleRef(db, raffleId);
  const doc = await readRaffle(ref);
  if (!canDraw(doc, Date.now())) {
    throw precondition(doc.status === "open" ?
      "As inscrições ainda estão abertas. Encerre antes de sortear." :
      "Este sorteio não pode ser sorteado.");
  }

  const mode = entryModeOf(doc);
  const everyone = mode === "everyone";
  // `selected` sorteia entre as entradas, como a inscrição: cada escolhido tem a sua.
  const candidates = everyone ?
    await loadEveryoneCandidates(doc.requirements) :
    await signupCandidates(ref);
  if (candidates.length === 0) {
    throw precondition(everyone ?
      "Nenhum atleta ativo com o app instalado cumpre os requisitos." :
      mode === "selected" ? "Nenhum atleta foi escolhido para este sorteio." : "Ninguém entrou neste sorteio.");
  }
  const hasAuto = doc.requirements.some((r) => isAutoRequirement(r.kind));
  const outcome = await runWeightedDraw({
    candidates,
    prizes: doc.prizes,
    alternates: doc.alternates,
    randomIndex: cryptoIndex,
    isStillEligible: async (c) => {
      if (!hasAuto) return true;
      const {checks} = await checksFor(db, doc, c.uid);
      return unmetAutomatic(checks).length === 0;
    },
  });

  const now = Timestamp.now();
  const final = await db.runTransaction(async (tx) => {
    const current = await readRaffle(ref, tx);
    if (!canDraw(current, Date.now())) throw precondition("O sorteio mudou enquanto era feito. Recarregue.");
    if (!everyone && current.entrantCount !== doc.entrantCount) {
      throw new HttpsError("aborted", "Entrou gente nova durante o sorteio. Tente de novo.");
    }
    const drafts: RaffleLogDraft[] = [];
    if (current.status === "open") drafts.push(draft("closed", now));
    for (const s of outcome.skipped) drafts.push(draft("skipped", now, {uid: s.uid, detail: "requisito não cumprido"}));
    for (const w of outcome.winners) drafts.push(draft("drawn", now, {uid: w.uid, prizeId: w.prizeId, detail: "ganhador"}));
    outcome.alternates.forEach((a, i) => drafts.push(draft("drawn", now, {uid: a.uid, detail: `suplente ${i + 1}`})));
    tx.update(ref, {
      status: "drawn",
      closedAt: current.closedAt ?? now,
      drawnAt: now,
      updatedAt: now,
      winners: outcome.winners,
      alternatesList: outcome.alternates,
      drawProof: {
        entriesDigest: entriesDigest(candidates),
        entrantCount: candidates.length,
        ticketCount: candidates.reduce((sum, c) => sum + c.tickets, 0),
      },
      ...withLog(current, drafts),
    });
    return current;
  });

  await notifyWinners(final, outcome.winners);
  return {
    winners: outcome.winners.map((w) => ({...w, resolvedAt: null})),
    alternates: outcome.alternates,
    skipped: outcome.skipped.length,
  };
});

async function signupCandidates(ref: DocumentReference): Promise<DrawCandidate[]> {
  const entriesSnap = await ref.collection("entries").get();
  return entriesSnap.docs.map((d) => {
    const e = d.data() as RaffleEntry;
    return {
      uid: e.uid,
      publicName: e.publicName,
      photoUrl: e.photoUrl,
      luckyNumber: e.luckyNumber,
      tickets: Math.max(1, e.tickets),
    };
  });
}

export const resolveRaffleWinner = onCall(OPTS, async (request) => {
  await assertRaffleAdmin(request);
  const input = parseResolveWinnerInput(request.data);
  const db = getFirestore();
  const ref = raffleRef(db, input.raffleId);
  const now = Timestamp.now();
  const {doc, promoted} = await db.runTransaction(async (tx) => {
    const current = await readRaffle(ref, tx);
    if (current.status !== "drawn") throw precondition("O sorteio ainda não foi feito.");
    const result = resolveWinner({
      winners: current.winners,
      alternatesList: current.alternatesList,
      slot: input.slot,
      outcome: input.outcome,
      reason: input.reason,
      now,
    });
    if (!result.ok) {
      throw precondition(result.reason === "not_found" ? "Ganhador não encontrado." : "Este ganhador já foi resolvido.");
    }
    const target = current.winners.find((w) => w.slot === input.slot)!;
    const drafts = [draft(input.outcome, now, {uid: target.uid, prizeId: target.prizeId, detail: input.reason})];
    if (result.promoted) {
      drafts.push(draft("promoted", now, {uid: result.promoted.uid, prizeId: result.promoted.prizeId, detail: "suplente"}));
    }
    tx.update(ref, {
      winners: result.winners,
      alternatesList: result.alternatesList,
      updatedAt: now,
      ...withLog(current, drafts),
    });
    return {doc: current, promoted: result.promoted};
  });
  if (promoted) await notifyWinners(doc, [promoted]);
  return {ok: true, promotedUid: promoted?.uid ?? null, noAlternateLeft: input.outcome === "disqualified" && !promoted};
});

// ─────────────────────────────────────────────────────────────────────────────
// Atleta
// ─────────────────────────────────────────────────────────────────────────────

export const getRaffleEligibility = onCall(OPTS, async (request) => {
  const uid = requireUid(request);
  const raffleId = parseRaffleId(dataOf(request)["raffleId"]);
  const db = getFirestore();
  const doc = await readRaffle(raffleRef(db, raffleId));
  if (doc.status === "draft") throw new HttpsError("not-found", "Sorteio não encontrado.");
  const entryMode = entryModeOf(doc);
  if (entryMode === "everyone") {
    const [{facts, checks}, hasApp] = await Promise.all([checksFor(db, doc, uid), hasAppInstalled(uid)]);
    const appCheck: RequirementCheck = {requirementId: APP_INSTALLED_CHECK_ID, met: hasApp, progress: null};
    const all = [...checks, appCheck];
    const eligible = unmetAutomatic(all).length === 0;
    // Concorre quem cumpre tudo E está na base ativa (cadastro concluído) — a mesma régua do sorteio.
    return {entryMode, checks: all, eligible, participating: eligible && isProfileComplete(facts.user ?? undefined), entry: null};
  }
  const [{checks}, entrySnap] = await Promise.all([
    checksFor(db, doc, uid),
    entryRef(db, raffleId, uid).get(),
  ]);
  const entry = entrySnap.exists ? (entrySnap.data() as RaffleEntry) : null;
  return {
    entryMode,
    checks,
    eligible: unmetAutomatic(checks).length === 0,
    participating: entry != null,
    entry: entryForClient(entry),
  };
});

async function findReferrerUid(db: Firestore, raffleId: string, ref: string | null, uid: string) {
  if (!ref) return null;
  const snap = await raffleRef(db, raffleId).collection("entries").where("refCode", "==", ref).limit(1).get();
  const referrer = snap.docs[0]?.id ?? null;
  return referrer && referrer !== uid ? referrer : null;
}

async function uniqueRefCode(db: Firestore, raffleId: string): Promise<string> {
  for (let i = 0; i < 4; i++) {
    const code = randomString(REF_ALPHABET, 6);
    const taken = await raffleRef(db, raffleId).collection("entries").where("refCode", "==", code).limit(1).get();
    if (taken.empty) return code;
  }
  throw new HttpsError("internal", "Não foi possível gerar seu link de convite. Tente de novo.");
}

export const joinRaffle = onCall(OPTS, async (request) => {
  const uid = requireUid(request);
  const input = parseJoinInput(request.data);
  const db = getFirestore();
  const ref = raffleRef(db, input.raffleId);
  const myEntryRef = entryRef(db, input.raffleId, uid);

  const [doc, existing] = await Promise.all([readRaffle(ref), myEntryRef.get()]);
  if (existing.exists) return {entry: entryForClient(existing.data() as RaffleEntry), alreadyJoined: true};

  const gate = joinGate(doc, Date.now());
  if (!gate.ok) {
    const message = gate.reason === "closed" ? "As inscrições deste sorteio já encerraram." :
      gate.reason === "no_signup_needed" ? "Este sorteio vale para todos os atletas: não precisa se inscrever." :
        gate.reason === "invite_only" ? "Este sorteio é só para os atletas escolhidos pela equipe nexaGO." :
          "Este sorteio não está aberto.";
    throw precondition(message, {reason: gate.reason});
  }

  const {facts, checks} = await checksFor(db, doc, uid);
  const unmet = unmetAutomatic(checks);
  if (unmet.length > 0) {
    throw precondition("Você ainda não cumpre todos os requisitos.", {reason: "requirements_unmet", unmet});
  }
  const declared = doc.requirements.filter((r) => !isAutoRequirement(r.kind));
  const missing = declared.filter((r) => !input.declaredRequirementIds.includes(r.id)).map((r) => r.id);
  if (missing.length > 0) {
    throw precondition("Confirme todos os requisitos para entrar.", {reason: "missing_declarations", unmet: missing});
  }
  const needsInstagram = declared.some((r) =>
    INSTAGRAM_REQUIREMENT_KINDS.includes(r.kind as DeclaredRequirementKind));
  const instagram = input.instagramHandle ?? (typeof facts.user?.["instagramHandle"] === "string" ?
    (facts.user["instagramHandle"] as string) : null);
  if (needsInstagram && !instagram) {
    throw precondition("Informe seu @ do Instagram para a equipe conferir.", {reason: "missing_instagram"});
  }

  const [referrerUid, refCode] = await Promise.all([
    findReferrerUid(db, input.raffleId, input.ref, uid),
    uniqueRefCode(db, input.raffleId),
  ]);
  const user = facts.user ?? {};
  const displayName = athleteDisplayName(user);
  const photo = resolveProfilePhotoUrl(user) || null;

  const entry = await db.runTransaction(async (tx) => {
    const current = await readRaffle(ref, tx);
    const mine = await tx.get(myEntryRef);
    if (mine.exists) return mine.data() as RaffleEntry;
    const again = joinGate(current, Date.now());
    if (!again.ok) throw precondition("As inscrições deste sorteio já encerraram.", {reason: again.reason});
    const referrerRef = referrerUid ? entryRef(db, input.raffleId, referrerUid) : null;
    const referrerSnap = referrerRef ? await tx.get(referrerRef) : null;

    const now = Timestamp.now();
    const created: RaffleEntry = {
      uid,
      displayName,
      publicName: publicNameOf(displayName),
      photoUrl: photo,
      luckyNumber: current.nextLuckyNumber,
      tickets: 1,
      refCode,
      referredBy: referrerSnap?.exists ? referrerUid : null,
      referralCount: 0,
      instagramHandle: instagram,
      declarations: Object.fromEntries(declared.map((r) => [r.id, now])),
      createdAt: now,
      updatedAt: now,
    };
    let bonusDelta = 0;
    if (referrerRef && referrerSnap?.exists) {
      const referrer = referrerSnap.data() as RaffleEntry;
      const referralCount = referrer.referralCount + 1;
      const tickets = ticketsFor(current.referral, referralCount);
      bonusDelta = tickets - referrer.tickets;
      tx.update(referrerRef, {referralCount, tickets, updatedAt: now});
    }
    tx.create(myEntryRef, created);
    tx.update(ref, {
      nextLuckyNumber: current.nextLuckyNumber + 1,
      entrantCount: FieldValue.increment(1),
      ticketCount: FieldValue.increment(1 + bonusDelta),
      updatedAt: now,
    });
    return created;
  }, {maxAttempts: JOIN_MAX_ATTEMPTS});

  if (input.instagramHandle) {
    await db.collection("users").doc(uid).set({instagramHandle: input.instagramHandle}, {merge: true});
  }
  return {entry: entryForClient(entry), alreadyJoined: false};
});
