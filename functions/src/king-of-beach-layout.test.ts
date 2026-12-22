import {describe, it} from "node:test";
import assert from "node:assert/strict";
import {
  isKobGroupSize,
  kobDecisiveStage,
  kobLaterStages,
  kobPhaseProfile,
  kobScoringIssue,
  kobStageFieldsFrom,
  kobStageQualifiers,
  kobStagesIssue,
  resolveKobConfig,
  type KobConfig,
} from "./king-of-beach-config";
import {kobFinalistLabels, kobSeatAthletes, kobStageLayouts} from "./king-of-beach-layout";
import {legacyScoringProfile} from "./sports/scoring";

const letters = (count: number): string[] =>
  Array.from({length: count}, (_, i) => String.fromCharCode(65 + i));
const labelsOf = (config: Pick<KobConfig, "qualifiers" | "stages">, groupCount: number) =>
  kobStageLayouts(config, letters(groupCount)).map((stage) =>
    Object.fromEntries(stage.groups.map((group) => [group.id, group.seats.map((seat) => seat.label)])));
const BASE: KobConfig = {groupCount: 2, groupSize: 4, qualifiers: 4, pointsPerWin: 3};

describe("plano de fases", () => {
  it("sem fases escolhidas, vale o formato de sempre: um grupo que leva dois à final", () => {
    assert.deepEqual(kobLaterStages({qualifiers: 4}), [{groupCount: 1, qualifiers: 2}]);
    assert.deepEqual(kobLaterStages({qualifiers: 4, stages: []}), [{groupCount: 1, qualifiers: 2}]);
    assert.deepEqual(kobLaterStages({qualifiers: 0, stages: [{groupCount: 1, qualifiers: 2}]}), []);
    assert.equal(kobDecisiveStage({qualifiers: 0}), 1);
    assert.equal(kobDecisiveStage({qualifiers: 4}), 2);
  });

  it("quantos passam de cada fase", () => {
    const config = {...BASE, qualifiers: 10, stages: [{groupCount: 2, qualifiers: 4}, {groupCount: 1, qualifiers: 2}]};
    assert.deepEqual([1, 2, 3].map((stage) => kobStageQualifiers(config, stage)), [10, 4, 2]);
    assert.equal(kobStageQualifiers({...BASE, qualifiers: 0}, 1), 2);
  });

  it("aceita qualquer combinação que caiba e recusa a que não fecha", () => {
    const issue = (qualifiers: number, ...stages: Array<[number, number]>) =>
      kobStagesIssue({qualifiers, stages: stages.map(([groupCount, q]) => ({groupCount, qualifiers: q}))});
    for (const ok of [
      issue(4, [1, 2]), issue(8, [2, 2]), issue(10, [2, 4], [1, 2]), issue(16, [4, 8], [2, 4], [1, 2]), issue(9, [2, 5], [1, 2]),
    ]) assert.equal(ok, null);
    assert.match(issue(10, [1, 2])!, /segunda fase precisa ter de 4 a 8/);
    assert.match(issue(10, [3, 4], [1, 2])!, /não cabem nos grupos/);
    assert.match(issue(10, [2, 10], [2, 2])!, /menos atletas do que recebe/);
    assert.match(issue(10, [2, 3], [1, 2])!, /terceira fase precisa ter de 4 a 8/);
    assert.match(issue(10, [2, 4])!, /última antes da final/);
    assert.match(issue(8, [2, 7], [1, 6], [1, 5], [1, 4], [1, 2])!, /até 4 fases/);
    for (const bad of [issue(NaN, [1, 2]), issue(10, [NaN, 2]), issue(10, [2, NaN], [1, 2]), issue(10, [0, 2])]) {
      assert.notEqual(bad, null);
    }
  });

  it("lê as fases do pedido ou da categoria, sem inventar valor para o que veio errado", () => {
    const planned = {...BASE, qualifiers: 8, stages: [{groupCount: 2, qualifiers: 2}], finalScoring: {bestOf: 3, setTarget: 21, decidingSetTarget: 15}};
    assert.deepEqual(resolveKobConfig(undefined, {kobConfig: planned}), planned);
    assert.deepEqual(resolveKobConfig(BASE as unknown as Record<string, unknown>, undefined), BASE);
    const broken = resolveKobConfig({qualifiers: 8, stages: [null]}, undefined);
    assert.notEqual(kobStagesIssue(broken), null);
  });

  it("os campos de retrato começam na segunda fase", () => {
    assert.deepEqual(kobStageFieldsFrom(2), ["kobStage2", "kobStage3", "kobStage4", "kobStage5"]);
    assert.deepEqual(kobStageFieldsFrom(5), ["kobStage5"]);
  });
});

