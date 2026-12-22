import {
  FieldValue,
  Timestamp,
  type Firestore,
} from "firebase-admin/firestore";
import * as logger from "firebase-functions/logger";
import {isKingOfBeachMatch, isMatchCanceled, isMatchCompleted} from "./match-status";
import {deliverNotificationToUser} from "./notification-delivery";
import {eventTimeLabel} from "./event-timezone";
import {loadTeamMemberUids} from "./tournament-team-roster";
import {
  loadTournamentMatches,
  matchDurationMin,
  matchRosterTeamIds,
  matchTeamIds,
  seedKobSchedule,
} from "./match-schedule-allocation";
import type {TeamGame} from "./team-schedule-intervals";
import {allocateCourtQueue} from "./court-queue-pass";

/** Atraso no início a partir do qual a cascata considera que a fila escorregou. */
export const SCHEDULE_DRIFT_THRESHOLD_MIN = 10;

/**
 * Aviso mínimo, em minutos, para ANTECIPAR uma partida já publicada. A quadra
 * que vaga cedo puxa a fila, mas nunca para menos que isso a partir de agora —
 * o atleta se planejou pelo horário que viu no app e pode estar a caminho.
 * Só protege antecipação: atraso empurra na hora que a quadra vagou, senão ela
 * ficaria parada de castigo.
 */
export const MIN_ANTICIPATION_LEAD_MIN = 10;

export interface RecalcTrigger {
  tournamentId: string;
  dayKey: string;
  courtId: string;
  anchor: Date;
  triggerMatchId: string;
  /**
   * Posição da partida-gatilho na fila da quadra. A cascata só pode empurrar
   * quem vem DEPOIS dela: reagendar quem já está antes na fila arrasta
   * partidas que ninguém tocou (e, com a âncora no fim do gatilho, ainda as
   * jogaria por cima dele).
   */
  matchNumber: number;
}

/**
 * Decide se a atualização de uma partida deve disparar o recálculo em
 * cascata do restante da fila daquela quadra, e a partir de quando (âncora).
 * Cobre os três gatilhos do design (partida concluída — vitória normal ou
 * W.O., já que ambas só mudam `status` para completed —, início atrasado em
 * quadra, e reagendamento manual) com UMA regra: nunca reagir à própria
 * escrita da cascata (`scheduleRecalcAt` mudou nesta atualização), senão
 * o trigger do Firestore reprocessaria a si mesmo infinitamente.
 */
export function determineRecalcTrigger(
  matchId: string,
  before: Record<string, unknown> | undefined,
  after: Record<string, unknown> | undefined,
  defaultDurationMin: number,
): RecalcTrigger | null {
  if (!after) return null;

  const beforeRecalcAt = before?.scheduleRecalcAt as Timestamp | undefined;
  const afterRecalcAt = after.scheduleRecalcAt as Timestamp | undefined;
  if (afterRecalcAt && afterRecalcAt.toMillis() !== (beforeRecalcAt?.toMillis() ?? -1)) {
    return null;
  }

  const tournamentId = String(after.tournamentId ?? "").trim();
  const dayKey = String(after.dayKey ?? "").trim();
  const courtId = String(after.courtId ?? "").trim();
  if (!tournamentId || !dayKey || !courtId) return null;

  const wasCompleted = isMatchCompleted(before?.status);
  const isCompletedNow = isMatchCompleted(after.status);
  if (isCompletedNow && !wasCompleted) {
    const endedAt = after.matchEndedAt as Timestamp | undefined;
    if (!endedAt) return null;
    return {
      tournamentId,
      dayKey,
      courtId,
      anchor: endedAt.toDate(),
      triggerMatchId: matchId,
      matchNumber: Number(after.matchNumber ?? 0),
    };
  }

  const wasOnCourt = before?.queueStatus === "on_court";
  const isOnCourtNow = after.queueStatus === "on_court";
  if (isOnCourtNow && !wasOnCourt) {
    const startedAt = after.matchStartedAt as Timestamp | undefined;
    const scheduled = after.scheduleTime as Timestamp | undefined;
    if (!startedAt || !scheduled) return null;
    const delayMin = (startedAt.toMillis() - scheduled.toMillis()) / 60000;
    if (delayMin < SCHEDULE_DRIFT_THRESHOLD_MIN) return null;
    const anchor = new Date(
      startedAt.toDate().getTime() +
        matchDurationMin(after, defaultDurationMin) * 60 * 1000,
    );
    return {
      tournamentId,
      dayKey,
      courtId,
      anchor,
      triggerMatchId: matchId,
      matchNumber: Number(after.matchNumber ?? 0),
    };
  }

  if (isCompletedNow || isOnCourtNow) return null;

  const beforeTime = before?.scheduleTime as Timestamp | undefined;
  const afterTime = after.scheduleTime as Timestamp | undefined;
  const beforeCourtId = String(before?.courtId ?? "").trim();
  if (!afterTime) return null;
  const timeChanged = afterTime.toMillis() !== (beforeTime?.toMillis() ?? -1);
  const courtChanged = courtId !== beforeCourtId;
  if (timeChanged || courtChanged) {
    // A âncora é "quando a quadra fica livre para a PRÓXIMA partida", ou seja
    // o FIM da partida movida — usar o início dela alocaria a fila por cima
    // dela mesma.
    const afterEnd = after.scheduleEndTime as Timestamp | undefined;
    const anchor = afterEnd ?
      afterEnd.toDate() :
      new Date(
        afterTime.toDate().getTime() +
          matchDurationMin(after, defaultDurationMin) * 60 * 1000,
      );
    return {
      tournamentId,
      dayKey,
      courtId,
      anchor,
      triggerMatchId: matchId,
      matchNumber: Number(after.matchNumber ?? 0),
    };
  }

  return null;
}

