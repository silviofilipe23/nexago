import {describe, it} from "node:test";
import assert from "node:assert/strict";
import {
  buildRefreshTokenUrl,
  createPrivateReplySender,
  versionsToDisable,
} from "./instagram-graph-client";

const input = {igAccountId: "acc", commentId: "c1", message: "oi"};

function jsonResponse(status: number, body: unknown): Response {
  return new Response(JSON.stringify(body), {status, headers: {"Content-Type": "application/json"}});
}

describe("createPrivateReplySender", () => {
  it("lê o token, chama a Graph API e devolve o id da mensagem", async () => {
    const calls: Array<{url: string; init: RequestInit}> = [];
    const send = createPrivateReplySender({
      readToken: async () => "tok",
      fetchFn: async (url, init) => {
        calls.push({url: String(url), init: init ?? {}});
        return jsonResponse(200, {recipient_id: "u1", message_id: "m1"});
      },
    });
    assert.deepEqual(await send(input), {ok: true, messageId: "m1"});
    assert.equal(calls[0].url, "https://graph.instagram.com/v27.0/acc/messages");
    assert.equal((calls[0].init.headers as Record<string, string>).Authorization, "Bearer tok");
  });

  it("erro da Graph API vira resultado classificado, com código e mensagem", async () => {
    const send = createPrivateReplySender({
      readToken: async () => "tok",
      fetchFn: async () => jsonResponse(400, {error: {code: 100, message: "Invalid parameter"}}),
    });
    assert.deepEqual(await send(input), {ok: false, kind: "permanent", code: 100, message: "Invalid parameter"});
  });

  it("limite de uso e falha de rede pedem nova tentativa", async () => {
    const limited = createPrivateReplySender({
      readToken: async () => "tok",
      fetchFn: async () => jsonResponse(400, {error: {code: 4, message: "rate"}}),
    });
    assert.equal((await limited(input)).ok, false);
    assert.equal((await limited(input) as {kind: string}).kind, "retry");

    const offline = createPrivateReplySender({
      readToken: async () => "tok",
      fetchFn: async () => {
        throw new Error("ECONNRESET");
      },
    });
    assert.deepEqual(await offline(input), {ok: false, kind: "retry", code: null, message: "ECONNRESET"});
  });

  it("nunca põe o token na mensagem de erro guardada", async () => {
    const send = createPrivateReplySender({
      readToken: async () => "tok-secreto",
      fetchFn: async () => {
        throw new Error("falhou chamando ?access_token=tok-secreto");
      },
    });
    const result = await send(input);
    assert.ok(!JSON.stringify(result).includes("tok-secreto"));
  });
});

describe("renovação do token", () => {
  it("monta a URL de refresh da Instagram Login", () => {
    const url = new URL(buildRefreshTokenUrl("abc"));
    assert.equal(`${url.origin}${url.pathname}`, "https://graph.instagram.com/refresh_access_token");
    assert.equal(url.searchParams.get("grant_type"), "ig_refresh_token");
    assert.equal(url.searchParams.get("access_token"), "abc");
  });

  it("desliga as versões habilitadas mais antigas, mantendo as 2 mais novas", () => {
    const v = (n: number, state = "ENABLED") => ({name: `projects/p/secrets/IG_ACCESS_TOKEN/versions/${n}`, state});
    const names = versionsToDisable([v(1), v(4), v(2, "DISABLED"), v(3), v(5)]);
    assert.deepEqual(names, [
      "projects/p/secrets/IG_ACCESS_TOKEN/versions/3",
      "projects/p/secrets/IG_ACCESS_TOKEN/versions/1",
    ]);
    assert.deepEqual(versionsToDisable([v(1), v(2)]), []);
  });
});
