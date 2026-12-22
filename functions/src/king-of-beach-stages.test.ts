import {describe, it} from "node:test";
import assert from "node:assert/strict";
import {buildKobCategoryDocs, kobSideKey, type KobConfig, type KobGroup} from "./king-of-beach-builder";
import {
  KobStageError,
  kobGroupTables,
  kobMatchStarted,
  kobSlotResidueReset,
  kobStageDrift as stageDrift,
  planFinal,
  planNextStage,
  type KobMatchDoc,
} from "./king-of-beach-stages";
import {legacyScoringProfile} from "./sports/scoring";

/** Força de cada atleta: soma dos dois lados decide o jogo, com a diferença no saldo. */
type Strength = Readonly<Record<string, number>>;

const GROUP_A = ["a1", "a2", "a3", "a4"];
const GROUP_B = ["b1", "b2", "b3", "b4"];
const TWO_GROUPS: KobGroup[] = [{id: "A", teamIds: GROUP_A}, {id: "B", teamIds: GROUP_B}];
const ALL = [...GROUP_A, ...GROUP_B];
/** Ordem final a1..a4 e b1..b4; o grupo A abre mais saldo que o B. */
const STRENGTH: Strength = {a1: 9, a2: 6, a3: 2, a4: 0, b1: 8, b2: 5, b3: 2, b4: 0};
const NAMES = new Map(ALL.map((id) => [id, `Nome ${id}`]));

interface Category {
  config: KobConfig;
  groups: KobGroup[];
  matches: KobMatchDoc[];
}

function category(groups: KobGroup[], qualifiers: number): Category {
  const {config, docs} = buildKobCategoryDocs({
    teamIds: groups.flatMap((g) => g.teamIds),
    names: NAMES,
    groupsPreview: groups,
    bracketConfig: {qualifiers},
    categoryMeta: undefined,
    tournamentId: "t",
    categoryId: "c",
    bestOf: 1,
    scoringProfile: legacyScoringProfile(1),
  });
  // Fora de ordem de propósito: a consulta do Firestore não garante `matchNumber`.
  const matches = docs.map((data) => ({id: `m${String(data.matchNumber)}`, data})).reverse();
  return {config, groups, matches};
}

const ids = (data: Record<string, unknown>, field: string): string[] => data[field] as string[];
const isStage = (stage: 1 | 2) => (match: KobMatchDoc): boolean => match.data.kobStage === stage;
const isFinal = (match: KobMatchDoc): boolean => match.data.matchType === "kob_final";

/** Conclui os jogos escolhidos, com placar pela força dos lados. */
function play(
  matches: readonly KobMatchDoc[],
  which: (match: KobMatchDoc) => boolean,
  strength: Strength = STRENGTH,
): KobMatchDoc[] {
  const total = (side: string[]): number => side.reduce((sum, id) => sum + (strength[id] ?? 0), 0);
  return matches.map((match) => {
    if (!which(match)) return match;
    const diff = total(ids(match.data, "kobSideA")) - total(ids(match.data, "kobSideB"));
    return finish(match, diff >= 0 ? "A" : "B", [{a: 20 + Math.max(0, diff), b: 20 - Math.min(0, diff)}]);
  });
}

/** `sets` vazio = W.O. (o servidor apaga os sets). */
function finish(match: KobMatchDoc, side: "A" | "B", sets?: Array<{a: number; b: number}>): KobMatchDoc {
  const {sets: _sets, ...data} = match.data;
  const winnerId = side === "A" ? data.teamAId : data.teamBId;
  return {id: match.id, data: {...data, status: "Completed", winnerId, ...(sets ? {sets} : {})}};
}

/** `absent` perde por W.O. todos os jogos em que está. */
function walkovers(matches: readonly KobMatchDoc[], absent: string): KobMatchDoc[] {
  return matches.map((match) =>
    ids(match.data, "kobTeamIds").includes(absent)
      ? finish(match, ids(match.data, "kobSideA").includes(absent) ? "B" : "A")
      : match);
}

