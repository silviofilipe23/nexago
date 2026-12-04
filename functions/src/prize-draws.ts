import {randomInt, randomUUID} from "node:crypto";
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
import {CLIENT_FACING_REGIONS} from "./function-regions";
import {artifactsPrizeDrawsPath} from "./firebase-paths";
import {deliverNotificationToUser} from "./notification-delivery";
import {resolveProfilePhotoUrl} from "./profile-completion-shared";
import {hasPaidInscriptionInTournament, paidUidsOfTournament} from "./prize-draw-eligibility";
import {
  isObj,
  parseDrawAt,
  parseExpectedAwardIndex,
  parseId,
  parseJoinInput,
  parsePrizeInput,
  parseResolveInput,
  parseRules,
} from "./prize-draw-input";
import {
  applyPrizeUpsert,
  applyResolution,
  computeNextAward,
  evaluateJoin,
  newPrizeDrawDoc,
  removePrize,
  withLogEntry,
  type DrawEntrant,
} from "./prize-draw-logic";
import {findPrize, type PrizeAward, type PrizeDrawDoc, type PrizeDrawEntry} from "./prize-draw-model";
import {assertCanManageTournament} from "./tournament-acl";
import {athleteDisplayName} from "./tournament-spot-pass-grant";

/**
 * Sorteio de brindes — as callables. Contrato em
 * `docs/superpowers/specs/2026-12-04-sorteio-de-brindes-design.md`.
 *
 * A decisão mora em `prize-draw-logic.ts`; aqui ficam o I/O, as transações, o
 * acaso (`crypto.randomInt`) e os pushes. O cliente nunca sorteia nem escreve
 * nos documentos do sorteio.
 */

export const PRIZE_DRAW_STARTED_PUSH_TYPE = "prize_draw_started";
export const PRIZE_DRAW_WON_PUSH_TYPE = "prize_draw_won";

const PUSH_BATCH = 20;
// Toda entrada escreve no doc do sorteio (número da sorte e contador). Com o QR
// no telão, muita gente entra ao mesmo tempo: mais tentativas que o padrão (5).
const JOIN_MAX_ATTEMPTS = 12;

type Raw = Record<string, unknown>;

const cryptoIndex = (max: number): number => (max <= 1 ? 0 : randomInt(max));
const newId = (): string => randomUUID().replace(/-/g, "").slice(0, 20);

const drawRef = (db: Firestore, tournamentId: string): DocumentReference =>
  db.collection(artifactsPrizeDrawsPath()).doc(tournamentId);
const entryRef = (db: Firestore, tournamentId: string, uid: string): DocumentReference =>
  drawRef(db, tournamentId).collection("entries").doc(uid);

function requireUid(request: CallableRequest): string {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError("unauthenticated", "Faça login para continuar.");
  return uid;
}

const dataOf = (request: CallableRequest): Raw => (isObj(request.data) ? request.data : {});

async function readDraw(tx: Transaction, ref: DocumentReference): Promise<PrizeDrawDoc> {
  const snap = await tx.get(ref);
  if (!snap.exists) throw new HttpsError("not-found", "Este torneio ainda não tem sorteio de brindes.");
  return snap.data() as PrizeDrawDoc;
}

/** Organizador: login + permissão no torneio. */
async function managerContext(request: CallableRequest) {
  const uid = requireUid(request);
  const data = dataOf(request);
  const tournamentId = parseId(data["tournamentId"], "Torneio");
  const db = getFirestore();
  const tournament = await assertCanManageTournament(db, uid, tournamentId);
  return {uid, data, db, tournamentId, tournament, ref: drawRef(db, tournamentId)};
}

function brindesLinks(tournamentId: string): Record<string, string> {
  // O portal do atleta não tem tela de brindes: lá o push abre o torneio.
  return {tournamentId, url: `/torneios/${tournamentId}/brindes`, webUrl: `/torneios/${tournamentId}`};
}

/** Award com horários em ms — `Timestamp` não atravessa a callable de forma legível. */
function awardForClient(award: PrizeAward): Raw {
  return {...award, drawnAt: award.drawnAt.toMillis(), resolvedAt: award.resolvedAt?.toMillis() ?? null};
}

// ─────────────────────────────────────────────────────────────────────────────
// Organizador — cadastro
// ─────────────────────────────────────────────────────────────────────────────

