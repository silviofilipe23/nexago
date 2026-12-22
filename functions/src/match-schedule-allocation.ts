import type {Firestore, Timestamp} from "firebase-admin/firestore";
import {cascadeTeamStart, type TeamGames} from "./team-schedule-intervals";
import {artifactsMatchesPath} from "./firebase-paths";
import {
  kobFreeAt,
  kobPhaseFloor,
  kobVacancyIds,
  newKobScheduleState,
  recordKobGame,
  type KobScheduleState,
} from "./king-of-beach-schedule";
import {isKingOfBeachMatch, isMatchCanceled, isMatchCompleted} from "./match-status";

/**
 * Compara duas partidas pela numeração GLOBAL cronológica (`matchNumber`).
 * NÃO comparar por `round`: em dupla eliminação, WB, LB, 3º lugar e final têm
 * cada um sua própria contagem de round reiniciando em 1, então "round" não é
 * uma sequência global — comparar por ele antes do matchNumber agendava a
 * final e o 3º lugar (round 1 na sua chave) antes da WB/LB R2.
 */
export function compareByMatchNumber(
  a: {matchNumber?: number},
  b: {matchNumber?: number},
): number {
  return (a.matchNumber ?? 0) - (b.matchNumber ?? 0);
}

/**
 * Troca entre rodadas King of the Court, em minutos.
 *
 * A duração configurada é o tempo de JOGO da rodada; o slot de quadra precisa
 * da troca também, senão a grade sai com as rodadas coladas uma na outra e o
 * dia inteiro estoura logo na primeira. É o mesmo colchão do desenho da etapa
 * (`docs/product/king-of-court-plan.md`, seção 7).
 */
export const KOC_CHANGEOVER_MIN = 5;

/**
 * Equipes cujos atletas jogam a partida, para quem vai avisar PESSOAS: todo id
 * devolvido é de equipe inscrita.
 *
 * A rodada KOTC grava `teamAId`/`teamBId` VAZIOS e põe o elenco em
 * `kocTeamIds`: colher só os dois lados deixaria a rodada sem marcar ninguém
 * ocupado, e a mesma dupla poderia ser agendada para um duelo no mesmo horário
 * em que está na rodada.
 *
 * No Rei/Rainha da Praia os lados são chaves de um jogo só (`kobside_…`):
 * o elenco é só `kobTeamIds`, vazio enquanto a partida é vaga.
 */
export function matchRosterTeamIds(data: FirebaseFirestore.DocumentData): string[] {
  const out: string[] = [];
  const push = (value: unknown): void => {
    if (typeof value !== "string") return;
    const id = value.trim();
    if (id && !out.includes(id)) out.push(id);
  };
  if (isKingOfBeachMatch(data.matchType)) {
    if (Array.isArray(data.kobTeamIds)) data.kobTeamIds.forEach(push);
    return out;
  }
  push(data.teamAId);
  push(data.teamBId);
  if (Array.isArray(data.kocTeamIds)) for (const id of data.kocTeamIds) push(id);
  return out;
}

/**
 * Quem a partida ocupa naquele horário, para calcular conflito de AGENDA. É o
 * elenco; na vaga do Rei/Rainha da Praia, os rótulos viram ids virtuais. Para
 * avisar pessoas, use `matchRosterTeamIds`.
 */
export function matchTeamIds(data: FirebaseFirestore.DocumentData): string[] {
  const roster = matchRosterTeamIds(data);
  return roster.length === 0 && isKingOfBeachMatch(data.matchType) ? kobVacancyIds(data) : roster;
}

/**
 * Quanto tempo de quadra a partida ocupa, em minutos.
 *
 * A rodada KOTC tem a sua própria duração no snapshot `kocConfig.durationSec`,
 * e ela VARIA POR FASE (a final costuma ser mais longa que a classificatória).
 * Reservar o padrão do dia erraria nas duas direções: sobraria quadra numa
 * rodada de 15 min e faltaria numa de 40.
 */
export function matchDurationMin(
  data: FirebaseFirestore.DocumentData,
  fallbackMin: number,
): number {
  const config = data.kocConfig;
  const raw = config && typeof config === "object" ?
    (config as Record<string, unknown>).durationSec :
    undefined;
  const sec = Number(raw);
  if (!Number.isFinite(sec) || sec <= 0) return fallbackMin;
  return Math.ceil(sec / 60) + KOC_CHANGEOVER_MIN;
}

/**
 * Janela em que a partida segura a quadra, ou `null` se não segura.
 *
 * Encerrada libera a quadra no fim REAL (`matchEndedAt`), não no previsto:
 * a partida que acabou antes do horário travava a quadra até o fim planejado,
 * e o organizador não conseguia pôr a próxima nela ("Quadra ocupada" com a
 * quadra vazia). Cancelada não segura nada. Encerrada sem `matchEndedAt`
 * (dado antigo) fica no previsto.
 */
