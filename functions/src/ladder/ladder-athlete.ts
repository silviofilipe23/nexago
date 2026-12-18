/**
 * Ranking Escada: ações do atleta (entrar, agendar, lançar e contestar placar).
 */
import {HttpsError} from "firebase-functions/v2/https";
import {Timestamp, type Firestore} from "firebase-admin/firestore";
import {whatsappDigits} from "../arena-crm-model";
import {
  CONTEST_WINDOW_MS,
  ENTRIES,
  GROUPS,
  INVITES,
  LADDERS,
  displayNameOf,
  ladderGamesOf,
  millisOf,
  nextSweepAtMs,
  parseGroup,
  parseLadder,
  parseSets,
  photoUrlOf,
  timestampOrNull,
  walkoversToStore,
  scheduleStateOf,
  type Data,
  type GroupDoc,
  type LadderDoc,
  type StoredGame,
  type StoredProposal,
} from "./ladder-model";
import type {LadderNotification} from "./ladder-notify";
import type {ProposalAnswer} from "./ladder-schedule";
import {windowOf} from "./ladder-round";
import {consensusProposal, firstOfGroup, proposalDateError} from "./ladder-schedule";
import {tiedClusters, validateLadderGame} from "./ladder-standings";

const MAX_PROPOSALS = 10;
const MAX_PLACE_LENGTH = 120;
const MAX_REASON_LENGTH = 300;

export interface AthleteResult {
  readonly result: Data;
  readonly notifications: readonly LadderNotification[];
}

function ids(input: Data): {ladderId: string; groupId: string} {
  const ladderId = typeof input.ladderId === "string" ? input.ladderId : "";
  const groupId = typeof input.groupId === "string" ? input.groupId : "";
  if (!ladderId || !groupId) throw new HttpsError("invalid-argument", "ladderId e groupId são obrigatórios.");
  return {ladderId, groupId};
}

/** Proposta fixada do grupo, se houver. */
export function fixedProposalOf(group: GroupDoc): StoredProposal | null {
  if (!group.fixed) return null;
  return group.proposals.find((p) => p.id === group.fixed!.proposalId) ?? null;
}

/**
 * Placar enviado pelo app: um item por jogo do rodízio, na mesma ordem. Os
 * lados vêm do grupo, nunca do cliente.
 */
export function parseGameInputs(raw: unknown, group: GroupDoc): StoredGame[] {
  const list = Array.isArray(raw) ? raw as Data[] : [];
  if (list.length !== group.games.length) {
    throw new HttpsError("invalid-argument", `Informe o placar dos ${group.games.length} jogos.`);
  }
  return group.games.map((g, i) => ({
    ...g,
    sets: parseSets(list[i]?.sets),
    interrupted: list[i]?.interrupted === true,
  }));
}

function othersOf(group: GroupDoc, uid: string): string[] {
  return group.athleteIds.filter((a) => a !== uid);
}

function notifyAll(uids: readonly string[], ladderId: string, groupId: string, type: string, title: string, body: string): LadderNotification[] {
  return uids.map((userId) => ({userId, type, title, body, data: {ladderId, groupId}}));
}

/**
 * Transação sobre o grupo da rodada aberta, feita por um atleta dele. `mutate`
 * devolve o patch e os avisos; o `nextSweepAt` é recalculado aqui.
 */
async function mutateAsMember(
  db: Firestore,
  uid: string,
  input: Data,
  mutate: (ctx: {group: GroupDoc; ladder: LadderDoc}) => {patch: Data; notifications?: LadderNotification[]},
): Promise<AthleteResult> {
  const {ladderId, groupId} = ids(input);
  const ladderRef = db.doc(`${LADDERS}/${ladderId}`);
  const ref = db.doc(`${LADDERS}/${ladderId}/${GROUPS}/${groupId}`);
  return db.runTransaction(async (tx) => {
    const ladder = parseLadder((await tx.get(ladderRef)).data() as Data | undefined);
    const group = parseGroup((await tx.get(ref)).data() as Data | undefined);
    if (!group.athleteIds.includes(uid)) throw new HttpsError("permission-denied", "Você não está neste grupo.");
    if (group.status !== "open" || ladder.currentRound !== group.round) {
      throw new HttpsError("failed-precondition", "A rodada deste grupo já fechou.");
    }
    const {patch, notifications = []} = mutate({group, ladder});
    const next = parseGroup({...(group as unknown as Data), walkovers: walkoversToStore(group.walkovers), ...patch});
    tx.set(ref, {
      ...patch,
      nextSweepAt: timestampOrNull(nextSweepAtMs(next, windowOf(ladder, group.round))),
    }, {merge: true});
    return {result: {ok: true}, notifications};
  });
}