/** Aplica o plano como a callable aplicará. */
function applyFills(
  matches: readonly KobMatchDoc[],
  fills: ReadonlyArray<{matchId: string; fields: Record<string, unknown>; deleteFields: readonly string[]}>,
): KobMatchDoc[] {
  return matches.map((match) => {
    const fill = fills.find((f) => f.matchId === match.id);
    if (!fill) return match;
    const merged = {...match.data, ...fill.fields};
    return {
      id: match.id,
      data: Object.fromEntries(Object.entries(merged).filter(([key]) => !fill.deleteFields.includes(key))),
    };
  });
}

const failsWith = (reason: string, check: (details: Record<string, unknown>) => void = () => {}) =>
  (error: unknown): boolean => {
    assert.ok(error instanceof KobStageError, String(error));
    assert.equal(error.reason, reason);
    check(error.details);
    return true;
  };

/** Os retratos da segunda fase como ela sempre foi: um grupo só, de id "2". */
const builtSecond = (qualified: readonly string[] | null): Map<number, KobGroup[]> =>
  new Map(qualified ? [[2, [{id: "2", teamIds: [...qualified]}]]] : []);

type NextStageInput = Parameters<typeof planNextStage>[0];

const planSecondStage = (input: Omit<NextStageInput, "stage" | "builtStages">) =>
  planNextStage({...input, stage: 2, builtStages: new Map()});

function kobStageDrift({stage2Qualified, ...input}: Category & {
  stage2Qualified: string[] | null;
  finalists: [string, string] | null;
}) {
  const {stages, final} = stageDrift({
    ...input,
    qualifiedByStage: new Map(stage2Qualified ? [[2, stage2Qualified]] : []),
    builtStages: builtSecond(stage2Qualified),
  });
  return {stage2: stages.get(2) ?? null, final};
}

/** Dois grupos com a fase 1 jogada, X = 4. */
function afterStage1(): Category {
  const base = category(TWO_GROUPS, 4);
  return {...base, matches: play(base.matches, isStage(1))};
}

/** Segunda fase montada e jogada: a1, b1, a2, b2 nessa ordem. */
function afterStage2(strength: Strength = STRENGTH): Category & {qualified: string[]} {
  const base = afterStage1();
  const plan = planSecondStage({...base, names: NAMES});
  const matches = play(applyFills(base.matches, plan.fills), isStage(2), strength);
  return {...base, matches, qualified: plan.qualified};
}

describe("kobMatchStarted", () => {
  it("em andamento, concluída, com vencedor ou com sets", () => {
    assert.equal(kobMatchStarted({status: "In Progress"}), true);
    assert.equal(kobMatchStarted({status: "Completed"}), true);
    assert.equal(kobMatchStarted({status: "Scheduled", winnerId: "x"}), true);
    assert.equal(kobMatchStarted({status: "Scheduled", sets: [{a: 1, b: 0}]}), true);
  });

  it("agendada, com sets e vencedor vazios, não começou", () => {
    assert.equal(kobMatchStarted({status: "Scheduled"}), false);
    assert.equal(kobMatchStarted({status: "Scheduled", sets: [], winnerId: ""}), false);
  });

  it("vaga de Rei nunca começou, mesmo com placar ou status lançados nela", () => {
    const residue = {status: "Completed", winnerId: "", sets: [{a: 21, b: 10}]};
    assert.equal(kobMatchStarted({...residue, matchType: "kob_final", kobTeamIds: []}), false);
    assert.equal(kobMatchStarted({...residue, matchType: "kob_round"}), false);
    assert.equal(kobMatchStarted({...residue, matchType: "kob_final", kobTeamIds: ["a", "b", "c", "d"]}), true);
  });
});

