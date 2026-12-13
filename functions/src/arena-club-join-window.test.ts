/** Clubinho: a lista fica aberta até o fim da sessão (dá para entrar com o jogo rolando). */
import {describe, it} from "node:test";
import assert from "node:assert/strict";
import {clubSessionEndMs, clubSessionJoinClosedReason} from "./arena-club-constants";

const at = (iso: string): number => new Date(iso).getTime();
const afternoon = {
  startTime: "14:00",
  endTime: "17:00",
  startAtMs: at("2026-12-12T14:00:00-03:00"),
};

describe("clubSessionJoinClosedReason", () => {
  it("aceita entrar antes do início", () => {
    assert.equal(clubSessionJoinClosedReason(afternoon, at("2026-12-12T10:00:00-03:00")), null);
  });

  it("aceita entrar com a sessão em andamento", () => {
    assert.equal(clubSessionJoinClosedReason(afternoon, at("2026-12-12T15:30:00-03:00")), null);
  });

  it("recusa quando a sessão já terminou", () => {
    assert.equal(
      clubSessionJoinClosedReason(afternoon, at("2026-12-12T17:00:00-03:00")),
      "Esta sessão já terminou.",
    );
  });

  it("fim 00:00 vira a meia-noite do dia seguinte", () => {
    const night = {startTime: "20:00", endTime: "00:00", startAtMs: at("2026-12-12T20:00:00-03:00")};
    assert.equal(clubSessionEndMs(night), at("2026-12-13T00:00:00-03:00"));
    assert.equal(clubSessionJoinClosedReason(night, at("2026-12-12T23:30:00-03:00")), null);
  });

  it("sem endTime válido mantém o corte antigo no início", () => {
    const legacy = {...afternoon, endTime: ""};
    assert.equal(clubSessionJoinClosedReason(legacy, at("2026-12-12T13:59:00-03:00")), null);
    assert.equal(
      clubSessionJoinClosedReason(legacy, at("2026-12-12T14:00:00-03:00")),
      "Esta sessão já terminou.",
    );
  });

  it("sem endTime nem startAt nunca fecha por horário", () => {
    assert.equal(clubSessionJoinClosedReason({...afternoon, endTime: "", startAtMs: null}, Date.now()), null);
  });
});
