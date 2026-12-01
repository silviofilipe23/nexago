import {describe, it} from "node:test";
import assert from "node:assert/strict";
import type {Firestore} from "firebase-admin/firestore";
import {FakeFirestore, type DocData} from "./fake-firestore.test-helper";
import {syncQualifyPromotion, type QualifySyncDeps} from "./qualify-promotion";
import {promotedRemovalTournamentPatch} from "./qualify-registration-rules";

const PROJECT = "demo";
const TOURNAMENT = "tour1";
const BASE = `artifacts/${PROJECT}/public/data`;
const TEAMS = ["t1", "t2", "t3", "t4", "t5", "t6", "t7", "t8"];

interface Notified {
  categoryId: string;
  teamIds: string[];
}

function seed(options: {applyFieldTransforms?: boolean} = {}): FakeFirestore {
  const db = new FakeFirestore(options);
  db.seedDoc(`tournaments/${TOURNAMENT}`, {
    categories: [
      {id: "q", name: "Qualify", maxTeams: 8},
      {id: "main", name: "Principal", maxTeams: 12},
    ],
    qualify: {q: {mainCategoryId: "main", spots: 4, directSpots: 12}},
    categoryOps: {
      q: {
        bracketStatus: "published",
        bracketConfig: {spots: 4, sections: 4, rounds: 1, directQualifiers: []},
      },
    },
  });

  TEAMS.forEach((teamId, i) => {
    db.seedDoc(`${BASE}/teams/${teamId}`, {
      player1Id: `u${i * 2}`,
      player2Id: `u${i * 2 + 1}`,
      pairKey: `u${i * 2}_u${i * 2 + 1}`,
      categoryId: "q",
      registrationPaid: true,
      createdAt: 1000,
    });
    db.seedDoc(`${BASE}/inscriptions/i_${teamId}`, {
      tournamentId: TOURNAMENT,
      categoryId: "q",
      teamId,
      isPaid: true,
      paidAmount: 80,
      participantUids: [`u${i * 2}`, `u${i * 2 + 1}`],
    });
  });

  for (let i = 0; i < 12; i++) {
    db.seedDoc(`${BASE}/inscriptions/m${i}`, {
      tournamentId: TOURNAMENT,
      categoryId: "main",
      teamId: `mt${i}`,
      isPaid: true,
    });
  }

  setWinners(db, ["t1", "t3", "t5", "t7"]);
  return db;
}

/** Uma rodada de 4 partidas do qualify: t1×t2, t3×t4, t5×t6, t7×t8. */
function setWinners(db: FakeFirestore, winners: Array<string | null>): void {
  winners.forEach((winnerId, i) => {
    db.seedDoc(`${BASE}/matches/qm${i}`, {
      tournamentId: TOURNAMENT,
      categoryId: "q",
      qualify: true,
      matchType: "knockout",
      round: 1,
      teamAId: TEAMS[i * 2],
      teamBId: TEAMS[i * 2 + 1],
      status: winnerId ? "Completed" : "Scheduled",
      winnerId: winnerId ?? "",
    });
  });
}

function docsUnder(db: FakeFirestore, collection: string, prefix: string): Array<[string, DocData]> {
  const dir = `${BASE}/${collection}/`;
  return [...db.store.entries()]
    .filter(([path]) => path.startsWith(`${dir}${prefix}`))
    .map(([path, data]) => [path.slice(dir.length), data]);
}

function tournament(db: FakeFirestore): DocData {
  return db.store.get(`tournaments/${TOURNAMENT}`) ?? {};
}

function mainMaxTeams(db: FakeFirestore): unknown {
  const categories = tournament(db).categories as DocData[];
  return categories[1].maxTeams;
}

function qualifyOps(db: FakeFirestore): DocData {
  return (tournament(db).categoryOps as Record<string, DocData>).q;
}

function deps(notified: Notified[] = []): QualifySyncDeps {
  return {
    notifyPromoted: async ({categoryId, teamIds}) => {
      notified.push({categoryId, teamIds});
    },
  };
}

