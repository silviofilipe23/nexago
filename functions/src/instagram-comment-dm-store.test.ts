import {describe, it} from "node:test";
import assert from "node:assert/strict";
import type {Firestore} from "firebase-admin/firestore";
import {FakeFirestore} from "./fake-firestore.test-helper";
import {PRIVATE_REPLY_WINDOW_MS, type IgCommentEvent, type KeywordTrigger} from "./instagram-comment-dm-model";
import {
  RetryableSendError,
  enqueueCommentReply,
  loadActiveTriggers,
  processCommentReply,
  type SendPrivateReply,
} from "./instagram-comment-dm-store";

const NOW = Date.UTC(2026, 11, 15, 12);

const event = (over: Partial<IgCommentEvent> = {}): IgCommentEvent => ({
  igAccountId: "acc",
  commentId: "c1",
  mediaId: "post-a",
  fromId: "u1",
  fromUsername: "atleta",
  text: "INSCREVER",
  parentId: null,
  eventAtMs: NOW,
  ...over,
});

const trigger: KeywordTrigger = {
  id: "g1",
  active: true,
  keywords: ["INSCREVER"],
  mediaIds: [],
  message: "Link: https://nexago.com.br/torneios/x",
  tournamentId: "t1",
};

function setup() {
  const fake = new FakeFirestore();
  return {fake, db: fake as unknown as Firestore};
}

async function readDoc(db: Firestore, path: string) {
  return (await db.doc(path).get()).data();
}

describe("loadActiveTriggers", () => {
  it("devolve só os gatilhos ativos e válidos", async () => {
    const {fake, db} = setup();
    fake.seedDoc("instagramKeywordTriggers/g1", {active: true, keywords: ["A"], message: "oi"});
    fake.seedDoc("instagramKeywordTriggers/g2", {active: false, keywords: ["A"], message: "oi"});
    fake.seedDoc("instagramKeywordTriggers/g3", {active: true, keywords: [], message: "oi"});
    const triggers = await loadActiveTriggers(db);
    assert.deepEqual(triggers.map((t) => t.id), ["g1"]);
  });
});

describe("enqueueCommentReply", () => {
  it("cria o pedido pendente com o prazo da Meta e marca o destinatário", async () => {
    const {db} = setup();
    assert.equal(await enqueueCommentReply(db, event(), trigger, NOW), "queued");
    const reply = await readDoc(db, "instagramCommentReplies/c1");
    assert.equal(reply?.status, "pending");
    assert.equal(reply?.triggerId, "g1");
    assert.equal(reply?.tournamentId, "t1");
    assert.equal(reply?.igAccountId, "acc");
    assert.equal(reply?.fromId, "u1");
    assert.equal(reply?.message, trigger.message);
    assert.equal(reply?.deadlineAt.toMillis(), NOW + PRIVATE_REPLY_WINDOW_MS - 60 * 60 * 1000);
    const marker = await readDoc(db, "instagramKeywordTriggers/g1/recipients/u1");
    assert.equal(marker?.commentId, "c1");
  });

  it("o mesmo comentário reenviado pela Meta não gera segundo pedido", async () => {
    const {db} = setup();
    await enqueueCommentReply(db, event(), trigger, NOW);
    assert.equal(await enqueueCommentReply(db, event(), trigger, NOW + 1000), "duplicate_comment");
  });

  it("segundo comentário da mesma pessoa no mesmo gatilho fica registrado, mas não manda DM", async () => {
    const {db} = setup();
    await enqueueCommentReply(db, event(), trigger, NOW);
    const outcome = await enqueueCommentReply(db, event({commentId: "c2"}), trigger, NOW);
    assert.equal(outcome, "already_sent_to_user");
    const reply = await readDoc(db, "instagramCommentReplies/c2");
    assert.equal(reply?.status, "skipped");
    assert.equal(reply?.reason, "already_sent_to_user");
  });

  it("a mesma pessoa em outro gatilho recebe", async () => {
    const {db} = setup();
    await enqueueCommentReply(db, event(), trigger, NOW);
    const outro = {...trigger, id: "g2"};
    assert.equal(await enqueueCommentReply(db, event({commentId: "c2"}), outro, NOW), "queued");
  });
});

describe("processCommentReply", () => {
  async function queued() {
    const {db} = setup();
    await enqueueCommentReply(db, event(), trigger, NOW);
    return db;
  }

  it("envia a private reply e marca como enviada", async () => {
    const db = await queued();
    const calls: unknown[] = [];
    const send: SendPrivateReply = async (input) => {
      calls.push(input);
      return {ok: true, messageId: "m1"};
    };
    assert.equal(await processCommentReply(db, "c1", {send, nowMs: NOW + 1000}), "sent");
    assert.deepEqual(calls, [{igAccountId: "acc", commentId: "c1", message: trigger.message}]);
    const reply = await readDoc(db, "instagramCommentReplies/c1");
    assert.equal(reply?.status, "sent");
    assert.equal(reply?.messageId, "m1");
    assert.equal(reply?.sentAt.toMillis(), NOW + 1000);
  });

  it("não envia o que não está pendente (já enviado, pulado ou inexistente)", async () => {
    const db = await queued();
    let sends = 0;
    const send: SendPrivateReply = async () => {
      sends += 1;
      return {ok: true, messageId: "m"};
    };
    await processCommentReply(db, "c1", {send, nowMs: NOW});
    assert.equal(await processCommentReply(db, "c1", {send, nowMs: NOW}), "ignored");
    assert.equal(await processCommentReply(db, "nao-existe", {send, nowMs: NOW}), "ignored");
    assert.equal(sends, 1);
  });

  it("depois do prazo não envia, marca expirado e libera a pessoa para um novo comentário", async () => {
    const db = await queued();
    const send: SendPrivateReply = async () => assert.fail("não deveria enviar");
    const late = NOW + PRIVATE_REPLY_WINDOW_MS;
    assert.equal(await processCommentReply(db, "c1", {send, nowMs: late}), "expired");
    assert.equal((await readDoc(db, "instagramCommentReplies/c1"))?.status, "expired");
    assert.equal(await readDoc(db, "instagramKeywordTriggers/g1/recipients/u1"), undefined);
  });

  it("erro permanente marca falha, guarda o erro e libera a pessoa", async () => {
    const db = await queued();
    const send: SendPrivateReply = async () => ({ok: false, kind: "permanent", code: 100, message: "já respondido"});
    assert.equal(await processCommentReply(db, "c1", {send, nowMs: NOW}), "failed");
    const reply = await readDoc(db, "instagramCommentReplies/c1");
    assert.equal(reply?.status, "failed");
    assert.deepEqual(reply?.lastError, {code: 100, message: "já respondido"});
    assert.equal(await readDoc(db, "instagramKeywordTriggers/g1/recipients/u1"), undefined);
  });

  it("erro passageiro conta a tentativa, continua pendente e lança para o gatilho tentar de novo", async () => {
    const db = await queued();
    const send: SendPrivateReply = async () => ({ok: false, kind: "retry", code: 4, message: "limite"});
    await assert.rejects(processCommentReply(db, "c1", {send, nowMs: NOW}), RetryableSendError);
    await assert.rejects(processCommentReply(db, "c1", {send, nowMs: NOW}), RetryableSendError);
    const reply = await readDoc(db, "instagramCommentReplies/c1");
    assert.equal(reply?.status, "pending");
    assert.equal(reply?.attempts, 2);
    assert.deepEqual(reply?.lastError, {code: 4, message: "limite"});
  });
});
