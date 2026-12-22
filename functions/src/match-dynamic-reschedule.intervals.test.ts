import {describe, it} from "node:test";
import assert from "node:assert/strict";
import {Timestamp} from "firebase-admin/firestore";
import type {Firestore} from "firebase-admin/firestore";
import {FakeFirestore} from "./fake-firestore.test-helper";
import {recalculateCourtSchedule} from "./match-dynamic-reschedule";
import {artifactsMatchesPath, getFirebaseProjectId} from "./firebase-paths";

/**
 * Equipes fixas alternando entre duas quadras. A cascata recalcula UMA quadra,
 * e o jogo que a equipe fará MAIS TARDE na outra só pode empurrar a fila se os
 * dois horários de fato se sobrepõem. O descanso mínimo cede quando é o ATRASO
 * que o consome; para adiantar uma partida ele continua valendo. E a partida
 * que fica presa por sobreposição real não segura a fila: quem pode jogar
 * passa na frente.
 */
const PROJECT_ID = getFirebaseProjectId();
const MATCHES_PATH = artifactsMatchesPath(PROJECT_ID);
const TOURNAMENT_ID = "t1";
const DAY_KEY = "2026-08-25";

const at = (hhmm: string): Date => new Date(`2026-08-25T${hhmm}:00-03:00`);
const ts = (hhmm: string): Timestamp => Timestamp.fromDate(at(hhmm));

function seedMatch(
  fake: FakeFirestore,
  id: string,
  court: string,
  matchNumber: number,
  start: string,
  end: string,
  teams: [string, string],
  overrides: Record<string, unknown> = {},
): void {
  fake.seedDoc(`${MATCHES_PATH}/${id}`, {
    tournamentId: TOURNAMENT_ID,
    dayKey: DAY_KEY,
    courtId: court,
    courtName: court,
    status: "Scheduled",
    queueStatus: "waiting",
    matchNumber,
    scheduleTime: ts(start),
    scheduleEndTime: ts(end),
    teamAId: teams[0],
    teamBId: teams[1],
    ...overrides,
  });
}

async function startOf(fake: FakeFirestore, id: string): Promise<string> {
  const data = (await fake.doc(`${MATCHES_PATH}/${id}`).get()).data();
  return (data?.scheduleTime as Timestamp).toDate().toISOString();
}

/** A partida `matchId` da quadra 1 termina de fato às `endedAt`. */
function recalcCourt1After(
  fake: FakeFirestore,
  matchId: string,
  matchNumber: number,
  endedAt: string,
): ReturnType<typeof recalculateCourtSchedule> {
  return recalculateCourtSchedule(
    fake as unknown as Firestore,
    PROJECT_ID,
    {
      tournamentId: TOURNAMENT_ID,
      dayKey: DAY_KEY,
      courtId: "court-1",
      anchor: at(endedAt),
      triggerMatchId: matchId,
      matchNumber,
    },
    {durationMin: 30, minRestMin: 30, now: at(endedAt)},
  );
}

/** m1 (quadra 1) termina 10 min atrasada, às 14:40. */
function recalcCourt1(fake: FakeFirestore): ReturnType<typeof recalculateCourtSchedule> {
  return recalcCourt1After(fake, "m1", 1, "14:40");
}

/** Partidas que a cascata tirou do horário (ela regrava também quem não mexeu). */
async function moved(recalc: ReturnType<typeof recalculateCourtSchedule>): Promise<string[]> {
  return (await recalc)
    .filter((shift) => shift.oldStart?.getTime() !== shift.newStart.getTime())
    .map((shift) => shift.matchId);
}

async function finish(fake: FakeFirestore, id: string, endedAt: string): Promise<void> {
  await fake.doc(`${MATCHES_PATH}/${id}`).update({
    status: "Completed",
    queueStatus: "completed",
    matchEndedAt: ts(endedAt),
  });
}

function seedCourt1(fake: FakeFirestore): void {
  seedMatch(fake, "m1", "court-1", 1, "14:00", "14:30", ["a1", "a2"], {
    status: "Completed",
    matchEndedAt: ts("14:40"),
  });
  seedMatch(fake, "m3", "court-1", 3, "14:30", "15:00", ["b1", "b2"]);
  seedMatch(fake, "m5", "court-1", 5, "15:00", "15:30", ["a1", "a3"]);
}

