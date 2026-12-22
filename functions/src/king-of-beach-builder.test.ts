import {describe, it} from "node:test";
import assert from "node:assert/strict";
import {
  KOB_BRACKET_FORMAT,
  KOB_MAX_GROUP,
  KOB_MIN_GROUP,
  KobBracketError,
  assertKobLayout,
  buildKobCategoryDocs,
  kobGroupSizes,
  kobRoundFields,
  kobSerpentineGroups,
  kobSideKey,
  resolveKobConfig,
} from "./king-of-beach-builder";
import {
  KobMatchType,
  MatchStatus,
  isDuelMatch,
  isFixedTeamDuelMatch,
  isKingOfBeachMatch,
} from "./match-status";
import {legacyScoringProfile} from "./sports/scoring";

type Group = {id: string; teamIds: string[]};
type Doc = Record<string, unknown>;

const athletes = (count: number): string[] =>
  Array.from({length: count}, (_, i) => `solo${String(i + 1).padStart(2, "0")}`);
const namesOf = (ids: readonly string[]): ReadonlyMap<string, string> =>
  new Map(ids.map((id) => [id, id.replace("solo", "Nome")]));
const failsWith = (reason: string) => (e: unknown): boolean =>
  e instanceof KobBracketError && e.reason === reason;
const idsOf = (doc: Doc, field: string): string[] => doc[field] as string[];

function build(
  count: number,
  kobConfig: Record<string, unknown>,
  groupsPreview: Group[] = [],
) {
  const teamIds = athletes(count);
  return buildKobCategoryDocs({
    teamIds,
    names: namesOf(teamIds),
    groupsPreview,
    bracketConfig: kobConfig,
    categoryMeta: undefined,
    tournamentId: "t1",
    categoryId: "c1",
    bestOf: 1,
    scoringProfile: legacyScoringProfile(1),
  });
}

describe("guardas de tipo do Rei/Rainha da Praia", () => {
  it("reconhece os tipos de Rei e não confunde com King of the Court", () => {
    assert.equal(isKingOfBeachMatch(KobMatchType.round), true);
    assert.equal(isKingOfBeachMatch(KobMatchType.final), true);
    assert.equal(isKingOfBeachMatch("KOB_ROUND"), true);
    assert.equal(isKingOfBeachMatch("koc_round"), false);
    assert.equal(isKingOfBeachMatch(undefined), false);
  });

  it("é duelo, mas não de equipe fixa", () => {
    assert.equal(isDuelMatch("kob_round"), true);
    assert.equal(isFixedTeamDuelMatch("kob_round"), false);
    assert.equal(isFixedTeamDuelMatch("kob_final"), false);
    assert.equal(isFixedTeamDuelMatch("koc_round"), false);
    assert.equal(isFixedTeamDuelMatch("Final"), true);
  });
});

describe("kobSideKey", () => {
  it("não depende da ordem dos atletas", () => {
    assert.equal(kobSideKey("b", "a"), "kobside_a_b");
    assert.equal(kobSideKey("a", "b"), "kobside_a_b");
  });
});

describe("resolveKobConfig", () => {
  const category = {kobConfig: {groupCount: 3, groupSize: 5, qualifiers: 6, pointsPerWin: 2}};

  it("usa a categoria quando o pedido não traz os campos", () => {
    assert.deepEqual(resolveKobConfig(undefined, category), category.kobConfig);
  });

  it("o pedido vence campo a campo, inclusive com zero", () => {
    assert.deepEqual(
      resolveKobConfig({groupCount: 1, qualifiers: 0}, category),
      {groupCount: 1, groupSize: 5, qualifiers: 0, pointsPerWin: 2},
    );
  });

  it("vitória vale 3 por padrão", () => {
    assert.equal(resolveKobConfig({groupCount: 2, groupSize: 4, qualifiers: 4}, undefined).pointsPerWin, 3);
    for (const pointsPerWin of [0, -1, 0.1, 2.5, "x", Infinity]) {
      assert.equal(resolveKobConfig({pointsPerWin}, undefined).pointsPerWin, 3, String(pointsPerWin));
    }
    assert.equal(resolveKobConfig({pointsPerWin: 1}, undefined).pointsPerWin, 1);
  });
});

