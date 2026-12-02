import {describe, it} from "node:test";
import assert from "node:assert/strict";
import type {MatchRecord, TeamRecord} from "./head-to-head";
import {
  isRecapFresh,
  millisOf,
  parseRecapYear,
  recapBookingFromDoc,
  recapMatchesFromRecords,
  recapTournamentsFromDocs,
  recapYearRange,
  sandRankSpan,
  type RecapTournamentDoc,
} from "./year-recap-callable";

const ME = "me";
const MID_2026 = new Date(Date.UTC(2026, 5, 15, 15));

function team(id: string, player1Id: string, player2Id = ""): [string, TeamRecord] {
  return [id, {id, player1Id, player2Id}];
}

function match(overrides: Partial<MatchRecord> & Pick<MatchRecord, "id" | "teamAId" | "teamBId">): MatchRecord {
  return {
    status: "Completed",
    winnerId: overrides.teamAId,
    tournamentId: "t1",
    matchEndedAt: Date.UTC(2026, 2, 10, 15),
    ...overrides,
  };
}

function tournamentDoc(overrides: Partial<RecapTournamentDoc> & Pick<RecapTournamentDoc, "id">): RecapTournamentDoc {
  return {
    name: "Torneio",
    city: "Goiânia",
    startAtMs: Date.UTC(2026, 2, 10, 15),
    sport: "beachVolleyball",
    championTeamIds: [],
    ...overrides,
  };
}

describe("year-recap-callable · ano e cache", () => {
  it("aceita só anos entre o primeiro da retrospectiva e o corrente", () => {
    assert.equal(parseRecapYear(2026, MID_2026), 2026);
    assert.equal(parseRecapYear("2026", MID_2026), 2026);
    assert.equal(parseRecapYear(2025, MID_2026), null);
    assert.equal(parseRecapYear(2027, MID_2026), null);
    assert.equal(parseRecapYear(2026.5, MID_2026), null);
    assert.equal(parseRecapYear(undefined, MID_2026), null);
  });

  it("o ano começa e termina à meia-noite de São Paulo", () => {
    const {startMs, endMs} = recapYearRange(2026);
    assert.equal(new Date(startMs).toISOString(), "2026-01-01T03:00:00.000Z");
    assert.equal(new Date(endMs).toISOString(), "2027-01-01T03:00:00.000Z");
  });

  it("retrospectiva recente vale; antiga é refeita enquanto o ano corre", () => {
    const hour = 60 * 60 * 1000;
    assert.equal(isRecapFresh(2026, MID_2026.getTime() - hour, MID_2026), true);
    assert.equal(isRecapFresh(2026, MID_2026.getTime() - 13 * hour, MID_2026), false);
    assert.equal(isRecapFresh(2026, null, MID_2026), false);
  });

  it("retrospectiva gerada depois da virada do ano fica congelada", () => {
    const afterYear = Date.UTC(2027, 0, 2);
    assert.equal(isRecapFresh(2026, afterYear, new Date(Date.UTC(2027, 5, 1))), true);
  });

  it("millisOf entende Timestamp, segundos, epoch e ISO", () => {
    assert.equal(millisOf({toMillis: () => 5}), 5);
    assert.equal(millisOf({seconds: 2}), 2000);
    assert.equal(millisOf(7), 7);
    assert.equal(millisOf("2026-01-01T00:00:00Z"), Date.UTC(2026, 0, 1));
    assert.equal(millisOf("nada"), null);
    assert.equal(millisOf(null), null);
  });
});

describe("year-recap-callable · reservas", () => {
  const base = {arenaId: "a1", arenaName: "Arena", date: "2026-03-05", startTime: "19:00", endTime: "20:00", status: "confirmed"};

  it("reserva garantida e passada entra", () => {
    assert.deepEqual(recapBookingFromDoc(base, "2026-06-15"), {
      arenaId: "a1", arenaName: "Arena", dateKey: "2026-03-05", startTime: "19:00", endTime: "20:00",
    });
  });

  it("reserva cancelada, pendente ou futura fica fora", () => {
    assert.equal(recapBookingFromDoc({...base, status: "cancelled"}, "2026-06-15"), null);
    assert.equal(recapBookingFromDoc({...base, status: "pending_payment"}, "2026-06-15"), null);
    assert.equal(recapBookingFromDoc({...base, date: "2026-07-01"}, "2026-06-15"), null);
    assert.equal(recapBookingFromDoc({...base, date: ""}, "2026-06-15"), null);
  });
});

