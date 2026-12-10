import {describe, it} from "node:test";
import assert from "node:assert/strict";
import {
  DEFAULT_BIRTHDAY_CONFIG,
  addDays,
  birthdayConfigErrors,
  birthdayCouponCode,
  celebrationDay,
  classifyCandidate,
  couponExpiresOn,
  firstNameOf,
  forecastMonthCents,
  planBirthdayGifts,
  renderBirthdayText,
  spDateKey,
  verdictsForDay,
  withBirthdayDefaults,
  type BirthdayCandidate,
  type BirthdayGiftConfig,
} from "./birthday-gifts-model";

const DAY = 86_400_000;
// 10/12/2026 às 09:00 em São Paulo.
const NOW = new Date("2026-12-10T12:00:00Z");
const NOW_MS = NOW.getTime();

function config(over: Partial<BirthdayGiftConfig> = {}): BirthdayGiftConfig {
  return {...DEFAULT_BIRTHDAY_CONFIG, enabled: true, ...over};
}

function athlete(over: Partial<BirthdayCandidate> = {}): BirthdayCandidate {
  return {
    uid: "a1",
    firstName: "Marina",
    name: "Marina Costa",
    birthDay: "1995-12-10",
    phoneKey: "62999990001",
    status: "active",
    isAthlete: true,
    profileComplete: true,
    lastSeenMs: NOW_MS - 2 * DAY,
    createdAtMs: NOW_MS - 400 * DAY,
    hasApp: true,
    birthDayChangedAtMs: null,
    ...over,
  };
}

describe("datas do aniversário", () => {
  it("29/02 comemora em 28/02 nos anos comuns e no próprio dia nos bissextos", () => {
    assert.equal(celebrationDay("2000-02-29", 2027), "2027-02-28");
    assert.equal(celebrationDay("2000-02-29", 2028), "2028-02-29");
    assert.equal(celebrationDay("1990-07-04", 2027), "2027-07-04");
    assert.equal(celebrationDay("", 2027), "");
  });

  it("dia em São Paulo, não em UTC", () => {
    // 02:00 UTC de 11/12 ainda é 10/12 em São Paulo.
    assert.equal(spDateKey(new Date("2026-12-11T02:00:00Z")), "2026-12-10");
  });

  it("validade inclusiva: 30 dias a partir de hoje terminam no 30º dia", () => {
    assert.equal(couponExpiresOn("2026-12-10", 30), "2027-01-08");
    assert.equal(addDays("2026-12-31", 1), "2027-01-01");
  });
});

describe("quem recebe", () => {
  it("passa quem está ativo, foi visto, tem conta antiga e (se pedido) o app", () => {
    assert.deepEqual(classifyCandidate(athlete(), config(), NOW_MS), {kind: "eligible"});
  });

  it("fora: não ativo, sumido, conta nova, sem app quando exigido", () => {
    assert.equal(classifyCandidate(athlete({status: "incomplete"}), config(), NOW_MS).kind, "out");
    assert.deepEqual(classifyCandidate(athlete({lastSeenMs: NOW_MS - 120 * DAY}), config(), NOW_MS),
      {kind: "out", reason: "inactive_recent"});
    assert.deepEqual(classifyCandidate(athlete({createdAtMs: NOW_MS - 5 * DAY}), config(), NOW_MS),
      {kind: "out", reason: "new_account"});
    const appOnly = config({audience: {...DEFAULT_BIRTHDAY_CONFIG.audience, requireApp: true}});
    assert.deepEqual(classifyCandidate(athlete({hasApp: false}), appOnly, NOW_MS), {kind: "out", reason: "no_app"});
  });

  it("filtro desligado (null) não barra ninguém", () => {
    const loose = config({audience: {activeWithinDays: null, minAccountAgeDays: null, requireApp: false}});
    assert.equal(classifyCandidate(athlete({lastSeenMs: null, createdAtMs: null}), loose, NOW_MS).kind, "eligible");
  });

  it("segura quem mudou a data de nascimento há menos de 30 dias", () => {
    assert.deepEqual(classifyCandidate(athlete({birthDayChangedAtMs: NOW_MS - 3 * DAY}), config(), NOW_MS),
      {kind: "held", reason: "birth_date_changed"});
    assert.equal(classifyCandidate(athlete({birthDayChangedAtMs: NOW_MS - 40 * DAY}), config(), NOW_MS).kind, "eligible");
  });

  it("contas gêmeas no mesmo dia: só a vista por último recebe", () => {
    const old = athlete({uid: "a1", lastSeenMs: NOW_MS - 10 * DAY});
    const recent = athlete({uid: "a2", lastSeenMs: NOW_MS - DAY});
    const other = athlete({uid: "a3", phoneKey: "62988880000"});
    const v = verdictsForDay([old, recent, other], config(), NOW_MS);
    assert.deepEqual(v.get("a1"), {kind: "out", reason: "twin"});
    assert.equal(v.get("a2")?.kind, "eligible");
    assert.equal(v.get("a3")?.kind, "eligible");
  });
});