export function courtOccupancyWindow(
  data: FirebaseFirestore.DocumentData,
  fallbackMin: number,
): {start: Date; end: Date} | null {
  if (!data.scheduleTime || isMatchCanceled(data.status)) return null;
  const start = (data.scheduleTime as Timestamp).toDate();
  const planned = data.scheduleEndTime ?
    (data.scheduleEndTime as Timestamp).toDate() :
    new Date(start.getTime() + matchDurationMin(data, fallbackMin) * 60 * 1000);
  if (!isMatchCompleted(data.status)) return {start, end: planned};
  const ended = (data.matchEndedAt as Timestamp | undefined)?.toDate?.();
  return {start, end: ended && ended < planned ? ended : planned};
}

/** Jogos de Rei/Rainha da Praia que já têm horário, para a alocação partir deles. */
export function seedKobSchedule(
  matches: readonly FirebaseFirestore.DocumentData[],
  fallbackMin: number,
): KobScheduleState {
  const state = newKobScheduleState();
  for (const data of matches) {
    if (!isKingOfBeachMatch(data.matchType)) continue;
    const window = courtOccupancyWindow(data, fallbackMin);
    if (window) recordKobGame(state, data, matchTeamIds(data), window);
  }
  return state;
}

/**
 * De quais rodadas esta depende, por `matchNumber`. Vazio para partidas de
 * duelo e para a rodada KOTC que já nasce com elenco fechado.
 */
export function kocSourceMatchNumbers(
  data: FirebaseFirestore.DocumentData,
): number[] {
  const slots = data.kocQualifiers;
  if (!Array.isArray(slots)) return [];
  const out = new Set<number>();
  for (const slot of slots) {
    const from = Number((slot as {fromMatchNumber?: unknown})?.fromMatchNumber);
    if (Number.isFinite(from) && from > 0) out.add(from);
  }
  return [...out];
}

export interface CourtAllocationSlot {
  matchId: string;
  courtId: string;
  start: Date;
  end: Date;
}

/**
 * Aloca sequencialmente cada partida de `unscheduled` (ordenada por
 * `compareByMatchNumber`) numa das `courts`, escolhendo sempre a quadra que
 * fica livre mais cedo (guloso), respeitando `courtBusyUntil`/`teamBusyUntil`
 * de entrada — que são MUTADOS a cada alocação, então o chamador os vê
 * atualizados ao final. Núcleo compartilhado entre `autoScheduleTournamentDay`
 * (grade do dia inteiro, courts = todas) e `recalculateCourtSchedule`
 * (cascata incremental restrita a uma quadra só).
 */