export const upsertPrizeDrawPrize = onCall({region: CLIENT_FACING_REGIONS}, async (request) => {
  const {data, db, tournamentId, ref} = await managerContext(request);
  const input = parsePrizeInput(data["prize"]);
  return db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    const now = Timestamp.now();
    const doc = snap.exists ? (snap.data() as PrizeDrawDoc) : newPrizeDrawDoc(tournamentId, now);
    const result = applyPrizeUpsert(doc, input, newId);
    tx.set(ref, {...doc, prizes: result.prizes, status: result.status, updatedAt: now});
    return {prizeId: result.prizeId};
  });
});

export const deletePrizeDrawPrize = onCall({region: CLIENT_FACING_REGIONS}, async (request) => {
  const {data, db, ref} = await managerContext(request);
  const prizeId = parseId(data["prizeId"], "Brinde");
  return db.runTransaction(async (tx) => {
    const doc = await readDraw(tx, ref);
    const result = removePrize(doc, prizeId);
    tx.update(ref, {
      prizes: result.prizes,
      status: result.status,
      [`entrantCounts.${prizeId}`]: FieldValue.delete(),
      updatedAt: Timestamp.now(),
    });
    return {ok: true};
  });
});

export const updatePrizeDrawRules = onCall({region: CLIENT_FACING_REGIONS}, async (request) => {
  const {data, db, tournamentId, ref} = await managerContext(request);
  const rules = parseRules(data["rules"]);
  const drawAt = parseDrawAt(data["drawAt"]);
  return db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    const now = Timestamp.now();
    const doc = snap.exists ? (snap.data() as PrizeDrawDoc) : newPrizeDrawDoc(tournamentId, now);
    if (doc.status === "live" || doc.status === "closed") {
      throw new HttpsError("failed-precondition", "As regras não mudam depois que o sorteio começa.", {
        reason: "already_started",
      });
    }
    const nextDrawAt = drawAt === undefined ? doc.drawAt : drawAt === null ? null : Timestamp.fromMillis(drawAt);
    tx.set(ref, {...doc, rules, drawAt: nextDrawAt, updatedAt: now});
    return {ok: true};
  });
});

// ─────────────────────────────────────────────────────────────────────────────
// Organizador — ao vivo
// ─────────────────────────────────────────────────────────────────────────────

async function notifyEntrantsStarted(db: Firestore, tournamentId: string, tournamentName: string): Promise<void> {
  const snap = await drawRef(db, tournamentId).collection("entries").get();
  const uids = snap.docs
    .filter((d) => Array.isArray(d.data()["prizeIds"]) && (d.data()["prizeIds"] as unknown[]).length > 0)
    .map((d) => d.id);
  const body = tournamentName ?
    `Os brindes de ${tournamentName} estão sendo sorteados agora. Fique de olho!` :
    "Os brindes estão sendo sorteados agora. Fique de olho!";
  for (let i = 0; i < uids.length; i += PUSH_BATCH) {
    const results = await Promise.allSettled(
      uids.slice(i, i + PUSH_BATCH).map((userId) =>
        deliverNotificationToUser({
          userId,
          title: "Começou o sorteio de brindes",
          body,
          type: PRIZE_DRAW_STARTED_PUSH_TYPE,
          data: brindesLinks(tournamentId),
          requireInteraction: false,
        }),
      ),
    );
    const failed = results.filter((r) => r.status === "rejected").length;
    if (failed > 0) logger.warn("startPrizeDraw: push falhou", {tournamentId, failed});
  }
}

export const startPrizeDraw = onCall({region: CLIENT_FACING_REGIONS}, async (request) => {
  const {db, tournamentId, tournament, ref} = await managerContext(request);
  const started = await db.runTransaction(async (tx) => {
    const doc = await readDraw(tx, ref);
    if (doc.status === "live") return false;
    if (doc.status === "closed") {
      throw new HttpsError("failed-precondition", "O sorteio já foi encerrado.", {reason: "closed"});
    }
    if (!doc.prizes.some((p) => p.status === "published")) {
      throw new HttpsError("failed-precondition", "Publique ao menos um brinde antes de começar.", {
        reason: "no_published_prize",
      });
    }
    const now = Timestamp.now();
    const log = withLogEntry(doc, {kind: "started", at: now, prizeId: null, awardIndex: null, uid: null, eligibleCount: null});
    tx.update(ref, {status: "live", ...log, updatedAt: now});
    return true;
  });
  if (started) {
    const name = typeof tournament["name"] === "string" ? tournament["name"].trim() : "";
    await notifyEntrantsStarted(db, tournamentId, name).catch((err: unknown) =>
      logger.error("startPrizeDraw: falha ao avisar inscritos", {tournamentId, err}),
    );
  }
  return {ok: true, alreadyLive: !started};
});

