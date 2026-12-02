import {describe, it} from "node:test";
import assert from "node:assert/strict";
import {
  qualifySideAthleteClashBlock,
  qualifySideCapacityBlock,
  qualifySideMoveNotification,
  qualifySideMoveTarget,
  qualifySideTeamPatch,
} from "./qualify-side-move";

function tournament(extra: Record<string, unknown> = {}): Record<string, unknown> {
  return {
    categories: [
      {id: "open", name: "Open Masculino", maxTeams: 4},
      {id: "open-q", name: "Open Masculino · Qualify", maxTeams: 12},
      {id: "inic", name: "Iniciante", maxTeams: 8},
    ],
    qualify: {"open-q": {mainCategoryId: "open", spots: 4, directSpots: 4}},
    ...extra,
  };
}

describe("troca de lado do qualify: destino", () => {
  it("dupla da principal vai para o qualify", () => {
    assert.deepEqual(qualifySideMoveTarget(tournament(), {categoryId: "open"}), {
      ok: true, fromCategoryId: "open", toCategoryId: "open-q", toSide: "qualify",
    });
  });

  it("dupla do qualify vai para a principal", () => {
    assert.deepEqual(qualifySideMoveTarget(tournament(), {categoryId: "open-q"}), {
      ok: true, fromCategoryId: "open-q", toCategoryId: "open", toSide: "main",
    });
  });

  it("inscrição legada pelo nome da categoria também acha o vínculo", () => {
    const result = qualifySideMoveTarget(tournament(), {categoryId: "Open Masculino"});
    assert.equal(result.ok && result.toCategoryId, "open-q");
  });

  it("recusa categoria sem qualify", () => {
    const result = qualifySideMoveTarget(tournament(), {categoryId: "inic"});
    assert.equal(!result.ok && result.reason, "not_linked");
  });

  it("recusa a inscrição promovida pelo qualify", () => {
    const result = qualifySideMoveTarget(tournament(), {categoryId: "open", createdVia: "qualify"});
    assert.equal(!result.ok && result.reason, "promoted");
  });

  it("recusa inscrição na lista de espera", () => {
    const result = qualifySideMoveTarget(tournament(), {categoryId: "open", waitlist: true});
    assert.equal(!result.ok && result.reason, "waitlist");
  });

  for (const [label, key] of [["principal", "open"], ["qualify", "open-q"]] as const) {
    it(`recusa quando a chave da ${label} já foi publicada`, () => {
      const t = tournament({categoryOps: {[key]: {bracketStatus: "published"}}});
      const result = qualifySideMoveTarget(t, {categoryId: "open"});
      assert.equal(!result.ok && result.reason, "bracket_published");
    });
  }

  it("chave em rascunho não trava a troca", () => {
    const t = tournament({categoryOps: {"open-q": {bracketStatus: "draft"}}});
    assert.equal(qualifySideMoveTarget(t, {categoryId: "open"}).ok, true);
  });
});

describe("troca de lado do qualify: vagas do destino", () => {
  it("cabe quando ainda há vaga", () => {
    assert.equal(qualifySideCapacityBlock({toSide: "main", capacity: 4, occupied: 3}), null);
  });

  it("sem teto declarado não lota", () => {
    assert.equal(qualifySideCapacityBlock({toSide: "qualify", capacity: null, occupied: 99}), null);
  });

  it("principal cheia recusa com as vagas na mensagem", () => {
    assert.deepEqual(qualifySideCapacityBlock({toSide: "main", capacity: 4, occupied: 4}), {
      ok: false,
      reason: "category_full",
      message: "As vagas diretas da chave principal estão preenchidas (4 de 4).",
    });
  });

  it("qualify cheio recusa com as vagas na mensagem", () => {
    const block = qualifySideCapacityBlock({toSide: "qualify", capacity: 12, occupied: 12});
    assert.equal(block?.message, "O qualify está lotado (12 de 12).");
  });
});

describe("troca de lado do qualify: atleta já do outro lado", () => {
  const dest = [
    {participantUids: ["c", "d"]},
    {participantUids: ["e"], player1Id: "e", partnerPending: true},
  ];

  it("passa quando nenhum atleta está no destino", () => {
    assert.equal(qualifySideAthleteClashBlock({entrantUids: ["a", "b"], destinationInscriptions: dest}), null);
  });

  it("recusa quando um atleta já tem outra dupla no destino", () => {
    const block = qualifySideAthleteClashBlock({entrantUids: ["a", "d"], destinationInscriptions: dest});
    assert.equal(block?.reason, "athlete_on_other_side");
  });

  it("reserva solo no destino também conta", () => {
    const block = qualifySideAthleteClashBlock({entrantUids: ["e", "f"], destinationInscriptions: dest});
    assert.equal(block?.reason, "athlete_on_other_side");
  });
});

describe("troca de lado do qualify: doc da equipe", () => {
  const fromKeys = new Set(["open", "Open Masculino"]);

  it("atualiza a equipe deste torneio que apontava para a origem", () => {
    const team = {tournamentId: "t1", categoryId: "open"};
    assert.deepEqual(
      qualifySideTeamPatch({team, tournamentId: "t1", fromKeys, toCategoryId: "open-q"}),
      {categoryId: "open-q"},
    );
  });

  it("equipe legada sem tournamentId também é atualizada", () => {
    const team = {categoryId: "Open Masculino"};
    assert.deepEqual(
      qualifySideTeamPatch({team, tournamentId: "t1", fromKeys, toCategoryId: "open-q"}),
      {categoryId: "open-q"},
    );
  });

  it("não mexe em equipe de outro torneio", () => {
    const team = {tournamentId: "t2", categoryId: "open"};
    assert.equal(qualifySideTeamPatch({team, tournamentId: "t1", fromKeys, toCategoryId: "open-q"}), null);
  });

  it("não mexe em equipe que aponta para outra categoria", () => {
    const team = {tournamentId: "t1", categoryId: "inic"};
    assert.equal(qualifySideTeamPatch({team, tournamentId: "t1", fromKeys, toCategoryId: "open-q"}), null);
  });

  it("sem doc de equipe não há patch", () => {
    assert.equal(qualifySideTeamPatch({team: null, tournamentId: "t1", fromKeys, toCategoryId: "open-q"}), null);
  });
});

describe("troca de lado do qualify: aviso aos atletas", () => {
  it("indo para o qualify", () => {
    assert.deepEqual(qualifySideMoveNotification({toSide: "qualify", categoryName: "Open Masculino"}), {
      title: "Sua dupla vai jogar o qualify",
      body: "O organizador moveu sua inscrição de Open Masculino para o qualify.",
    });
  });

  it("indo para a principal", () => {
    assert.deepEqual(qualifySideMoveNotification({toSide: "main", categoryName: "Open Masculino"}), {
      title: "Sua dupla entrou direto na chave principal",
      body: "O organizador moveu sua inscrição do qualify para a chave principal de Open Masculino.",
    });
  });
});
