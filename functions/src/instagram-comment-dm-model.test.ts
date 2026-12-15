import {describe, it} from "node:test";
import assert from "node:assert/strict";
import {createHmac} from "node:crypto";
import {
  MAX_MESSAGE_BYTES,
  PRIVATE_REPLY_WINDOW_MS,
  buildPrivateReplyRequest,
  classifySendError,
  commentMatchesKeyword,
  findMatchingTrigger,
  normalizeForMatch,
  parseCommentEvents,
  parseKeywordTrigger,
  replyDeadlineMs,
  verifyMetaSignature,
  verifyWebhookChallenge,
  type IgCommentEvent,
  type KeywordTrigger,
} from "./instagram-comment-dm-model";

const APP_SECRET = "segredo-do-app";
const sign = (body: string, secret = APP_SECRET) =>
  `sha256=${createHmac("sha256", secret).update(body).digest("hex")}`;

describe("verifyMetaSignature", () => {
  const body = JSON.stringify({object: "instagram", entry: []});

  it("aceita a assinatura HMAC-SHA256 do corpo bruto com o app secret", () => {
    assert.equal(verifyMetaSignature(Buffer.from(body), sign(body), APP_SECRET), true);
  });

  it("recusa assinatura feita com outro segredo", () => {
    assert.equal(verifyMetaSignature(Buffer.from(body), sign(body, "outro"), APP_SECRET), false);
  });

  it("recusa corpo alterado depois de assinado", () => {
    assert.equal(verifyMetaSignature(Buffer.from(`${body} `), sign(body), APP_SECRET), false);
  });

  it("recusa cabeçalho ausente, sem prefixo ou com tamanho errado", () => {
    assert.equal(verifyMetaSignature(Buffer.from(body), undefined, APP_SECRET), false);
    assert.equal(verifyMetaSignature(Buffer.from(body), sign(body).slice(7), APP_SECRET), false);
    assert.equal(verifyMetaSignature(Buffer.from(body), "sha256=abc", APP_SECRET), false);
  });

  it("recusa tudo quando o app secret não está configurado", () => {
    assert.equal(verifyMetaSignature(Buffer.from(body), sign(body, ""), ""), false);
  });
});

describe("verifyWebhookChallenge", () => {
  it("devolve o challenge quando o modo é subscribe e o token confere", () => {
    const query = {"hub.mode": "subscribe", "hub.verify_token": "tk", "hub.challenge": "1158201444"};
    assert.equal(verifyWebhookChallenge(query, "tk"), "1158201444");
  });

  it("recusa token errado, modo errado, challenge ausente ou token esperado vazio", () => {
    assert.equal(verifyWebhookChallenge({"hub.mode": "subscribe", "hub.verify_token": "x", "hub.challenge": "1"}, "tk"), null);
    assert.equal(verifyWebhookChallenge({"hub.mode": "unsubscribe", "hub.verify_token": "tk", "hub.challenge": "1"}, "tk"), null);
    assert.equal(verifyWebhookChallenge({"hub.mode": "subscribe", "hub.verify_token": "tk"}, "tk"), null);
    assert.equal(verifyWebhookChallenge({"hub.mode": "subscribe", "hub.verify_token": "", "hub.challenge": "1"}, ""), null);
  });
});

