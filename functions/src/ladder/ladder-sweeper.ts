/**
 * Ranking Escada: sweeper dos prazos (W.O. automático, data fixada pelo
 * servidor, placar confirmado depois de 24h, aviso de pendências e fechamento
 * da rodada às 12:00 da segunda seguinte).
 *
 * Cada grupo é tratado numa transação que relê o doc; as `deadlines` gravadas
 * no grupo são o lock de idempotência, então sweeper e callables podem correr
 * juntos sem aplicar um prazo duas vezes.
 */
import {Timestamp, type Firestore} from "firebase-admin/firestore";
import * as logger from "firebase-functions/logger";
import {
  CONTEST_WINDOW_MS,
  GROUPS,
  LADDERS,
  ROUNDS,
  nextSweepAtMs,
  parseGroup,
  parseLadder,
  scheduleStateOf,
  timestampOrNull,
  walkoversToStore,
  type Data,
  type LadderDoc,
} from "./ladder-model";
import type {LadderNotification} from "./ladder-notify";
import {closeRoundCore, loadRoundGroups, windowOf} from "./ladder-round";
import {evaluateDeadlines, type WalkoverReason} from "./ladder-schedule";

const GROUP_SWEEP_LIMIT = 200;

const WALKOVER_TEXT: Record<WalkoverReason, string> = {
  no_proposal: "você não propôs nenhuma data até sexta",
  no_answer: "você não respondeu a nenhuma proposta de data",
  refused_fixed_date: "você recusou a data fixada do jogo",
  organizer: "o organizador registrou o W.O.",
};

export async function sweepGroup(
  db: Firestore,
  ladderId: string,
  ladder: LadderDoc,
  groupDocId: string,
  nowMs: number,
): Promise<LadderNotification[]> {
  const ref = db.doc(`${LADDERS}/${ladderId}/${GROUPS}/${groupDocId}`);
  return db.runTransaction(async (tx) => {
    const group = parseGroup((await tx.get(ref)).data() as Data | undefined);
    if (group.status !== "open" || group.round !== ladder.currentRound) {
      tx.set(ref, {nextSweepAt: null}, {merge: true});
      return [];
    }
    const window = windowOf(ladder, group.round);
    const notifications: LadderNotification[] = [];
    const data = {ladderId, groupId: groupDocId};
    const patch: Data = {};

    const actions = evaluateDeadlines(scheduleStateOf(group), window, nowMs);
    patch.deadlines = actions.flags;
    if (actions.remindUid) {
      patch.schedulerRemindedAt = Timestamp.fromMillis(nowMs);
      notifications.push({
        userId: actions.remindUid, type: "ladder_schedule_reminder", title: ladder.name,
        body: `Você marca o jogo do Grupo ${group.index}. Proponha a data até sexta para não levar W.O.`, data,
      });
    }
    if (actions.fix) patch.fixed = actions.fix;
    if (actions.walkovers.length > 0) {
      const walkovers = {...group.walkovers};
      for (const w of actions.walkovers) walkovers[w.uid] = w.reason;
      patch.walkovers = walkoversToStore(walkovers);
      for (const w of actions.walkovers) {
        notifications.push({
          userId: w.uid, type: "ladder_walkover", title: ladder.name,
          body: `W.O. no Grupo ${group.index}: ${WALKOVER_TEXT[w.reason]}.`, data,
        });
      }
      const hit = new Set(actions.walkovers.map((w) => w.uid));
      for (const uid of group.athleteIds.filter((a) => !hit.has(a))) {
        notifications.push({
          userId: uid, type: "ladder_group_walkover", title: ladder.name,
          body: `Teve W.O. no Grupo ${group.index}. O grupo não joga nesta rodada e você mantém o grupo.`, data,
        });
      }
    } else if (actions.fix) {
      for (const uid of group.athleteIds) {
        notifications.push({
          userId: uid, type: "ladder_date_fixed", title: ladder.name,
          body: `A data do jogo do Grupo ${group.index} foi fixada (a proposta com mais aceites).`, data,
        });
      }
    }

    const reportedAtMs = group.reportedAt?.toMillis() ?? null;
    if (group.resultStatus === "reported" && reportedAtMs != null && nowMs >= reportedAtMs + CONTEST_WINDOW_MS) {
      patch.resultStatus = "confirmed";
      patch.confirmedAt = Timestamp.fromMillis(nowMs);
      patch.confirmedBy = "server";
    }

    const next = parseGroup({...(group as unknown as Data), walkovers: walkoversToStore(group.walkovers), ...patch});
    tx.set(ref, {...patch, nextSweepAt: timestampOrNull(nextSweepAtMs(next, window))}, {merge: true});
    return notifications;
  });
}