describe("kobGroupSizes", () => {
  it("divide do jeito mais parelho, maiores primeiro", () => {
    assert.deepEqual(kobGroupSizes(13, 3), [5, 4, 4]);
    assert.deepEqual(kobGroupSizes(12, 3), [4, 4, 4]);
  });

  it("recusa divisão que deixa grupo fora de 4 a 8 ou quantidade inválida", () => {
    assert.equal(KOB_MIN_GROUP, 4);
    assert.equal(KOB_MAX_GROUP, 8);
    for (const [count, groups] of [[9, 3], [9, 1], [8, 0], [8, 1.5], [8, NaN]] as const) {
      assert.throws(() => kobGroupSizes(count, groups), failsWith("kob_invalid_layout"));
    }
  });
});

describe("kobSerpentineGroups", () => {
  it("vai e volta entre os grupos, respeitando o tamanho de cada um", () => {
    assert.deepEqual(kobSerpentineGroups(["1", "2", "3", "4", "5", "6", "7", "8", "9"], [5, 4]), [
      {id: "A", teamIds: ["1", "4", "5", "8", "9"]},
      {id: "B", teamIds: ["2", "3", "6", "7"]},
    ]);
  });
});

describe("assertKobLayout", () => {
  const ids = athletes(8);
  const good: Group[] = [
    {id: "A", teamIds: ids.slice(0, 4)},
    {id: "B", teamIds: ids.slice(4)},
  ];
  const badLayout = (groups: Group[], teamIds: string[]) =>
    assert.throws(() => assertKobLayout(groups, teamIds, {qualifiers: 4}), failsWith("kob_invalid_layout"));

  it("aceita grupos que fecham com os pagos", () => {
    assert.doesNotThrow(() => assertKobLayout(good, ids, {qualifiers: 4}));
  });

  it("recusa atleta repetido, pago de fora e não pago dentro", () => {
    badLayout([good[0]!, {id: "B", teamIds: [ids[0]!, ...ids.slice(5)]}], ids);
    badLayout(good, [...ids, "outro"]);
    badLayout([good[0]!, {id: "B", teamIds: [...ids.slice(4), "intruso"]}], ids);
  });

  it("recusa grupo de 3 e de 9", () => {
    const seven = athletes(7);
    badLayout([{id: "A", teamIds: seven.slice(0, 4)}, {id: "B", teamIds: seven.slice(4)}], seven);
    badLayout([{id: "A", teamIds: athletes(9)}], athletes(9));
  });

  it("recusa grupo sem letra ou com letra repetida, que misturaria as tabelas", () => {
    badLayout([good[0]!, {...good[1]!, id: "A"}], ids);
    badLayout([good[0]!, {...good[1]!, id: ""}], ids);
    badLayout([], ids);
  });

  it("recusa classificados fora de 4 a 8, sem sobrar ninguém, ou zero com vários grupos", () => {
    for (const qualifiers of [3, 9, 8, 0, 4.5, NaN]) {
      assert.throws(() => assertKobLayout(good, ids, {qualifiers}), failsWith("kob_invalid_qualifiers"));
    }
    assert.doesNotThrow(() => assertKobLayout([{id: "A", teamIds: ids}], ids, {qualifiers: 0}));
  });
});

