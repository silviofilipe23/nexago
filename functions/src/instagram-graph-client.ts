import {SecretManagerServiceClient} from "@google-cloud/secret-manager";
import {
  IG_GRAPH_HOST,
  buildPrivateReplyRequest,
  classifySendError,
} from "./instagram-comment-dm-model";
import type {SendPrivateReply, SendResult} from "./instagram-comment-dm-store";

/**
 * Rede do Comentário → DM: Graph API do Instagram e o token no Secret Manager.
 *
 * O token de acesso (`IG_ACCESS_TOKEN`) é lido em tempo de execução, e não por
 * `defineSecret`: este último fixa a versão quando a instância sobe, e a
 * renovação mensal (`rotateInstagramAccessToken`) grava uma versão nova.
 */

export const IG_ACCESS_TOKEN_SECRET = "IG_ACCESS_TOKEN";
const TOKEN_CACHE_MS = 5 * 60 * 1000;
/** A atual e a anterior ficam habilitadas; a anterior é o plano B se a nova falhar. */
const ENABLED_VERSIONS_TO_KEEP = 2;
const REDACTED = "[token]";
/** `SecretVersion.State.ENABLED` quando o enum chega como número. */
const ENABLED_STATE_NUMBER = 1;

type FetchFn = (url: string, init?: RequestInit) => Promise<Response>;

interface SecretVersionInfo {
  name?: string | null;
  state?: string | number | null;
}

let secretManager: SecretManagerServiceClient | null = null;
function secrets(): SecretManagerServiceClient {
  // Preguiçoso: carregar o módulo (testes, inventário de endpoints) não cria cliente.
  secretManager ??= new SecretManagerServiceClient();
  return secretManager;
}

function secretPath(): string {
  return `projects/${process.env.GCLOUD_PROJECT ?? ""}/secrets/${IG_ACCESS_TOKEN_SECRET}`;
}

let cachedToken: {value: string; expiresAtMs: number} | null = null;

export async function readInstagramAccessToken(nowMs: number = Date.now()): Promise<string> {
  if (cachedToken && cachedToken.expiresAtMs > nowMs) return cachedToken.value;
  const [version] = await secrets().accessSecretVersion({name: `${secretPath()}/versions/latest`});
  const value = version.payload?.data?.toString().trim();
  if (!value) throw new Error("IG_ACCESS_TOKEN vazio no Secret Manager");
  cachedToken = {value, expiresAtMs: nowMs + TOKEN_CACHE_MS};
  return value;
}

function errorMessage(error: unknown): string {
  return error instanceof Error ? error.message : String(error);
}

function redact(text: string, token: string): string {
  return token ? text.split(token).join(REDACTED) : text;
}

async function readJson(response: Response): Promise<unknown> {
  try {
    return await response.json();
  } catch {
    return null;
  }
}

function graphError(body: unknown): {code: number | null; message: string} {
  const error = (body as {error?: {code?: unknown; message?: unknown}} | null)?.error;
  return {
    code: typeof error?.code === "number" ? error.code : null,
    message: typeof error?.message === "string" ? error.message : "erro sem mensagem",
  };
}

export function createPrivateReplySender(deps: {
  readToken: () => Promise<string>;
  fetchFn: FetchFn;
}): SendPrivateReply {
  return async ({igAccountId, commentId, message}): Promise<SendResult> => {
    let token = "";
    try {
      token = await deps.readToken();
      const request = buildPrivateReplyRequest(igAccountId, commentId, message, token);
      const response = await deps.fetchFn(request.url, request.init);
      const body = await readJson(response);
      if (response.ok) {
        const messageId = (body as {message_id?: unknown} | null)?.message_id;
        return {ok: true, messageId: typeof messageId === "string" ? messageId : null};
      }
      const {code, message: detail} = graphError(body);
      return {ok: false, kind: classifySendError(response.status, body), code, message: redact(detail, token)};
    } catch (error) {
      // Rede ou Secret Manager fora do ar: passageiro.
      return {ok: false, kind: "retry", code: null, message: redact(errorMessage(error), token)};
    }
  };
}

export const sendPrivateReply: SendPrivateReply = createPrivateReplySender({
  readToken: () => readInstagramAccessToken(),
  fetchFn: (url, init) => fetch(url, init),
});

export function buildRefreshTokenUrl(accessToken: string): string {
  const url = new URL(`${IG_GRAPH_HOST}/refresh_access_token`);
  url.searchParams.set("grant_type", "ig_refresh_token");
  url.searchParams.set("access_token", accessToken);
  return url.toString();
}

function versionNumber(name: string): number {
  return Number(name.slice(name.lastIndexOf("/") + 1)) || 0;
}

/** Versões habilitadas além das `ENABLED_VERSIONS_TO_KEEP` mais novas. */
export function versionsToDisable(versions: readonly SecretVersionInfo[]): string[] {
  return versions
    .filter((v) => (v.state === "ENABLED" || v.state === ENABLED_STATE_NUMBER) && typeof v.name === "string")
    .map((v) => v.name as string)
    .sort((a, b) => versionNumber(b) - versionNumber(a))
    .slice(ENABLED_VERSIONS_TO_KEEP);
}

/**
 * Troca o token de 60 dias por um novo (a Meta exige que ele tenha ao menos
 * 24h) e grava como versão nova do secret. Devolve a validade em segundos.
 */
export async function rotateInstagramAccessToken(): Promise<number> {
  cachedToken = null;
  const current = await readInstagramAccessToken();
  const response = await fetch(buildRefreshTokenUrl(current));
  const body = await readJson(response) as {access_token?: unknown; expires_in?: unknown} | null;
  const next = typeof body?.access_token === "string" ? body.access_token : "";
  if (!response.ok || !next) {
    throw new Error(`refresh do token do Instagram falhou: HTTP ${response.status} ${redact(graphError(body).message, current)}`);
  }
  await secrets().addSecretVersion({parent: secretPath(), payload: {data: Buffer.from(next, "utf8")}});
  cachedToken = null;
  const [versions] = await secrets().listSecretVersions({parent: secretPath()});
  for (const name of versionsToDisable(versions)) {
    await secrets().disableSecretVersion({name});
  }
  return typeof body?.expires_in === "number" ? body.expires_in : 0;
}
