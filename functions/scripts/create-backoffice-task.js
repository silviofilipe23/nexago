/* eslint-disable */
/**
 * Cria um cartão no quadro de tarefas do backoffice (`backofficeTasks`, kanban em
 * /painel/tarefas) pelo Admin SDK, no mesmo formato que o painel grava
 * (`frontend/projects/backoffice/src/app/painel/tarefas/data/tasks.repository.ts`).
 *
 * O cartão entra em "A fazer" (`todo`), no fim da coluna (maior `order` + 1000, como
 * `orderAtEnd`), com `archived: false`. Autor e "quem mexeu por último" são o usuário
 * admin informado; `createdAt`/`updatedAt` usam a hora do servidor.
 *
 * O Admin SDK ignora as rules, então o script repete aqui as validações de
 * `backofficeTaskValid` (firestore.rules) para não gravar um doc que o painel não editaria.
 *
 * Projeto: o backoffice lê `volley-track-dev-4596c` (frontend/shared/firebase/firebase.config.ts),
 * que é a base real (o `default` do .firebaserc, volley-track-2dd3b, não é o do painel).
 *
 * Credencial: ADC do gcloud/Firebase CLI (~/.config/gcloud/application_default_credentials.json)
 * ou GOOGLE_APPLICATION_CREDENTIALS.
 *
 * Uso (na pasta functions/):
 *   node scripts/create-backoffice-task.js --project volley-track-dev-4596c --as-email voce@x.com \
 *     --title "Revisar contrato" [--description "..."] [--priority low|medium|high|urgent] \
 *     [--area produto|comercial|operacao|marketing|financeiro|suporte] [--due 2026-12-20] \
 *     [--check "item 1" --check "item 2"] [--yes]
 *
 * Sem --yes: dry-run, mostra o doc que seria gravado e não grava nada.
 * Com --yes: grava e imprime o id do cartão novo.
 */

const crypto = require("crypto");
const admin = require("firebase-admin");
const {FieldValue} = require("firebase-admin/firestore");

const COLLECTION = "backofficeTasks";
const PRIORITIES = ["low", "medium", "high", "urgent"];
const AREAS = ["produto", "comercial", "operacao", "marketing", "financeiro", "suporte"];
const TITLE_MAX = 200;
const DESCRIPTION_MAX = 4000;
const CHECKLIST_MAX = 50;
const CHECKLIST_TEXT_MAX = 200;
const NAME_MAX = 120;
const ORDER_STEP = 1000;
const DATE_KEY = /^\d{4}-\d{2}-\d{2}$/;

function argValue(flag) {
  const i = process.argv.indexOf(flag);
  return i >= 0 && i + 1 < process.argv.length ? process.argv[i + 1] : undefined;
}

function argValues(flag) {
  const out = [];
  process.argv.forEach((a, i) => {
    if (a === flag && i + 1 < process.argv.length) out.push(process.argv[i + 1]);
  });
  return out;
}

function fail(msg) {
  console.error(msg);
  process.exit(1);
}

const APPLY = process.argv.includes("--yes");
const projectId = argValue("--project");
const asEmail = argValue("--as-email");
const asUid = argValue("--as-uid");

function buildFields() {
  // Mesmo padrão do painel: título vazio vira "Sem título" (taskFromDoc), mas as rules exigem > 0.
  const title = (argValue("--title") ?? "").trim() || "Sem título";
  const description = (argValue("--description") ?? "").trim();
  const priority = argValue("--priority") ?? "medium";
  const area = argValue("--area") ?? "produto";
  const dueDate = argValue("--due") ?? null;
  const checklist = argValues("--check")
    .map((t) => t.trim())
    .filter((t) => t !== "")
    .map((text) => ({id: crypto.randomUUID().slice(0, 8), text, done: false}));

  if (title.length > TITLE_MAX) fail(`--title passa de ${TITLE_MAX} caracteres.`);
  if (description.length > DESCRIPTION_MAX) fail(`--description passa de ${DESCRIPTION_MAX} caracteres.`);
  if (!PRIORITIES.includes(priority)) fail(`--priority inválida. Use: ${PRIORITIES.join(", ")}.`);
  if (!AREAS.includes(area)) fail(`--area inválida. Use: ${AREAS.join(", ")}.`);
  if (dueDate !== null && !DATE_KEY.test(dueDate)) fail("--due tem de ser YYYY-MM-DD.");
  if (checklist.length > CHECKLIST_MAX) fail(`No máximo ${CHECKLIST_MAX} itens de --check.`);
  if (checklist.some((i) => i.text.length > CHECKLIST_TEXT_MAX)) {
    fail(`Cada --check tem no máximo ${CHECKLIST_TEXT_MAX} caracteres.`);
  }
  return {title, description, priority, area, dueDate, checklist};
}

/** Usuário admin que assina o cartão; o nome segue o painel: displayName, senão e-mail. */
async function resolveAuthor() {
  const user = asUid ? await admin.auth().getUser(asUid) : await admin.auth().getUserByEmail(asEmail);
  const claims = user.customClaims ?? {};
  const roles = Array.isArray(claims.roles) ? claims.roles : [];
  if (!roles.includes("admin") && claims.superAdmin !== true) {
    fail(`O usuário ${user.uid} não tem o papel admin nos claims; o painel não o reconheceria.`);
  }
  const name = ((user.displayName ?? user.email ?? "").trim() || "Equipe").slice(0, NAME_MAX);
  return {uid: user.uid, name};
}

/** Fim da coluna "A fazer" entre os não arquivados, como `orderAtEnd` no painel. */
async function orderAtEndOfTodo(db) {
  const snap = await db.collection(COLLECTION).where("archived", "==", false).get();
  const max = snap.docs
    .map((d) => d.data())
    .filter((d) => d.status === "todo" && typeof d.order === "number" && Number.isFinite(d.order))
    .reduce((acc, d) => Math.max(acc, d.order), 0);
  return max + ORDER_STEP;
}

async function main() {
  if (!projectId) fail("Informe o projeto: --project <projectId> (o painel usa volley-track-dev-4596c).");
  if (!asEmail && !asUid) fail("Informe o autor admin: --as-email <email> ou --as-uid <uid>.");

  const fields = buildFields();
  admin.initializeApp({projectId});
  const db = admin.firestore();

  const author = await resolveAuthor();
  const order = await orderAtEndOfTodo(db);

  const doc = {
    ...fields,
    status: "todo",
    assigneeUid: null,
    assigneeName: null,
    order,
    archived: false,
    createdBy: author.uid,
    createdByName: author.name,
    createdAt: FieldValue.serverTimestamp(),
    updatedBy: author.uid,
    updatedByName: author.name,
    updatedAt: FieldValue.serverTimestamp(),
    doneAt: null,
  };

  if (!APPLY) {
    console.error(`[dry-run] projeto ${projectId}, coleção ${COLLECTION}. Nada foi gravado; rode com --yes.`);
    console.error(JSON.stringify({...doc, createdAt: "<serverTimestamp>", updatedAt: "<serverTimestamp>"}, null, 2));
    return;
  }

  const ref = await db.collection(COLLECTION).add(doc);
  console.log(ref.id);
}

main().catch((error) => fail(`Erro: ${error?.message ?? error}`));