describe("parseCommentEvents", () => {
  const payload = (value: Record<string, unknown>, extra: Record<string, unknown> = {}) => ({
    object: "instagram",
    entry: [{id: "17841400000000001", time: 1765800000, changes: [{field: "comments", value}], ...extra}],
  });
  const value = {
    from: {id: "232323", username: "atleta.teste"},
    comment_id: "17865799348089039",
    text: "Quero INSCREVER!",
    media: {id: "123123", media_product_type: "FEED"},
  };

  it("lê o comentário no formato com `comment_id`", () => {
    const [event] = parseCommentEvents(payload(value));
    assert.deepEqual(event, {
      igAccountId: "17841400000000001",
      commentId: "17865799348089039",
      mediaId: "123123",
      fromId: "232323",
      fromUsername: "atleta.teste",
      text: "Quero INSCREVER!",
      parentId: null,
      eventAtMs: 1765800000 * 1000,
    });
  });

  it("aceita o id do comentário em `id` (o outro formato do exemplo da Meta)", () => {
    const {comment_id: commentId, ...rest} = value;
    const [event] = parseCommentEvents(payload({...rest, id: commentId, parent_id: "999"}));
    assert.equal(event.commentId, "17865799348089039");
    assert.equal(event.parentId, "999");
  });

  it("aceita `time` já em milissegundos", () => {
    const [event] = parseCommentEvents({
      object: "instagram",
      entry: [{id: "1", time: 1765800000123, changes: [{field: "comments", value}]}],
    });
    assert.equal(event.eventAtMs, 1765800000123);
  });

  it("ignora outros objetos, outros campos (live_comments, mentions) e comentário sem texto", () => {
    assert.deepEqual(parseCommentEvents({object: "page", entry: []}), []);
    const live = {object: "instagram", entry: [{id: "1", time: 1, changes: [{field: "live_comments", value}]}]};
    assert.deepEqual(parseCommentEvents(live), []);
    const {text: _ignored, ...noText} = value;
    assert.deepEqual(parseCommentEvents(payload(noText)), []);
  });

  it("ignora ids com caracteres que não servem de id de documento", () => {
    assert.deepEqual(parseCommentEvents(payload({...value, comment_id: "a/b"})), []);
    assert.deepEqual(parseCommentEvents(payload({...value, from: {id: "../x"}})), []);
  });

  it("não quebra com lixo", () => {
    assert.deepEqual(parseCommentEvents(null), []);
    assert.deepEqual(parseCommentEvents({object: "instagram", entry: "x"}), []);
    assert.deepEqual(parseCommentEvents({object: "instagram", entry: [{changes: [null, 1]}]}), []);
  });
});

describe("palavra-chave", () => {
  it("normaliza acento, caixa e espaços", () => {
    assert.equal(normalizeForMatch("  Inscrevêr  já "), "INSCREVER JA");
  });

  it("casa a palavra inteira, ignorando caixa, acento e pontuação", () => {
    assert.equal(commentMatchesKeyword("inscrever", "INSCREVER"), true);
    assert.equal(commentMatchesKeyword("Quero me INSCREVER!!", "inscrever"), true);
    assert.equal(commentMatchesKeyword("Inscrevêr 🔥", "INSCREVER"), true);
    assert.equal(commentMatchesKeyword("@nexago inscrever", "INSCREVER"), true);
  });

  it("não casa pedaço de palavra", () => {
    assert.equal(commentMatchesKeyword("reinscrever", "INSCREVER"), false);
    assert.equal(commentMatchesKeyword("inscreverei", "INSCREVER"), false);
  });

  it("casa palavra-chave com mais de uma palavra em sequência", () => {
    assert.equal(commentMatchesKeyword("eu QUERO jogar!", "quero jogar"), true);
    assert.equal(commentMatchesKeyword("jogar quero", "quero jogar"), false);
  });

  it("palavra-chave vazia não casa nada", () => {
    assert.equal(commentMatchesKeyword("qualquer coisa", "  "), false);
  });
});

describe("parseKeywordTrigger", () => {
  const valid = {
    active: true,
    keywords: ["INSCREVER", " quero "],
    mediaIds: ["123"],
    message: "Oi! Inscrição: https://nexago.com.br/torneios/x",
    tournamentId: "t1",
  };

  it("lê um gatilho válido e normaliza as palavras-chave", () => {
    assert.deepEqual(parseKeywordTrigger("g1", valid), {
      id: "g1",
      active: true,
      keywords: ["INSCREVER", "QUERO"],
      mediaIds: ["123"],
      message: valid.message,
      tournamentId: "t1",
    });
  });

  it("sem mediaIds vale para todos os posts; tournamentId é opcional", () => {
    const parsed = parseKeywordTrigger("g1", {active: true, keywords: ["A"], message: "oi"});
    assert.deepEqual(parsed?.mediaIds, []);
    assert.equal(parsed?.tournamentId, null);
  });

  it("recusa gatilho sem palavra-chave, sem mensagem ou com mensagem acima de 1000 bytes", () => {
    assert.equal(parseKeywordTrigger("g", {...valid, keywords: []}), null);
    assert.equal(parseKeywordTrigger("g", {...valid, keywords: ["  "]}), null);
    assert.equal(parseKeywordTrigger("g", {...valid, message: " "}), null);
    // "é" ocupa 2 bytes em UTF-8: 501 deles passam de 1000 bytes com só 501 caracteres.
    assert.equal(parseKeywordTrigger("g", {...valid, message: "é".repeat(501)}), null);
    assert.ok(parseKeywordTrigger("g", {...valid, message: "é".repeat(500)}));
    assert.equal(MAX_MESSAGE_BYTES, 1000);
  });

  it("recusa lixo", () => {
    assert.equal(parseKeywordTrigger("g", undefined), null);
    assert.equal(parseKeywordTrigger("g", {...valid, active: "sim"}), null);
  });
});