function entrantFrom(id: string, d: Raw): DrawEntrant {
  return {
    uid: id,
    displayName: typeof d["displayName"] === "string" ? d["displayName"] : "Atleta",
    photoUrl: typeof d["photoUrl"] === "string" ? d["photoUrl"] : null,
    luckyNumber: typeof d["luckyNumber"] === "number" ? d["luckyNumber"] : 0,
    prizeIds: Array.isArray(d["prizeIds"]) ? (d["prizeIds"] as string[]) : [],
  };
}

export const drawNextPrizeAward = onCall({region: CLIENT_FACING_REGIONS}, async (request) => {
  const {data, db, tournamentId, ref} = await managerContext(request);
  const prizeId = parseId(data["prizeId"], "Brinde");
  const expectedAwardIndex = parseExpectedAwardIndex(data["expectedAwardIndex"]);

  // Inscrição paga é reconferida na hora; fora da transação porque não disputa
  // com o sorteio (é leitura de outra coleção, e pode ser grande).
  const preload = (await ref.get()).data() as PrizeDrawDoc | undefined;
  const preloadPrize = preload ? findPrize(preload, prizeId) : undefined;
  const paidUids = preloadPrize?.eligibility === "registered" ? await paidUidsOfTournament(db, tournamentId) : null;

  const result = await db.runTransaction(async (tx) => {
    const doc = await readDraw(tx, ref);
    const entriesSnap = await tx.get(ref.collection("entries").where("prizeIds", "array-contains", prizeId));
    const outcome = computeNextAward({
      doc,
      prizeId,
      expectedAwardIndex,
      entrants: entriesSnap.docs.map((d) => entrantFrom(d.id, d.data())),
      paidUids: paidUids ?? (findPrize(doc, prizeId)?.eligibility === "registered" ? new Set<string>() : null),
      random: cryptoIndex,
      now: Timestamp.now(),
    });
    if (outcome.kind !== "drawn") return {outcome, prizeName: ""};
    tx.update(ref, {
      prizes: outcome.doc.prizes,
      log: outcome.doc.log,
      headHash: outcome.doc.headHash,
      updatedAt: outcome.doc.updatedAt,
    });
    tx.update(entryRef(db, tournamentId, outcome.award.uid), {
      wins: FieldValue.arrayUnion({prizeId, awardIndex: outcome.award.index, pickupCode: outcome.pickupCode}),
      updatedAt: outcome.doc.updatedAt,
    });
    return {outcome, prizeName: findPrize(doc, prizeId)?.name ?? "brinde"};
  });

  const {outcome, prizeName} = result;
  if (outcome.kind === "stale") return {status: "stale", currentIndex: outcome.currentIndex};
  if (outcome.kind !== "drawn") return {status: outcome.kind};

  await deliverNotificationToUser({
    userId: outcome.award.uid,
    title: "Você ganhou um brinde!",
    body: `${prizeName}: abra o app para ver seu código de retirada.`,
    type: PRIZE_DRAW_WON_PUSH_TYPE,
    data: {...brindesLinks(tournamentId), prizeId},
  }).catch((err: unknown) => logger.error("drawNextPrizeAward: push falhou", {tournamentId, err}));

  return {status: "drawn", award: awardForClient(outcome.award)};
});

export const resolvePrizeAward = onCall({region: CLIENT_FACING_REGIONS}, async (request) => {
  const input = parseResolveInput(request.data);
  const {db, ref} = await managerContext(request);
  return db.runTransaction(async (tx) => {
    const doc = await readDraw(tx, ref);
    const now = Timestamp.now();
    const next = applyResolution(doc, input, now);
    tx.update(ref, {...next, updatedAt: now});
    return {ok: true};
  });
});

export const closePrizeDraw = onCall({region: CLIENT_FACING_REGIONS}, async (request) => {
  const {db, ref} = await managerContext(request);
  return db.runTransaction(async (tx) => {
    const doc = await readDraw(tx, ref);
    if (doc.status === "closed") return {ok: true, alreadyClosed: true};
    const now = Timestamp.now();
    const log = withLogEntry(doc, {kind: "closed", at: now, prizeId: null, awardIndex: null, uid: null, eligibleCount: null});
    tx.update(ref, {status: "closed", ...log, updatedAt: now});
    return {ok: true, alreadyClosed: false};
  });
});

// ─────────────────────────────────────────────────────────────────────────────
// Atleta
// ─────────────────────────────────────────────────────────────────────────────