describe("cascata com equipes alternando entre quadras", () => {
  it("jogo MAIS TARDE da equipe em outra quadra não empurra a fila", async () => {
    const fake = new FakeFirestore();
    seedCourt1(fake);
    // Quadra 2, horas depois: b2 e a3 jogam de novo. Nenhum conflito real.
    seedMatch(fake, "m6", "court-2", 6, "17:00", "17:30", ["b2", "b4"]);
    seedMatch(fake, "m8", "court-2", 8, "17:30", "18:00", ["a3", "a4"]);

    await recalcCourt1(fake);

    assert.equal(
      await startOf(fake, "m3"),
      at("14:40").toISOString(),
      "m3 foi empurrada para depois do jogo das 17:00 de b2 na outra quadra",
    );
    assert.equal(
      await startOf(fake, "m5"),
      at("15:10").toISOString(),
      "m5 foi empurrada para depois do jogo das 17:30 de a3 na outra quadra",
    );
    // A outra quadra não é tocada pela cascata.
    assert.equal(await startOf(fake, "m6"), at("17:00").toISOString());
    assert.equal(await startOf(fake, "m8"), at("17:30").toISOString());
  });

  it("atraso que só come o descanso NÃO empurra: o descanso cede", async () => {
    const fake = new FakeFirestore();
    seedCourt1(fake);
    // b2 joga na quadra 2 às 15:20. m3 às 14:40 termina 15:10 e deixa só
    // 10 min de descanso, mas os horários não se sobrepõem.
    seedMatch(fake, "m6", "court-2", 6, "15:20", "15:50", ["b2", "b4"]);

    await recalcCourt1(fake);

    assert.equal(await startOf(fake, "m3"), at("14:40").toISOString());
    assert.equal(await startOf(fake, "m5"), at("15:10").toISOString());
  });

  it("sobreposição REAL empurra para depois do jogo, com o descanso", async () => {
    const fake = new FakeFirestore();
    seedCourt1(fake);
    // b2 joga na quadra 2 das 15:00 às 15:30: m3 às 14:40 ainda estaria em
    // quadra. Vai para depois desse jogo, e aí o descanso vale: 16:00.
    seedMatch(fake, "m6", "court-2", 6, "15:00", "15:30", ["b2", "b4"]);

    await recalcCourt1(fake);

    assert.equal(await startOf(fake, "m3"), at("16:00").toISOString());
    // m5 não fica presa atrás de m3: joga no horário dela, com a quadra livre.
    assert.equal(await startOf(fake, "m5"), at("15:00").toISOString());
  });

  /** m3 presa até 16:00 (b2 joga na quadra 2 das 15:00 às 15:30), 4 atrás dela. */
  function seedStuckQueue(fake: FakeFirestore): void {
    seedMatch(fake, "m1", "court-1", 1, "14:00", "14:30", ["a1", "a2"], {
      status: "Completed",
      matchEndedAt: ts("14:40"),
    });
    seedMatch(fake, "m3", "court-1", 3, "14:30", "15:00", ["b1", "b2"]);
    seedMatch(fake, "f1", "court-1", 4, "15:00", "15:30", ["c1", "c2"]);
    seedMatch(fake, "f2", "court-1", 5, "15:30", "16:00", ["c3", "c4"]);
    seedMatch(fake, "f3", "court-1", 6, "16:00", "16:30", ["c5", "c6"]);
    seedMatch(fake, "f4", "court-1", 7, "16:30", "17:00", ["c7", "c8"]);
    seedMatch(fake, "m6", "court-2", 8, "15:00", "15:30", ["b2", "b4"]);
  }

  it("quem ficou presa volta no meio da fila, não no fim dela", async () => {
    const fake = new FakeFirestore();
    seedStuckQueue(fake);

    await recalcCourt1(fake);

    // f1 e f2 enchem a quadra antes das 16:00. f3 ainda passa (15:50), porque
    // ganha mais do que os 20 min que tira de m3. f4 já fica atrás.
    assert.equal(await startOf(fake, "f1"), at("14:50").toISOString());
    assert.equal(await startOf(fake, "f2"), at("15:20").toISOString());
    assert.equal(await startOf(fake, "f3"), at("15:50").toISOString());
    assert.equal(await startOf(fake, "m3"), at("16:20").toISOString());
    assert.equal(await startOf(fake, "f4"), at("16:50").toISOString());
  });

  it("a ordem trocada continua valendo no recálculo seguinte", async () => {
    // Depois da troca, m3 (nº 3) está publicada DEPOIS de f1, f2 e f3. O
    // próximo recálculo tem de seguir a fila publicada, não voltar ao número.
    const fake = new FakeFirestore();
    seedStuckQueue(fake);
    await recalcCourt1(fake);

    assert.deepEqual(await moved(recalcCourt1(fake)), [], "recalcular de novo não muda nada");

    // f1 termina no horário novo dela: ninguém se mexe.
    await finish(fake, "f1", "15:20");
    assert.deepEqual(await moved(recalcCourt1After(fake, "f1", 4, "15:20")), []);
    assert.equal(await startOf(fake, "f2"), at("15:20").toISOString());
    assert.equal(await startOf(fake, "m3"), at("16:20").toISOString());
  });

  it("quem saiu da frente continua na fila quando a que passou atrasa", async () => {
    const fake = new FakeFirestore();
    seedMatch(fake, "m1", "court-1", 1, "14:00", "14:30", ["a1", "a2"], {
      status: "Completed",
      matchEndedAt: ts("14:40"),
    });
    seedMatch(fake, "m3", "court-1", 3, "14:30", "15:00", ["b1", "b2"]);
    seedMatch(fake, "f1", "court-1", 4, "15:00", "15:30", ["c1", "c2"]);
    seedMatch(fake, "f2", "court-1", 5, "15:30", "16:00", ["c3", "c4"]);
    // b2 joga na quadra 2 das 14:20 às 14:50: m3 só pode a partir das 15:20.
    seedMatch(fake, "m6", "court-2", 8, "14:20", "14:50", ["b2", "b4"]);
    await recalcCourt1(fake);
    assert.equal(await startOf(fake, "f1"), at("14:50").toISOString());
    assert.equal(await startOf(fake, "m3"), at("15:20").toISOString());

    // f1 (nº 4) estoura e só termina às 15:50, quando m3 (nº 3) já deveria ter
    // acabado. m3 ainda não jogou: tem de ir para depois de f1.
    await finish(fake, "f1", "15:50");
    await recalcCourt1After(fake, "f1", 4, "15:50");

    assert.equal(await startOf(fake, "m3"), at("15:50").toISOString());
    assert.equal(await startOf(fake, "f2"), at("16:20").toISOString());
  });

  it("partida que ainda depende de outra não passa, nem quem vem atrás dela", async () => {
    const fake = new FakeFirestore();
    seedMatch(fake, "m1", "court-1", 1, "14:00", "14:30", ["a1", "a2"], {
      status: "Completed",
      matchEndedAt: ts("14:40"),
    });
    seedMatch(fake, "m3", "court-1", 3, "14:30", "15:00", ["b1", "b2"]);
    // Semifinal ainda sem equipes: pode depender justamente de m3.
    seedMatch(fake, "sf", "court-1", 4, "15:00", "15:30", ["", ""]);
    seedMatch(fake, "f2", "court-1", 5, "15:30", "16:00", ["c3", "c4"]);
    seedMatch(fake, "m6", "court-2", 8, "15:00", "15:30", ["b2", "b4"]);

    await recalcCourt1(fake);

    assert.equal(await startOf(fake, "m3"), at("16:00").toISOString());
    assert.equal(await startOf(fake, "sf"), at("16:30").toISOString());
    assert.equal(await startOf(fake, "f2"), at("17:00").toISOString());
  });

  it("antecipação não espreme a partida sem descanso antes do jogo da equipe", async () => {
    const fake = new FakeFirestore();
    seedMatch(fake, "m1", "court-1", 1, "14:00", "14:30", ["a1", "a2"], {
      status: "Completed",
      matchEndedAt: ts("14:10"),
    });
    // m3 está publicada para 16:00, depois do jogo de b2 na quadra 2 (15:00).
    // A quadra 1 vagou 14:10, mas 14:20–14:50 deixaria 10 min até esse jogo:
    // o descanso só cede a ATRASO, nunca para adiantar ninguém.
    seedMatch(fake, "m3", "court-1", 3, "16:00", "16:30", ["b1", "b2"]);
    seedMatch(fake, "m6", "court-2", 6, "15:00", "15:30", ["b2", "b4"]);

    await recalculateCourtSchedule(
      fake as unknown as Firestore,
      PROJECT_ID,
      {
        tournamentId: TOURNAMENT_ID,
        dayKey: DAY_KEY,
        courtId: "court-1",
        anchor: at("14:10"),
        triggerMatchId: "m1",
        matchNumber: 1,
      },
      {durationMin: 30, minRestMin: 30, now: at("14:10")},
    );

    assert.equal(await startOf(fake, "m3"), at("16:00").toISOString());
  });

  it("antecipação respeita o descanso do jogo que a equipe ACABOU de fazer na outra quadra", async () => {
    const fake = new FakeFirestore();
    seedCourt1(fake);
    // b2 jogou na quadra 2 até 13:55 e ainda joga lá às 17:00.
    seedMatch(fake, "m0", "court-2", 0, "13:25", "13:55", ["b2", "b4"], {status: "Completed"});
    seedMatch(fake, "m6", "court-2", 6, "17:00", "17:30", ["b2", "b4"]);

    // m1 acabou CEDO, 14:10: m3 pode vir para 14:20 pelo colchão de aviso, mas
    // b2 só completa o descanso às 14:25.
    await recalculateCourtSchedule(
      fake as unknown as Firestore,
      PROJECT_ID,
      {
        tournamentId: TOURNAMENT_ID,
        dayKey: DAY_KEY,
        courtId: "court-1",
        anchor: at("14:10"),
        triggerMatchId: "m1",
        matchNumber: 1,
      },
      {durationMin: 30, minRestMin: 30, now: at("14:10")},
    );

    assert.equal(await startOf(fake, "m3"), at("14:25").toISOString());
  });
});

