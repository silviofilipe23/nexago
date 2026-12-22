import {describe, it} from "node:test";
import assert from "node:assert/strict";
import {kobAthleteName} from "./king-of-beach-names";

describe("kobAthleteName", () => {
  it("prefere o apelido ao nome completo", () => {
    assert.equal(kobAthleteName({nickname: "Bia", fullName: "Beatriz Souza"}), "Bia");
  });

  it("sem apelido, usa o nome completo", () => {
    assert.equal(kobAthleteName({fullName: "Beatriz Souza"}), "Beatriz Souza");
    assert.equal(kobAthleteName({nickname: "  ", fullName: "Beatriz Souza"}), "Beatriz Souza");
  });

  it("perfil vazio, ausente ou com tipo errado vira \"Atleta\"", () => {
    assert.equal(kobAthleteName({}), "Atleta");
    assert.equal(kobAthleteName(undefined), "Atleta");
    assert.equal(kobAthleteName({nickname: 7, fullName: null}), "Atleta");
  });

  it("barra no nome vira hífen: as telas separam a dupla pela barra", () => {
    assert.equal(kobAthleteName({nickname: "Ana/Bia"}), "Ana-Bia");
    assert.equal(kobAthleteName({fullName: "A/B/C"}), "A-B-C");
  });
});