function assertSchedulingOpen(group: GroupDoc): void {
  if (Object.keys(group.walkovers).length > 0) {
    throw new HttpsError("failed-precondition", "O grupo teve W.O. e não joga nesta rodada.");
  }
  if (group.resultStatus !== "none") throw new HttpsError("failed-precondition", "O placar já foi lançado.");
}

export function proposeDateCore(db: Firestore, uid: string, input: Data, nowMs: number): Promise<AthleteResult> {
  return mutateAsMember(db, uid, input, ({group, ladder}) => {
    assertSchedulingOpen(group);
    if (group.proposals.length >= MAX_PROPOSALS) throw new HttpsError("resource-exhausted", "Limite de propostas do grupo.");
    const startsAtMs = Number(input.startsAtMs);
    const error = proposalDateError({startsAtMs, nowMs, window: windowOf(ladder, group.round)});
    if (error) throw new HttpsError("invalid-argument", error);
    const place = typeof input.place === "string" ? input.place.trim().slice(0, MAX_PLACE_LENGTH) : "";
    const proposal: StoredProposal = {
      id: `p${nowMs}_${group.proposals.length + 1}`,
      by: uid,
      startsAt: Timestamp.fromMillis(startsAtMs),
      place,
      answers: {},
    };
    return {
      patch: {proposals: [...group.proposals, proposal]},
      notifications: notifyAll(othersOf(group, uid), input.ladderId as string, input.groupId as string,
        "ladder_date_proposed", ladder.name, "Nova proposta de data para o jogo do seu grupo. Responda no app."),
    };
  });
}

export function answerProposalCore(db: Firestore, uid: string, input: Data): Promise<AthleteResult> {
  return mutateAsMember(db, uid, input, ({group, ladder}) => {
    assertSchedulingOpen(group);
    const answer: ProposalAnswer | null = input.answer === "yes" ? "yes" : input.answer === "no" ? "no" : null;
    if (!answer) throw new HttpsError("invalid-argument", "Responda sim ou não.");
    const target = group.proposals.find((p) => p.id === input.proposalId);
    if (!target) throw new HttpsError("not-found", "Proposta não encontrada.");
    if (target.by === uid) throw new HttpsError("failed-precondition", "Você é o autor desta proposta.");
    const proposals = group.proposals.map((p) => p.id === target.id ? {...p, answers: {...p.answers, [uid]: answer}} : p);
    const updated: GroupDoc = {...group, proposals};
    const consensus = consensusProposal(scheduleStateOf(updated));
    const fixesNow = consensus != null && group.fixed?.proposalId !== consensus.id;
    return {
      patch: {proposals, ...(fixesNow ? {fixed: {proposalId: consensus!.id, by: "consensus"}} : {})},
      notifications: fixesNow ?
        notifyAll(group.athleteIds, input.ladderId as string, input.groupId as string,
          "ladder_date_fixed", ladder.name, "Jogo marcado: todos aceitaram a data.") :
        [],
    };
  });
}

/** Dias 6 e 7: sem consenso, o 1º do grupo fixa uma das datas propostas. */
export function fixDateCore(db: Firestore, uid: string, input: Data, nowMs: number): Promise<AthleteResult> {
  return mutateAsMember(db, uid, input, ({group, ladder}) => {
    assertSchedulingOpen(group);
    if (firstOfGroup(scheduleStateOf(group)) !== uid) {
      throw new HttpsError("permission-denied", "Só o mais bem ranqueado do grupo fixa a data.");
    }
    const window = windowOf(ladder, group.round);
    if (nowMs < window.fixOpensAtMs || nowMs >= window.scheduleDeadlineMs) {
      throw new HttpsError("failed-precondition", "A data só pode ser fixada no 6º e no 7º dia da rodada.");
    }
    const target = group.proposals.find((p) => p.id === input.proposalId);
    if (!target) throw new HttpsError("not-found", "Proposta não encontrada.");
    return {
      patch: {fixed: {proposalId: target.id, by: "first"}},
      notifications: notifyAll(othersOf(group, uid), input.ladderId as string, input.groupId as string,
        "ladder_date_fixed", ladder.name, "O 1º do grupo fixou a data do jogo. Quem não puder ir leva W.O."),
    };
  });
}

