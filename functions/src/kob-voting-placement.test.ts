import {describe, it} from "node:test";
import assert from "node:assert/strict";
import type {Firestore} from "firebase-admin/firestore";
import {FakeFirestore, type DocData} from "./fake-firestore.test-helper";
import {artifactsMatchesPath, getFirebaseProjectId} from "./firebase-paths";
import {finalStateFromMatches, loadCategoryMatches} from "./tournament-voting-data";
import {placementFromMatches} from "./tournament-voting-logic";

/** No Rei/Rainha da Praia o pódio do desempate é por atleta, não pela chave de lado. */

const PROJECT_ID = getFirebaseProjectId();
const FINAL: DocData = {
  tournamentId: "t1", categoryId: "rei", matchType: "kob_final", status: "Completed",
  teamAId: "kobside_a_c", teamBId: "kobside_b_d", winnerId: "kobside_b_d",
  kobTeamIds: ["a", "c", "b", "d"], kobFinalists: {A: "a", B: "b"},
};

async function load(final: DocData, kobFinal?: DocData) {
  const fake = new FakeFirestore();
  fake.seedDoc("tournaments/t1", {categoryOps: {rei: kobFinal ? {kobFinal} : {}}});
  fake.seedDoc(`${artifactsMatchesPath(PROJECT_ID)}/f`, final);
  return loadCategoryMatches(fake as unknown as Firestore, PROJECT_ID, "t1", "rei");
}

describe("pódio do Rei/Rainha da Praia na votação", () => {
  it("campeão, vice e terceiro pelos ids solo", async () => {
    const matches = await load(FINAL, {finalists: ["a", "b"], partners: ["c", "d"], third: "c"});
    assert.deepEqual([...placementFromMatches(matches)].sort(), [["a", 2], ["b", 1], ["c", 3]]);
    assert.deepEqual(finalStateFromMatches(matches), {hasBothTeams: true, completed: true});
  });

  it("sem terceiro gravado, só campeão e vice", async () => {
    const matches = await load(FINAL, {finalists: ["a", "b"], partners: ["c", "d"], third: null});
    assert.deepEqual([...placementFromMatches(matches)].sort(), [["a", 2], ["b", 1]]);
  });

  it("final ainda vaga não tem lados nem pódio", async () => {
    const matches = await load({
      ...FINAL, status: "Scheduled", teamAId: "", teamBId: "", winnerId: "", kobTeamIds: [], kobFinalists: null,
    });
    assert.equal(placementFromMatches(matches).size, 0);
    assert.deepEqual(finalStateFromMatches(matches), {hasBothTeams: false, completed: false});
  });
});
