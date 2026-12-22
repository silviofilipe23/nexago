import {after, before, beforeEach, describe, it} from "node:test";
import assert from "node:assert/strict";
import * as adminFirestore from "firebase-admin/firestore";
import {Timestamp, type Firestore} from "firebase-admin/firestore";
import {FakeFirestore} from "./fake-firestore.test-helper";
import {artifactsMatchesPath, artifactsTeamsPath, getFirebaseProjectId} from "./firebase-paths";
import {kobChampionTeamId} from "./king-of-beach-builder";
import {matchRosterTeamIds, matchTeamIds} from "./match-schedule-allocation";
import * as notificationDelivery from "./notification-delivery";
import {sendMatchReminders} from "./notification-endpoints";
import {
  callMatchToCourt,
  isMatchAutoSchedulable,
  kobRoundIsPlanned,
  notifyMatchCalledToCourt,
  onTournamentMatchCompletedAdvance,
  releaseMatchAfterCheckIn,
  submitMatchResult,
  updateLiveMatchScore,
  validateMatchResult,
  walkoverFields,
} from "./organizer-match-ops";

const PROJECT_ID = getFirebaseProjectId();
const MATCHES = artifactsMatchesPath(PROJECT_ID);
const TEAMS = artifactsTeamsPath(PROJECT_ID);

const FILLED_ROUND = {
  matchType: "kob_round",
  teamAId: "kobside_a_c",
  teamBId: "kobside_b_d",
  teamADescription: "Ana / Carla",
  teamBDescription: "Bia / Duda",
  kobTeamIds: ["a", "c", "b", "d"],
};
const VACANT_ROUND = {
  matchType: "kob_round",
  teamAId: "",
  teamBId: "",
  kobTeamIds: [],
  kobSlots: {A: ["1º classificado", "4º classificado"], B: ["2º classificado", "3º classificado"]},
};
const FINAL = {
  ...FILLED_ROUND,
  matchType: "kob_final",
  tournamentId: "t1",
  categoryId: "rei",
  round: 1,
  matchNumber: 7,
  status: "In Progress",
  kobFinalists: {A: "a", B: "b"},
};

const asDb = (fake: FakeFirestore): Firestore => fake as unknown as Firestore;

function seedSoloTeams(fake: FakeFirestore): void {
  for (const id of ["a", "b", "c", "d"]) {
    fake.seedDoc(`${TEAMS}/${id}`, {memberUids: [`uid-${id}`], teamSize: 1});
  }
}

// Os gatilhos e a função agendada pegam o banco por `getFirestore()`.
const originalGetFirestore = adminFirestore.getFirestore;
const mutableFirestore = adminFirestore as unknown as {getFirestore: unknown};
const mutableDelivery = notificationDelivery as unknown as {deliverNotificationToUser: unknown};
const originalDeliver = notificationDelivery.deliverNotificationToUser;
let sent: Array<{userId: string; body: string}> = [];

const useDb = (fake: FakeFirestore): void => {
  mutableFirestore.getFirestore = () => fake;
};

before(() => {
  mutableDelivery.deliverNotificationToUser = async (input: {userId: string; body: string}) => {
    sent.push({userId: input.userId, body: input.body});
    return {sent: 1, failed: 0};
  };
});
beforeEach(() => {
  sent = [];
});
after(() => {
  mutableFirestore.getFirestore = originalGetFirestore;
  mutableDelivery.deliverNotificationToUser = originalDeliver;
});

const sentUserIds = (): string[] => sent.map((n) => n.userId).sort();

describe("kobChampionTeamId", () => {
  it("devolve o finalista do lado vencedor, não a chave de lado", () => {
    assert.equal(kobChampionTeamId({...FINAL, winnerId: "kobside_a_c"}), "a");
    assert.equal(kobChampionTeamId({...FINAL, winnerId: "kobside_b_d"}), "b");
  });

  it("vazio quando não dá para resolver", () => {
    assert.equal(kobChampionTeamId(FINAL), "");
    assert.equal(kobChampionTeamId({...FINAL, winnerId: "kobside_x_y"}), "");
    assert.equal(kobChampionTeamId({...FINAL, winnerId: "kobside_a_c", kobFinalists: undefined}), "");
    assert.equal(kobChampionTeamId({teamAId: "", teamBId: "", winnerId: "", kobFinalists: {A: "a", B: "b"}}), "");
  });
});