/**
 * Grade real de dois grupos de 4 alternando as duas quadras, 30 min de jogo e
 * 30 de descanso. Cada equipe joga de hora em hora, ora numa quadra, ora na
 * outra: é o caso em que "ocupada até o último jogo do dia" desmontava a quadra
 * inteira na primeira partida encerrada, mesmo sem atraso nenhum.
 */
describe("cascata na grade de grupos alternando quadras", () => {
  const GRID: ReadonlyArray<readonly [string, string, number, string, string, [string, string]]> = [
    ["m1", "court-1", 1, "14:00", "14:30", ["a1", "a2"]],
    ["m2", "court-2", 2, "14:00", "14:30", ["a3", "a4"]],
    ["m3", "court-1", 3, "14:30", "15:00", ["b1", "b2"]],
    ["m4", "court-2", 4, "14:30", "15:00", ["b3", "b4"]],
    ["m5", "court-1", 5, "15:00", "15:30", ["a1", "a3"]],
    ["m6", "court-2", 6, "15:00", "15:30", ["a2", "a4"]],
    ["m7", "court-1", 7, "15:30", "16:00", ["b1", "b3"]],
    ["m8", "court-2", 8, "15:30", "16:00", ["b2", "b4"]],
    ["m9", "court-1", 9, "16:00", "16:30", ["a1", "a4"]],
    ["m10", "court-2", 10, "16:00", "16:30", ["a2", "a3"]],
    ["m11", "court-1", 11, "16:30", "17:00", ["b1", "b4"]],
    ["m12", "court-2", 12, "16:30", "17:00", ["b2", "b3"]],
  ];

  function seedGrid(fake: FakeFirestore, m1EndedAt: string): void {
    for (const [id, court, matchNumber, start, end, teams] of GRID) {
      seedMatch(fake, id, court, matchNumber, start, end, teams, id === "m1" ?
        {status: "Completed", matchEndedAt: ts(m1EndedAt)} :
        {});
    }
  }

  function recalcAfterM1(fake: FakeFirestore, endedAt: string, minRestMin = 30): Promise<unknown> {
    return recalculateCourtSchedule(
      fake as unknown as Firestore,
      PROJECT_ID,
      {
        tournamentId: TOURNAMENT_ID,
        dayKey: DAY_KEY,
        courtId: "court-1",
        anchor: at(endedAt),
        triggerMatchId: "m1",
        matchNumber: 1,
      },
      {durationMin: 30, minRestMin, now: at(endedAt)},
    );
  }

  interface Placed {
    id: string;
    court: string;
    teams: string[];
    start: number;
    end: number;
  }

  async function placed(fake: FakeFirestore): Promise<Placed[]> {
    const out: Placed[] = [];
    for (const [id] of GRID) {
      const d = (await fake.doc(`${MATCHES_PATH}/${id}`).get()).data();
      out.push({
        id,
        court: String(d?.courtId),
        teams: [String(d?.teamAId), String(d?.teamBId)],
        start: (d?.scheduleTime as Timestamp).toMillis(),
        end: (d?.scheduleEndTime as Timestamp).toMillis(),
      });
    }
    return out;
  }

  /**
   * Varredura par a par das partidas que ainda vão acontecer: nenhuma quadra
   * com dois jogos ao mesmo tempo, nenhuma equipe sem o descanso entre dois.
   */
  function assertGridIsPlayable(matches: Placed[], minRestMin: number): void {
    const restMs = minRestMin * 60 * 1000;
    const upcoming = matches.filter((m) => m.id !== "m1");
    for (const a of upcoming) {
      for (const b of upcoming) {
        if (a.id >= b.id) continue;
        if (a.court === b.court) {
          assert.ok(
            a.end <= b.start || b.end <= a.start,
            `${a.id} e ${b.id} ocupam a mesma quadra ao mesmo tempo`,
          );
        }
        if (a.teams.some((team) => b.teams.includes(team))) {
          assert.ok(
            a.end + restMs <= b.start || b.end + restMs <= a.start,
            `${a.id} e ${b.id} deixam uma equipe sem o descanso mínimo`,
          );
        }
      }
    }
  }

  it("partida encerrada NO HORÁRIO não mexe em ninguém", async () => {
    const fake = new FakeFirestore();
    seedGrid(fake, "14:30");

    await recalcAfterM1(fake, "14:30");

    for (const [id, , , start] of GRID) {
      assert.equal(await startOf(fake, id), at(start).toISOString(), `${id} saiu do horário publicado`);
    }
  });

  it("atraso que cabe no descanso desloca a fila só pelo atraso", async () => {
    // Descanso de 15: os 10 min de atraso de m1 ainda deixam 20 min entre os
    // jogos de cada equipe. A fila da quadra 1 anda 10 min, e só.
    const fake = new FakeFirestore();
    seedGrid(fake, "14:40");

    await recalcAfterM1(fake, "14:40", 15);

    const expected: Record<string, string> = {m3: "14:40", m5: "15:10", m7: "15:40", m9: "16:10", m11: "16:40"};
    for (const [id, court, , start] of GRID) {
      if (id === "m1") continue;
      const want = court === "court-1" ? expected[id] : start;
      assert.equal(await startOf(fake, id), at(want).toISOString(), `${id} fora do horário esperado`);
    }
    assertGridIsPlayable(await placed(fake), 15);
  });

  it("atraso que come o descanso desloca a fila só pelo atraso: o descanso cede", async () => {
    // Descanso de 30 = intervalo entre os jogos da equipe. Com m1 atrasando
    // 10 min sobram 20 de descanso, e ninguém joga em duas quadras de uma vez:
    // a fila anda os 10 min, sem ir para o fim do dia.
    const fake = new FakeFirestore();
    seedGrid(fake, "14:40");

    await recalcAfterM1(fake, "14:40");

    const expected: Record<string, string> = {m3: "14:40", m5: "15:10", m7: "15:40", m9: "16:10", m11: "16:40"};
    for (const [id, court, , start] of GRID) {
      if (id === "m1") continue;
      const want = court === "court-1" ? expected[id] : start;
      assert.equal(await startOf(fake, id), at(want).toISOString(), `${id} fora do horário esperado`);
    }
    assertGridIsPlayable(await placed(fake), 20);
  });

  it("atraso maior que a folga: quem se sobrepõe sai da frente e a fila anda", async () => {
    // m1 termina 15:05. m3 às 15:05 estaria em quadra quando b2 começa m8
    // (15:30) na quadra 2: sobreposição real, e b2 só tem descanso às 17:30.
    // As outras quatro não têm conflito e jogam na sequência; m3 entra depois.
    const fake = new FakeFirestore();
    seedGrid(fake, "15:05");

    await recalcAfterM1(fake, "15:05");

    const expected: Record<string, string> = {m5: "15:05", m7: "15:35", m9: "16:05", m11: "16:35", m3: "17:35"};
    for (const [id, court, , start] of GRID) {
      if (id === "m1") continue;
      const want = court === "court-1" ? expected[id] : start;
      assert.equal(await startOf(fake, id), at(want).toISOString(), `${id} fora do horário esperado`);
    }
    // O atraso come parte do descanso de quem joga logo depois na quadra 2.
    assertGridIsPlayable(await placed(fake), 25);
  });
});
