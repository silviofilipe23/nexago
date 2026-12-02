import {describe, it} from "node:test";
import assert from "node:assert/strict";
import {
  bookingMinutes,
  buildYearRecap,
  downsampleSeries,
  saoPauloDateKey,
  type RecapBookingInput,
  type RecapInput,
  type RecapMatchInput,
} from "./year-recap";

const YEAR = 2026;

function booking(overrides: Partial<RecapBookingInput> = {}): RecapBookingInput {
  return {
    arenaId: "arena-1",
    arenaName: "Arena Um",
    dateKey: "2026-03-05",
    startTime: "19:00",
    endTime: "20:00",
    ...overrides,
  };
}

let matchSeq = 0;
function match(overrides: Partial<RecapMatchInput> = {}): RecapMatchInput {
  matchSeq += 1;
  return {
    matchId: `m${matchSeq}`,
    sportCode: "VOLEI_PRAIA",
    tournamentId: "t1",
    // Meio-dia UTC do dia N de março: longe da virada do dia em São Paulo.
    endedAtMs: Date.UTC(YEAR, 2, matchSeq, 12),
    won: true,
    walkover: false,
    partnerUids: ["partner"],
    opponentUids: ["rival", "other"],
    ratingPre: 1400,
    ratingPost: 1410,
    sets: [{mine: 21, theirs: 15}],
    ...overrides,
  };
}

function input(overrides: Partial<RecapInput> = {}): RecapInput {
  return {
    year: YEAR,
    bookings: [],
    peladas: 0,
    classes: 0,
    matches: [],
    tournaments: [],
    levelChanges: [],
    sandRankFrom: null,
    sandRankTo: null,
    rankingPointsBySport: {},
    ...overrides,
  };
}

describe("year-recap · helpers", () => {
  it("reserva que passa da meia-noite conta a duração inteira", () => {
    assert.equal(bookingMinutes(booking({startTime: "23:00", endTime: "00:30"})), 90);
  });

  it("horário inválido vale zero minutos", () => {
    assert.equal(bookingMinutes(booking({startTime: "", endTime: "20:00"})), 0);
  });

  it("partida às 01h UTC cai no dia anterior em São Paulo", () => {
    assert.equal(saoPauloDateKey(Date.UTC(2026, 0, 1, 1)), "2025-12-31");
  });

  it("série longa encolhe mantendo o primeiro e o último ponto", () => {
    const series = Array.from({length: 40}, (_, i) => i);
    const out = downsampleSeries(series, 12);
    assert.equal(out.length, 12);
    assert.equal(out[0], 0);
    assert.equal(out[11], 39);
  });
});