describe("matchTeamIds / matchRosterTeamIds", () => {
  for (const [name, idsOf] of [["matchTeamIds", matchTeamIds], ["matchRosterTeamIds", matchRosterTeamIds]] as const) {
    it(`${name}: partida de Rei devolve os atletas`, () => {
      assert.deepEqual(idsOf(FILLED_ROUND), ["a", "c", "b", "d"]);
    });

    it(`${name}: duelo comum e rodada KOTC seguem iguais`, () => {
      assert.deepEqual(idsOf({matchType: "Final", teamAId: "t1", teamBId: "t2"}), ["t1", "t2"]);
      assert.deepEqual(
        idsOf({matchType: "koc_round", teamAId: "", teamBId: "", kocTeamIds: ["t1", "t2", "t3"]}),
        ["t1", "t2", "t3"],
      );
    });
  }
});

describe("auto-agendamento", () => {
  it("agenda partida preenchida e vaga da segunda fase", () => {
    assert.equal(isMatchAutoSchedulable(FILLED_ROUND, true), true);
    assert.equal(isMatchAutoSchedulable(VACANT_ROUND, true), true);
  });

  it("fica de fora só o jogo sem elenco e sem rótulos", () => {
    assert.equal(kobRoundIsPlanned({kobTeamIds: []}), false);
    assert.equal(
      isMatchAutoSchedulable({matchType: "kob_round", teamAId: "", teamBId: "", kobTeamIds: []}, true),
      false,
    );
  });
});

describe("conclusão da final pelo gatilho", () => {
  async function complete(match: Record<string, unknown>): Promise<FakeFirestore> {
    const fake = new FakeFirestore();
    fake.seedDoc("tournaments/t1", {listingStatus: "closed", categories: [{id: "rei"}]});
    const completed = {...FINAL, status: "Completed", ...match};
    fake.seedDoc(`${MATCHES}/m7`, completed);
    useDb(fake);
    await onTournamentMatchCompletedAdvance.run({
      params: {appId: PROJECT_ID, matchId: "m7"},
      data: {before: {data: () => FINAL}, after: {data: () => completed}},
    } as unknown as Parameters<typeof onTournamentMatchCompletedAdvance.run>[0]);
    return fake;
  }
  const opsOf = (fake: FakeFirestore) =>
    (fake.store.get("tournaments/t1")?.categoryOps as Record<string, Record<string, unknown>> | undefined)?.rei;

  it("grava o finalista como campeão e encerra o torneio", async () => {
    const fake = await complete({winnerId: "kobside_a_c"});
    assert.equal(opsOf(fake)?.championTeamId, "a");
    assert.equal(opsOf(fake)?.bracketStatus, "completed");
    assert.equal(fake.store.get("tournaments/t1")?.listingStatus, "completed");
    assert.equal(fake.store.get("tournaments/t1")?.liveMatchesNow, 0);
  });

  it("final decidida por W.O. também grava o finalista", async () => {
    const fake = await complete(walkoverFields({match: FINAL, winnerTeamId: "kobside_b_d", uid: "org"}));
    assert.equal(opsOf(fake)?.championTeamId, "b");
  });

  it("sem finalistas no doc, não grava campeão nem encerra", async () => {
    const fake = await complete({winnerId: "kobside_a_c", kobFinalists: null});
    assert.equal(opsOf(fake), undefined);
    assert.equal(fake.store.get("tournaments/t1")?.listingStatus, "closed");
  });

  it("vaga de final 'encerrada' em outra categoria não fecha o torneio", async () => {
    const fake = new FakeFirestore();
    fake.seedDoc("tournaments/t1", {listingStatus: "closed", categories: [{id: "rei"}, {id: "rainha"}]});
    const completed = {...FINAL, status: "Completed", winnerId: "kobside_a_c"};
    fake.seedDoc(`${MATCHES}/m7`, completed);
    fake.seedDoc(`${MATCHES}/vaga`, {
      ...VACANT_ROUND, matchType: "kob_final", tournamentId: "t1", categoryId: "rainha", status: "Completed", winnerId: "",
    });
    useDb(fake);
    await onTournamentMatchCompletedAdvance.run({
      params: {appId: PROJECT_ID, matchId: "m7"},
      data: {before: {data: () => FINAL}, after: {data: () => completed}},
    } as unknown as Parameters<typeof onTournamentMatchCompletedAdvance.run>[0]);
    assert.equal(opsOf(fake)?.championTeamId, "a");
    assert.equal(fake.store.get("tournaments/t1")?.listingStatus, "closed");
  });

  it("jogo do rodízio encerrado não conclui a categoria", async () => {
    const fake = await complete({matchType: "kob_round", winnerId: "kobside_a_c"});
    assert.equal(opsOf(fake), undefined);
  });
});

