import {describe, it} from "node:test";
import assert from "node:assert/strict";
import {Timestamp} from "firebase-admin/firestore";
import {
  appendPrizeLog,
  prizeDrawGenesisHash,
  prizeLogHash,
  verifyPrizeLogChain,
  type PrizeLogDraft,
} from "./prize-draw-log";

const at = (ms: number) => Timestamp.fromMillis(ms);

const drawn = (over: Partial<PrizeLogDraft> = {}): PrizeLogDraft => ({
  kind: "drawn",
  at: at(1_700_000_000_000),
  prizeId: "p1",
  awardIndex: 0,
  uid: "u1",
  eligibleCount: 12,
  ...over,
});

describe("prizeDrawGenesisHash", () => {
  it("deriva do torneio — dois torneios nunca compartilham raiz", () => {
    assert.notEqual(prizeDrawGenesisHash("t1"), prizeDrawGenesisHash("t2"));
    assert.equal(prizeDrawGenesisHash("t1"), prizeDrawGenesisHash("t1"));
    assert.match(prizeDrawGenesisHash("t1"), /^[0-9a-f]{64}$/);
  });
});

describe("prizeLogHash", () => {
  it("muda quando qualquer campo muda", () => {
    const base = {...drawn(), index: 1, prevHash: "g"};
    const h = prizeLogHash(base);
    assert.notEqual(h, prizeLogHash({...base, uid: "u2"}));
    assert.notEqual(h, prizeLogHash({...base, prizeId: "p2"}));
    assert.notEqual(h, prizeLogHash({...base, awardIndex: 1}));
    assert.notEqual(h, prizeLogHash({...base, eligibleCount: 11}));
    assert.notEqual(h, prizeLogHash({...base, kind: "absent"}));
    assert.notEqual(h, prizeLogHash({...base, at: at(1_700_000_000_001)}));
    assert.notEqual(h, prizeLogHash({...base, index: 2}));
    assert.notEqual(h, prizeLogHash({...base, prevHash: "x"}));
  });

  it("null não colide com string vazia", () => {
    const base = {...drawn(), index: 1, prevHash: "g"};
    assert.notEqual(prizeLogHash({...base, uid: null}), prizeLogHash({...base, uid: ""}));
  });
});

describe("appendPrizeLog / verifyPrizeLogChain", () => {
  const genesis = prizeDrawGenesisHash("t1");

  it("encadeia a partir do genesis com índice 1-based, sem mutar a cadeia", () => {
    const chain: ReturnType<typeof appendPrizeLog>[] = [];
    const first = appendPrizeLog(chain, genesis, {...drawn(), kind: "started", prizeId: null, awardIndex: null, uid: null, eligibleCount: null});
    assert.equal(chain.length, 0);
    assert.equal(first.index, 1);
    const second = appendPrizeLog([first], genesis, drawn());
    assert.equal(second.index, 2);
    assert.deepEqual(verifyPrizeLogChain(genesis, [first, second]), {ok: true});
  });

  it("detecta adulteração, reordenação e remoção", () => {
    const a = appendPrizeLog([], genesis, drawn());
    const b = appendPrizeLog([a], genesis, drawn({uid: "u2", awardIndex: 1}));
    const c = appendPrizeLog([a, b], genesis, drawn({kind: "delivered", eligibleCount: null}));
    assert.deepEqual(verifyPrizeLogChain(genesis, [a, {...b, uid: "u9"}, c]), {ok: false, brokenAt: 2});
    assert.deepEqual(verifyPrizeLogChain(genesis, [b, a, c]), {ok: false, brokenAt: 1});
    assert.deepEqual(verifyPrizeLogChain(genesis, [a, c]), {ok: false, brokenAt: 2});
    assert.deepEqual(verifyPrizeLogChain(prizeDrawGenesisHash("t2"), [a, b, c]), {ok: false, brokenAt: 1});
  });
});