describe("year-recap · buildYearRecap", () => {
  it("atleta sem atividade recebe tier vazio e seções nulas", () => {
    const recap = buildYearRecap(input());
    assert.equal(recap.tier, "empty");
    assert.equal(recap.arena, null);
    assert.equal(recap.matches, null);
    assert.equal(recap.time.hours, 0);
    assert.equal(recap.time.peakMonth, null);
  });

  it("soma horas, dias e mês de pico só das reservas do ano", () => {
    const recap = buildYearRecap(input({
      bookings: [
        booking({dateKey: "2026-03-05", endTime: "21:00"}),
        booking({dateKey: "2026-08-10", endTime: "22:00"}),
        booking({dateKey: "2026-08-10", startTime: "08:00", endTime: "09:00"}),
        booking({dateKey: "2025-12-30", endTime: "23:00"}),
      ],
      peladas: 2,
    }));
    assert.equal(recap.time.hours, 6);
    assert.equal(recap.time.bookings, 3);
    assert.equal(recap.time.daysPlayed, 2);
    assert.equal(recap.time.peakMonth, 7);
    assert.equal(recap.time.hoursByMonth[2], 2);
    assert.equal(recap.time.peladas, 2);
    assert.equal(recap.tier, "light");
  });

  it("dia de torneio também conta como dia jogado", () => {
    const recap = buildYearRecap(input({
      bookings: [booking({dateKey: "2026-03-05"})],
      matches: [match({endedAtMs: Date.UTC(YEAR, 5, 20, 15)})],
    }));
    assert.equal(recap.time.daysPlayed, 2);
  });

  it("arena do ano exige o mínimo de visitas", () => {
    const two = buildYearRecap(input({bookings: [booking(), booking({dateKey: "2026-03-06"})]}));
    assert.equal(two.arena, null);
  });

  it("arena do ano traz dia e horário favoritos e as outras arenas", () => {
    const recap = buildYearRecap(input({
      bookings: [
        // 2026-03-05, 12 e 19 são quintas-feiras.
        booking({dateKey: "2026-03-05"}),
        booking({dateKey: "2026-03-12"}),
        booking({dateKey: "2026-03-19"}),
        booking({dateKey: "2026-03-21", arenaId: "arena-2", arenaName: "Outra", startTime: "08:00", endTime: "09:00"}),
      ],
    }));
    assert.equal(recap.arena?.arenaId, "arena-1");
    assert.equal(recap.arena?.visits, 3);
    assert.equal(recap.arena?.topWeekday, 3);
    assert.equal(recap.arena?.topHour, 19);
    assert.equal(recap.arena?.otherArenas, 1);
  });

  it("torneios contam cidades distintas, títulos e pódios", () => {
    const recap = buildYearRecap(input({
      tournaments: [
        {id: "a", name: "A", city: "Goiânia", startAtMs: Date.UTC(YEAR, 2, 10, 12), sportCode: "VOLEI_PRAIA", placement: 1},
        {id: "b", name: "B", city: "goiânia ", startAtMs: Date.UTC(YEAR, 7, 10, 12), sportCode: "VOLEI_PRAIA", placement: 2},
        {id: "c", name: "C", city: "Anápolis", startAtMs: null, sportCode: "FUTEVOLEI", placement: null},
        {id: "d", name: "D", city: "Anápolis", startAtMs: Date.UTC(YEAR, 9, 10, 12), sportCode: null, placement: 5},
      ],
    }));
    assert.equal(recap.tournaments?.count, 4);
    assert.equal(recap.tournaments?.cities, 2);
    assert.equal(recap.tournaments?.titles, 1);
    assert.equal(recap.tournaments?.podiums, 2);
    assert.deepEqual(recap.tournaments?.sportCodes, ["VOLEI_PRAIA", "FUTEVOLEI"]);
    assert.deepEqual(recap.tournaments?.highlights.map((h) => h.id), ["a", "b", "d"]);
    assert.equal(recap.tournaments?.highlights[0].month, 2);
  });

  it("partidas dão vitórias, sequência, sets, pontos e o set mais disputado", () => {
    const recap = buildYearRecap(input({
      matches: [
        match({won: true, sets: [{mine: 21, theirs: 19}, {mine: 21, theirs: 10}]}),
        match({won: true, sets: [{mine: 24, theirs: 22}]}),
        match({won: false, sets: [{mine: 15, theirs: 21}]}),
        match({won: true, walkover: true, ratingPre: null, ratingPost: null, sets: []}),
      ],
    }));
    assert.equal(recap.matches?.played, 4);
    assert.equal(recap.matches?.wins, 3);
    assert.equal(recap.matches?.losses, 1);
    assert.equal(recap.matches?.winRate, 75);
    assert.equal(recap.matches?.bestStreak, 2);
    assert.equal(recap.matches?.setsWon, 3);
    assert.equal(recap.matches?.pointsFor, 81);
    assert.deepEqual(recap.matches?.tightestSet, {mine: 24, theirs: 22});
  });

  it("partida de outro ano fica fora da conta", () => {
    const recap = buildYearRecap(input({matches: [match({endedAtMs: Date.UTC(2025, 5, 1, 12)})]}));
    assert.equal(recap.matches, null);
  });

  it("parceria do ano é quem mais jogou junto, com mínimo de partidas", () => {
    const recap = buildYearRecap(input({
      matches: [
        match({partnerUids: ["bia"], tournamentId: "t1"}),
        match({partnerUids: ["bia"], tournamentId: "t2", won: false}),
        match({partnerUids: ["bia"], tournamentId: "t2"}),
        match({partnerUids: ["ana"]}),
      ],
    }));
    assert.deepEqual(recap.partner, {uid: "bia", matches: 3, wins: 2, tournaments: 2});
    const few = buildYearRecap(input({matches: [match({partnerUids: ["bia"]})]}));
    assert.equal(few.partner, null);
  });

  it("rival do ano traz o retrospecto em ordem cronológica", () => {
    const recap = buildYearRecap(input({
      matches: [
        match({opponentUids: ["carol", "x"], won: true}),
        match({opponentUids: ["carol", "y"], won: false}),
        match({opponentUids: ["carol", "z"], won: true}),
      ],
    }));
    assert.deepEqual(recap.rival, {uid: "carol", matches: 3, wins: 2, losses: 1, results: [true, false, true]});
  });

  it("evolução usa o esporte com mais partidas avaliadas", () => {
    const recap = buildYearRecap(input({
      matches: [
        match({ratingPre: 1400, ratingPost: 1420}),
        match({ratingPre: 1420, ratingPost: 1410}),
        match({ratingPre: 1410, ratingPost: 1455.4}),
        match({sportCode: "FUTEVOLEI", ratingPre: 1500, ratingPost: 1490}),
      ],
      levelChanges: [
        {sportCode: "VOLEI_PRAIA", fromLevel: "C", toLevel: "B", atMs: 2},
        {sportCode: "VOLEI_PRAIA", fromLevel: "D", toLevel: "C", atMs: 1},
        {sportCode: "FUTEVOLEI", fromLevel: "A", toLevel: "B", atMs: 3},
      ],
      sandRankFrom: "Prata II",
      sandRankTo: "Ouro I",
      rankingPointsBySport: {VOLEI_PRAIA: 1240},
    }));
    assert.equal(recap.evolution?.sportCode, "VOLEI_PRAIA");
    assert.equal(recap.evolution?.ratingStart, 1400);
    assert.equal(recap.evolution?.ratingEnd, 1455);
    assert.equal(recap.evolution?.delta, 55);
    assert.deepEqual(recap.evolution?.series, [1400, 1420, 1410, 1455]);
    assert.equal(recap.evolution?.levelFrom, "D");
    assert.equal(recap.evolution?.levelTo, "B");
    assert.equal(recap.evolution?.sandRankTo, "Ouro I");
    assert.equal(recap.evolution?.rankingPoints, 1240);
  });

  it("poucas partidas avaliadas não geram a tela de evolução", () => {
    const recap = buildYearRecap(input({matches: [match(), match()]}));
    assert.equal(recap.evolution, null);
  });

  it("estilo: pódios vencem os outros critérios", () => {
    const recap = buildYearRecap(input({
      tournaments: [1, 2, 3].map((p) => ({
        id: `t${p}`, name: "T", city: "Goiânia", startAtMs: null, sportCode: null, placement: p,
      })),
    }));
    assert.equal(recap.style.code, "colecionador_de_podios");
  });

  it("estilo: muitos dias de quadra viram rato de quadra", () => {
    const bookings = Array.from({length: 60}, (_, i) => {
      const month = String(Math.floor(i / 20) + 1).padStart(2, "0");
      const day = String((i % 20) + 1).padStart(2, "0");
      return booking({dateKey: `2026-${month}-${day}`});
    });
    const recap = buildYearRecap(input({bookings}));
    assert.equal(recap.style.code, "rato_de_quadra");
    assert.equal(recap.style.consistency, 60);
  });

  it("estilo: aproveitamento alto com volume vira máquina de vitórias", () => {
    const matches = Array.from({length: 10}, (_, i) => match({won: i < 8}));
    const recap = buildYearRecap(input({matches}));
    assert.equal(recap.style.code, "maquina_de_vitorias");
    assert.equal(recap.tier, "full");
  });

  it("estilo padrão é alma da resenha", () => {
    const recap = buildYearRecap(input({bookings: [booking()], peladas: 4}));
    assert.equal(recap.style.code, "alma_da_resenha");
    assert.equal(recap.style.social, 12);
  });
});