export function reportResultCore(db: Firestore, uid: string, input: Data, nowMs: number): Promise<AthleteResult> {
  return mutateAsMember(db, uid, input, ({group, ladder}) => {
    assertSchedulingOpen(group);
    const fixed = fixedProposalOf(group);
    if (!fixed) throw new HttpsError("failed-precondition", "Marque a data do jogo antes de lançar o placar.");
    if (nowMs < (millisOf(fixed.startsAt) ?? Infinity)) {
      throw new HttpsError("failed-precondition", "O placar só pode ser lançado depois da data marcada.");
    }
    const games = parseGameInputs(input.games, group);
    for (const [i, g] of games.entries()) {
      const issues = validateLadderGame(g, ladder.scoringProfile);
      if (issues.length) throw new HttpsError("invalid-argument", `Jogo ${i + 1}: ${issues[0]}`);
    }
    return {
      patch: {games, resultStatus: "reported", reportedBy: uid, reportedAt: Timestamp.fromMillis(nowMs)},
      notifications: notifyAll(othersOf(group, uid), input.ladderId as string, input.groupId as string,
        "ladder_result_reported", ladder.name, "O placar do seu grupo foi lançado. Confira: dá para contestar em 24h."),
    };
  });
}

export function contestResultCore(db: Firestore, uid: string, input: Data, nowMs: number): Promise<AthleteResult> {
  return mutateAsMember(db, uid, input, ({group, ladder}) => {
    if (group.resultStatus !== "reported") throw new HttpsError("failed-precondition", "Não há placar aguardando conferência.");
    if (group.reportedBy === uid) throw new HttpsError("failed-precondition", "Quem lançou o placar não contesta.");
    const reportedAtMs = group.reportedAt?.toMillis() ?? 0;
    if (nowMs >= reportedAtMs + CONTEST_WINDOW_MS) throw new HttpsError("failed-precondition", "O prazo de 24h para contestar já passou.");
    const reason = typeof input.reason === "string" ? input.reason.trim().slice(0, MAX_REASON_LENGTH) : "";
    return {
      patch: {resultStatus: "contested", contestedBy: uid, contestReason: reason, contestedAt: Timestamp.fromMillis(nowMs)},
      notifications: [
        {
          userId: ladder.managerId, type: "ladder_result_contested", title: ladder.name,
          body: `Placar contestado no Grupo ${group.index}. Confirme ou corrija até o fechamento.`,
          data: {ladderId: input.ladderId as string, groupId: input.groupId as string},
        },
        ...notifyAll(othersOf(group, uid), input.ladderId as string, input.groupId as string,
          "ladder_result_contested", ladder.name, "O placar do seu grupo foi contestado e vai para o organizador."),
      ],
    };
  });
}

/** Desempate combinado entre os empatados (jogo de simples, tie-break ou sorteio). */
export function reportTiebreakCore(db: Firestore, uid: string, input: Data): Promise<AthleteResult> {
  return mutateAsMember(db, uid, input, ({group, ladder}) => {
    if (group.resultStatus === "none") throw new HttpsError("failed-precondition", "Lance o placar antes do desempate.");
    const order = Array.isArray(input.order) ? input.order.map(String) : [];
    const cluster = tiedClusters(group.athleteIds, ladderGamesOf(group), ladder.scoringProfile)
      .find((c) => c.includes(uid));
    if (!cluster) throw new HttpsError("failed-precondition", "Você não está empatado com ninguém.");
    const sameSet = order.length === cluster.length && cluster.every((a) => order.includes(a));
    if (!sameSet) throw new HttpsError("invalid-argument", "Informe a ordem de todos os empatados.");
    return {patch: {tiebreak: [...group.tiebreak.filter((a) => !cluster.includes(a)), ...order]}};
  });
}

/**
 * Entrar no ranking: pelo convite (guarda a posição importada antes da 1ª
 * rodada; depois, entra como novato) ou, se o ranking aceita, como novato.
 */
