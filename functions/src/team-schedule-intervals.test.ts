import {describe, it} from "node:test";
import assert from "node:assert/strict";
import {cascadeTeamStart, teamFreeAt, type TeamGames} from "./team-schedule-intervals";
import {allocateCourtSlots} from "./match-schedule-allocation";

const at = (hhmm: string): Date => new Date(`2026-08-25T${hhmm}:00-03:00`);
const game = (start: string, end: string): {start: Date; end: Date} => ({start: at(start), end: at(end)});
const OPTIONS = {durationMin: 30, minRestMin: 30};

function freeAt(games: TeamGames, teamIds: string[], from: string): string {
  return teamFreeAt(games, teamIds, at(from), OPTIONS).toISOString();
}

describe("teamFreeAt", () => {
  it("sem jogo fixo, o horário pedido já serve", () => {
    assert.equal(freeAt({}, ["t1"], "14:00"), at("14:00").toISOString());
  });

  it("jogo fixo bem mais tarde não segura a equipe", () => {
    const games = {t1: [game("17:00", "17:30")]};
    assert.equal(freeAt(games, ["t1"], "14:40"), at("14:40").toISOString());
  });

  it("cabe ANTES do jogo fixo com o descanso exato", () => {
    // 15:00–15:30 + 30 de descanso = 16:00, hora do jogo fixo.
    const games = {t1: [game("16:00", "16:30")]};
    assert.equal(freeAt(games, ["t1"], "15:00"), at("15:00").toISOString());
  });

  it("um minuto a menos de descanso antes do jogo fixo joga para depois dele", () => {
    const games = {t1: [game("16:00", "16:30")]};
    assert.equal(freeAt(games, ["t1"], "15:01"), at("17:00").toISOString());
  });

  it("dentro do jogo fixo ou do descanso dele, sai no fim do descanso", () => {
    const games = {t1: [game("14:00", "14:30")]};
    assert.equal(freeAt(games, ["t1"], "14:10"), at("15:00").toISOString());
    assert.equal(freeAt(games, ["t1"], "14:45"), at("15:00").toISOString());
    assert.equal(freeAt(games, ["t1"], "15:00"), at("15:00").toISOString());
  });

  it("o salto que cai em outro jogo fixo continua até caber", () => {
    const games = {
      t1: [game("15:30", "16:00")],
      t2: [game("16:30", "17:00")],
    };
    // 14:40 esbarra no jogo de t1 -> 16:30, que é o jogo de t2 -> 17:30.
    assert.equal(freeAt(games, ["t1", "t2"], "14:40"), at("17:30").toISOString());
  });

  it("a ordem em que os jogos fixos chegam não importa", () => {
    // O banco não devolve as partidas em ordem de horário.
    const games = {t1: [game("16:30", "17:00"), game("15:30", "16:00")]};
    assert.equal(freeAt(games, ["t1"], "14:40"), at("17:30").toISOString());
  });

  it("jogo longo que engloba outro mais curto: vale o fim do mais longo", () => {
    const games = {t1: [game("15:00", "17:00"), game("15:30", "16:00")]};
    assert.equal(freeAt(games, ["t1"], "15:10"), at("17:30").toISOString());
  });

  it("jogos de outras equipes não contam", () => {
    const games = {t9: [game("14:00", "18:00")]};
    assert.equal(freeAt(games, ["t1", "t2"], "14:40"), at("14:40").toISOString());
  });
});

describe("cascadeTeamStart", () => {
  function startAt(games: TeamGames, from: string, publishedStart?: string): string {
    return cascadeTeamStart(games, ["t1"], at(from), {
      ...OPTIONS,
      publishedStart: publishedStart ? at(publishedStart) : undefined,
    }).toISOString();
  }

  it("sem horário publicado, vale o descanso inteiro", () => {
    const games = {t1: [game("15:30", "16:00")]};
    assert.equal(startAt(games, "14:40"), at("16:30").toISOString());
  });

  it("atrasada, pode terminar colada no próximo jogo da equipe", () => {
    const games = {t1: [game("15:30", "16:00")]};
    // Publicada 14:30; a quadra só vagou 14:40 e depois 15:00.
    assert.equal(startAt(games, "14:40", "14:30"), at("14:40").toISOString());
    assert.equal(startAt(games, "15:00", "14:30"), at("15:00").toISOString());
  });

  it("atrasada a ponto de se sobrepor, vai para depois do jogo com o descanso", () => {
    const games = {t1: [game("15:30", "16:00")]};
    assert.equal(startAt(games, "15:01", "14:30"), at("16:30").toISOString());
  });

  it("o descanso DEPOIS de um jogo da equipe não cede", () => {
    const games = {t1: [game("14:00", "14:30")]};
    assert.equal(startAt(games, "14:40", "14:35"), at("15:00").toISOString());
  });

  it("adiantada, só entra onde o descanso inteiro cabe", () => {
    const games = {t1: [game("15:00", "15:30")]};
    // Publicada 16:00. Às 14:20 terminaria 14:50, a 10 min do jogo: fica.
    assert.equal(startAt(games, "14:20", "16:00"), at("16:00").toISOString());
    // Às 13:40 termina 14:10, com 50 min de folga: pode adiantar.
    assert.equal(startAt(games, "13:40", "16:00"), at("13:40").toISOString());
  });
});

function fakeDoc(id: string, data: Record<string, unknown>): FirebaseFirestore.QueryDocumentSnapshot {
  return {id, data: () => data} as unknown as FirebaseFirestore.QueryDocumentSnapshot;
}

describe("allocateCourtSlots com teamGames", () => {
  const base = {
    courts: [{id: "court-1"}],
    unscheduled: [fakeDoc("m1", {matchNumber: 1, teamAId: "t1", teamBId: "t2"})],
    durationMin: 30,
    minRestMin: 30,
    dayStart: at("14:40"),
    teamGames: {t2: [game("15:20", "15:50")]},
  };

  it("encaixa a partida fora do jogo fixo da equipe, com o descanso", () => {
    const slots = allocateCourtSlots({
      ...base,
      courtBusyUntil: {},
      teamBusyUntil: {},
      avoidAthleteConflict: true,
    });
    assert.equal(slots[0].start.toISOString(), at("16:20").toISOString());
    assert.equal(slots[0].end.toISOString(), at("16:50").toISOString());
  });

  it("o piso da partida é aplicado ANTES de comparar com os jogos fixos", () => {
    // Às 14:40 caberia antes do jogo das 16:00. O piso leva a 15:10, e daí a
    // partida terminaria 15:40, sem os 30 min de descanso: vai para depois.
    const slots = allocateCourtSlots({
      ...base,
      courtBusyUntil: {},
      teamBusyUntil: {},
      avoidAthleteConflict: true,
      teamGames: {t2: [game("16:00", "16:30")]},
      minStartById: {m1: at("15:10")},
    });
    assert.equal(slots[0].start.toISOString(), at("17:00").toISOString());
  });

  it("sem evitar conflito de atleta, os jogos fixos são ignorados", () => {
    const slots = allocateCourtSlots({
      ...base,
      courtBusyUntil: {},
      teamBusyUntil: {},
      avoidAthleteConflict: false,
    });
    assert.equal(slots[0].start.toISOString(), at("14:40").toISOString());
  });
});