export interface ScheduleShift {
  matchId: string;
  /** Duplas a avisar. Lista, e não dois lados: a rodada KOTC tem elenco, e com
   *  `teamAId`/`teamBId` vazios NINGUÉM era notificado do reagendamento. */
  teamIds: string[];
  oldStart: Date | null;
  newStart: Date;
  courtLabel: string;
}

/**
 * Recalcula a fila de UMA quadra a partir da âncora, reaproveitando o mesmo
 * núcleo guloso de `autoScheduleTournamentDay` (`allocateCourtSlots`), mas só
 * sobre as partidas daquela quadra/dia que ainda não começaram. Só o ATRASO
 * de uma partida faz o descanso ceder (`cascadeTeamStart`); fora isso, o descanso
 * mínimo (`minRestMin`) continua respeitado mesmo contra partidas em OUTRAS
 * quadras: `teamBusyUntil` é semeado com o dia inteiro, não só a quadra. Os
 * jogos de Rei/Rainha da Praia entram como intervalos (`seedKobSchedule`): só
 * empurra a fila quem se sobrepõe, não o jogo que o atleta fará mais tarde.
 */
export async function recalculateCourtSchedule(
  db: Firestore,
  projectId: string,
  trigger: RecalcTrigger,
  config: {durationMin: number; minRestMin: number; now?: Date},
): Promise<ScheduleShift[]> {
  const allMatches = await loadTournamentMatches(
    db,
    projectId,
    trigger.tournamentId,
    trigger.dayKey,
  );

  const triggerStart = (allMatches
    .find((doc) => doc.id === trigger.triggerMatchId)?.data().scheduleTime as Timestamp | undefined)
    ?.toMillis();
  const reassign = allMatches.filter((doc) => {
    if (doc.id === trigger.triggerMatchId) return false;
    const d = doc.data();
    if (String(d.courtId ?? "").trim() !== trigger.courtId) return false;
    // Só pula quem é comprovadamente anterior ao gatilho — anterior na fila E
    // no relógio. `matchNumber` sozinho não serve: a numeração REINICIA a cada
    // categoria (como o `poolId`), e o painel agenda por categoria, então uma
    // quadra com duas categorias na fila é o caso comum. Ali a categoria de
    // número baixo pode estar marcada bem DEPOIS da âncora: excluí-la faria o
    // alocador escrever por cima dela sem ninguém ser notificado.
    // Sem `scheduleEndTime` não dá pra provar que é anterior, então entra na
    // reatribuição — recalcular à toa é melhor que deixar passar sobreposição.
    const matchNumber = Number(d.matchNumber ?? 0);
    const scheduledEnd = d.scheduleEndTime ?
      (d.scheduleEndTime as Timestamp).toDate() :
      null;
    // Publicada do gatilho em diante, está ATRÁS dele na fila, seja qual for o
    // número: a cascata deixa passar na frente (`allocateCourtQueue`), e quem
    // saiu da frente fica com número menor e horário maior que o de quem passou.
    const scheduledStart = (d.scheduleTime as Timestamp | undefined)?.toMillis();
    const isQueuedBehindTrigger =
      triggerStart !== undefined && scheduledStart !== undefined && scheduledStart >= triggerStart;
    const isDefinitelyBeforeAnchor =
      matchNumber <= trigger.matchNumber &&
      !isQueuedBehindTrigger &&
      scheduledEnd !== null &&
      scheduledEnd.getTime() <= trigger.anchor.getTime();
    if (isDefinitelyBeforeAnchor) return false;
    if (isMatchCompleted(d.status) || isMatchCanceled(d.status)) return false;
    if (d.queueStatus === "on_court" || d.queueStatus === "completed") return false;
    return true;
  });
  if (reassign.length === 0) return [];

  const reassignIds = new Set(reassign.map((doc) => doc.id));
  // Jogos das equipes que a cascata NÃO mexe (outras quadras, e o que já passou
  // nesta), guardados como intervalos: o jogo que a equipe fará mais tarde em
  // outra quadra só empurra a fila se os dois se sobrepõem.
  const teamGames: Record<string, TeamGame[]> = {};
  for (const doc of allMatches) {
    if (reassignIds.has(doc.id)) continue;
    const d = doc.data();
    // Rei/Rainha da Praia tem a sua própria conta (`seedKobSchedule`, abaixo).
    if (!d.scheduleTime || isKingOfBeachMatch(d.matchType)) continue;
    const start = (d.scheduleTime as Timestamp).toDate();
    const end = d.scheduleEndTime ?
      (d.scheduleEndTime as Timestamp).toDate() :
      new Date(
        start.getTime() + matchDurationMin(d, config.durationMin) * 60 * 1000,
      );
    for (const tid of matchTeamIds(d)) {
      teamGames[tid] = [...(teamGames[tid] ?? []), {start, end}];
    }
  }

  // Piso de cada partida: `min(agora + colchão, horário publicado)`. Fica
  // abaixo do publicado, então nunca ADIA ninguém — só corta a antecipação.
  const now = config.now ?? new Date();
  const leadFloor = new Date(now.getTime() + MIN_ANTICIPATION_LEAD_MIN * 60 * 1000);
  const minStartById: Record<string, Date> = {};
  const publishedStartById: Record<string, Date> = {};
  for (const doc of reassign) {
    const published = doc.data().scheduleTime as Timestamp | undefined;
    if (!published) continue; // sem horário publicado não há promessa a proteger
    const publishedStart = published.toDate();
    minStartById[doc.id] = leadFloor < publishedStart ? leadFloor : publishedStart;
    publishedStartById[doc.id] = publishedStart;
  }

  const slots = allocateCourtQueue({
    courts: [{id: trigger.courtId}],
    unscheduled: reassign,
    courtBusyUntil: {[trigger.courtId]: trigger.anchor},
    teamBusyUntil: {},
    teamGames,
    publishedStartById,
    durationMin: config.durationMin,
    minRestMin: config.minRestMin,
    avoidAthleteConflict: true,
    dayStart: trigger.anchor,
    minStartById,
    kobSchedule: seedKobSchedule(
      allMatches.filter((doc) => !reassignIds.has(doc.id)).map((doc) => doc.data()),
      config.durationMin,
    ),
  });

  const matchesById = new Map(reassign.map((doc) => [doc.id, doc] as const));
  const shifts: ScheduleShift[] = [];
  for (const slot of slots) {
    const doc = matchesById.get(slot.matchId);
    if (!doc) continue;
    const data = doc.data();
    const oldStart = data.scheduleTime ? (data.scheduleTime as Timestamp).toDate() : null;
    try {
      await doc.ref.update({
        scheduleTime: Timestamp.fromDate(slot.start),
        scheduleEndTime: Timestamp.fromDate(slot.end),
        scheduleRecalcAt: FieldValue.serverTimestamp(),
        updatedAt: FieldValue.serverTimestamp(),
      });
    } catch (e) {
      logger.warn("recalculateCourtSchedule: falha ao atualizar partida", {matchId: slot.matchId, e});
      continue;
    }
    shifts.push({
      matchId: slot.matchId,
      teamIds: matchRosterTeamIds(data),
      oldStart,
      newStart: slot.start,
      courtLabel: String(data.courtName ?? trigger.courtId),
    });
  }
  return shifts;
}