describe("placar e quadra em vaga", () => {
  const PRESENT = {checkIn: {teamA: {status: "present"}, teamB: {status: "present"}}};
  const callables = {
    submitMatchResult: [submitMatchResult, {sets: [{a: 21, b: 10}], bestOf: 1}],
    updateLiveMatchScore: [updateLiveMatchScore, {setsA: 0, setsB: 0, currentGamesA: 1, currentGamesB: 0}],
    callMatchToCourt: [callMatchToCourt, {}],
    releaseMatchAfterCheckIn: [releaseMatchAfterCheckIn, {}],
    validateMatchResult: [validateMatchResult, {}],
  } as const;

  function run(name: keyof typeof callables, match: Record<string, unknown>) {
    const [callable, input] = callables[name];
    const fake = new FakeFirestore();
    fake.seedDoc("tournaments/t1", {managerId: "org"});
    const seeded = {...match, ...PRESENT, tournamentId: "t1", categoryId: "rei", status: "Scheduled"};
    fake.seedDoc(`${MATCHES}/m1`, seeded);
    useDb(fake);
    const promise = (callable as unknown as {run: (request: unknown) => Promise<unknown>}).run({
      auth: {uid: "org", token: {}}, data: {matchId: "m1", ...input},
    });
    return {fake, seeded, promise};
  }

  for (const name of Object.keys(callables) as Array<keyof typeof callables>) {
    it(`${name}: recusa a vaga sem gravar e aceita a partida com elenco`, async () => {
      for (const kobTeamIds of [[], undefined]) {
        const {fake, seeded, promise} = run(name, {...VACANT_ROUND, kobTeamIds});
        await assert.rejects(promise, (error: {code?: string; details?: {reason?: string}}) => {
          assert.equal(error.code, "failed-precondition");
          assert.equal(error.details?.reason, "kob_match_vacant");
          return true;
        });
        assert.deepEqual(fake.store.get(`${MATCHES}/m1`), seeded);
      }
      await run(name, FILLED_ROUND).promise;
    });
  }
});

describe("chamada para a quadra", () => {
  const call = (fake: FakeFirestore, match: Record<string, unknown>) =>
    notifyMatchCalledToCourt(asDb(fake), PROJECT_ID, {
      matchId: "m1", tournamentId: "t1", teamIds: matchRosterTeamIds(match), courtId: "q1", courtLabel: "Quadra 1",
    });

  it("chega aos quatro atletas; em vaga, a ninguém", async () => {
    const fake = new FakeFirestore();
    seedSoloTeams(fake);
    await call(fake, FILLED_ROUND);
    assert.deepEqual(sentUserIds(), ["uid-a", "uid-b", "uid-c", "uid-d"]);

    sent = [];
    await call(fake, VACANT_ROUND);
    assert.deepEqual(sent, []);
  });
});

describe("lembrete de partida", () => {
  async function remind(match: Record<string, unknown>) {
    const fake = new FakeFirestore();
    seedSoloTeams(fake);
    fake.seedDoc(`${TEAMS}/dupla-1`, {player1Id: "p1", player2Id: "p2", teamName: "Dupla Um"});
    fake.seedDoc(`${TEAMS}/dupla-2`, {player1Id: "p3", player2Id: "p4", teamName: "Dupla Dois"});
    fake.seedDoc(`${MATCHES}/m1`, {
      ...match,
      tournamentId: "t1",
      categoryId: "rei",
      status: "Scheduled",
      scheduleTime: Timestamp.fromMillis(Date.now() + 90 * 60 * 1000),
    });
    useDb(fake);
    let body: Record<string, unknown> = {};
    const res = {
      on: () => res,
      status: () => res,
      json: (payload: Record<string, unknown>) => {
        body = payload;
        return res;
      },
    };
    await sendMatchReminders(
      {headers: {}, method: "GET"} as unknown as Parameters<typeof sendMatchReminders>[0],
      res as unknown as Parameters<typeof sendMatchReminders>[1],
    );
    return {body, match: fake.store.get(`${MATCHES}/m1`)};
  }

  it("chega aos quatro atletas da partida de Rei, com os nomes dos lados", async () => {
    const result = await remind(FILLED_ROUND);
    assert.deepEqual(sentUserIds(), ["uid-a", "uid-b", "uid-c", "uid-d"]);
    assert.match(sent[0]!.body, /^Ana \/ Carla vs Bia \/ Duda\n/);
    assert.equal(result.match?.sentReminder, true);
  });

  it("vaga não avisa ninguém, não falha e não gasta o lembrete", async () => {
    const result = await remind(VACANT_ROUND);
    assert.deepEqual(sent, []);
    assert.deepEqual(result.body, {success: true, sent: 0, failed: 0});
    assert.equal(result.match?.sentReminder, undefined);
  });

  it("duelo comum segue avisando as duas duplas pelo nome da equipe", async () => {
    await remind({matchType: "Final", teamAId: "dupla-1", teamBId: "dupla-2"});
    assert.deepEqual(sentUserIds(), ["p1", "p2", "p3", "p4"]);
    assert.match(sent[0]!.body, /^Dupla Um vs Dupla Dois\n/);
  });
});
