import {describe, it} from "node:test";
import assert from "node:assert/strict";
import {qualifyDrawSessionBlock, qualifyGenerationBlock} from "./qualify-guards";

function tournament(opts: {
  mainStatus?: string;
  qualifyStatus?: string;
} = {}): Record<string, unknown> {
  const categoryOps: Record<string, unknown> = {};
  if (opts.mainStatus) categoryOps["main"] = {bracketStatus: opts.mainStatus};
  if (opts.qualifyStatus) categoryOps["qual"] = {bracketStatus: opts.qualifyStatus};
  return {
    categories: [
      {id: "main", categoryName: "Open"},
      {id: "qual", categoryName: "Open Qualify"},
      {id: "solo", categoryName: "Iniciante"},
    ],
    qualify: {qual: {mainCategoryId: "main", spots: 2, directSpots: 0}},
    categoryOps,
  };
}

const gen = (
  t: Record<string, unknown>,
  categoryId: string,
  format: string,
  paidTeamCount = 10,
) => qualifyGenerationBlock({tournament: t, categoryId, format, paidTeamCount});

describe("qualifyGenerationBlock", () => {
  it("recusa formato comum numa categoria de qualify", () => {
    assert.equal(gen(tournament(), "qual", "single_elimination")?.reason, "qualify_format_mismatch");
  });

  it("recusa qualify_knockout numa categoria que não é qualify", () => {
    const block = gen(tournament(), "main", "qualify_knockout");
    assert.equal(block?.reason, "qualify_format_mismatch");
    assert.equal(block?.message, "Este formato não vale para esta categoria.");
  });

  it("recusa regerar o qualify com a chave principal publicada", () => {
    const block = gen(tournament({mainStatus: "published"}), "qual", "qualify_knockout");
    assert.equal(block?.reason, "main_bracket_published");
    assert.equal(
      block?.message,
      "A chave principal já foi publicada. O qualify não pode mais ser regerado.",
    );
  });

  it("recusa o qualify quando há vagas para todos", () => {
    const block = gen(tournament(), "qual", "qualify_knockout", 2);
    assert.equal(block?.reason, "qualify_not_needed");
    assert.equal(block?.message, "Há vagas para todos os inscritos. Use \"Classificar todos\".");
  });

  it("libera o qualify com mais inscritos do que vagas", () => {
    assert.equal(gen(tournament(), "qual", "qualify_knockout", 3), null);
  });

  it("recusa a principal enquanto o qualify não terminou", () => {
    const block = gen(tournament(), "main", "single_elimination");
    assert.equal(block?.reason, "qualify_pending");
    assert.equal(block?.message, "Aguardando o fim do qualify para sortear a chave principal.");
    assert.equal(
      gen(tournament({qualifyStatus: "published"}), "main", "single_elimination")?.reason,
      "qualify_pending",
    );
  });

  it("libera a principal com o qualify concluído", () => {
    assert.equal(gen(tournament({qualifyStatus: "completed"}), "main", "single_elimination"), null);
  });

  it("não interfere em torneio sem vínculo", () => {
    const plain = {categories: [{id: "solo", categoryName: "Iniciante"}]};
    for (const f of ["groups_knockout", "single_elimination", "double_elimination", "king_of_court", "round_robin"]) {
      assert.equal(gen(plain, "solo", f), null);
    }
  });
});

describe("qualifyDrawSessionBlock", () => {
  it("recusa o sorteio ao vivo do qualify", () => {
    assert.equal(qualifyDrawSessionBlock(tournament(), "qual")?.reason, "qualify_draw_unsupported");
  });

  it("recusa o sorteio da principal com qualify pendente", () => {
    assert.equal(qualifyDrawSessionBlock(tournament(), "main")?.reason, "qualify_pending");
  });

  it("libera a principal com qualify concluído e categorias sem vínculo", () => {
    assert.equal(qualifyDrawSessionBlock(tournament({qualifyStatus: "completed"}), "main"), null);
    assert.equal(qualifyDrawSessionBlock(tournament(), "solo"), null);
  });
});