/**
 * Avisa os atletas de TODA mudança de horário da cascata, por menor que seja:
 * quem se planejou pelo horário publicado é quem decide se 2 minutos importam.
 * A única partida que não gera push é a que a cascata regravou sem mexer no
 * relógio — aí não houve mudança para contar.
 */
export async function notifyScheduleShifts(
  db: Firestore,
  projectId: string,
  tournamentId: string,
  shifts: ScheduleShift[],
): Promise<void> {
  for (const shift of shifts) {
    const oldStart = shift.oldStart;
    // Sem horário anterior a partida não "mudou": ela acabou de ganhar um.
    const isFirstSchedule = oldStart === null;
    if (oldStart && shift.newStart.getTime() === oldStart.getTime()) continue;

    const title = isFirstSchedule ?
      "Sua partida foi agendada" :
      "Horário da sua partida mudou";
    const body = isFirstSchedule ?
      `Horário: ${eventTimeLabel(shift.newStart)} na ${shift.courtLabel}.` :
      `Nova previsão: ${eventTimeLabel(shift.newStart)} na ${shift.courtLabel}.`;

    for (const teamId of shift.teamIds) {
      // Elenco COMPLETO (trio/quarteto/quinteto incluídos), não só player1/2.
      const players = await loadTeamMemberUids(db, projectId, teamId);
      for (const playerId of players) {
        try {
          await deliverNotificationToUser({
            userId: playerId,
            title,
            body,
            type: "match_schedule_updated",
            data: {
              type: "match_schedule_updated",
              matchId: shift.matchId,
              tournamentId,
              newScheduleTime: shift.newStart.toISOString(),
            },
          });
        } catch (e) {
          logger.warn("notifyScheduleShifts: falha ao notificar", {matchId: shift.matchId, playerId, e});
        }
      }
    }
  }
}

