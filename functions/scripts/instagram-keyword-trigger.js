/* eslint-disable */
/**
 * Cadastra os gatilhos do Comentário → DM no Instagram
 * (`instagramKeywordTriggers/{id}`, lidos por `instagramWebhook`).
 *
 * Quem comentar uma das palavras-chave recebe UMA DM com a mensagem do gatilho
 * (uma por comentário e uma por pessoa em cada gatilho). Setup completo em
 * `docs/instagram-comment-dm.md`.
 *
 * Pré-requisitos (credenciais admin):
 *   gcloud auth application-default login
 *
 * Uso (na pasta functions/):
 *   # Gatilho de um torneio, valendo em todos os posts (dry-run):
 *   node scripts/instagram-keyword-trigger.js --project <id> --tournament <tournamentId> --keywords INSCREVER
 *   # Só num post, com texto próprio, e gravando:
 *   node scripts/instagram-keyword-trigger.js --project <id> --tournament <tId> --keywords "INSCREVER,QUERO" \
 *     --media 18012345678901234 --message "Bora! Inscrição do {torneio}: {link}" --yes
 *   # Listar gatilhos / desligar um:
 *   node scripts/instagram-keyword-trigger.js --project <id> --list
 *   node scripts/instagram-keyword-trigger.js --project <id> --id <triggerId> --deactivate --yes
 *   # Ids dos posts recentes da conta (lê o IG_ACCESS_TOKEN do Secret Manager):
 *   node scripts/instagram-keyword-trigger.js --project <id> --list-media
 *
 * Sem --yes é DRY-RUN.
 *
 * Flags:
 *   --id <id>          id do gatilho (padrão: torneio-<tournamentId>)
 *   --keywords <a,b>   palavras-chave; caixa e acento não importam
 *   --tournament <id>  torneio do link; o nome entra em {torneio}
 *   --link <url>       link no lugar do padrão (página pública do torneio no site)
 *   --media <a,b>      ids dos posts; sem isso vale para todos
 *   --message <texto>  texto da DM; aceita {torneio} e {link}; até 1000 bytes
 */

const admin = require("firebase-admin");

const COLLECTION = "instagramKeywordTriggers";
const SITE_URL = "https://nexago.com.br";
const MAX_MESSAGE_BYTES = 1000;
const IG_GRAPH = "https://graph.instagram.com/v27.0";
const DEFAULT_MESSAGE = "Oi! 👋 Aqui está o link para se inscrever no {torneio}: {link}";

function argValue(flag) {
  const i = process.argv.indexOf(flag);
  return i >= 0 && i + 1 < process.argv.length ? process.argv[i + 1] : undefined;
}
const has = (flag) => process.argv.includes(flag);
const list = (raw) => (raw ? raw.split(",").map((s) => s.trim()).filter(Boolean) : []);

const APPLY = has("--yes");
const projectId = argValue("--project") || process.env.GCLOUD_PROJECT || process.env.GOOGLE_CLOUD_PROJECT;
if (!projectId) {
  console.error("Informe o projeto: --project <projectId> (ou GCLOUD_PROJECT).");
  process.exit(1);
}
admin.initializeApp({projectId});
const db = admin.firestore();

/** Igual ao `slugify`/`toSlugId` do site (frontend/projects/site/src/lib/slug.ts). */
function slugify(input) {
  return input
    .normalize("NFD")
    .replace(/[̀-ͯ]/g, "")
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, "-")
    .replace(/^-+|-+$/g, "")
    .slice(0, 60)
    .replace(/-+$/g, "");
}
function toSlugId(name, id) {
  const slug = slugify(name);
  return slug ? `${slug}-${id}` : id;
}

function fail(message) {
  console.error(`\n✖ ${message}`);
  process.exit(1);
}

async function listTriggers() {
  const snap = await db.collection(COLLECTION).get();
  if (snap.empty) return console.log("Nenhum gatilho cadastrado.");
  for (const doc of snap.docs) {
    const t = doc.data();
    const recipients = await doc.ref.collection("recipients").count().get();
    console.log(`\n• ${doc.id} ${t.active ? "(ativo)" : "(desligado)"}`);
    console.log(`  palavras: ${(t.keywords || []).join(", ")}`);
    console.log(`  posts: ${(t.mediaIds || []).length ? t.mediaIds.join(", ") : "todos"}`);
    console.log(`  torneio: ${t.tournamentId || "-"}  ·  DMs enviadas/na fila: ${recipients.data().count}`);
    console.log(`  mensagem: ${t.message}`);
  }
}

