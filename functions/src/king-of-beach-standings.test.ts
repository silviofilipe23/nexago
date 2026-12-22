import {describe, it} from "node:test";
import assert from "node:assert/strict";
import {
  kobDivergence,
  kobGameFromMatch,
  kobQualifiers,
  kobTiedClusters,
  rankKobGroup,
  tallyKobGroup,
  type KobGame,
  type KobGroupTable,
  type KobRow,
} from "./king-of-beach-standings";

const POINTS_PER_WIN = 3;

/** Linha de tabela coerente (derrotas, pontos e saldo saem dos demais). */
function row(teamId: string, played: number, wins: number, scored = 0, conceded = 0): KobRow {
  return {
    teamId,
    played,
    wins,
    losses: played - wins,
    points: wins * POINTS_PER_WIN,
    scored,
    conceded,
    balance: scored - conceded,
  };
}

/** Grupo com a ordem já definida pela posição das linhas. */
function group(groupId: string, rows: KobRow[]): KobGroupTable {
  return {groupId, order: rows.map((r) => r.teamId), rows};
}

function game(a: [string, string], b: [string, string], pointsA: number, pointsB: number): KobGame {
  return {sideA: a, sideB: b, winner: pointsA > pointsB ? "A" : "B", pointsA, pointsB};
}

describe("kobGameFromMatch", () => {
  const match = {
    status: "Completed",
    teamAId: "kobside_a_b",
    teamBId: "kobside_c_d",
    winnerId: "kobside_c_d",
    kobSideA: ["a", "b"],
    kobSideB: ["c", "d"],
    sets: [{a: 21, b: 18}, {a: 15, b: 21}, {a: 10, b: 15}],
  };

  it("soma os sets e resolve o lado vencedor pela chave de lado", () => {
    assert.deepEqual(kobGameFromMatch(match), {
      sideA: ["a", "b"],
      sideB: ["c", "d"],
      winner: "B",
      pointsA: 46,
      pointsB: 54,
    });
  });

  it("W.O. sem sets vale vitória com zero ponto de jogo", () => {
    const {sets: _sets, ...walkover} = match;
    const parsed = kobGameFromMatch({...walkover, winnerId: "kobside_a_b"});
    assert.equal(parsed?.winner, "A");
    assert.equal(parsed?.pointsA, 0);
    assert.equal(parsed?.pointsB, 0);
  });

  it("ignora partida não concluída ou sem elenco", () => {
    assert.equal(kobGameFromMatch({...match, status: "In Progress"}), null);
    assert.equal(kobGameFromMatch({...match, kobSideA: [], kobSideB: []}), null);
    assert.equal(kobGameFromMatch({...match, kobSideB: undefined}), null);
  });

  it("não inventa vencedor quando winnerId não é de nenhum lado", () => {
    assert.equal(kobGameFromMatch({...match, winnerId: "outra"})?.winner, null);
    assert.equal(kobGameFromMatch({...match, winnerId: "", teamAId: ""})?.winner, null);
  });
});

describe("tallyKobGroup", () => {
  it("grupo de 4 completo: pontos, marcados, sofridos e saldo por atleta", () => {
    const rows = tallyKobGroup(
      ["a", "b", "c", "d"],
      [
        game(["a", "b"], ["c", "d"], 21, 15),
        game(["a", "c"], ["b", "d"], 21, 18),
        game(["a", "d"], ["b", "c"], 21, 10),
      ],
      POINTS_PER_WIN,
    );
    assert.deepEqual(rows, [
      row("a", 3, 3, 63, 43),
      row("b", 3, 1, 49, 57),
      row("c", 3, 1, 46, 60),
      row("d", 3, 1, 54, 52),
    ]);
    assert.equal(rows[0].points, 9);
    assert.equal(rows[0].balance, 20);
  });

  it("atleta sem jogo aparece zerado", () => {
    assert.deepEqual(tallyKobGroup(["a"], [], POINTS_PER_WIN), [row("a", 0, 0)]);
  });
});