/**
 * Ponto de entrada chamado pelo trigger de matches em TODA atualização (não
 * só conclusão): reagendamento manual e início atrasado não são "conclusão",
 * então dependeriam de um segundo trigger se ficassem atrás do guard de
 * `shouldPropagateMatchAdvance`.
 */
export async function handleDynamicRescheduleOnMatchUpdate(
  db: Firestore,
  projectId: string,
  matchId: string,
  before: Record<string, unknown> | undefined,
  after: Record<string, unknown> | undefined,
): Promise<void> {
  if (!after) return;
  const tournamentId = String(after.tournamentId ?? "").trim();
  if (!tournamentId) return;

  const tournamentSnap = await db.doc(`tournaments/${tournamentId}`).get();
  const matchOps = tournamentSnap.data()?.matchOps as Record<string, unknown> | undefined;
  // Ligado por padrão: só `false` explícito (o organizador desmarcou no painel
  // ou no app) desliga a cascata. Torneio antigo, sem `matchOps`, reagenda.
  if (matchOps?.dynamicRescheduleEnabled === false) return;

  const durationMin = (matchOps?.defaultMatchDurationMin as number) ?? 30;
  const minRestMin = (matchOps?.minRestBetweenMatchesMin as number) ?? 30;

  const trigger = determineRecalcTrigger(matchId, before, after, durationMin);
  if (!trigger) return;

  const shifts = await recalculateCourtSchedule(db, projectId, trigger, {durationMin, minRestMin});
  await notifyScheduleShifts(db, projectId, tournamentId, shifts);
}