describe("kobSlotResidueReset", () => {
  const SLOT = {matchType: "kob_final", kobTeamIds: [], status: "Scheduled", resultA: "", resultB: ""};

  it("vaga limpa, partida com elenco e partida de outro formato: nada a limpar", () => {
    assert.equal(kobSlotResidueReset(SLOT), null);
    assert.equal(kobSlotResidueReset({...SLOT, status: "Completed", kobTeamIds: ["a", "b", "c", "d"]}), null);
    assert.equal(kobSlotResidueReset({matchType: "Final", status: "Completed"}), null);
  });

  it("vaga com placar volta a agendada e perde todo o ao vivo", () => {
    const reset = kobSlotResidueReset({
      ...SLOT, status: "Completed", resultA: "1", resultB: "0", sets: [{a: 21, b: 10}], matchEndedAt: 1,
    });
    assert.equal(reset?.status, "Scheduled");
    for (const field of ["sets", "resultA", "resultB", "winnerId", "liveScore", "matchStartedAt", "currentGame"]) {
      assert.ok(reset?.deleteFields.includes(field), field);
    }
  });

  it("resíduo sem troca de status também é limpo; cancelada continua cancelada", () => {
    assert.equal(kobSlotResidueReset({...SLOT, liveScore: {setsA: 0}})?.status, "Scheduled");
    assert.equal(kobSlotResidueReset({...SLOT, status: "Canceled"}), null);
    assert.equal(kobSlotResidueReset({...SLOT, status: "Canceled", sets: [{a: 1, b: 0}]})?.status, "Canceled");
  });
});

describe("kobGroupTables", () => {
  it("monta uma tabela por grupo e só fecha com todos os jogos concluídos", () => {
    const {matches, groups} = category(TWO_GROUPS, 4);
    assert.equal(kobGroupTables(matches, 1, groups, 3).complete, false);
    const {tables, complete} = kobGroupTables(play(matches, isStage(1)), 1, groups, 3);
    assert.equal(complete, true);
    assert.deepEqual(tables.map((t) => [t.groupId, t.order]), [["A", GROUP_A], ["B", GROUP_B]]);
    assert.deepEqual(tables[0]!.rows.map((r) => r.played), [3, 3, 3, 3]);
  });

  it("não conta jogo de outro grupo nem de outra fase", () => {
    const {matches, groups} = afterStage2();
    const {tables} = kobGroupTables(matches, 1, groups, 3);
    assert.ok(tables.flatMap((t) => t.rows).every((r) => r.played === 3));
  });

  it("concluída sem vencedor, jogo faltando ou nenhum grupo: não fecha", () => {
    const {matches, groups} = afterStage1();
    const noWinner = matches.map((m) => (m.id === "m1" ? {...m, data: {...m.data, winnerId: ""}} : m));
    assert.equal(kobGroupTables(noWinner, 1, groups, 3).complete, false);
    assert.equal(kobGroupTables(matches.filter((m) => m.id !== "m1"), 1, groups, 3).complete, false);
    assert.equal(kobGroupTables(matches, 1, [], 3).complete, false);
  });

  it("a final não se mistura com o grupo F da fase 1", () => {
    const final = {id: "f", data: {matchType: "kob_final", kobStage: null, kobGroupId: "F"}};
    const groups = [{id: "F", teamIds: GROUP_A}];
    const {matches} = category(groups, 0);
    const played = play(matches.filter((m) => !isFinal(m)), isStage(1));
    assert.equal(kobGroupTables([...played, final], 1, groups, 3).complete, true);
  });
});