async function sync(db: FakeFirestore, notified: Notified[] = [], promoteAll = false) {
  return syncQualifyPromotion(
    db as unknown as Firestore,
    PROJECT,
    TOURNAMENT,
    "q",
    {promoteAll, ...deps(notified)},
  );
}

describe("syncQualifyPromotion", () => {
  it("promove os 4 vencedores para a principal e abre 4 vagas", async () => {
    const db = seed();
    const notified: Notified[] = [];

    const result = await sync(db, notified);

    assert.deepEqual(result, {created: 4, removed: 0, drift: false, decided: true});
    const promoted = docsUnder(db, "inscriptions", "qualify_");
    assert.deepEqual(promoted.map(([id]) => id).sort(),
      ["qualify_i_t1", "qualify_i_t3", "qualify_i_t5", "qualify_i_t7"]);
    for (const [id, data] of promoted) {
      assert.equal(data.isPaid, true);
      assert.equal(data.paidAmount, 0);
      assert.equal(data.waitlist, false);
      assert.equal(data.createdVia, "qualify");
      assert.equal(data.categoryId, "main");
      assert.equal(data.tournamentId, TOURNAMENT);
      const source = id.replace("qualify_", "");
      assert.deepEqual(data.qualifiedFrom, {
        categoryId: "q",
        inscriptionId: source,
        teamId: source.replace("i_", ""),
      });
      assert.equal(data.teamId, `qualify_${source}`);
    }

    const teams = docsUnder(db, "teams", "qualify_");
    assert.equal(teams.length, 4);
    const t1 = db.store.get(`${BASE}/teams/qualify_i_t1`) ?? {};
    assert.equal(t1.categoryId, "main");
    assert.equal(t1.registrationPaid, true);
    assert.equal(t1.player1Id, "u0");
    assert.equal(t1.pairKey, "u0_u1");
    // O doc histórico da dupla (o mais antigo) continua sendo o escolhido em torneios futuros.
    assert.notEqual(t1.createdAt, 1000);

    assert.equal(mainMaxTeams(db), 16);
    assert.equal((tournament(db).qualify as Record<string, DocData>).q.promotedCount, 4);
    assert.equal(qualifyOps(db).bracketStatus, "completed");
    assert.equal("championTeamId" in qualifyOps(db), false);
    assert.notEqual(qualifyOps(db).qualifyDrift, true);

    assert.equal(notified.length, 1);
    assert.equal(notified[0].categoryId, "main");
    assert.deepEqual([...notified[0].teamIds].sort(),
      ["qualify_i_t1", "qualify_i_t3", "qualify_i_t5", "qualify_i_t7"]);
  });

  it("é idempotente: sincronizar de novo não duplica nem sobe o teto", async () => {
    const db = seed();
    await sync(db);
    const notified: Notified[] = [];

    const result = await sync(db, notified);

    assert.deepEqual(result, {created: 0, removed: 0, drift: false, decided: true});
    assert.equal(docsUnder(db, "inscriptions", "qualify_").length, 4);
    assert.equal(docsUnder(db, "teams", "qualify_").length, 4);
    assert.equal(mainMaxTeams(db), 16);
    assert.equal(notified.length, 0);
  });

  it("vencedor trocado: sai a promovida antiga, entra a nova, teto parado", async () => {
    const db = seed();
    await sync(db);
    setWinners(db, ["t1", "t3", "t5", "t8"]);

    const result = await sync(db);

    assert.equal(result.created, 1);
    assert.equal(result.removed, 1);
    assert.equal(db.store.has(`${BASE}/inscriptions/qualify_i_t7`), false);
    assert.equal(db.store.has(`${BASE}/teams/qualify_i_t7`), false);
    assert.equal(db.store.has(`${BASE}/inscriptions/qualify_i_t8`), true);
    assert.equal(db.store.has(`${BASE}/teams/qualify_i_t8`), true);
    assert.equal(mainMaxTeams(db), 16);
    assert.equal((tournament(db).qualify as Record<string, DocData>).q.promotedCount, 4);
  });

  it("principal publicada e vencedor trocado: não mexe nas inscrições e marca drift", async () => {
    const db = seed();
    await sync(db);
    db.seedDoc(`tournaments/${TOURNAMENT}`, {
      ...tournament(db),
      categoryOps: {
        ...(tournament(db).categoryOps as DocData),
        main: {bracketStatus: "published"},
      },
    });
    setWinners(db, ["t1", "t3", "t5", "t8"]);

    const result = await sync(db);

    assert.equal(result.drift, true);
    assert.equal(db.store.has(`${BASE}/inscriptions/qualify_i_t7`), true);
    assert.equal(db.store.has(`${BASE}/inscriptions/qualify_i_t8`), false);
    assert.equal(mainMaxTeams(db), 16);
    assert.equal(qualifyOps(db).qualifyDrift, true);
    assert.equal(qualifyOps(db).bracketStatus, "completed");
  });

  it("regerar o qualify (partidas novas, sem resultado) desfaz a promoção", async () => {
    const db = seed();
    await sync(db);
    // O que `runGenerateCategoryBracket` deixa: partidas recriadas sem vencedor e promoteAll false.
    setWinners(db, [null, null, null, null]);

    const result = await sync(db);

    assert.deepEqual(result, {created: 0, removed: 4, drift: false, decided: false});
    assert.equal(docsUnder(db, "inscriptions", "qualify_").length, 0);
    assert.equal(docsUnder(db, "teams", "qualify_").length, 0);
    assert.equal(mainMaxTeams(db), 12);
    assert.equal((tournament(db).qualify as Record<string, DocData>).q.promotedCount, 0);
    assert.equal(qualifyOps(db).bracketStatus, "published");
  });

  it("promoteAll grava a escolha e promove todas as inscrições pagas", async () => {
    const db = seed();
    setWinners(db, [null, null, null, null]);

    const result = await sync(db, [], true);

    assert.equal(result.created, 8);
    assert.equal((tournament(db).qualify as Record<string, DocData>).q.promoteAll, true);
    assert.equal(mainMaxTeams(db), 20);
    assert.equal(qualifyOps(db).bracketStatus, "completed");
  });

  it("classificado removido pelo organizador não volta na próxima sincronização", async () => {
    // Firestore de verdade aplica `increment`/`arrayUnion`: é deles que a desistência depende.
    const db = seed({applyFieldTransforms: true});
    await sync(db);
    assert.equal(mainMaxTeams(db), 16);

    // A mesma gravação de `organizerRemoveFromCategory` para uma promovida: apaga a inscrição
    // (e a equipe) e devolve a vaga no mesmo lote.
    const removedId = "qualify_i_t3";
    const removed = db.store.get(`${BASE}/inscriptions/${removedId}`) ?? {};
    const patch = promotedRemovalTournamentPatch({
      tournament: tournament(db),
      registration: removed,
      occupiedAfterRemoval: 15,
    });
    assert.ok(patch);
    const batch = db.batch();
    batch.set(db.doc(`tournaments/${TOURNAMENT}`), patch, {merge: true});
    batch.delete(db.doc(`${BASE}/inscriptions/${removedId}`));
    batch.delete(db.doc(`${BASE}/teams/qualify_i_t3`));
    await batch.commit();

    const result = await sync(db);

    assert.equal(result.created, 0);
    assert.equal(db.store.has(`${BASE}/inscriptions/${removedId}`), false);
    assert.equal(docsUnder(db, "inscriptions", "qualify_").length, 3);
    assert.equal(mainMaxTeams(db), 15);
    const link = (tournament(db).qualify as Record<string, DocData>).q;
    assert.equal(link.promotedCount, 3);
    assert.deepEqual(link.withdrawn, ["i_t3"]);
  });

  it("mesma dupla classificada em dois torneios: duas equipes promovidas independentes", async () => {
    const db = seed();
    // Torneio 2 com a MESMA equipe t1 (doc de dupla reaproveitado por `resolvePairTeamTx`).
    db.seedDoc("tournaments/tour2", {
      categories: [
        {id: "q", name: "Qualify", maxTeams: 8},
        {id: "main", name: "Principal", maxTeams: 12},
      ],
      qualify: {q: {mainCategoryId: "main", spots: 1, directSpots: 12}},
      categoryOps: {
        q: {bracketStatus: "published", bracketConfig: {spots: 1, sections: 1, rounds: 1}},
      },
    });
    db.seedDoc(`${BASE}/inscriptions/t2_i_t1`, {
      tournamentId: "tour2", categoryId: "q", teamId: "t1", isPaid: true,
    });
    db.seedDoc(`${BASE}/inscriptions/t2_i_t2`, {
      tournamentId: "tour2", categoryId: "q", teamId: "t2", isPaid: true,
    });
    db.seedDoc(`${BASE}/matches/t2_qm0`, {
      tournamentId: "tour2", categoryId: "q", qualify: true, matchType: "knockout",
      round: 1, teamAId: "t1", teamBId: "t2", status: "Completed", winnerId: "t1",
    });
    const syncTour2 = () => syncQualifyPromotion(
      db as unknown as Firestore, PROJECT, "tour2", "q", deps());

    await sync(db);
    await syncTour2();

    const tour1Team = `${BASE}/teams/qualify_i_t1`;
    const tour2Team = `${BASE}/teams/qualify_t2_i_t1`;
    assert.equal(db.store.has(tour1Team), true);
    assert.equal(db.store.has(tour2Team), true);
    assert.equal(db.store.get(`${BASE}/inscriptions/qualify_i_t1`)?.teamId, "qualify_i_t1");
    assert.equal(db.store.get(`${BASE}/inscriptions/qualify_t2_i_t1`)?.teamId, "qualify_t2_i_t1");

    // Torneio 2 desfaz a promoção (regeração): o torneio 1 continua com a equipe dele.
    db.seedDoc(`${BASE}/matches/t2_qm0`, {
      tournamentId: "tour2", categoryId: "q", qualify: true, matchType: "knockout",
      round: 1, teamAId: "t1", teamBId: "t2", status: "Scheduled", winnerId: "",
    });
    await syncTour2();

    assert.equal(db.store.has(tour2Team), false);
    assert.equal(db.store.has(tour1Team), true);
  });

  it("equipe do qualify sumida: não promove essa inscrição e segue com as outras", async () => {
    const db = seed();
    db.store.delete(`${BASE}/teams/t3`);

    const result = await sync(db);

    assert.equal(result.created, 3);
    assert.equal(db.store.has(`${BASE}/inscriptions/qualify_i_t3`), false);
    assert.equal(db.store.has(`${BASE}/teams/qualify_i_t3`), false);
    assert.equal(docsUnder(db, "inscriptions", "qualify_").length, 3);
    assert.equal(mainMaxTeams(db), 15);
    assert.equal((tournament(db).qualify as Record<string, DocData>).q.promotedCount, 3);
  });

  it("não mexe em promovida que veio de outro qualify da mesma principal", async () => {
    const db = seed();
    db.seedDoc(`tournaments/${TOURNAMENT}`, {
      ...tournament(db),
      categories: [
        ...(tournament(db).categories as DocData[]),
        {id: "q2", name: "Qualify 2", maxTeams: 4},
      ],
    });
    db.seedDoc(`${BASE}/inscriptions/qualify_other`, {
      tournamentId: TOURNAMENT,
      categoryId: "main",
      teamId: "qualify_other",
      isPaid: true,
      createdVia: "qualify",
      qualifiedFrom: {categoryId: "q2", inscriptionId: "other", teamId: "tx"},
    });

    const result = await sync(db);

    assert.equal(result.removed, 0);
    assert.equal(db.store.has(`${BASE}/inscriptions/qualify_other`), true);
    assert.equal((tournament(db).qualify as Record<string, DocData>).q.promotedCount, 4);
  });

  it("categoria que não é qualify não faz nada", async () => {
    const db = seed();

    const result = await syncQualifyPromotion(
      db as unknown as Firestore, PROJECT, TOURNAMENT, "main", deps(),
    );

    assert.deepEqual(result, {created: 0, removed: 0, drift: false, decided: false});
    assert.equal(docsUnder(db, "inscriptions", "qualify_").length, 0);
  });
});