describe("placar por fase", () => {
  const category = {...legacyScoringProfile(3), bestOf: 1};

  it("sem placar próprio, a fase usa o da categoria", () => {
    assert.equal(kobPhaseProfile(category, undefined), category);
  });

  it("troca sets e alvos, e solta um teto que o novo alvo passou", () => {
    const scoring = {bestOf: 1, setTarget: 15, decidingSetTarget: 15};
    assert.deepEqual(kobPhaseProfile(category, scoring), {...category, ...scoring});
    assert.equal(kobPhaseProfile({...category, pointCap: 12}, scoring).kind, "sets_points");
    assert.deepEqual(kobPhaseProfile({...category, pointCap: 12}, scoring), {...category, ...scoring, pointCap: null});
  });

  it("recusa melhor de 5, alvo fora de 5 a 50 e desempate maior que o set", () => {
    const issue = (bestOf: number, setTarget: number, decidingSetTarget: number) =>
      kobScoringIssue({...BASE, finalScoring: {bestOf, setTarget, decidingSetTarget}});
    assert.equal(issue(3, 21, 15), null);
    for (const bad of [issue(5, 21, 15), issue(1, 4, 4), issue(1, 51, 15), issue(3, 15, 21), issue(3, NaN, 15)]) {
      assert.notEqual(bad, null);
    }
  });
});

describe("kobStageLayouts", () => {
  it("grupo único mantém os rótulos e o id de sempre", () => {
    assert.deepEqual(labelsOf({qualifiers: 4}, 2), [
      {2: ["1º classificado", "2º classificado", "3º classificado", "4º classificado"]},
    ]);
    assert.deepEqual(kobFinalistLabels(2), ["1º da 2ª fase", "2º da 2ª fase"]);
    assert.deepEqual(kobFinalistLabels(1), ["1º do grupo", "2º do grupo"]);
  });

  it("5 grupos, 10 classificados em 2 grupos: quem veio junto fica separado", () => {
    const config = {qualifiers: 10, stages: [{groupCount: 2, qualifiers: 4}, {groupCount: 1, qualifiers: 2}]};
    assert.deepEqual(labelsOf(config, 5), [
      {
        A: ["1º do Grupo A", "1º do Grupo B", "1º do Grupo C", "2º do Grupo D", "2º do Grupo E"],
        B: ["1º do Grupo D", "1º do Grupo E", "2º do Grupo A", "2º do Grupo B", "2º do Grupo C"],
      },
      {3: ["1º classificado", "2º classificado", "3º classificado", "4º classificado"]},
    ]);
  });

  it("os melhores de um nível completam os grupos menores", () => {
    const [stage] = labelsOf({qualifiers: 8, stages: [{groupCount: 2, qualifiers: 2}]}, 3);
    assert.deepEqual(stage, {
      A: ["1º do Grupo A", "1º do Grupo B", "2º do Grupo C", "1º melhor 3º"],
      B: ["1º do Grupo C", "2º do Grupo A", "2º do Grupo B", "2º melhor 3º"],
    });
  });

  it("um grupo de origem, ou só parte dos 1ºs: serpentina pela classificação", () => {
    const single = {qualifiers: 8, stages: [{groupCount: 2, qualifiers: 2}]};
    assert.deepEqual(labelsOf(single, 1)[0]!.A, ["1º classificado", "4º classificado", "5º classificado", "8º classificado"]);
    assert.deepEqual(labelsOf(single, 10)[0]!.B, ["2º melhor 1º", "3º melhor 1º", "6º melhor 1º", "7º melhor 1º"]);
  });

  it("em toda combinação: grupos de 4 a 8, parelhos, sem rótulo repetido e com a origem separada", () => {
    for (let sources = 1; sources <= 26; sources += 1) {
      for (let entrants = 4; entrants <= sources * 4; entrants += 1) {
        for (let targets = 1; targets <= 26; targets += 1) {
          const config = {qualifiers: entrants, stages: [{groupCount: targets, qualifiers: 2}]};
          if (kobStagesIssue(config) !== null) continue;
          const {groups} = kobStageLayouts(config, letters(sources))[0]!;
          const sizes = groups.map((group) => group.seats.length);
          const where = `${sources} grupos, ${entrants} em ${targets}`;
          assert.ok(sizes.every(isKobGroupSize), where);
          assert.ok(Math.max(...sizes) - Math.min(...sizes) <= 1, where);
          const labels = groups.flatMap((group) => group.seats.map((seat) => seat.label));
          assert.equal(new Set(labels).size, entrants, where);
          const levels = Math.floor(entrants / sources);
          if (sources === 1 || levels > targets) continue;
          for (const {seats} of groups) {
            const origins = seats.flatMap((seat) => (seat.kind === "place" ? [seat.sourceId] : []));
            assert.equal(new Set(origins).size, origins.length, where);
          }
        }
      }
    }
  });
});

describe("kobSeatAthletes", () => {
  it("cada um cai na vaga da sua colocação, qualquer que seja a campanha", () => {
    const layout = kobStageLayouts({qualifiers: 8, stages: [{groupCount: 2, qualifiers: 2}]}, letters(3))[0]!;
    // Dentro de cada nível a ordem é por campanha, não por letra.
    const qualified = ["c1", "a1", "b1", "b2", "c2", "a2", "c3", "a3"];
    const seated = kobSeatAthletes(layout.groups, qualified, letters(3), (id) => id[0]!.toUpperCase());
    assert.deepEqual(seated, [
      {id: "A", teamIds: ["a1", "b1", "c2", "c3"]},
      {id: "B", teamIds: ["c1", "a2", "b2", "a3"]},
    ]);
  });
});