describe("buildKobCategoryDocs", () => {
  const preview: Group[] = [
    {id: "A", teamIds: ["solo01", "solo04", "solo05", "solo08"]},
    {id: "B", teamIds: ["solo02", "solo03", "solo06", "solo07"]},
  ];
  const twoGroups = () => build(8, {groupCount: 2, groupSize: 4, qualifiers: 4, pointsPerWin: 3}, preview);

  it("2 grupos de 4, X=4: 6 jogos, 3 vagas e a final, numerados sem buraco", () => {
    const {docs, config, groups} = twoGroups();
    assert.deepEqual(docs.map((d) => d.kobStage), [1, 1, 1, 1, 1, 1, 2, 2, 2, null]);
    assert.deepEqual(docs.map((d) => d.matchNumber), [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]);
    assert.deepEqual(docs.map((d) => d.kobGroupId), ["A", "B", "A", "B", "A", "B", "2", "2", "2", "F"]);
    assert.deepEqual(docs.map((d) => d.round), [1, 1, 2, 2, 3, 3, 1, 2, 3, 1]);
    assert.equal(docs[docs.length - 1]!.matchType, KobMatchType.final);
    assert.equal(docs.slice(0, -1).every((d) => d.matchType === KobMatchType.round), true);
    assert.deepEqual(config, {groupCount: 2, groupSize: 4, qualifiers: 4, pointsPerWin: 3});
    assert.deepEqual(groups, preview);
  });

  it("jogo da fase 1 nasce completo, com os campos comuns de partida", () => {
    assert.deepEqual(twoGroups().docs[0], {
      tournamentId: "t1",
      categoryId: "c1",
      matchType: "kob_round",
      status: MatchStatus.scheduled,
      bestOf: 1,
      scoringProfile: legacyScoringProfile(1),
      resultA: "",
      resultB: "",
      isGroupMatch: false,
      poolId: "",
      matchNumber: 1,
      round: 1,
      kobStage: 1,
      kobGroupId: "A",
      teamAId: "kobside_solo01_solo08",
      teamBId: "kobside_solo04_solo05",
      teamADescription: "Nome01 / Nome08",
      teamBDescription: "Nome04 / Nome05",
      kobSideA: ["solo01", "solo08"],
      kobSideB: ["solo04", "solo05"],
      kobTeamIds: ["solo01", "solo08", "solo04", "solo05"],
      kobSitsOut: [],
    });
  });

  it("vagas da fase 2 seguem o rodízio pela ordem de classificação", () => {
    const slots = twoGroups().docs.filter((d) => d.kobStage === 2);
    assert.deepEqual(slots.map((d) => d.kobSlots), [
      {A: ["1º classificado", "4º classificado"], B: ["2º classificado", "3º classificado"]},
      {A: ["1º classificado", "2º classificado"], B: ["3º classificado", "4º classificado"]},
      {A: ["1º classificado", "3º classificado"], B: ["2º classificado", "4º classificado"]},
    ]);
    for (const slot of slots) {
      assert.equal(slot.teamAId, "");
      assert.equal(slot.teamBId, "");
      for (const field of ["kobSideA", "kobSideB", "kobTeamIds", "kobSitsOut"]) {
        assert.deepEqual(slot[field], []);
      }
      assert.equal(slot.isGroupMatch, false);
      assert.equal(slot.poolId, "");
      assert.equal(slot.bestOf, 1);
    }
    assert.equal(slots[0]!.teamADescription, "1º classificado / 4º classificado");
  });

  it("a final espera os dois melhores da 2ª fase, cada um com seu parceiro", () => {
    const {docs} = twoGroups();
    const final = docs[docs.length - 1]!;
    assert.deepEqual(final.kobSlots, {A: ["1º da 2ª fase", "parceiro"], B: ["2º da 2ª fase", "parceiro"]});
    assert.equal(final.teamAId, "");
    assert.deepEqual(final.kobTeamIds, []);
    assert.equal("kobFinalists" in final, false);
  });

  it("1 grupo de 5 sem segunda fase: 5 jogos com uma folga cada, e a final sai do grupo", () => {
    const {docs} = build(5, {groupCount: 1, groupSize: 5, qualifiers: 0});
    assert.deepEqual(docs.map((d) => d.kobStage), [1, 1, 1, 1, 1, null]);
    assert.deepEqual(docs.slice(0, 5).flatMap((d) => idsOf(d, "kobSitsOut")), athletes(5));
    assert.deepEqual(docs[docs.length - 1]!.kobSlots, {A: ["1º do grupo", "parceiro"], B: ["2º do grupo", "parceiro"]});
  });

  it("grupo de 8: duas partidas por rodada, sem folga", () => {
    const {docs} = build(8, {groupCount: 1, groupSize: 8, qualifiers: 0});
    assert.deepEqual(docs.slice(0, 14).map((d) => d.round), [1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7]);
    assert.equal(docs.slice(0, 14).every((d) => idsOf(d, "kobSitsOut").length === 0), true);
  });

  it("grupos de tamanhos diferentes: o maior segue sozinho nas rodadas que sobram", () => {
    const {docs} = build(9, {groupCount: 2, groupSize: 4, qualifiers: 4});
    const stage1 = docs.filter((d) => d.kobStage === 1);
    assert.deepEqual(stage1.map((d) => `${d.kobGroupId}${d.round}`), ["A1", "B1", "A2", "B2", "A3", "B3", "A4", "A5"]);
  });

  it("sem prévia, faz a serpentina da semeadura e devolve o plano efetivo", () => {
    const {groups, config} = build(13, {groupCount: 3, groupSize: 4, qualifiers: 4});
    assert.deepEqual(groups.map((g) => g.teamIds.length), [5, 4, 4]);
    assert.deepEqual(groups.map((g) => g.teamIds[0]), ["solo01", "solo02", "solo03"]);
    assert.deepEqual(config, {groupCount: 3, groupSize: 5, qualifiers: 4, pointsPerWin: 3});
  });

  it("a prévia manda na quantidade de grupos, não o planejado", () => {
    const {config} = build(8, {groupCount: 5, groupSize: 4, qualifiers: 4}, preview);
    assert.equal(config.groupCount, 2);
  });

  it("prévia desatualizada não gera", () => {
    assert.throws(() => build(9, {groupCount: 2, qualifiers: 4}, preview), failsWith("kob_invalid_layout"));
  });

  it("grupo malformado no pedido vira kob_invalid_layout, não erro interno", () => {
    const malformed: unknown[] = [
      null,
      "A",
      {teamIds: preview[0]!.teamIds},
      {id: 1, teamIds: preview[0]!.teamIds},
      {id: "A"},
      {id: "A", teamIds: "solo01"},
      {id: "A", teamIds: ["solo01", null, "solo05", "solo08"]},
    ];
    for (const group of malformed) {
      const groups = [group, preview[1]] as Group[];
      assert.throws(() => build(8, {groupCount: 2, qualifiers: 4}, groups), failsWith("kob_invalid_layout"));
      assert.throws(() => assertKobLayout(groups, athletes(8), {qualifiers: 4}), failsWith("kob_invalid_layout"));
    }
    const notAList = {A: preview[0]} as unknown as Group[];
    assert.throws(() => build(8, {groupCount: 2, qualifiers: 4}, notAList), failsWith("kob_invalid_layout"));
  });

  it("não altera a prévia recebida", () => {
    const frozen = structuredClone(preview);
    twoGroups();
    assert.deepEqual(preview, frozen);
  });
});

describe("kobRoundFields", () => {
  it("preenche a segunda fase com os mesmos confrontos das vagas", () => {
    const ids = ["w", "x", "y", "z"];
    const [first] = kobRoundFields({
      stage: 2,
      groupId: "2",
      athleteIds: ids,
      names: new Map([["w", "Wal"], ["z", "Zé"]]),
    });
    assert.equal(first!.kobStage, 2);
    assert.equal(first!.teamAId, "kobside_w_z");
    assert.equal(first!.teamADescription, "Wal / Zé");
    assert.equal(first!.teamBDescription, "Atleta / Atleta");
    assert.equal("kobSlots" in first!, false);
  });

  it("a chave de lado é alfabética mesmo quando o lado segue outra ordem", () => {
    const [first] = kobRoundFields({stage: 1, groupId: "A", athleteIds: ["z", "x", "y", "a"], names: new Map()});
    assert.deepEqual(first!.kobSideA, ["z", "a"]);
    assert.equal(first!.teamAId, "kobside_a_z");
  });
});

it("formato", () => assert.equal(KOB_BRACKET_FORMAT, "king_of_beach"));