describe("rankKobGroup", () => {
  it("pontos vêm antes de saldo", () => {
    assert.deepEqual(rankKobGroup([row("a", 3, 1, 60, 30), row("b", 3, 2, 40, 45)], ["a", "b"]), ["b", "a"]);
  });

  it("empate em pontos e vitórias: decide o saldo", () => {
    assert.deepEqual(rankKobGroup([row("a", 3, 2, 60, 55), row("b", 3, 2, 50, 40)], ["a", "b"]), ["b", "a"]);
  });

  it("empate em saldo: decide quem marcou mais", () => {
    assert.deepEqual(rankKobGroup([row("a", 3, 2, 50, 45), row("b", 3, 2, 60, 55)], ["a", "b"]), ["b", "a"]);
  });

  it("empate em saldo e marcados: decide quem sofreu menos", () => {
    // Saldo é derivado; só uma linha incoerente isola este critério.
    const a = {...row("a", 3, 2, 60, 55), balance: 5};
    const b = {...row("b", 3, 2, 60, 50), balance: 5};
    assert.deepEqual(rankKobGroup([a, b], ["a", "b"]), ["b", "a"]);
  });

  it("empate total: vale a semeadura, sem mutar a entrada", () => {
    const rows = [row("a", 3, 2, 60, 55), row("b", 3, 2, 60, 55)];
    assert.deepEqual(rankKobGroup(rows, ["b", "a"]), ["b", "a"]);
    assert.deepEqual(rows.map((r) => r.teamId), ["a", "b"]);
  });
});

describe("desistência resolvida por W.O.", () => {
  const seeds = ["a", "b", "c", "d"];
  const walkover = (withD: [string, string], against: [string, string]): KobGame => ({
    sideA: withD,
    sideB: against,
    winner: "B",
    pointsA: 0,
    pointsB: 0,
  });
  const rows = tallyKobGroup(
    seeds,
    [walkover(["c", "d"], ["a", "b"]), walkover(["b", "d"], ["a", "c"]), walkover(["a", "d"], ["b", "c"])],
    POINTS_PER_WIN,
  );

  it("os três que ficaram terminam iguais e o desistente fica por último", () => {
    assert.deepEqual(rows, [row("a", 3, 2), row("b", 3, 2), row("c", 3, 2), row("d", 3, 0)]);
    assert.deepEqual(rankKobGroup(rows, seeds), ["a", "b", "c", "d"]);
  });

  it("o empate triplo é sinalizado", () => {
    assert.deepEqual(kobTiedClusters(rows), [["a", "b", "c"]]);
  });
});

