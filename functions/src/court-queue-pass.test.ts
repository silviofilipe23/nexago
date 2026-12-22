import {describe, it} from "node:test";
import assert from "node:assert/strict";
import {allocateCourtQueue} from "./court-queue-pass";
import {allocateCourtSlots} from "./match-schedule-allocation";

const at = (hhmm: string): Date => new Date(`2026-08-25T${hhmm}:00-03:00`);
const game = (start: string, end: string): {start: Date; end: Date} => ({start: at(start), end: at(end)});

function fakeDoc(id: string, data: Record<string, unknown>): FirebaseFirestore.QueryDocumentSnapshot {
  return {id, data: () => data} as unknown as FirebaseFirestore.QueryDocumentSnapshot;
}

const duel = (id: string, matchNumber: number, teamAId: string, teamBId: string) =>
  fakeDoc(id, {matchNumber, teamAId, teamBId});

type Params = Parameters<typeof allocateCourtSlots>[0];

/** Quadra 1 livre às 14:40; a fila estava publicada de 14:30 em diante. */
function params(overrides: Partial<Params>): Params {
  return {
    courts: [{id: "court-1"}],
    unscheduled: [],
    courtBusyUntil: {"court-1": at("14:40")},
    teamBusyUntil: {},
    durationMin: 30,
    minRestMin: 30,
    avoidAthleteConflict: true,
    dayStart: at("14:40"),
    ...overrides,
  };
}

const starts = (slots: Array<{matchId: string; start: Date}>): string[] =>
  slots.map((slot) => `${slot.matchId} ${slot.start.toISOString()}`);
const expected = (...rows: Array<[string, string]>): string[] =>
  rows.map(([id, hhmm]) => `${id} ${at(hhmm).toISOString()}`);

describe("allocateCourtQueue", () => {
  const queue = [duel("x", 1, "b1", "b2"), duel("y", 2, "c1", "c2"), duel("z", 3, "c3", "c4")];
  const publishedStartById = {x: at("14:30"), y: at("15:00"), z: at("15:30")};

  it("sem ninguém preso, devolve o mesmo que a alocação em ordem", () => {
    const input = (): Params => params({unscheduled: queue, teamGames: {}, publishedStartById});
    assert.deepEqual(starts(allocateCourtQueue(input())), starts(allocateCourtSlots(input())));
  });

  it("quem está presa por um jogo da equipe deixa a fila passar", () => {
    // b2 joga em outra quadra das 15:00 às 15:30: x só pode às 16:00.
    const slots = allocateCourtQueue(params({
      unscheduled: queue,
      teamGames: {b2: [game("15:00", "15:30")]},
      publishedStartById,
    }));
    assert.deepEqual(starts(slots), expected(["y", "14:40"], ["z", "15:10"], ["x", "16:00"]));
  });

  it("não passa quem tiraria da presa a única vaga dela", () => {
    // b2 tem jogos às 15:00–15:30 e 16:30–17:00: x só cabe às 16:00 em ponto.
    // z às 15:40 terminaria 16:10 e mandaria x para depois das 17:30.
    const slots = allocateCourtQueue(params({
      unscheduled: queue,
      courtBusyUntil: {"court-1": at("15:10")},
      dayStart: at("15:10"),
      teamGames: {b2: [game("15:00", "15:30"), game("16:30", "17:00")]},
      publishedStartById,
    }));
    assert.deepEqual(starts(slots), expected(["y", "15:10"], ["x", "16:00"], ["z", "16:30"]));
  });

  it("partida sem os dois lados definidos não passa e segura quem vem atrás", () => {
    const slots = allocateCourtQueue(params({
      unscheduled: [queue[0], duel("sf", 2, "", ""), queue[2]],
      teamGames: {b2: [game("15:00", "15:30")]},
      publishedStartById: {x: at("14:30"), sf: at("15:00"), z: at("15:30")},
    }));
    assert.deepEqual(starts(slots), expected(["x", "16:00"], ["sf", "16:30"], ["z", "17:00"]));
  });

  it("quem só espera o horário publicado não é ultrapassada", () => {
    // x está publicada para 16:00 e não pode adiantar, por causa do descanso
    // depois do jogo das 15:00. Não é atraso: a fila fica na ordem.
    const slots = allocateCourtQueue(params({
      unscheduled: queue,
      teamGames: {b2: [game("15:00", "15:30")]},
      publishedStartById: {x: at("16:00"), y: at("16:30"), z: at("17:00")},
    }));
    assert.deepEqual(starts(slots), expected(["x", "16:00"], ["y", "16:30"], ["z", "17:00"]));
  });

  it("a fila parte da ordem publicada, não do número da partida", () => {
    // x (nº 1) já foi passada para trás num recálculo anterior.
    const slots = allocateCourtQueue(params({
      unscheduled: queue,
      teamGames: {},
      publishedStartById: {y: at("14:40"), z: at("15:10"), x: at("15:40")},
    }));
    assert.deepEqual(starts(slots), expected(["y", "14:40"], ["z", "15:10"], ["x", "15:40"]));
  });

  it("a ordem publicada não leva ninguém para antes de uma partida com lado em aberto", () => {
    const slots = allocateCourtQueue(params({
      unscheduled: [queue[0], duel("sf", 2, "", ""), queue[2]],
      teamGames: {},
      publishedStartById: {z: at("14:40"), sf: at("15:10"), x: at("15:40")},
    }));
    assert.deepEqual(starts(slots), expected(["x", "14:40"], ["sf", "15:10"], ["z", "15:40"]));
  });

  it("não altera o estado que recebeu", () => {
    const courtBusyUntil = {"court-1": at("14:40")};
    const teamBusyUntil = {};
    allocateCourtQueue(params({
      unscheduled: queue,
      courtBusyUntil,
      teamBusyUntil,
      teamGames: {b2: [game("15:00", "15:30")]},
      publishedStartById,
    }));
    assert.deepEqual(courtBusyUntil, {"court-1": at("14:40")});
    assert.deepEqual(teamBusyUntil, {});
  });
});
