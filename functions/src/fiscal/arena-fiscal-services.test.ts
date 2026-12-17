import {describe, it} from "node:test";
import assert from "node:assert/strict";
import type {Firestore} from "firebase-admin/firestore";
import {FakeFirestore} from "../fake-firestore.test-helper";
import {saveArenaFiscalServicesCore} from "./arena-fiscal-services";

const CONFIG_PATH = "arenas/arena1/fiscal/config";

function db(fake: FakeFirestore): Firestore {
  return fake as unknown as Firestore;
}

const QUADRA = {id: "s1", codigoMunicipal: "3.03", descricao: "Locação de quadra", aliquotaIss: 2};
const AULA = {id: "s2", codigoMunicipal: "6.04", descricao: "Aulas", aliquotaIss: 3};

/** Config de uma arena que já emite: ativa, modo ligado, emissor registrado. */
function activeConfig(): Record<string, unknown> {
  return {
    cnpj: "12345678000199",
    razaoSocial: "Arena X Ltda",
    issuerId: "emp_12345678000199",
    credentialSecretName: "fiscal-issuer-token-arena1",
    certificateExpiresAt: "2027-08-01",
    status: "active",
    mode: "always",
    statusMessage: null,
    authorizationTermVersion: "v1",
    authorizationAcceptedByUid: "manager1",
    services: [QUADRA],
    defaultServiceIdBooking: "s1",
    defaultServiceIdClub: "s1",
  };
}

function setup(config: Record<string, unknown> | null = activeConfig()): FakeFirestore {
  const fake = new FakeFirestore();
  fake.seedDoc("arenas/arena1", {managerUserId: "manager1", name: "Arena X"});
  if (config) fake.seedDoc(CONFIG_PATH, config);
  return fake;
}

function save(fake: FakeFirestore, overrides: Record<string, unknown> = {}) {
  return saveArenaFiscalServicesCore(db(fake), {
    arenaId: "arena1",
    callerUid: "manager1",
    services: [QUADRA, AULA],
    ...overrides,
  });
}

function savedConfig(fake: FakeFirestore): Record<string, unknown> {
  return fake.store.get(CONFIG_PATH) as Record<string, unknown>;
}

