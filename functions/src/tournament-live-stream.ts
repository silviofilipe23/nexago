/**
 * Transmissão ao vivo do torneio no YouTube (caminho A: vídeo embutido no app e no portal).
 *
 * O painel (tela "Transmissão") grava `tournaments/{id}/broadcast/stream` — gestão e Mídia,
 * pelas rules. Este gatilho faz duas coisas quando esse doc muda:
 *
 * 1. **Espelha** a live no doc do torneio (`liveStream`), que o app, o portal do atleta e `/t/:id`
 *    já escutam. Assim ninguém abre listener novo só para saber se há vídeo, e a listagem pode
 *    mostrar o selo AO VIVO. A escrita no torneio acontece só no início e no fim da live (e na
 *    troca de link/quadra), não a cada ajuste do painel.
 * 2. **Avisa** "Começou a transmissão", uma vez por torneio por dia (trava em
 *    `tournamentLiveStreamPushes`), para inscritos confirmados, quem segue alguma partida do
 *    torneio e quem segue o organizador. Reentrega do gatilho, "Encerrar" e "No ar" de novo, ou a
 *    troca do link no meio da tarde (o YouTube gera um id novo quando a live cai) não repetem o push.
 */

import {FieldValue, Timestamp, getFirestore, type Firestore} from "firebase-admin/firestore";
import {onDocumentWritten} from "firebase-functions/v2/firestore";
import * as logger from "firebase-functions/logger";

import {EVENT_TIME_ZONE} from "./event-timezone";
import {artifactsInscriptionsPath, artifactsTeamsPath, getFirebaseProjectId} from "./firebase-paths";
import {
  deliverNotificationToUser,
  loadUserNotificationPrefs,
  type DeliverNotificationInput,
  type UserNotificationPrefs,
  WEB_PUSH_PRIVATE_KEY,
  WEB_PUSH_PUBLIC_KEY,
  WEB_PUSH_SUBJECT,
} from "./notification-delivery";
import {
  ORGANIZER_FOLLOWERS_SUBCOLLECTION,
  ORGANIZER_PUBLIC_PROFILES_COLLECTION,
  type DocData,
} from "./organizer-public-profile";
import {registrationAthleteUids} from "./tournament-registration-pix-helpers";

export const LIVE_STREAM_PUSH_TYPE = "tournament_live_stream";
export const LIVE_STREAM_PUSHES_COLLECTION = "tournamentLiveStreamPushes";
const PUSH_BATCH = 20;

/** Id de vídeo do YouTube: 11 caracteres. Mesma regra das rules e do painel. */
const YOUTUBE_VIDEO_ID = /^[A-Za-z0-9_-]{11}$/;

/** O que o doc `broadcast/stream` diz, já validado. `null` = sem live no ar. */
export interface LiveStreamState {
  provider: "youtube";
  videoId: string;
  courtId: string | null;
}

/** O que vai para `tournaments/{id}.liveStream`. */
export interface LiveStreamMirror extends LiveStreamState {
  startedAt: Timestamp | null;
}

export type Notify = (input: DeliverNotificationInput) => Promise<unknown>;
export type PrefsLoader = (userId: string) => Promise<UserNotificationPrefs>;

function str(value: unknown): string {
  return typeof value === "string" ? value.trim() : "";
}

/** Live no ar segundo o doc do painel. Qualquer coisa fora do contrato conta como "sem live". */
export function liveStreamStateOf(data: DocData | null | undefined): LiveStreamState | null {
  if (!data || data.status !== "live" || data.provider !== "youtube") return null;
  const videoId = str(data.videoId);
  if (!YOUTUBE_VIDEO_ID.test(videoId)) return null;
  return {provider: "youtube", videoId, courtId: str(data.courtId) || null};
}

function sameState(a: LiveStreamState | null, b: LiveStreamState | null): boolean {
  if (!a || !b) return a === b;
  return a.videoId === b.videoId && a.courtId === b.courtId;
}

/** Espelho atual no doc do torneio, no mesmo formato de `liveStreamStateOf`. */
export function mirroredStateOf(tournament: DocData | null | undefined): LiveStreamState | null {
  const raw = tournament?.liveStream;
  if (!raw || typeof raw !== "object") return null;
  return liveStreamStateOf({...(raw as DocData), status: "live"});
}

/**
 * O que gravar no torneio: o espelho novo, `"delete"` para tirar, ou `null` quando o torneio já
 * mostra o estado certo (evita acordar todo listener do torneio por nada).
 */
export function liveStreamMirrorUpdate(
  after: LiveStreamState | null,
  current: LiveStreamState | null,
  startedAt: Timestamp | null,
): LiveStreamMirror | "delete" | null {
  if (sameState(after, current)) return null;
  if (!after) return "delete";
  return {...after, startedAt};
}