describe("year-recap-callable · partidas", () => {
  const teams = new Map<string, TeamRecord>([
    team("mine", ME, "bia"),
    team("theirs", "carol", "dani"),
    ["squad", {id: "squad", player1Id: "", player2Id: "", memberUids: ["x", "y", "z"]}],
  ]);
  const myTeamIds = new Set(["mine"]);
  const sports = new Map([["t1", "VOLEI_PRAIA"]]);

  it("monta a partida do ponto de vista do atleta, dos dois lados da chave", () => {
    const out = recapMatchesFromRecords(ME, [
      match({id: "m1", teamAId: "mine", teamBId: "theirs", sets: [{a: 21, b: 18}]}),
      match({id: "m2", teamAId: "theirs", teamBId: "mine", winnerId: "theirs", sets: [{a: 21, b: 12}]}),
    ], teams, myTeamIds, sports, new Map([["m1", {pre: 1400, post: 1412}]]));
    assert.equal(out.length, 2);
    assert.equal(out[0].won, true);
    assert.deepEqual(out[0].partnerUids, ["bia"]);
    assert.deepEqual(out[0].opponentUids, ["carol", "dani"]);
    assert.deepEqual(out[0].sets, [{mine: 21, theirs: 18}]);
    assert.equal(out[0].ratingPost, 1412);
    assert.equal(out[0].sportCode, "VOLEI_PRAIA");
    assert.equal(out[1].won, false);
    assert.deepEqual(out[1].sets, [{mine: 12, theirs: 21}]);
    assert.equal(out[1].ratingPre, null);
  });

  it("adversários de equipe vêm do elenco completo", () => {
    const out = recapMatchesFromRecords(ME, [
      match({id: "m1", teamAId: "mine", teamBId: "squad"}),
    ], teams, myTeamIds, sports, new Map());
    assert.deepEqual(out[0].opponentUids, ["x", "y", "z"]);
  });

  it("W.O. conta a vitória mas não os sets", () => {
    const out = recapMatchesFromRecords(ME, [
      match({id: "m1", teamAId: "mine", teamBId: "theirs", resultA: "W.O.", resultB: "0", sets: [{a: 21, b: 0}]}),
    ], teams, myTeamIds, sports, new Map());
    assert.equal(out[0].walkover, true);
    assert.equal(out[0].won, true);
    assert.deepEqual(out[0].sets, []);
  });

  it("partida em aberto, sem vencedor ou sem data fica fora", () => {
    const out = recapMatchesFromRecords(ME, [
      match({id: "m1", teamAId: "mine", teamBId: "theirs", status: "In Progress"}),
      match({id: "m2", teamAId: "mine", teamBId: "theirs", winnerId: null}),
      match({id: "m3", teamAId: "mine", teamBId: "theirs", matchEndedAt: null}),
      match({id: "m4", teamAId: "theirs", teamBId: "squad"}),
    ], teams, myTeamIds, sports, new Map());
    assert.equal(out.length, 0);
  });
});

describe("year-recap-callable · torneios e elo", () => {
  const myTeamIds = new Set(["mine"]);

  it("campeão vem do categoryOps e as outras colocações do ranking", () => {
    const out = recapTournamentsFromDocs([
      tournamentDoc({id: "a", championTeamIds: ["mine"]}),
      tournamentDoc({id: "b", championTeamIds: ["outro"]}),
      tournamentDoc({id: "c"}),
    ], 2026, myTeamIds, new Map([["a", 3], ["b", 2]]), new Set());
    assert.deepEqual(out.map((t) => t.placement), [1, 2, null]);
    assert.equal(out[0].sportCode, "VOLEI_PRAIA");
  });

  it("torneio de outro ano fica fora; sem data, vale se teve partida no ano", () => {
    const out = recapTournamentsFromDocs([
      tournamentDoc({id: "old", startAtMs: Date.UTC(2025, 5, 1, 15)}),
      tournamentDoc({id: "undated-played", startAtMs: null}),
      tournamentDoc({id: "undated-idle", startAtMs: null}),
    ], 2026, myTeamIds, new Map(), new Set(["undated-played"]));
    assert.deepEqual(out.map((t) => t.id), ["undated-played"]);
  });

  it("elo do ano vai do degrau anterior à primeira promoção até a última", () => {
    assert.deepEqual(sandRankSpan([4, 5, 6]), {from: "Competidor III", to: "Desafiante III"});
    assert.deepEqual(sandRankSpan([15]), {from: "Mestre I", to: "Lenda"});
    assert.deepEqual(sandRankSpan([]), {from: null, to: null});
  });
});