describe("planBirthdayGifts", () => {
  const base = {config: config(), today: "2026-12-10", nowMs: NOW_MS, alreadyGranted: new Set<string>(), spentCents: 0};

  it("só os aniversariantes do dia, e só uma vez no ano", () => {
    const plan = planBirthdayGifts({
      ...base,
      candidates: [athlete({uid: "hoje"}), athlete({uid: "amanha", birthDay: "1995-12-11"}), athlete({uid: "ja"})],
      alreadyGranted: new Set(["ja"]),
    });
    assert.deepEqual(plan, [{uid: "hoje", kind: "gift", holdReason: null}]);
  });

  it("teto do mês batido: só parabéns ou segurado, conforme a regra", () => {
    const candidates = [athlete()];
    const greeting = planBirthdayGifts({...base, candidates, spentCents: 120000});
    assert.equal(greeting[0].kind, "greeting");
    const holdCfg = config({budget: {monthlyCapCents: 120000, onCap: "hold"}});
    const held = planBirthdayGifts({...base, config: holdCfg, candidates, spentCents: 150000});
    assert.deepEqual(held[0], {uid: "a1", kind: "held", holdReason: "budget"});
  });

  it("brinde 'só parabéns' não gera cupom", () => {
    const cfg = config({gift: {...DEFAULT_BIRTHDAY_CONFIG.gift, type: "none"}});
    assert.equal(planBirthdayGifts({...base, config: cfg, candidates: [athlete()]})[0].kind, "greeting");
  });
});

describe("regra salva pelo backoffice", () => {
  it("o padrão é válido e vem desligado", () => {
    assert.deepEqual(birthdayConfigErrors(DEFAULT_BIRTHDAY_CONFIG), []);
    assert.equal(withBirthdayDefaults(undefined).enabled, false);
  });

  it("aponta cada campo inválido", () => {
    const bad = {
      ...DEFAULT_BIRTHDAY_CONFIG,
      gift: {...DEFAULT_BIRTHDAY_CONFIG.gift, percent: 80, validityDays: 10},
      message: {...DEFAULT_BIRTHDAY_CONFIG.message, title: ""},
      budget: {monthlyCapCents: -1, onCap: "explode"},
    };
    assert.deepEqual(birthdayConfigErrors(bad).sort(), [
      "budget.monthlyCapCents", "budget.onCap", "gift.percent", "gift.validityDays", "message.title",
    ]);
  });

  it("doc estragado cai no padrão campo a campo", () => {
    const cfg = withBirthdayDefaults({enabled: true, gift: {percent: 999}, budget: {monthlyCapCents: null}});
    assert.equal(cfg.enabled, true);
    assert.equal(cfg.gift.percent, 15);
    assert.equal(cfg.budget.monthlyCapCents, null);
  });
});

describe("textos e código", () => {
  it("troca os marcadores da mensagem", () => {
    const text = renderBirthdayText(DEFAULT_BIRTHDAY_CONFIG.message.body, {
      firstName: "Marina", gift: "15% na Loja nexaGO", expires: "08/01",
    });
    assert.equal(text, "Seu presente de aniversário chegou: 15% na Loja nexaGO. Vale até 08/01.");
    assert.equal(renderBirthdayText("Parabéns, [PRIMEIRO NOME]!", {firstName: "Rui", gift: "", expires: ""}),
      "Parabéns, Rui!");
  });

  it("primeiro nome do nome completo; sem nada, 'atleta'", () => {
    assert.equal(firstNameOf("mari", "Marina Costa", null), "Marina");
    assert.equal(firstNameOf("mari", null, null), "mari");
    assert.equal(firstNameOf(null, null, "  "), "atleta");
  });

  it("código cabe no formato dos cupons e evita letras ambíguas", () => {
    let i = 0;
    const code = birthdayCouponCode(() => (i++ % 10) / 10);
    assert.match(code, /^NIVER[A-Z0-9]{6}$/);
    assert.match(code, /^[A-Z0-9]{4,20}$/);
    assert.doesNotMatch(code.slice(5), /[01OIL]/);
  });
});

describe("previsão do mês", () => {
  it("sem resgate ainda, não há base", () => {
    assert.equal(forecastMonthCents({spentCents: 0, redeemed: 0, sent: 5, remainingEligible: 10}), null);
  });

  it("projeta o que falta pela taxa de resgate e pelo desconto médio", () => {
    // 2 de 4 resgataram, R$ 20 cada; faltam 6 → 6 × 0,5 × 2000 = 6000.
    assert.equal(forecastMonthCents({spentCents: 4000, redeemed: 2, sent: 4, remainingEligible: 6}), 10000);
  });
});