/** Push só na passagem para "no ar". Trocar link ou quadra com a live já no ar não avisa. */
export function shouldAnnounceLiveStream(before: DocData | null, after: DocData | null): boolean {
  return liveStreamStateOf(before) == null && liveStreamStateOf(after) != null;
}

/** Trava diária: no máximo um "Começou a transmissão" por torneio por dia do evento. */
export function liveStreamPushLockId(tournamentId: string, nowMs: number): string {
  const day = new Date(nowMs).toLocaleDateString("en-CA", {timeZone: EVENT_TIME_ZONE});
  return `${tournamentId}_${day}`;
}

export function liveStreamPushContent(
  tournamentId: string,
  tournament: DocData,
): Omit<DeliverNotificationInput, "userId"> {
  const name = str(tournament.name);
  const path = `/torneios/${tournamentId}`;
  return {
    title: "Começou a transmissão",
    body: name ? `${name} está ao vivo. Toque para assistir.` : "O torneio está ao vivo. Toque para assistir.",
    type: LIVE_STREAM_PUSH_TYPE,
    requireInteraction: false,
    // `/torneios/{id}` existe no app (inclusive nos builds antigos, que só leem `url`) e no
    // portal do atleta: os dois abrem o torneio com o player no topo.
    data: {url: path, webUrl: path, tournamentId},
  };
}

async function confirmedAthleteUids(db: Firestore, tournamentId: string, projectId: string): Promise<string[]> {
  const inscriptions = await db.collection(artifactsInscriptionsPath(projectId))
    .where("tournamentId", "==", tournamentId)
    .get();
  // Mesmo critério de "confirmados" da Comunicação: paga e fora da lista de espera.
  const confirmed = inscriptions.docs
    .map((doc) => doc.data() as DocData)
    .filter((inscription) => inscription.isPaid === true && inscription.waitlist !== true);
  // Equipes numa leitura só (`getAll`), não uma por inscrição: torneio grande atrasaria o push.
  const teamIds = [...new Set(confirmed.map((inscription) => str(inscription.teamId)).filter(Boolean))];
  const teamSnaps = teamIds.length > 0 ?
    await db.getAll(...teamIds.map((id) => db.doc(`${artifactsTeamsPath(projectId)}/${id}`))) :
    [];
  const teams = new Map<string, DocData>();
  teamSnaps.forEach((snap, i) => {
    if (snap.exists) teams.set(teamIds[i], snap.data() as DocData);
  });
  const uids = new Set<string>();
  for (const inscription of confirmed) {
    const team = teams.get(str(inscription.teamId)) ?? null;
    for (const uid of registrationAthleteUids(inscription, team)) uids.add(uid);
  }
  return [...uids];
}

async function matchFollowerUids(db: Firestore, tournamentId: string): Promise<string[]> {
  const follows = await db.collectionGroup("followedMatches").where("tournamentId", "==", tournamentId).get();
  // `users/{uid}/followedMatches/{matchId}`: o dono é o avô do doc.
  return follows.docs
    .map((doc) => doc.ref.parent.parent?.id ?? "")
    .filter((uid) => uid.length > 0);
}

async function organizerFollowerUids(db: Firestore, organizerId: string): Promise<string[]> {
  if (!organizerId) return [];
  const followers = await db.collection(ORGANIZER_PUBLIC_PROFILES_COLLECTION).doc(organizerId)
    .collection(ORGANIZER_FOLLOWERS_SUBCOLLECTION).get();
  return followers.docs.map((doc) => doc.id);
}

/** Inscritos confirmados + seguidores de partida + seguidores do organizador, sem repetir. */
export async function liveStreamRecipients(
  db: Firestore,
  tournamentId: string,
  tournament: DocData,
  projectId: string = getFirebaseProjectId(),
): Promise<string[]> {
  const organizerId = str(tournament.managerId);
  const groups = await Promise.all([
    confirmedAthleteUids(db, tournamentId, projectId),
    matchFollowerUids(db, tournamentId),
    organizerFollowerUids(db, organizerId),
  ]);
  const all = new Set(groups.flat());
  // Quem opera a live não precisa ser avisado de que ela começou.
  all.delete(organizerId);
  return [...all];
}

/**
 * Envia o aviso. Quem desligou o push ou o tema "Reservas e jogos" recebe só no histórico
 * do app (`skipPush`), como os outros avisos de torneio. Um aviso que falha não segura os outros.
 */
