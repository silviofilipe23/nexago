import {describe, it} from "node:test";
import assert from "node:assert/strict";
import {readFileSync} from "node:fs";
import {join} from "node:path";

/**
 * O deploy das rules recusa arquivo com 262.144 bytes ou mais ("Total size of
 * sources must be smaller than 262144"), e o erro só aparece na hora do deploy.
 * Em 18/12/2026 a main passou do limite sem ninguém ver. Este teste pega antes,
 * com folga para a próxima regra. Explicação longa vai para
 * docs/firestore-rules-notas.md, com um comentário curto apontando.
 */
const RULES_SOURCE_LIMIT = 262_144;
const HEADROOM = 1_024;

describe("firestore.rules · tamanho", () => {
  it("cabe no limite de deploy das rules, com folga", () => {
    const bytes = readFileSync(join(__dirname, "../../firestore.rules")).length;
    assert.ok(
      bytes < RULES_SOURCE_LIMIT - HEADROOM,
      `firestore.rules tem ${bytes} bytes; o deploy recusa a partir de ${RULES_SOURCE_LIMIT}. ` +
        "Mova comentários longos para docs/firestore-rules-notas.md.",
    );
  });
});