describe("planSecondStage", () => {
  it("preenche as vagas na ordem da classificação", () => {
    const base = afterStage1();
    const plan = planSecondStage({...base, names: NAMES});
    assert.deepEqual(plan.qualified, ["a1", "b1", "a2", "b2"]);
    // 6 jogos na fase 1; as vagas são 7, 8 e 9, e a final é a 10.
    assert.deepEqual(plan.fills.map((f) => f.matchId), ["m7", "m8", "m9"]);
    assert.deepEqual(plan.fills[0], {
      matchId: "m7",
      fields: {
        round: 1,
        kobStage: 2,
        kobGroupId: "2",
        teamAId: kobSideKey("a1", "b2"),
        teamBId: kobSideKey("b1", "a2"),
        teamADescription: "Nome a1 / Nome b2",
        teamBDescription: "Nome b1 / Nome a2",
        kobSideA: ["a1", "b2"],
        kobSideB: ["b1", "a2"],
        kobTeamIds: ["a1", "b2", "b1", "a2"],
        kobSitsOut: [],
      },
      deleteFields: ["kobSlots"],
    });
  });

  it("cada campo de rodada continua o da vaga que preenche", () => {
    const base = afterStage1();
    for (const fill of planSecondStage({...base, names: NAMES}).fills) {
      const slot = base.matches.find((m) => m.id === fill.matchId)!;
      assert.equal(fill.fields.round, slot.data.round);
    }
  });

  it("fase 1 incompleta", () => {
    const base = category(TWO_GROUPS, 4);
    const matches = play(base.matches, (m) => isStage(1)(m) && m.id !== "m3");
    assert.throws(() => planSecondStage({...base, matches, names: NAMES}), failsWith("kob_stage_incomplete"));
  });

  it("categoria sem segunda fase", () => {
    const base = category([TWO_GROUPS[0]!], 0);
    assert.throws(() => planSecondStage({...base, names: NAMES}), failsWith("kob_no_second_stage"));
  });

  it("segunda fase já começou", () => {
    const base = afterStage1();
    const filled = applyFills(base.matches, planSecondStage({...base, names: NAMES}).fills);
    const matches = filled.map((m) =>
      m.id === "m8" ? {...m, data: {...m.data, status: "In Progress"}} : m);
    assert.throws(() => planSecondStage({...base, matches, names: NAMES}), failsWith("kob_next_stage_started"));
  });

  it("placar lançado numa vaga não impede montar a fase", () => {
    const base = afterStage1();
    const matches = base.matches.map((m) =>
      m.id === "m8" ? {...m, data: {...m.data, status: "Completed", winnerId: "", sets: [{a: 21, b: 10}]}} : m);
    assert.deepEqual(planSecondStage({...base, matches, names: NAMES}).qualified, ["a1", "b1", "a2", "b2"]);
  });

  it("vagas que não batem com os classificados", () => {
    const base = afterStage1();
    const matches = base.matches.filter((m) => m.id !== "m9");
    assert.throws(() => planSecondStage({...base, matches, names: NAMES}), failsWith("kob_invalid_layout"));
  });

  it("não muda a entrada", () => {
    const base = afterStage1();
    const before = structuredClone(base.matches);
    planSecondStage({...base, names: NAMES});
    assert.deepEqual(base.matches, before);
  });

  describe("empate na linha de corte (grupo morto por W.O.)", () => {
    // a4 desiste: a1, a2 e a3 ficam com 2 vitórias e saldo 0.
    function deadGroup(): Category {
      const base = category(TWO_GROUPS, 4);
      return {...base, matches: walkovers(play(base.matches, isStage(1)), "a4")};
    }
    const plan = (confirmedOrder?: string[]) =>
      planSecondStage({...deadGroup(), names: NAMES, confirmedOrder});

    it("pede a ordem confirmada, com os empatados e a proposta", () => {
      assert.throws(() => plan(), failsWith("kob_cut_tie", (details) => {
        const ties = details.ties as string[][];
        assert.equal(ties.length, 1);
        assert.deepEqual([...ties[0]!].sort(), ["a1", "a2", "a3"]);
        // a2 venceu 2 de 3; b2, 1 de 3: entre os segundos, o do grupo A passa na frente.
        assert.deepEqual(details.proposed, ["b1", "a1", "a2", "b2"]);
      }));
    });

    it("aceita a proposta e qualquer troca dentro do empate", () => {
      assert.deepEqual(plan(["b1", "a1", "a2", "b2"]).qualified, ["b1", "a1", "a2", "b2"]);
      const swapped = plan(["b1", "a3", "a1", "b2"]);
      assert.deepEqual(swapped.qualified, ["b1", "a3", "a1", "b2"]);
      assert.deepEqual(swapped.fills[0]!.fields.kobSideB, ["a3", "a1"]);
    });

    it("recusa quem está fora do empate, repetido, a menos ou fora do lugar", () => {
      const refused = [
        ["b1", "a1", "a2", "b3"],
        ["b1", "a1", "a4", "b2"],
        ["b1", "a1", "a1", "b2"],
        ["b1", "a1", "a2"],
        ["b2", "a1", "a2", "b1"],
      ];
      for (const order of refused) assert.throws(() => plan(order), failsWith("kob_cut_tie"));
    });
  });

  it("empate encadeado (no grupo e entre grupos) aceita qualquer um dos envolvidos", () => {
    // W.O. nos dois grupos: a1=a2=a3 e b1=b2=b3, e os níveis empatam entre os grupos.
    const base = category(TWO_GROUPS, 4);
    const matches = walkovers(walkovers(play(base.matches, isStage(1)), "a4"), "b4");
    const input = {...base, matches, names: NAMES};
    const confirmed = ["a3", "b3", "a1", "b2"];
    assert.throws(() => planSecondStage(input), failsWith("kob_cut_tie"));
    assert.deepEqual(planSecondStage({...input, confirmedOrder: confirmed}).qualified, confirmed);
  });

  describe("a ordem confirmada precisa ser alcançável pelo corte por nível", () => {
    const accepts = (input: Parameters<typeof planSecondStage>[0], confirmedOrder: string[]): boolean => {
      try {
        return planSecondStage({...input, confirmedOrder}).qualified.join() === confirmedOrder.join();
      } catch (error) {
        return !failsWith("kob_cut_tie")(error);
      }
    };

    it("4 grupos mortos por W.O., X = 4: um atleta de cada grupo, nunca dois do mesmo", () => {
      const groups = ["A", "B", "C", "D"].map((id) => ({
        id, teamIds: [1, 2, 3, 4].map((n) => `${id.toLowerCase()}${n}`),
      }));
      const base = category(groups, 4);
      const matches = groups.reduce(
        (current, group) => walkovers(current, group.teamIds[3]!),
        play(base.matches, isStage(1)),
      );
      const input = {...base, matches, names: NAMES};
      assert.throws(() => planSecondStage(input), failsWith("kob_cut_tie", (details) => {
        assert.deepEqual(details.proposed, ["a1", "b1", "c1", "d1"]);
      }));
      for (const order of [["a1", "b1", "c1", "d1"], ["d2", "a3", "c1", "b2"]]) {
        assert.equal(accepts(input, order), true, order.join());
      }
      for (const order of [["a1", "a2", "a3", "b1"], ["a1", "b1", "c1", "a2"], ["a4", "b1", "c1", "d1"]]) {
        assert.equal(accepts(input, order), false, order.join());
      }
    });

    it("2 grupos mortos, X = 4: aceita exatamente as listas que alguma ordenação produz", () => {
      const base = category(TWO_GROUPS, 4);
      const matches = walkovers(walkovers(play(base.matches, isStage(1)), "a4"), "b4");
      const input = {...base, matches, names: NAMES};
      const lists = ALL.flatMap((w) => ALL.flatMap((x) => ALL.flatMap((y) => ALL.map((z) => [w, x, y, z]))));
      const accepted = lists.filter((order) => accepts(input, order));
      // 1ºs: 3 × 3 escolhas em 2 ordens; 2ºs: 2 × 2 dos que sobraram em 2 ordens.
      assert.equal(accepted.length, 18 * 8);
      const oneOfEach = (pair: string[]): boolean => pair[0]![0] !== pair[1]![0];
      assert.ok(accepted.every((order) => oneOfEach(order.slice(0, 2)) && oneOfEach(order.slice(2))));
    });
  });

  it("sem empate, ordem confirmada diferente da tabela é recusada", () => {
    const base = afterStage1();
    const input = {...base, names: NAMES};
    assert.deepEqual(
      planSecondStage({...input, confirmedOrder: ["a1", "b1", "a2", "b2"]}).qualified,
      ["a1", "b1", "a2", "b2"],
    );
    assert.throws(
      () => planSecondStage({...input, confirmedOrder: ["a1", "b1", "a2", "b3"]}),
      failsWith("kob_cut_tie", (details) => assert.deepEqual(details.ties, [])),
    );
  });
});