async function notifyRecipients(
  recipients: readonly string[],
  content: Omit<DeliverNotificationInput, "userId">,
  tournamentId: string,
  deps: Pick<LiveStreamDeps, "notify" | "loadPrefs">,
): Promise<void> {
  for (let i = 0; i < recipients.length; i += PUSH_BATCH) {
    await Promise.all(recipients.slice(i, i + PUSH_BATCH).map(async (userId) => {
      try {
        const prefs = await deps.loadPrefs(userId);
        const skipPush = !prefs.pushEnabled || !prefs.bookingsAndGamesTopic;
        await deps.notify({userId, ...content, skipPush});
      } catch (error) {
        logger.warn("liveStreamPush: aviso falhou", {userId, tournamentId, error});
      }
    }));
  }
}

function isAlreadyExists(error: unknown): boolean {
  const code = (error as {code?: unknown})?.code;
  return code === 6 || code === "already-exists" || /already exists/i.test(String((error as Error)?.message));
}

export interface LiveStreamDeps {
  notify: Notify;
  loadPrefs: PrefsLoader;
  projectId?: string;
}

/** Corpo do gatilho, testável com o Firestore fake. */
export async function handleLiveStreamWritten(
  db: Firestore,
  tournamentId: string,
  before: DocData | null,
  after: DocData | null,
  nowMs: number,
  deps: LiveStreamDeps,
): Promise<void> {
  const tournament = await syncLiveStreamMirror(db, tournamentId, nowMs);
  if (!tournament) return;
  if (!shouldAnnounceLiveStream(before, after)) return;

  // Destinatários ANTES da trava: se a consulta falhar (ex.: índice de `followedMatches` ainda
  // construindo), a trava não fica presa e o próximo "Pôr no ar" do dia tenta de novo.
  const projectId = deps.projectId ?? getFirebaseProjectId();
  const recipients = await liveStreamRecipients(db, tournamentId, tournament, projectId);

  const lockRef = db.collection(LIVE_STREAM_PUSHES_COLLECTION).doc(liveStreamPushLockId(tournamentId, nowMs));
  try {
    // Criada já como `sending`: se a function cair no meio, preferimos perder um aviso a duplicar.
    await lockRef.create({tournamentId, status: "sending", createdAt: Timestamp.fromMillis(nowMs)});
  } catch (error) {
    if (isAlreadyExists(error)) return;
    throw error;
  }
  await notifyRecipients(recipients, liveStreamPushContent(tournamentId, tournament), tournamentId, deps);
  await lockRef.update({status: "sent", sentAt: Timestamp.fromMillis(nowMs), recipients: recipients.length});
}

/**
 * Espelha no torneio o estado ATUAL de `broadcast/stream`, relido numa transação — e não o
 * `after` do evento. Gatilhos chegam fora de ordem: com "Pôr no ar" e "Encerrar" em sequência, o
 * evento do "Pôr no ar" processado por último regravaria uma live já encerrada. Devolve o doc do
 * torneio (ou `null` se ele não existe mais).
 */
async function syncLiveStreamMirror(db: Firestore, tournamentId: string, nowMs: number): Promise<DocData | null> {
  const tournamentRef = db.collection("tournaments").doc(tournamentId);
  const streamRef = tournamentRef.collection("broadcast").doc("stream");
  return db.runTransaction(async (tx) => {
    const tournamentSnap = await tx.get(tournamentRef);
    if (!tournamentSnap.exists) return null;
    const tournament = tournamentSnap.data() as DocData;
    const streamSnap = await tx.get(streamRef);
    const stream = streamSnap.exists ? (streamSnap.data() as DocData) : null;
    const startedAt = stream?.startedAt instanceof Timestamp ? stream.startedAt : Timestamp.fromMillis(nowMs);
    const mirror = liveStreamMirrorUpdate(liveStreamStateOf(stream), mirroredStateOf(tournament), startedAt);
    if (mirror === "delete") {
      tx.update(tournamentRef, {liveStream: FieldValue.delete()});
    } else if (mirror) {
      tx.update(tournamentRef, {liveStream: mirror});
    }
    return tournament;
  });
}

function dataOf(snap: {exists: boolean; data: () => unknown} | undefined): DocData | null {
  return snap?.exists ? (snap.data() ?? {}) as DocData : null;
}

export const onTournamentLiveStreamWritten = onDocumentWritten(
  {
    document: "tournaments/{tournamentId}/broadcast/stream",
    // Fan-out para inscritos + seguidores pode passar do teto padrão de 60 s.
    timeoutSeconds: 540,
    secrets: [WEB_PUSH_PUBLIC_KEY, WEB_PUSH_PRIVATE_KEY, WEB_PUSH_SUBJECT],
  },
  async (event) => {
    await handleLiveStreamWritten(
      getFirestore(),
      event.params.tournamentId,
      dataOf(event.data?.before),
      dataOf(event.data?.after),
      Date.now(),
      {notify: deliverNotificationToUser, loadPrefs: loadUserNotificationPrefs},
    );
  },
);
