import {describe, it} from "node:test";
import assert from "node:assert/strict";
import {HttpsError} from "firebase-functions/v2/https";
import {
  SUPPORTED_BRACKET_FORMATS,
  minimumTeamsForFormat,
  resolveGenerationFormat,
} from "./organizer-category-ops";

const KOB_CATEGORY = {id: "rei", bracketFormat: "king_of_beach", teamSize: 1};
const PAIRS_CATEGORY = {id: "duplas", bracketFormat: "groups_knockout"};

function assertMismatch(run: () => unknown): void {
  assert.throws(run, (e: unknown) => {
    assert.ok(e instanceof HttpsError);
    assert.equal(e.code, "failed-precondition");
    assert.equal((e.details as {reason?: string}).reason, "kob_format_mismatch");
    return true;
  });
}

describe("Rei/Rainha da Praia na geração de chave", () => {
  it("é um formato suportado, com piso de 4 atletas", () => {
    assert.ok(SUPPORTED_BRACKET_FORMATS.has("king_of_beach"));
    assert.equal(minimumTeamsForFormat("king_of_beach"), 4);
  });

  it("os pisos dos outros formatos não mudam", () => {
    assert.equal(minimumTeamsForFormat("round_robin"), 3);
    assert.equal(minimumTeamsForFormat("groups_knockout"), 2);
  });
});

describe("resolveGenerationFormat", () => {
  it("categoria de Rei recusa qualquer outro formato, inclusive o padrão do app antigo", () => {
    for (const requested of ["single_elimination", "groups_knockout", ""]) {
      assertMismatch(() => resolveGenerationFormat(requested, KOB_CATEGORY));
    }
  });

  it("categoria que não é de Rei recusa o formato de Rei", () => {
    assertMismatch(() => resolveGenerationFormat("king_of_beach", PAIRS_CATEGORY));
    assertMismatch(() => resolveGenerationFormat("king_of_beach", {id: "sem-formato"}));
    assertMismatch(() => resolveGenerationFormat("king_of_beach", undefined));
  });

  it("formato e categoria iguais passam", () => {
    assert.equal(resolveGenerationFormat("king_of_beach", KOB_CATEGORY), "king_of_beach");
  });

  it("entre os outros formatos o pedido continua mandando", () => {
    assert.equal(resolveGenerationFormat("double_elimination", PAIRS_CATEGORY), "double_elimination");
    assert.equal(resolveGenerationFormat("groups_knockout", undefined), "groups_knockout");
  });
});
