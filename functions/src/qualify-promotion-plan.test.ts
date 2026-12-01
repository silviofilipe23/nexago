import {describe, it} from "node:test";
import assert from "node:assert/strict";
import {
  planQualifyPromotion,
  promotedInscriptionId,
  promotedTeamId,
  shouldSyncQualifyPromotion,
  type QualifyPromotionInput,
} from "./qualify-promotion-plan";
import type {QualifyLink} from "./qualify-link";

function link(overrides: Partial<QualifyLink> = {}): QualifyLink {
  return {
    qualifyCategoryId: "q",
    mainCategoryId: "main",
    spots: 4,
    directSpots: 12,
    promotedCount: 0,
    withdrawn: [],
    promoteAll: false,
    ...overrides,
  };
}

/** Qualify de 8 equipes (t1..t8), 4 vagas: uma rodada de 4 partidas, vence o lado A (ímpar). */
const TEAMS = ["t1", "t2", "t3", "t4", "t5", "t6", "t7", "t8"];

function inscriptions(teamIds: string[] = TEAMS) {
  return teamIds.map((teamId) => ({
    id: `i_${teamId}`,
    teamId,
    isPaid: true,
    waitlist: false,
    partnerPending: false,
  }));
}

function lastRoundMatches(winners: Array<string | null>) {
  return winners.map((winnerId) => ({
    round: 1,
    status: winnerId ? "Completed" : "Scheduled",
    winnerId: winnerId ?? "",
  }));
}

function input(overrides: Partial<QualifyPromotionInput> = {}): QualifyPromotionInput {
  return {
    link: link(),
    lastRound: 1,
    directQualifiers: [],
    matches: lastRoundMatches(["t1", "t3", "t5", "t7"]),
    qualifyInscriptions: inscriptions(),
    promotedInscriptionIds: [],
    mainBracketPublished: false,
    ...overrides,
  };
}

const PROMOTED_ODD = ["i_t1", "i_t3", "i_t5", "i_t7"].map(promotedInscriptionId);

describe("ids da promoção", () => {
  it("prefixa inscrição e equipe com qualify_ + id da inscrição do qualify", () => {
    assert.equal(promotedInscriptionId("abc"), "qualify_abc");
    // A equipe usa o id da INSCRIÇÃO do qualify (único por torneio), não o da equipe: a mesma
    // dupla reaproveita o doc de equipe entre torneios.
    assert.equal(promotedTeamId("i9"), "qualify_i9");
  });
});

