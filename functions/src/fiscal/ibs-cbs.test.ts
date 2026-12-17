import {describe, it} from "node:test";
import assert from "node:assert/strict";
import {intermediarioFor, validateServiceIbsCbs} from "./ibs-cbs";

describe("validateServiceIbsCbs", () => {
  it("aceita serviço sem classificação — a arena ainda não a cadastrou", () => {
    assert.deepEqual(validateServiceIbsCbs(undefined), {ok: true, value: null});
    assert.deepEqual(validateServiceIbsCbs(null), {ok: true, value: null});
  });

  it("aceita a quadra como locação (CST 200, cClassTrib 200027)", () => {
    const result = validateServiceIbsCbs({
      situacaoTributaria: "200",
      classificacaoTributaria: "200027",
    });
    assert.deepEqual(result, {
      ok: true,
      value: {situacaoTributaria: "200", classificacaoTributaria: "200027"},
    });
  });

  it("aceita a aula com NBS e indicador de operação", () => {
    const result = validateServiceIbsCbs({
      situacaoTributaria: "200",
      classificacaoTributaria: "200041",
      codigoNbs: "1.2205.12.00",
      codigoIndicadorOperacao: "020101",
    });
    assert.equal(result.ok, true);
    assert.equal(result.ok && result.value?.codigoNbs, "1.2205.12.00");
    assert.equal(result.ok && result.value?.codigoIndicadorOperacao, "020101");
  });

  it("tira espaços das pontas antes de validar", () => {
    const result = validateServiceIbsCbs({
      situacaoTributaria: " 000 ",
      classificacaoTributaria: "000001 ",
    });
    assert.deepEqual(result, {
      ok: true,
      value: {situacaoTributaria: "000", classificacaoTributaria: "000001"},
    });
  });

  it("recusa CST que não tem 3 dígitos", () => {
    const result = validateServiceIbsCbs({situacaoTributaria: "20", classificacaoTributaria: "200027"});
    assert.equal(result.ok, false);
  });

  it("recusa cClassTrib que não tem 6 dígitos", () => {
    const result = validateServiceIbsCbs({situacaoTributaria: "200", classificacaoTributaria: "20002"});
    assert.equal(result.ok, false);
  });

  it("recusa cClassTrib que não começa pelo CST", () => {
    const result = validateServiceIbsCbs({situacaoTributaria: "000", classificacaoTributaria: "200027"});
    assert.equal(result.ok, false);
  });

  it("recusa NBS fora do formato 0.0000.00.00", () => {
    const result = validateServiceIbsCbs({
      situacaoTributaria: "200",
      classificacaoTributaria: "200041",
      codigoNbs: "122051200",
    });
    assert.equal(result.ok, false);
  });

  it("recusa indicador de operação que não tem 6 dígitos", () => {
    const result = validateServiceIbsCbs({
      situacaoTributaria: "200",
      classificacaoTributaria: "200041",
      codigoIndicadorOperacao: "0201",
    });
    assert.equal(result.ok, false);
  });

  it("recusa valor que não é objeto", () => {
    assert.equal(validateServiceIbsCbs("200027").ok, false);
  });
});

describe("intermediarioFor", () => {
  const nexago = {cnpj: "11.222.333/0001-81", razaoSocial: "NexaGO Tecnologia Ltda"};

  it("põe a nexaGO como intermediária na reserva paga pelo app", () => {
    assert.deepEqual(intermediarioFor("booking", nexago), {
      cnpj: "11222333000181",
      razaoSocial: "NexaGO Tecnologia Ltda",
    });
  });

  it("põe a nexaGO como intermediária no clubinho pago pelo app", () => {
    assert.equal(intermediarioFor("club", nexago)?.cnpj, "11222333000181");
  });

  it("não põe intermediário na nota manual nem na nota de teste", () => {
    assert.equal(intermediarioFor("manual", nexago), null);
    assert.equal(intermediarioFor("activation_test", nexago), null);
  });

  it("não põe intermediário enquanto o CNPJ da nexaGO não foi configurado", () => {
    assert.equal(intermediarioFor("booking", {cnpj: "", razaoSocial: ""}), null);
  });

  it("não põe intermediário com CNPJ inválido — melhor sem o grupo do que com dado errado", () => {
    assert.equal(intermediarioFor("booking", {cnpj: "11222333000100", razaoSocial: "X"}), null);
  });
});