async function listMedia() {
  const {SecretManagerServiceClient} = require("@google-cloud/secret-manager");
  const [version] = await new SecretManagerServiceClient().accessSecretVersion({
    name: `projects/${projectId}/secrets/IG_ACCESS_TOKEN/versions/latest`,
  });
  const token = version.payload.data.toString().trim();
  const url = `${IG_GRAPH}/me/media?fields=id,caption,permalink,timestamp&limit=25`;
  const res = await fetch(url, {headers: {Authorization: `Bearer ${token}`}});
  const body = await res.json();
  if (!res.ok) fail(`Graph API: HTTP ${res.status} ${body?.error?.message || ""}`);
  for (const m of body.data || []) {
    const caption = (m.caption || "").replace(/\s+/g, " ").slice(0, 60);
    console.log(`${m.id}  ${m.timestamp?.slice(0, 10)}  ${m.permalink}  ${caption}`);
  }
}

async function deactivate(id) {
  const ref = db.collection(COLLECTION).doc(id);
  if (!(await ref.get()).exists) fail(`Gatilho ${id} não existe.`);
  console.log(`Desligar ${id}.`);
  if (!APPLY) return console.log("\nDRY-RUN: nada gravado. Rode com --yes.");
  await ref.update({active: false, updatedAt: admin.firestore.FieldValue.serverTimestamp()});
  console.log("✔ Desligado.");
}

async function upsert() {
  const keywords = list(argValue("--keywords"));
  const tournamentId = argValue("--tournament") || null;
  const id = argValue("--id") || (tournamentId ? `torneio-${tournamentId}` : null);
  if (!id || !/^[A-Za-z0-9_-]+$/.test(id)) fail("Informe --id (letras, números, - e _) ou --tournament.");
  if (keywords.length === 0) fail("Informe --keywords.");

  let tournamentName = "";
  if (tournamentId) {
    const snap = await db.doc(`tournaments/${tournamentId}`).get();
    if (!snap.exists) fail(`Torneio ${tournamentId} não existe em ${projectId}.`);
    tournamentName = String(snap.data().name || "").trim();
  }
  const link = argValue("--link") || (tournamentId ? `${SITE_URL}/torneios/${toSlugId(tournamentName, tournamentId)}` : "");
  if (link && !link.startsWith("https://")) fail("O link precisa começar com https://.");
  const template = argValue("--message") || DEFAULT_MESSAGE;
  if (template.includes("{link}") && !link) fail("A mensagem usa {link}: informe --tournament ou --link.");
  if (template.includes("{torneio}") && !tournamentName) fail("A mensagem usa {torneio}: informe --tournament.");
  const message = template.split("{torneio}").join(tournamentName).split("{link}").join(link).trim();
  const bytes = Buffer.byteLength(message, "utf8");
  if (bytes > MAX_MESSAGE_BYTES) fail(`A mensagem tem ${bytes} bytes; a Meta aceita até ${MAX_MESSAGE_BYTES}.`);

  const ref = db.collection(COLLECTION).doc(id);
  const exists = (await ref.get()).exists;
  const data = {
    active: true,
    keywords,
    mediaIds: list(argValue("--media")),
    message,
    tournamentId,
    updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    ...(exists ? {} : {createdAt: admin.firestore.FieldValue.serverTimestamp()}),
  };
  console.log(`${exists ? "Atualizar" : "Criar"} ${COLLECTION}/${id} em ${projectId}:`);
  console.log(`  palavras: ${keywords.join(", ")}`);
  console.log(`  posts: ${data.mediaIds.length ? data.mediaIds.join(", ") : "todos"}`);
  console.log(`  mensagem (${bytes} bytes): ${message}`);
  if (!APPLY) return console.log("\nDRY-RUN: nada gravado. Rode com --yes.");
  await ref.set(data, {merge: true});
  console.log("✔ Gravado. O webhook passa a usar em até 1 minuto.");
}

async function main() {
  if (has("--list")) return listTriggers();
  if (has("--list-media")) return listMedia();
  if (has("--deactivate")) return deactivate(argValue("--id") || fail("Informe --id."));
  return upsert();
}

main().catch((e) => fail(e.message || String(e)));