describe("planFinal", () => {
  const plan = (
    base: Category & {qualified: string[] | null},
    partners: [string, string],
    confirmedOrder?: [string, string],
  ) => planFinal({
    ...base,
    builtStages: builtSecond(base.qualified),
    names: NAMES,
    categoryTeamIds: ALL,
    partners,
    confirmedOrder,
  });

  it("finalistas da segunda fase, com parceiro eliminado na classificatória", () => {
    const result = plan(afterStage2(), ["a4", "b3"]);
    assert.deepEqual(result, {
      finalists: ["a1", "b1"],
      partners: ["a4", "b3"],
      third: "a2",
      fill: {
        matchId: "m10",
        fields: {
          teamAId: kobSideKey("a1", "a4"),
          teamBId: kobSideKey("b1", "b3"),
          teamADescription: "Nome a1 / Nome a4",
          teamBDescription: "Nome b1 / Nome b3",
          kobSideA: ["a1", "a4"],
          kobSideB: ["b1", "b3"],
          kobTeamIds: ["a1", "a4", "b1", "b3"],
          kobSitsOut: [],
          kobFinalists: {A: "a1", B: "b1"},
        },
        deleteFields: ["kobSlots"],
      },
    });
  });

  it("sem segunda fase, os finalistas saem do grupo único", () => {
    const base = category([TWO_GROUPS[0]!], 0);
    const played = {...base, matches: play(base.matches, isStage(1)), qualified: null};
    const result = plan(played, ["a3", "a4"]);
    assert.deepEqual(result.finalists, ["a1", "a2"]);
    assert.equal(result.third, "a3");
    assert.equal(result.fill.matchId, "m4");
  });

  it("parceiro inválido", () => {
    const base = afterStage2();
    const invalid: Array<[string, string]> = [
      ["b1", "a4"], ["a4", "a1"], ["a1", "a4"], ["a4", "a4"], ["zz", "a4"], ["", "a4"],
    ];
    for (const partners of invalid) {
      assert.throws(() => plan(base, partners), failsWith("kob_invalid_partner"));
    }
  });

  it("fase decisiva em aberto ou segunda fase não montada", () => {
    const open = afterStage1();
    assert.throws(() => plan({...open, qualified: null}, ["a4", "b4"]), failsWith("kob_stage_incomplete"));
    const done = afterStage2();
    const reopened = done.matches.map((m) =>
      m.id === "m8" ? {...m, data: {...m.data, status: "In Progress"}} : m);
    assert.throws(() => plan({...done, matches: reopened}, ["a4", "b4"]), failsWith("kob_stage_incomplete"));
  });

  it("empate entre 2º e 3º pede confirmação e o preterido vira 3º", () => {
    // b2 desiste na segunda fase: a1, b1 e a2 empatam em tudo.
    const base = afterStage2();
    const tied = {...base, matches: base.matches.map((m) =>
      isStage(2)(m) ? walkovers([m], "b2")[0]! : m)};
    assert.throws(() => plan(tied, ["a4", "b4"]), failsWith("kob_cut_tie", (details) => {
      assert.deepEqual(details, {ties: [["a1", "b1", "a2"]], proposed: ["a1", "b1"]});
    }));
    const result = plan(tied, ["a4", "b4"], ["a1", "a2"]);
    assert.deepEqual([result.finalists, result.third], [["a1", "a2"], "b1"]);
    assert.throws(() => plan(tied, ["a4", "b4"], ["a1", "b2"]), failsWith("kob_cut_tie"));
  });

  it("final já começou; antes disso, chamar de novo troca os parceiros", () => {
    const base = afterStage2();
    const filled = applyFills(base.matches, [plan(base, ["a4", "b3"]).fill]);
    const again = plan({...base, matches: filled}, ["a3", "b4"]);
    assert.deepEqual(again.fill.fields.kobTeamIds, ["a1", "a3", "b1", "b4"]);
    const started = filled.map((m) => (isFinal(m) ? {...m, data: {...m.data, sets: [{a: 1, b: 0}]}} : m));
    assert.throws(() => plan({...base, matches: started}, ["a4", "b3"]), failsWith("kob_next_stage_started"));
  });

  it("final ausente", () => {
    const base = afterStage2();
    const matches = base.matches.filter((m) => !isFinal(m));
    assert.throws(() => plan({...base, matches}, ["a4", "b3"]), failsWith("kob_invalid_layout"));
  });
});

