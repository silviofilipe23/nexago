/** Um torneio inteiro com fases variáveis, do sorteio à final, pelos planejadores do servidor. */
import {describe, it} from "node:test";
import assert from "node:assert/strict";
import {buildKobCategoryDocs, kobStageSlotFields} from "./king-of-beach-builder";
import {kobDecisiveStage, type KobConfig} from "./king-of-beach-config";
import {kobStageLayouts} from "./king-of-beach-layout";
import {kobPhaseFloor, kobVacancyIds, newKobScheduleState, recordKobGame} from "./king-of-beach-schedule";
import {
  KobStageError,
  assertLaterStagesOpen,
  kobStageDrift,
  planFinal,
  planNextStage,
  type KobGroupRoster,
  type KobMatchDoc,
  type KobMatchFill,
} from "./king-of-beach-stages";
import {scoringProfileOfMatch, setPointsTarget, type SetsPointsProfile} from "./sports/scoring";
import {legacyScoringProfile} from "./sports/scoring";

const SET_OF_15 = {bestOf: 1, setTarget: 15, decidingSetTarget: 15};
const SET_OF_21 = {bestOf: 1, setTarget: 21, decidingSetTarget: 21};
const BEST_OF_3 = {bestOf: 3, setTarget: 21, decidingSetTarget: 15};

/** 5 grupos de 5, 10 em 2 grupos de 5, 4 num grupo só e a final. */
const TWENTY_FIVE = {
  groupCount: 5, groupSize: 5, qualifiers: 10, pointsPerWin: 1,
  firstScoring: SET_OF_15,
  stages: [
    {groupCount: 2, qualifiers: 4, scoring: SET_OF_15},
    {groupCount: 1, qualifiers: 2, scoring: SET_OF_21},
  ],
  finalScoring: BEST_OF_3,
};

interface State {
  config: KobConfig;
  groups: KobGroupRoster[];
  matches: KobMatchDoc[];
  builtStages: Map<number, KobGroupRoster[]>;
  qualifiedByStage: Map<number, string[]>;
}

const athletes = (count: number): string[] =>
  Array.from({length: count}, (_, i) => `s${String(i + 1).padStart(3, "0")}`);
/** Quanto menor o número, mais forte; pesos irregulares evitam empates de soma. */
const strength = (id: string): number => 1000 / Number(id.slice(1));

function start(count: number, bracketConfig: Record<string, unknown>): State {
  const {config, groups, docs} = buildKobCategoryDocs({
    teamIds: athletes(count), names: new Map(), groupsPreview: [], bracketConfig, categoryMeta: undefined,
    tournamentId: "t", categoryId: "c", bestOf: 3, scoringProfile: legacyScoringProfile(3),
  });
  const matches = docs.map((data) => ({id: `m${String(data.matchNumber)}`, data}));
  return {config, groups, matches, builtStages: new Map(), qualifiedByStage: new Map()};
}

function play(state: State, stage: number): State {
  const total = (side: unknown): number => (side as string[]).reduce((sum, id) => sum + strength(id), 0);
  const matches = state.matches.map((match) => {
    if (match.data.kobStage !== stage) return match;
    const diff = total(match.data.kobSideA) - total(match.data.kobSideB);
    const winnerId = diff >= 0 ? match.data.teamAId : match.data.teamBId;
    return {id: match.id, data: {...match.data, status: "Completed", winnerId, sets: [{a: 5000 + diff, b: 5000}]}};
  });
  return {...state, matches};
}

function applyFills(matches: readonly KobMatchDoc[], fills: readonly KobMatchFill[]): KobMatchDoc[] {
  return matches.map((match) => {
    const fill = fills.find((candidate) => candidate.matchId === match.id);
    if (!fill) return match;
    const merged = {...match.data, ...fill.fields};
    return {id: match.id, data: Object.fromEntries(Object.entries(merged).filter(([key]) => !fill.deleteFields.includes(key)))};
  });
}

function build(state: State, stage: number): State {
  const plan = planNextStage({...state, stage, names: new Map()});
  return {
    ...state,
    matches: applyFills(state.matches, plan.fills),
    builtStages: new Map([...state.builtStages, [stage, plan.groups]]),
    qualifiedByStage: new Map([...state.qualifiedByStage, [stage, plan.qualified]]),
  };
}

/** Joga até a fase decisiva, inclusive. */
function playThrough(count: number, config: Record<string, unknown>): State {
  const first = play(start(count, config), 1);
  return Array.from({length: kobDecisiveStage(first.config) - 1}, (_, i) => i + 2)
    .reduce((state, stage) => play(build(state, stage), stage), first);
}

const failsWith = (reason: string) => (error: unknown): boolean =>
  error instanceof KobStageError && error.reason === reason;
const stageOf = (state: State, stage: number | null) => state.matches.filter((m) => m.data.kobStage === stage);