describe("findMatchingTrigger", () => {
  const event: IgCommentEvent = {
    igAccountId: "acc",
    commentId: "c1",
    mediaId: "post-a",
    fromId: "u1",
    fromUsername: "u",
    text: "quero INSCREVER",
    parentId: null,
    eventAtMs: 0,
  };
  const trigger = (over: Partial<KeywordTrigger>): KeywordTrigger => ({
    id: "g",
    active: true,
    keywords: ["INSCREVER"],
    mediaIds: [],
    message: "m",
    tournamentId: null,
    ...over,
  });

  it("prefere o gatilho do post ao gatilho geral", () => {
    const geral = trigger({id: "geral"});
    const doPost = trigger({id: "post", mediaIds: ["post-a"]});
    assert.equal(findMatchingTrigger(event, [geral, doPost])?.id, "post");
  });

  it("usa o gatilho geral quando nenhum é do post", () => {
    const outroPost = trigger({id: "outro", mediaIds: ["post-b"]});
    const geral = trigger({id: "geral"});
    assert.equal(findMatchingTrigger(event, [outroPost, geral])?.id, "geral");
  });

  it("ignora gatilho inativo e palavra que não aparece", () => {
    assert.equal(findMatchingTrigger(event, [trigger({active: false})]), null);
    assert.equal(findMatchingTrigger(event, [trigger({keywords: ["LINK"]})]), null);
  });

  it("nunca responde à própria conta", () => {
    assert.equal(findMatchingTrigger({...event, fromId: "acc"}, [trigger({})]), null);
  });
});

describe("prazo e envio", () => {
  it("o prazo é 7 dias depois do comentário, com 1h de folga", () => {
    assert.equal(PRIVATE_REPLY_WINDOW_MS, 7 * 24 * 60 * 60 * 1000);
    assert.equal(replyDeadlineMs(0), PRIVATE_REPLY_WINDOW_MS - 60 * 60 * 1000);
  });

  it("monta o POST de private reply na Graph API do Instagram", () => {
    const req = buildPrivateReplyRequest("acc", "c1", "oi", "tok");
    assert.equal(req.url, "https://graph.instagram.com/v27.0/acc/messages");
    assert.equal(req.init.method, "POST");
    assert.deepEqual(JSON.parse(String(req.init.body)), {recipient: {comment_id: "c1"}, message: {text: "oi"}});
    const headers = req.init.headers as Record<string, string>;
    assert.equal(headers.Authorization, "Bearer tok");
    assert.equal(headers["Content-Type"], "application/json");
  });

  it("classifica erro passageiro (5xx, limite de uso, is_transient) para tentar de novo", () => {
    assert.equal(classifySendError(503, {}), "retry");
    assert.equal(classifySendError(400, {error: {code: 4}}), "retry");
    assert.equal(classifySendError(400, {error: {code: 613}}), "retry");
    assert.equal(classifySendError(400, {error: {code: 100, is_transient: true}}), "retry");
  });

  it("classifica o resto como permanente (comentário já respondido, token inválido...)", () => {
    assert.equal(classifySendError(400, {error: {code: 100}}), "permanent");
    assert.equal(classifySendError(401, {error: {code: 190}}), "permanent");
    assert.equal(classifySendError(400, "lixo"), "permanent");
  });
});