export async function joinLadderCore(db: Firestore, uid: string, input: Data, nowMs: number): Promise<AthleteResult> {
  const token = typeof input.token === "string" ? input.token.trim() : "";
  let ladderId = typeof input.ladderId === "string" ? input.ladderId : "";
  let invitedEntryId: string | null = null;
  if (token) {
    const invite = await db.doc(`${INVITES}/${token}`).get();
    if (!invite.exists) throw new HttpsError("not-found", "Convite inválido ou já usado.");
    ladderId = String((invite.data() as Data).ladderId ?? "");
    invitedEntryId = String((invite.data() as Data).entryId ?? "");
  }
  if (!ladderId) throw new HttpsError("invalid-argument", "ladderId é obrigatório.");
  const profileSnap = await db.doc(`public_profiles/${uid}`).get();
  if (!profileSnap.exists) throw new HttpsError("failed-precondition", "Complete seu cadastro no nexaGO para entrar.");
  const profile = profileSnap.data() as Data;

  return db.runTransaction(async (tx) => {
    const ladder = parseLadder((await tx.get(db.doc(`${LADDERS}/${ladderId}`))).data() as Data | undefined);
    if (ladder.status === "closed" || ladder.status === "cancelled") throw new HttpsError("failed-precondition", "Este ranking já terminou.");
    const ownRef = db.doc(`${LADDERS}/${ladderId}/${ENTRIES}/${uid}`);
    const own = await tx.get(ownRef);
    if (own.exists && (own.data() as Data).status !== "withdrawn") {
      throw new HttpsError("already-exists", "Você já está neste ranking.");
    }
    let base: Data;
    if (invitedEntryId) {
      const invitedRef = db.doc(`${LADDERS}/${ladderId}/${ENTRIES}/${invitedEntryId}`);
      const invited = await tx.get(invitedRef);
      if (!invited.exists || (invited.data() as Data).status !== "invited") {
        throw new HttpsError("failed-precondition", "Convite já usado.");
      }
      base = invited.data() as Data;
      tx.delete(invitedRef);
      tx.delete(db.doc(`${INVITES}/${token}`));
    } else {
      if (!ladder.acceptsNewcomers) throw new HttpsError("permission-denied", "Este ranking só aceita atletas convidados.");
      const divisionId = typeof input.divisionId === "string" ? input.divisionId : "";
      const division = ladder.divisions.find((d) => d.id === divisionId);
      if (!division) throw new HttpsError("invalid-argument", "Escolha a divisão.");
      base = {divisionId, category: division.categories[division.categories.length - 1], history: [], paidManually: false};
    }
    // Antes da 1ª rodada o convidado guarda a posição; depois, entra no fim no próximo fechamento.
    const keepsPosition = ladder.status === "draft" && invitedEntryId != null;
    tx.set(ownRef, {
      ...base,
      uid,
      status: "active",
      name: displayNameOf(profile),
      photoUrl: photoUrlOf(profile),
      consecutiveWalkovers: 0,
      position: keepsPosition ? base.position ?? null : null,
      joinedAt: Timestamp.fromMillis(nowMs),
    });
    return {result: {ladderId, newcomer: !keepsPosition}, notifications: []};
  });
}

/** WhatsApp do grupo: só para quem é do grupo e para o organizador. */
export async function groupContactsCore(db: Firestore, uid: string, input: Data, isManagerOrAdmin: (ladder: LadderDoc) => boolean): Promise<AthleteResult> {
  const {ladderId, groupId} = ids(input);
  const [ladderSnap, groupSnap] = await Promise.all([
    db.doc(`${LADDERS}/${ladderId}`).get(),
    db.doc(`${LADDERS}/${ladderId}/${GROUPS}/${groupId}`).get(),
  ]);
  const ladder = parseLadder(ladderSnap.data() as Data | undefined);
  const group = parseGroup(groupSnap.data() as Data | undefined);
  if (!group.athleteIds.includes(uid) && !isManagerOrAdmin(ladder)) {
    throw new HttpsError("permission-denied", "Contato disponível só para o grupo.");
  }
  const users = await db.getAll(...group.athleteIds.map((a) => db.doc(`users/${a}`)));
  const contacts = users
    .map((u, i) => ({uid: group.athleteIds[i]!, whatsapp: whatsappDigits((u.data() as Data | undefined)?.phoneNumber as string | undefined)}))
    .filter((c) => c.uid !== uid && c.whatsapp != null);
  return {result: {contacts}, notifications: []};
}