export function allocateCourtSlots(params: {
  courts: ReadonlyArray<{id: string}>;
  unscheduled: FirebaseFirestore.QueryDocumentSnapshot[];
  courtBusyUntil: Record<string, Date>;
  teamBusyUntil: Record<string, Date>;
  /**
   * Jogos FIXOS das equipes (já marcados, fora deste lote), como intervalos.
   * Usado pela cascata, que recalcula uma quadra só: o jogo que a equipe fará
   * depois em outra quadra só empurra a partida se os dois se sobrepõem, com o
   * descanso mínimo. Não é mutado; o que este lote aloca segue em `teamBusyUntil`.
   */
  teamGames?: TeamGames;
  /**
   * Horário já publicado de cada partida (id → instante), para `teamGames`.
   * A partida que passou dele está ATRASADA, e aí o descanso contra o próximo
   * jogo fixo da equipe cede; ver `cascadeTeamStart`.
   */
  publishedStartById?: Record<string, Date>;
  /**
   * `unscheduled` já vem na ordem em que deve ser alocado. Usado por
   * `allocateCourtQueue`, que decide quem passa na frente; quem muda a ordem
   * responde por não pôr uma partida antes daquela de que ela depende.
   */
  keepOrder?: boolean;
  durationMin: number;
  minRestMin: number;
  avoidAthleteConflict: boolean;
  dayStart: Date;
  /**
   * Piso de início por partida (id → instante). Usado pela cascata para não
   * puxar ninguém para antes do colchão de aviso; `autoScheduleTournamentDay`
   * não passa nada e segue alocando a partir do `dayStart`.
   */
  minStartById?: Record<string, Date>;
  /**
   * Fim das partidas JÁ agendadas, por `matchNumber`. Alimenta a dependência
   * das rodadas King of the Court quando a rodada de origem não está neste
   * lote — sem isso a rodada seguinte seria alocada como se a origem não
   * existisse.
   */
  endByMatchNumber?: Record<number, Date>;
  /** Jogos de Rei/Rainha da Praia já agendados (`seedKobSchedule`). Também é mutado. */
  kobSchedule?: KobScheduleState;
}): CourtAllocationSlot[] {
  const {
    courts,
    unscheduled,
    courtBusyUntil,
    teamBusyUntil,
    teamGames,
    publishedStartById,
    keepOrder,
    durationMin,
    minRestMin,
    avoidAthleteConflict,
    dayStart,
    minStartById,
    kobSchedule = newKobScheduleState(),
  } = params;

  /**
   * Fim de cada rodada por `matchNumber` — o que torna a dependência da KOTC
   * exigível.
   *
   * A rodada que nasce só com `kocQualifiers` NÃO tem `kocTeamIds`: o elenco
   * dela só existe quando a rodada de origem termina. Como `matchTeamIds`
   * devolve vazio, não havia conflito de atleta nenhum para empurrá-la, e o
   * alocador guloso punha a 2ª rodada da chave no MESMO horário da 1ª, em
   * outra quadra — com as mesmas duplas — e a final junto com as semis.
   */
  const endByMatchNumber: Record<number, Date> = {...(params.endByMatchNumber ?? {})};

  const slots: CourtAllocationSlot[] = [];
  const sorted = keepOrder ? [...unscheduled] : [...unscheduled].sort((a, b) =>
    compareByMatchNumber(a.data(), b.data()),
  );

  for (const doc of sorted) {
    const data = doc.data();

    // A rodada só pode começar depois que TODAS as suas fontes terminarem. A
    // duração já inclui o changeover (`matchDurationMin`), então o fim da
    // origem é o piso.
    let dependencyFloor: Date | null = kobPhaseFloor(kobSchedule, data);
    for (const from of kocSourceMatchNumbers(data)) {
      const end = endByMatchNumber[from];
      if (end && (!dependencyFloor || end > dependencyFloor)) dependencyFloor = end;
    }

    // Quadra já definida pelo organizador (partida com quadra e ainda sem horário):
    // o horário é procurado SÓ nela — a quadra é o que as atletas já estão vendo.
    // Fora das quadras deste lote (desmarcada no painel) a preferência não vale.
    const pinnedCourtId = String(data.courtId ?? "").trim();
    const pinned = courts.filter((court) => court.id === pinnedCourtId);
    const pool = pinned.length > 0 ? pinned : courts;

    const gameMin = matchDurationMin(data, durationMin);
    const candidates = pool.map((court) => {
      let start = courtBusyUntil[court.id] ?? dayStart;
      if (start < dayStart) start = new Date(dayStart);

      if (avoidAthleteConflict) {
        for (const tid of matchTeamIds(data)) {
          const busy = teamBusyUntil[tid];
          if (busy && busy > start) start = busy;
        }
      }

      // O piso entra ANTES da comparação entre quadras, como o ajuste de
      // conflito: comparar um candidato já ajustado contra outro cru elege a
      // quadra errada.
      if (dependencyFloor && dependencyFloor > start) start = new Date(dependencyFloor);

      const floor = minStartById?.[doc.id];
      if (floor && floor > start) start = new Date(floor);

      // Por último: os pisos acima podem cair dentro de um jogo do atleta, e o
      // horário que se compara com os intervalos é o definitivo.
      if (avoidAthleteConflict) {
        start = kobFreeAt(kobSchedule, matchTeamIds(data), data, start, {
          durationMin: gameMin,
          minRestMin,
        });
      }

      return {courtId: court.id, start};
    });
    // Jogos fixos das equipes entram por último, e ainda antes da comparação
    // entre quadras: os pisos acima podem cair dentro de um deles, e o horário
    // que se compara com os intervalos é o definitivo.
    const fitted = avoidAthleteConflict && teamGames ?
      candidates.map((candidate) => ({
        ...candidate,
        start: cascadeTeamStart(teamGames, matchTeamIds(data), candidate.start, {
          durationMin: matchDurationMin(data, durationMin),
          minRestMin,
          publishedStart: publishedStartById?.[doc.id],
        }),
      })) :
      candidates;
    // `courts` nunca é vazio (ambos os chamadores garantem isso), então
    // `reduce` sem valor inicial é seguro e tipa como não-opcional.
    const chosen = fitted.reduce((best, c) => (c.start < best.start ? c : best));
    const chosenCourt = chosen.courtId;
    const chosenStart = chosen.start;

    const end = new Date(
      chosenStart.getTime() + gameMin * 60 * 1000,
    );
    slots.push({matchId: doc.id, courtId: chosenCourt, start: chosenStart, end});
    courtBusyUntil[chosenCourt] = end;
    const number = Number(data.matchNumber);
    if (Number.isFinite(number)) endByMatchNumber[number] = end;

    if (isKingOfBeachMatch(data.matchType)) {
      recordKobGame(kobSchedule, data, matchTeamIds(data), {start: chosenStart, end});
    } else if (avoidAthleteConflict) {
      const teamRestUntil = new Date(end.getTime() + minRestMin * 60 * 1000);
      for (const tid of matchTeamIds(data)) {
        teamBusyUntil[tid] = teamRestUntil;
      }
    }
  }

  return slots;
}

/** Todas as partidas do torneio (opcionalmente restritas a um `dayKey`). */
export async function loadTournamentMatches(
  db: Firestore,
  projectId: string,
  tournamentId: string,
  dayKey?: string,
): Promise<FirebaseFirestore.QueryDocumentSnapshot[]> {
  let query: FirebaseFirestore.Query = db
    .collection(artifactsMatchesPath(projectId))
    .where("tournamentId", "==", tournamentId);
  const dk = dayKey?.trim();
  if (dk) {
    query = query.where("dayKey", "==", dk);
  }
  const snap = await query.get();
  return snap.docs;
}