describe("saveArenaFiscalServicesCore", () => {
  it("troca o catálogo de uma arena que já emite sem mexer em status, modo, emissor nem aceite", async () => {
    const fake = setup();
    const before = activeConfig();

    await save(fake);

    const after = savedConfig(fake);
    assert.deepEqual(after.services, [QUADRA, AULA]);
    for (const key of [
      "status",
      "mode",
      "statusMessage",
      "issuerId",
      "credentialSecretName",
      "certificateExpiresAt",
      "cnpj",
      "razaoSocial",
      "authorizationTermVersion",
      "authorizationAcceptedByUid",
    ]) {
      assert.deepEqual(after[key], before[key], `${key} não pode mudar`);
    }
    assert.ok(after.updatedAt);
  });

  it("serviço sem códigos é gravado exatamente como antes, sem a chave ibsCbs", async () => {
    const fake = setup();

    await save(fake, {services: [QUADRA, {...AULA, ibsCbs: null}]});

    const services = savedConfig(fake).services as Array<Record<string, unknown>>;
    assert.deepEqual(services[0], QUADRA);
    assert.deepEqual(services[1], AULA);
    assert.equal("ibsCbs" in services[1], false);
  });

  it("grava a classificação de IBS/CBS com os nomes do módulo fiscal, sem espaços", async () => {
    const fake = setup();

    await save(fake, {
      services: [
        QUADRA,
        {
          ...AULA,
          ibsCbs: {
            situacaoTributaria: " 200",
            classificacaoTributaria: "200041 ",
            codigoNbs: "1.2205.12.00",
            codigoIndicadorOperacao: "",
          },
        },
      ],
    });

    const services = savedConfig(fake).services as Array<Record<string, unknown>>;
    assert.deepEqual(services[1].ibsCbs, {
      situacaoTributaria: "200",
      classificacaoTributaria: "200041",
      codigoNbs: "1.2205.12.00",
    });
  });

  it("recusa código de IBS/CBS inválido sem gravar nada", async () => {
    const fake = setup();

    await assert.rejects(
      () =>
        save(fake, {
          services: [{...QUADRA, ibsCbs: {situacaoTributaria: "000", classificacaoTributaria: "200027"}}],
        }),
      /INVALID_IBS_CBS: O cClassTrib deve começar pelos 3 dígitos do CST\. \(serviço "Locação de quadra"\)/,
    );
    assert.deepEqual(savedConfig(fake), activeConfig());
  });

  it("guarda só os campos que o módulo fiscal lê", async () => {
    const fake = setup();

    await save(fake, {services: [{...QUADRA, status: "active", issuerId: "invasor", extra: {a: 1}}]});

    const services = savedConfig(fake).services as Array<Record<string, unknown>>;
    assert.deepEqual(services, [QUADRA]);
    assert.equal(savedConfig(fake).issuerId, "emp_12345678000199");
  });

  it("sem serviço padrão no pedido, mantém o atual", async () => {
    const fake = setup();

    const result = await save(fake);

    assert.equal(savedConfig(fake).defaultServiceIdBooking, "s1");
    assert.equal(savedConfig(fake).defaultServiceIdClub, "s1");
    assert.equal(result.defaultServiceIdBooking, "s1");
  });

  it("troca e tira o serviço padrão quando o pedido diz", async () => {
    const fake = setup();

    await save(fake, {defaultServiceIdBooking: "s2", defaultServiceIdClub: null});

    assert.equal(savedConfig(fake).defaultServiceIdBooking, "s2");
    assert.equal(savedConfig(fake).defaultServiceIdClub, null);
  });

  it("recusa tirar do catálogo o serviço padrão sem escolher outro", async () => {
    const fake = setup();

    await assert.rejects(
      () => save(fake, {services: [AULA]}),
      /INVALID_DEFAULT_SERVICE: o serviço padrão de reserva não está no catálogo/,
    );
    assert.deepEqual(savedConfig(fake).services, [QUADRA]);
  });

  it("recusa serviço padrão que não está no catálogo", async () => {
    const fake = setup();

    await assert.rejects(
      () => save(fake, {defaultServiceIdClub: "inexistente"}),
      /INVALID_DEFAULT_SERVICE: o serviço padrão de clubinho/,
    );
  });

  it("recusa catálogo vazio, ids repetidos e serviço incompleto", async () => {
    const fake = setup();

    await assert.rejects(() => save(fake, {services: []}), /ao menos um serviço/);
    await assert.rejects(() => save(fake, {services: "s1"}), /ao menos um serviço/);
    await assert.rejects(() => save(fake, {services: [QUADRA, {...AULA, id: "s1"}]}), /mesmo identificador/);
    await assert.rejects(
      () => save(fake, {services: [{...QUADRA, codigoMunicipal: "  "}]}),
      /informe o código municipal do serviço 1/,
    );
    await assert.rejects(
      () => save(fake, {services: [{...QUADRA, aliquotaIss: "2"}]}),
      /alíquota de ISS do serviço 1/,
    );
    assert.deepEqual(savedConfig(fake), activeConfig());
  });

  it("recusa quem não é gestor da arena", async () => {
    const fake = setup();

    await assert.rejects(
      () => saveArenaFiscalServicesCore(db(fake), {arenaId: "arena1", callerUid: "intruso", services: [QUADRA]}),
      /PERMISSION_DENIED/,
    );
    assert.deepEqual(savedConfig(fake), activeConfig());
  });

  it("recusa arena sem cadastro fiscal: o catálogo não cria config pela metade", async () => {
    const fake = setup(null);

    await assert.rejects(() => save(fake), /NOT_CONFIGURED/);
    assert.equal(fake.store.get(CONFIG_PATH), undefined);
  });

  describe("padrão de reserva com a emissão ligada", () => {
    for (const mode of ["always", "on_demand"]) {
      it(`modo "${mode}": recusa tirar o padrão de reserva, com erro claro e sem gravar`, async () => {
        const fake = setup({...activeConfig(), mode});
        const before = savedConfig(fake);

        await assert.rejects(
          () => save(fake, {defaultServiceIdBooking: null}),
          (err: unknown) => {
            assert.equal((err as {code?: string}).code, "failed-precondition");
            assert.match((err as Error).message, /^BOOKING_DEFAULT_REQUIRED: a emissão está ligada/);
            assert.match((err as Error).message, /"Padrão reserva"/);
            return true;
          },
        );
        assert.deepEqual(savedConfig(fake), before);
      });
    }

    it("recusa também quando a arena já estava sem padrão e o pedido não informa um", async () => {
      const fake = setup({...activeConfig(), defaultServiceIdBooking: null});

      await assert.rejects(() => save(fake), /BOOKING_DEFAULT_REQUIRED/);
      assert.deepEqual(savedConfig(fake).services, [QUADRA]);
    });

    it("aceita quando o pedido marca um padrão de reserva", async () => {
      const fake = setup({...activeConfig(), defaultServiceIdBooking: null});

      await save(fake, {defaultServiceIdBooking: "s2"});

      assert.equal(savedConfig(fake).defaultServiceIdBooking, "s2");
      assert.equal(savedConfig(fake).mode, "always");
    });

    it("emissão desligada salva sem padrão de reserva, como antes", async () => {
      const fake = setup({...activeConfig(), mode: "off"});

      const result = await save(fake, {defaultServiceIdBooking: null});

      assert.equal(result.defaultServiceIdBooking, null);
      assert.equal(savedConfig(fake).defaultServiceIdBooking, null);
      assert.deepEqual(savedConfig(fake).services, [QUADRA, AULA]);
    });

    it("config sem modo conta como desligada, igual ao portal", async () => {
      const config = activeConfig();
      delete config.mode;
      const fake = setup({...config, status: "testing"});

      await save(fake, {defaultServiceIdBooking: null});

      assert.equal(savedConfig(fake).defaultServiceIdBooking, null);
    });
  });
});