describe("planQualifyPromotion", () => {
  it("promove os 4 vencedores da última rodada quando nada foi promovido", () => {
    const plan = planQualifyPromotion(input());

    assert.equal(plan.decided, true);
    assert.deepEqual([...plan.toCreate].sort(), ["i_t1", "i_t3", "i_t5", "i_t7"]);
    assert.deepEqual(plan.toRemove, []);
    assert.equal(plan.capacityDelta, 4);
    assert.equal(plan.drift, false);
    assert.equal(plan.qualifyBracketStatus, "completed");
  });

  it("com 3 de 4 partidas concluídas não decide nem promove ninguém", () => {
    const plan = planQualifyPromotion(input({
      matches: lastRoundMatches(["t1", "t3", "t5", null]),
    }));

    assert.equal(plan.decided, false);
    assert.deepEqual(plan.toCreate, []);
    assert.deepEqual(plan.toRemove, []);
    assert.equal(plan.capacityDelta, 0);
    assert.equal(plan.qualifyBracketStatus, "published");
  });

  it("partida concluída sem winnerId não conta como decidida", () => {
    const matches = lastRoundMatches(["t1", "t3", "t5", "t7"]);
    matches[3] = {round: 1, status: "Completed", winnerId: ""};

    const plan = planQualifyPromotion(input({matches}));

    assert.equal(plan.decided, false);
    assert.deepEqual(plan.toCreate, []);
  });

  it("vencedor trocado com a principal sem chave: cria a nova e remove a antiga, teto parado", () => {
    const plan = planQualifyPromotion(input({
      matches: lastRoundMatches(["t1", "t3", "t5", "t8"]),
      promotedInscriptionIds: PROMOTED_ODD,
    }));

    assert.deepEqual(plan.toCreate, ["i_t8"]);
    assert.deepEqual(plan.toRemove, [promotedInscriptionId("i_t7")]);
    assert.equal(plan.capacityDelta, 0);
    assert.equal(plan.drift, false);
    assert.equal(plan.qualifyBracketStatus, "completed");
  });

  it("vencedor trocado com a principal já publicada vira drift e não mexe em nada", () => {
    const plan = planQualifyPromotion(input({
      matches: lastRoundMatches(["t1", "t3", "t5", "t8"]),
      promotedInscriptionIds: PROMOTED_ODD,
      mainBracketPublished: true,
    }));

    assert.equal(plan.drift, true);
    assert.deepEqual(plan.toCreate, []);
    assert.deepEqual(plan.toRemove, []);
    assert.equal(plan.capacityDelta, 0);
    assert.equal(plan.qualifyBracketStatus, null);
  });

  it("principal publicada e tudo em dia não é drift", () => {
    const plan = planQualifyPromotion(input({
      promotedInscriptionIds: PROMOTED_ODD,
      mainBracketPublished: true,
    }));

    assert.equal(plan.drift, false);
    assert.equal(plan.qualifyBracketStatus, "completed");
  });

  it("W.O. revertido na última rodada remove as 4 promovidas e devolve o teto", () => {
    const plan = planQualifyPromotion(input({
      matches: lastRoundMatches(["t1", "t3", "t5", null]),
      promotedInscriptionIds: PROMOTED_ODD,
    }));

    assert.equal(plan.decided, false);
    assert.deepEqual(plan.toCreate, []);
    assert.deepEqual([...plan.toRemove].sort(), [...PROMOTED_ODD].sort());
    assert.equal(plan.capacityDelta, -4);
    assert.equal(plan.qualifyBracketStatus, "published");
  });

  it("classificados diretos entram junto com o vencedor da única partida", () => {
    const plan = planQualifyPromotion(input({
      directQualifiers: ["t1", "t2", "t3"],
      matches: [{round: 1, status: "Completed", winnerId: "t5"}],
      qualifyInscriptions: inscriptions(["t1", "t2", "t3", "t4", "t5"]),
    }));

    assert.equal(plan.decided, true);
    assert.deepEqual([...plan.toCreate].sort(), ["i_t1", "i_t2", "i_t3", "i_t5"]);
    assert.equal(plan.capacityDelta, 4);
  });

  it("só olha a última rodada: vencedor de rodada anterior não é promovido", () => {
    const plan = planQualifyPromotion(input({
      lastRound: 2,
      matches: [
        {round: 1, status: "Completed", winnerId: "t1"},
        {round: 2, status: "Completed", winnerId: "t3"},
      ],
    }));

    assert.deepEqual(plan.toCreate, ["i_t3"]);
  });

  it("partida cancelada na última rodada é ignorada", () => {
    const matches = [
      ...lastRoundMatches(["t1", "t3", "t5"]),
      {round: 1, status: "Canceled", winnerId: ""},
    ];

    const plan = planQualifyPromotion(input({matches}));

    assert.equal(plan.decided, true);
    assert.equal(plan.toCreate.length, 3);
  });

  it("promoteAll promove só as inscrições pagas, fora da fila e com dupla completa", () => {
    const plan = planQualifyPromotion(input({
      link: link({promoteAll: true}),
      lastRound: 0,
      matches: [],
      qualifyInscriptions: [
        {id: "a", teamId: "ta", isPaid: true, waitlist: false, partnerPending: false},
        {id: "b", teamId: "tb", isPaid: true, waitlist: false, partnerPending: false},
        {id: "c", teamId: "tc", isPaid: true, waitlist: false, partnerPending: false},
        {id: "d", teamId: "td", isPaid: true, waitlist: true, partnerPending: false},
        {id: "e", teamId: "te", isPaid: false, waitlist: false, partnerPending: false},
        {id: "f", teamId: "tf", isPaid: true, waitlist: false, partnerPending: true},
      ],
    }));

    assert.equal(plan.decided, true);
    assert.deepEqual([...plan.toCreate].sort(), ["a", "b", "c"]);
    assert.equal(plan.capacityDelta, 3);
    assert.equal(plan.qualifyBracketStatus, "completed");
  });

  it("sem chave e sem promoteAll não decide e não mexe no status", () => {
    const plan = planQualifyPromotion(input({lastRound: 0, matches: []}));

    assert.equal(plan.decided, false);
    assert.deepEqual(plan.toCreate, []);
    assert.equal(plan.qualifyBracketStatus, null);
  });

  it("inscrição desistente nunca é criada, e a promovida dela não é removida nem é drift", () => {
    const withdrawn = ["i_t7"];
    const created = planQualifyPromotion(input({link: link({withdrawn})}));
    assert.equal(created.toCreate.includes("i_t7"), false);
    assert.equal(created.toCreate.length, 3);

    const alreadyPromoted = planQualifyPromotion(input({
      link: link({withdrawn}),
      promotedInscriptionIds: ["i_t1", "i_t3", "i_t5"].map(promotedInscriptionId),
      mainBracketPublished: true,
    }));
    assert.equal(alreadyPromoted.drift, false);
    assert.deepEqual(alreadyPromoted.toCreate, []);
    assert.deepEqual(alreadyPromoted.toRemove, []);

    const stillThere = planQualifyPromotion(input({
      link: link({withdrawn}),
      promotedInscriptionIds: PROMOTED_ODD,
    }));
    assert.deepEqual(stillThere.toRemove, []);
  });

  it("tudo já sincronizado: listas vazias e sem drift", () => {
    const plan = planQualifyPromotion(input({promotedInscriptionIds: PROMOTED_ODD}));

    assert.deepEqual(plan.toCreate, []);
    assert.deepEqual(plan.toRemove, []);
    assert.equal(plan.capacityDelta, 0);
    assert.equal(plan.drift, false);
  });
});

describe("shouldSyncQualifyPromotion", () => {
  const base = {qualify: true, status: "Completed", winnerId: "t1", courtId: "c1"};

  it("dispara quando o vencedor muda numa partida do qualify", () => {
    assert.equal(shouldSyncQualifyPromotion(base, {...base, winnerId: "t2"}), true);
  });

  it("dispara quando a partida passa a estar concluída ou cancelada", () => {
    const open = {qualify: true, status: "In Progress", winnerId: ""};
    assert.equal(shouldSyncQualifyPromotion(open, {...open, status: "Completed"}), true);
    assert.equal(shouldSyncQualifyPromotion(open, {...open, status: "Canceled"}), true);
  });

  it("não dispara em partida sem qualify", () => {
    const plain = {status: "Completed", winnerId: "t1"};
    assert.equal(shouldSyncQualifyPromotion(plain, {...plain, winnerId: "t2"}), false);
  });

  it("não dispara quando só a quadra muda", () => {
    assert.equal(shouldSyncQualifyPromotion(base, {...base, courtId: "c2"}), false);
  });

  it("não dispara sem o doc depois", () => {
    assert.equal(shouldSyncQualifyPromotion(base, undefined), false);
  });
});