describe("torneio de 25 atletas", () => {
  const base = start(25, TWENTY_FIVE);

  it("39 partidas: 25 na classificatória, 10 na segunda fase, 3 na terceira e a final", () => {
    assert.deepEqual([1, 2, 3, null].map((stage) => stageOf(base, stage).length), [25, 10, 3, 1]);
    assert.deepEqual(base.matches.map((m) => m.data.matchNumber), Array.from({length: 39}, (_, i) => i + 1));
    assert.deepEqual(base.groups.map((group) => group.teamIds.length), [5, 5, 5, 5, 5]);
    assert.deepEqual(stageOf(base, 2).map((m) => m.data.kobGroupId), ["A", "B", "A", "B", "A", "B", "A", "B", "A", "B"]);
    assert.deepEqual(stageOf(base, null)[0]!.data.kobSlots, {
      A: ["1º da 3ª fase", "parceiro"], B: ["2º da 3ª fase", "parceiro"],
    });
  });

  it("cada fase leva o seu placar", () => {
    const targets = (stage: number | null, set: number): number =>
      setPointsTarget(scoringProfileOfMatch(stageOf(base, stage)[0]!.data) as SetsPointsProfile, set);
    assert.deepEqual([1, 2, 3, null].map((stage) => stageOf(base, stage)[0]!.data.bestOf), [1, 1, 1, 3]);
    assert.deepEqual([targets(1, 0), targets(2, 0), targets(3, 0)], [15, 15, 21]);
    assert.deepEqual([0, 1, 2].map((set) => targets(null, set)), [21, 21, 15]);
  });

  it("vai até a final, com quem veio do mesmo grupo separado na segunda fase", () => {
    const done = playThrough(25, TWENTY_FIVE);
    const originOf = (id: string) => done.groups.find((group) => group.teamIds.includes(id))!.id;
    for (const group of done.builtStages.get(2)!) {
      assert.equal(new Set(group.teamIds.map(originOf)).size, 5);
    }
    assert.equal(done.qualifiedByStage.get(2)!.length, 10);
    assert.equal(done.builtStages.get(3)![0]!.teamIds.length, 4);

    const final = planFinal({...done, names: new Map(), categoryTeamIds: athletes(25), partners: ["s025", "s024"]});
    assert.deepEqual(final.finalists, ["s001", "s002"]);
    assert.ok(done.builtStages.get(3)![0]!.teamIds.includes(final.third!));
    const drift = kobStageDrift({...done, finalists: final.finalists});
    assert.deepEqual([[...drift.stages.values()], drift.final], [[null, null], null]);
  });

  it("uma fase só se monta com a anterior encerrada, e não se pula fase", () => {
    assert.throws(() => build(base, 2), failsWith("kob_stage_incomplete"));
    const first = play(base, 1);
    assert.throws(() => build(first, 3), failsWith("kob_stage_incomplete"));
    assert.throws(() => build(first, 4), failsWith("kob_no_second_stage"));
  });

  it("refazer uma fase é recusado quando uma seguinte já começou", () => {
    const third = build(play(build(play(base, 1), 2), 2), 3);
    assert.doesNotThrow(() => assertLaterStagesOpen(third.config, 2, third.matches));
    assert.throws(() => assertLaterStagesOpen(third.config, 2, play(third, 3).matches), failsWith("kob_next_stage_started"));
  });

  it("os jogos de vaga de uma fase são os mesmos da geração, para poder desfazê-la", () => {
    const layouts = kobStageLayouts(base.config, base.groups.map((group) => group.id));
    for (const layout of layouts) {
      const slots = stageOf(base, layout.stage);
      kobStageSlotFields(layout).forEach((fields, i) => {
        for (const [key, value] of Object.entries(fields)) assert.deepEqual(slots[i]!.data[key], value);
      });
    }
  });

  it("na agenda, cada fase espera a anterior e a vaga não joga duas vezes ao mesmo tempo", () => {
    const at = (minute: number) => new Date(minute * 60_000);
    const [second, third, final] = [2, 3, null].map((stage) => stageOf(base, stage)[0]!.data);
    const state = newKobScheduleState();
    recordKobGame(state, second!, kobVacancyIds(second!), {start: at(0), end: at(20)});
    recordKobGame(state, third!, kobVacancyIds(third!), {start: at(20), end: at(45)});
    assert.equal(kobPhaseFloor(state, second!), null);
    assert.deepEqual(kobPhaseFloor(state, third!), at(20));
    assert.deepEqual(kobPhaseFloor(state, final!), at(45));
    assert.equal(kobVacancyIds(second!).length, 4);
  });
});

describe("outras combinações", () => {
  const cases: Array<[string, number, Record<string, unknown>]> = [
    ["o formato de sempre", 8, {groupCount: 2, qualifiers: 4}],
    ["direto do grupo à final", 6, {groupCount: 1, qualifiers: 0}],
    ["duas semifinais, um finalista de cada", 16, {groupCount: 4, qualifiers: 8, stages: [{groupCount: 2, qualifiers: 2}]}],
    ["melhores 3ºs completam os grupos", 12, {groupCount: 3, qualifiers: 8, stages: [{groupCount: 2, qualifiers: 4}, {groupCount: 1, qualifiers: 2}]}],
    ["grupos desiguais em todas as fases", 23, {groupCount: 4, qualifiers: 13, stages: [{groupCount: 3, qualifiers: 7}, {groupCount: 1, qualifiers: 2}]}],
    ["quatro fases depois da classificatória", 64, {
      groupCount: 8, qualifiers: 32,
      stages: [{groupCount: 8, qualifiers: 16}, {groupCount: 4, qualifiers: 8}, {groupCount: 2, qualifiers: 4}, {groupCount: 1, qualifiers: 2}],
    }],
  ];
  for (const [name, count, config] of cases) {
    it(`${name}: joga até a final sem vaga sobrando`, () => {
      const done = playThrough(count, config);
      const ids = athletes(count);
      const {finalists, fill} = planFinal({
        ...done, names: new Map(), categoryTeamIds: ids, partners: [ids[count - 1]!, ids[count - 2]!],
      });
      assert.equal(new Set(finalists).size, 2);
      const matches = applyFills(done.matches, [fill]);
      assert.ok(matches.every((m) => (m.data.kobTeamIds as string[]).length === 4 && !("kobSlots" in m.data)));
    });
  }
});