async function noticePendingGroups(db: Firestore, ladderId: string, ladder: LadderDoc, nowMs: number): Promise<LadderNotification[]> {
  const roundRef = db.doc(`${LADDERS}/${ladderId}/${ROUNDS}/${ladder.currentRound}`);
  const claimed = await db.runTransaction(async (tx) => {
    const round = (await tx.get(roundRef)).data() as Data | undefined;
    if (!round || round.status !== "open" || round.pendingNoticeSent === true) return false;
    tx.set(roundRef, {pendingNoticeSent: true}, {merge: true});
    return true;
  });
  if (!claimed) return [];
  const groups = await loadRoundGroups(db, ladderId, ladder.currentRound);
  const pending = groups.filter(({group}) =>
    group.status === "open" && group.resultStatus === "none" && Object.keys(group.walkovers).length === 0);
  const contested = groups.filter(({group}) => group.resultStatus === "contested");
  if (pending.length === 0 && contested.length === 0) return [];
  const parts = [
    pending.length ? `${pending.length} grupo(s) sem placar` : "",
    contested.length ? `${contested.length} placar(es) contestado(s)` : "",
  ].filter(Boolean).join(" e ");
  return [{
    userId: ladder.managerId, type: "ladder_round_pending", title: ladder.name,
    body: `Rodada ${ladder.currentRound} fecha amanhã às 12h: ${parts}.`,
    data: {ladderId, round: String(ladder.currentRound)},
  }];
}

/** Um ranking: grupos vencidos, aviso de pendências e fechamento. */
export async function sweepLadder(db: Firestore, ladderId: string, nowMs: number): Promise<LadderNotification[]> {
  const ladder = parseLadder((await db.doc(`${LADDERS}/${ladderId}`).get()).data() as Data | undefined);
  if (ladder.status !== "running" || ladder.currentRound < 1) return [];
  const notifications: LadderNotification[] = [];

  const due = await db.collection(`${LADDERS}/${ladderId}/${GROUPS}`)
    .where("nextSweepAt", "<=", Timestamp.fromMillis(nowMs))
    .limit(GROUP_SWEEP_LIMIT)
    .get();
  for (const doc of due.docs) {
    try {
      notifications.push(...await sweepGroup(db, ladderId, ladder, doc.id, nowMs));
    } catch (error) {
      logger.error("ladder: falha no prazo do grupo", {ladderId, groupId: doc.id, error});
    }
  }

  const window = windowOf(ladder, ladder.currentRound);
  if (nowMs >= window.pendingNoticeAtMs && nowMs < window.closesAtMs) {
    notifications.push(...await noticePendingGroups(db, ladderId, ladder, nowMs));
  }
  if (nowMs >= window.closesAtMs) {
    try {
      const out = await closeRoundCore(db, ladderId, "server", nowMs);
      notifications.push(...out.notifications);
    } catch (error) {
      // Já fechando (botão do organizador) ou fechado: a próxima volta confere de novo.
      logger.warn("ladder: fechamento automático não rodou", {ladderId, error});
    }
  }
  return notifications;
}

export async function sweepAllLadders(db: Firestore, nowMs: number): Promise<LadderNotification[]> {
  const running = await db.collection(LADDERS).where("status", "==", "running").get();
  const notifications: LadderNotification[] = [];
  for (const doc of running.docs) {
    try {
      notifications.push(...await sweepLadder(db, doc.id, nowMs));
    } catch (error) {
      logger.error("ladder: falha no sweeper", {ladderId: doc.id, error});
    }
  }
  return notifications;
}