function declarationsFor(doc: PrizeDrawDoc, prizeId: string, declared: readonly string[], now: Timestamp) {
  const ids = new Set(declared);
  const requirements = findPrize(doc, prizeId)?.requirements ?? [];
  return Object.fromEntries(requirements.filter((r) => ids.has(r.id)).map((r) => [r.id, now]));
}

export const joinPrizeDraw = onCall({region: CLIENT_FACING_REGIONS}, async (request) => {
  const uid = requireUid(request);
  const input = parseJoinInput(request.data);
  const db = getFirestore();
  const ref = drawRef(db, input.tournamentId);
  const eRef = entryRef(db, input.tournamentId, uid);

  const [preloadSnap, userSnap] = await Promise.all([ref.get(), db.doc(`users/${uid}`).get()]);
  if (!preloadSnap.exists) throw new HttpsError("not-found", "Este torneio não tem sorteio de brindes.");
  const preload = preloadSnap.data() as PrizeDrawDoc;
  const needsRegistration = input.prizeIds.some((id) => findPrize(preload, id)?.eligibility === "registered");
  const isRegistered = needsRegistration ? await hasPaidInscriptionInTournament(db, uid, input.tournamentId) : true;
  const user = userSnap.data() ?? {};

  return db.runTransaction(async (tx) => {
    const doc = await readDraw(tx, ref);
    const entrySnap = await tx.get(eRef);
    const existing = entrySnap.exists ? (entrySnap.data() as PrizeDrawEntry) : null;
    const instagramHandle = input.instagramHandle ?? existing?.instagramHandle ?? null;
    const evaluation = evaluateJoin({...input, doc, instagramHandle, isRegistered});

    if (!existing && evaluation.joined.length === 0) {
      return {luckyNumber: null, joined: [], rejected: evaluation.rejected};
    }
    const now = Timestamp.now();
    const already = new Set(existing?.prizeIds ?? []);
    const added = evaluation.joined.filter((id) => !already.has(id));
    const luckyNumber = existing?.luckyNumber ?? doc.nextLuckyNumber;

    const entry: PrizeDrawEntry = {
      uid,
      displayName: athleteDisplayName(user),
      photoUrl: resolveProfilePhotoUrl(user) || null,
      luckyNumber,
      instagramHandle,
      prizeIds: [...already, ...added],
      declarations: {
        ...(existing?.declarations ?? {}),
        ...Object.fromEntries(added.map((id) => [id, declarationsFor(doc, id, input.declared[id] ?? [], now)])),
      },
      wins: existing?.wins ?? [],
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
    };
    tx.set(eRef, entry);
    tx.update(ref, {
      ...Object.fromEntries(added.map((id) => [`entrantCounts.${id}`, FieldValue.increment(1)])),
      ...(existing ? {} : {nextLuckyNumber: doc.nextLuckyNumber + 1}),
      updatedAt: now,
    });
    if (input.instagramHandle) {
      tx.set(db.doc(`users/${uid}`), {instagramHandle: input.instagramHandle}, {merge: true});
    }
    return {luckyNumber, joined: evaluation.joined, rejected: evaluation.rejected};
  }, {maxAttempts: JOIN_MAX_ATTEMPTS});
});

export const leavePrizeDraw = onCall({region: CLIENT_FACING_REGIONS}, async (request) => {
  const uid = requireUid(request);
  const data = dataOf(request);
  const tournamentId = parseId(data["tournamentId"], "Torneio");
  const prizeId = parseId(data["prizeId"], "Brinde");
  const db = getFirestore();
  const ref = drawRef(db, tournamentId);
  const eRef = entryRef(db, tournamentId, uid);

  return db.runTransaction(async (tx) => {
    const doc = await readDraw(tx, ref);
    const entrySnap = await tx.get(eRef);
    const entry = entrySnap.data() as PrizeDrawEntry | undefined;
    if (!entry || !entry.prizeIds.includes(prizeId)) return {ok: true};
    if (findPrize(doc, prizeId)?.awards.some((a) => a.uid === uid)) {
      throw new HttpsError("failed-precondition", "Você já foi sorteado neste brinde e não pode sair da lista.", {
        reason: "already_awarded",
      });
    }
    const now = Timestamp.now();
    tx.update(eRef, {
      prizeIds: entry.prizeIds.filter((id) => id !== prizeId),
      [`declarations.${prizeId}`]: FieldValue.delete(),
      updatedAt: now,
    });
    tx.update(ref, {[`entrantCounts.${prizeId}`]: FieldValue.increment(-1), updatedAt: now});
    return {ok: true};
  });
});