describe("kobStageDrift", () => {
  const NONE = {stage2: null, final: null};
  /** O grupo A passa a ter a3 em 2º no lugar de a2. */
  const CORRECTED: Strength = {...STRENGTH, a2: 2, a3: 6};

  it("nada gravado ou tudo igual ao retrato: sem divergência", () => {
    const base = afterStage2();
    assert.deepEqual(kobStageDrift({...base, stage2Qualified: null, finalists: null}), NONE);
    assert.deepEqual(
      kobStageDrift({...base, stage2Qualified: base.qualified, finalists: ["a1", "b1"]}),
      NONE,
    );
  });

  it("placar da fase 1 corrigido depois do retrato; regerar é chamar de novo", () => {
    const base = afterStage1();
    const first = planSecondStage({...base, names: NAMES});
    const matches = play(applyFills(base.matches, first.fills), isStage(1), CORRECTED);
    const drift = kobStageDrift({...base, matches, stage2Qualified: first.qualified, finalists: null});
    assert.deepEqual(drift, {stage2: {added: ["a3"], removed: ["a2"], reordered: false}, final: null});

    const again = planSecondStage({...base, matches, names: NAMES});
    assert.deepEqual(again.qualified, ["a1", "b1", "a3", "b2"]);
    assert.deepEqual(again.fills.map((f) => f.matchId), ["m7", "m8", "m9"]);
    assert.deepEqual(again.fills[0]!.fields.kobSideB, ["b1", "a3"]);
  });

  it("placar da segunda fase corrigido depois da final montada", () => {
    const base = afterStage2({...STRENGTH, b1: 5, a2: 8});
    const drift = kobStageDrift({...base, stage2Qualified: base.qualified, finalists: ["a1", "b1"]});
    assert.deepEqual(drift, {stage2: null, final: {added: ["a2"], removed: ["b1"], reordered: false}});
  });

  it("sem segunda fase, a final é comparada com o grupo único", () => {
    const base = category([TWO_GROUPS[0]!], 0);
    const matches = play(base.matches, isStage(1));
    const drift = kobStageDrift({...base, matches, stage2Qualified: null, finalists: ["a2", "a1"]});
    assert.deepEqual(drift, {stage2: null, final: {added: [], removed: [], reordered: true}});
  });

  it("desempate confirmado pelo organizador não é divergência", () => {
    const base = category(TWO_GROUPS, 4);
    const matches = walkovers(play(base.matches, isStage(1)), "a4");
    const qualified = ["b1", "a3", "a1", "b2"];
    assert.deepEqual(kobStageDrift({...base, matches, stage2Qualified: qualified, finalists: null}), NONE);
  });

  it("retrato com dois do mesmo grupo no lugar de um 1º é divergência", () => {
    const base = category(TWO_GROUPS, 4);
    const matches = walkovers(walkovers(play(base.matches, isStage(1)), "a4"), "b4");
    const drift = (qualified: string[]) =>
      kobStageDrift({...base, matches, stage2Qualified: qualified, finalists: null}).stage2;
    assert.equal(drift(["b2", "a3", "a1", "b1"]), null);
    assert.notEqual(drift(["a1", "a2", "a3", "b1"]), null);
  });

  it("fase reaberta: sem tabela final não há o que comparar", () => {
    const base = afterStage2();
    const matches = play(base.matches, isStage(1), CORRECTED).map((m) =>
      m.id === "m1" ? {...m, data: {...m.data, status: "Scheduled", winnerId: ""}} : m);
    const input = {...base, matches, stage2Qualified: base.qualified, finalists: null};
    assert.equal(kobStageDrift(input).stage2, null);
  });
});