describe("kobQualifiers", () => {
  /** Grupo de 4 sem empates; `bonus` diferencia a campanha entre grupos. */
  const fourOf = (id: string, bonus: number): KobGroupTable =>
    group(id, [
      row(`${id}1`, 3, 3, 60 + bonus, 30),
      row(`${id}2`, 3, 2, 50 + bonus, 40),
      row(`${id}3`, 3, 1, 40 + bonus, 50),
      row(`${id}4`, 3, 0, 30 + bonus, 60),
    ]);

  it("1 grupo, X=4: os quatro primeiros", () => {
    const only = group("A", [5, 4, 3, 2, 1, 0].map((n, i) => row(`A${i + 1}`, 5, n)));
    assert.deepEqual(kobQualifiers([only], 4), {qualified: ["A1", "A2", "A3", "A4"], cutTies: []});
  });

  it("2 grupos, X=4: 1ºs e depois 2ºs", () => {
    assert.deepEqual(kobQualifiers([fourOf("A", 0), fourOf("B", 5)], 4), {
      qualified: ["B1", "A1", "B2", "A2"],
      cutTies: [],
    });
  });

  it("3 grupos, X=4: três 1ºs e o melhor 2º", () => {
    const {qualified} = kobQualifiers([fourOf("A", 0), fourOf("B", 9), fourOf("C", 5)], 4);
    assert.deepEqual(qualified, ["B1", "C1", "A1", "B2"]);
  });

  it("4 grupos, X=6: quatro 1ºs e os dois melhores 2ºs", () => {
    const {qualified} = kobQualifiers([fourOf("A", 1), fourOf("B", 4), fourOf("C", 2), fourOf("D", 3)], 6);
    assert.deepEqual(qualified, ["B1", "D1", "C1", "A1", "B2", "D2"]);
  });

  it("colocação vence campanha: um 1º fraco entra antes de um 2º forte", () => {
    const strong = group("A", [row("A1", 3, 3, 60, 20), row("A2", 3, 2, 60, 20)]);
    const weak = group("B", [row("B1", 3, 1, 30, 40), row("B2", 3, 1, 20, 40)]);
    assert.deepEqual(kobQualifiers([strong, weak], 2).qualified, ["A1", "B1"]);
  });

  it("grupos de tamanhos diferentes comparam por jogo", () => {
    const five = group("A", [row("A1", 4, 4, 80, 40), row("A2", 4, 2, 90, 50)]);
    const four = group("B", [row("B1", 3, 3, 60, 30), row("B2", 3, 2, 45, 45)]);
    const {qualified} = kobQualifiers([five, four], 3);
    assert.equal(qualified[2], "B2");
  });

  it("saldo, marcados e sofridos também são por jogo", () => {
    // Mesmo aproveitamento (50%); no total A2 tem saldo maior, por jogo perde.
    const eight = group("A", [row("A1", 6, 6, 1, 0), row("A2", 6, 3, 66, 60)]);
    const five = group("B", [row("B1", 4, 4, 1, 0), row("B2", 4, 2, 45, 40)]);
    assert.equal(kobQualifiers([eight, five], 3).qualified[2], "B2");
  });

  it("dois 2ºs idênticos por jogo na última vaga: empate no corte, groupId decide a proposta", () => {
    const a = group("A", [row("A1", 3, 3, 63, 30), row("x", 3, 2, 50, 40)]);
    const b = group("B", [row("B1", 3, 3, 60, 30), row("y", 3, 2, 50, 40)]);
    assert.deepEqual(kobQualifiers([b, a], 3), {qualified: ["A1", "B1", "x"], cutTies: [["x", "y"]]});
  });

  it("empate inteiro dentro ou inteiro fora do corte não é sinalizado", () => {
    const a = group("A", [row("A1", 3, 3, 60, 30), row("A2", 3, 1, 40, 45)]);
    const b = group("B", [row("B1", 3, 3, 60, 30), row("B2", 3, 1, 40, 45)]);
    assert.deepEqual(kobQualifiers([a, b], 2).cutTies, []);
    assert.deepEqual(kobQualifiers([a, b], 4).cutTies, []);
  });

  it("empate de semeadura dentro do grupo que cruza o corte é sinalizado", () => {
    const only = group("A", [
      row("p1", 4, 4, 80, 40),
      row("p2", 4, 3, 70, 50),
      row("p3", 4, 2, 65, 55),
      row("p4", 4, 1, 50, 60),
      row("p5", 4, 1, 50, 60),
      row("p6", 4, 0, 40, 80),
    ]);
    assert.deepEqual(kobQualifiers([only], 4), {
      qualified: ["p1", "p2", "p3", "p4"],
      cutTies: [["p4", "p5"]],
    });
  });

  it("empate no grupo encadeado com empate entre grupos vira um só", () => {
    // A1 e A2 só se separam pela semeadura, e A2 disputa a vaga com B2.
    const a = group("A", [row("A1", 3, 2, 50, 40), row("A2", 3, 2, 50, 40)]);
    const b = group("B", [row("B1", 3, 3, 60, 30), row("B2", 3, 2, 50, 40)]);
    assert.deepEqual(kobQualifiers([a, b], 3), {
      qualified: ["B1", "A1", "A2"],
      cutTies: [["A1", "A2", "B2"]],
    });
  });

  it("X=0 não classifica ninguém; sem jogos a média é zero", () => {
    assert.deepEqual(kobQualifiers([fourOf("A", 0)], 0), {qualified: [], cutTies: []});
    const idle = group("A", [row("a", 0, 0), row("b", 0, 0)]);
    assert.deepEqual(kobQualifiers([idle], 1), {qualified: ["a"], cutTies: [["a", "b"]]});
  });
});

describe("kobDivergence", () => {
  it("igual: null", () => {
    assert.equal(kobDivergence(["a", "b"], ["a", "b"]), null);
  });

  it("mesma lista em outra ordem", () => {
    assert.deepEqual(kobDivergence(["a", "b"], ["b", "a"]), {added: [], removed: [], reordered: true});
  });

  it("troca de atleta sem mexer na ordem de quem ficou", () => {
    assert.deepEqual(kobDivergence(["a", "b", "c"], ["a", "x", "c"]), {
      added: ["x"],
      removed: ["b"],
      reordered: false,
    });
  });
});
