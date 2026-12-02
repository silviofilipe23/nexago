/* eslint-disable */
/**
 * Liga/desliga a campanha da retrospectiva anual do atleta ("Seu ano na areia") —
 * `appConfig/yearRecap` (`enabled` + `year`), lido pelo card da Início do app
 * (nexago_app/lib/features/year_recap). Doc ausente ou desligado = card não aparece.
 *
 * A callable `getYearRecap` precisa estar publicada antes de ligar: sem ela o card abre
 * uma tela de erro. Versões do app anteriores à feature ignoram o doc.
 *
 * Pré-requisitos (credenciais admin):
 *   gcloud auth application-default login
 *
 * Uso (na pasta functions/):
 *   node scripts/set-year-recap-flag.js --project <projectId> --show
 *   node scripts/set-year-recap-flag.js --project <projectId> --enable --year 2026        # dry-run
 *   node scripts/set-year-recap-flag.js --project <projectId> --enable --year 2026 --yes
 *   node scripts/set-year-recap-flag.js --project <projectId> --disable --yes
 */

const admin = require("firebase-admin");

/** Primeiro ano com retrospectiva (o mesmo de functions/src/year-recap-callable.ts). */
const FIRST_YEAR = 2026;

function argValue(flag) {
  const i = process.argv.indexOf(flag);
  return i >= 0 && i + 1 < process.argv.length ? process.argv[i + 1] : undefined;
}

const APPLY = process.argv.includes("--yes");
const SHOW_ONLY = process.argv.includes("--show");
const ENABLE = process.argv.includes("--enable");
const DISABLE = process.argv.includes("--disable");
const year = Number(argValue("--year"));
const projectId =
  argValue("--project") ||
  process.env.GCLOUD_PROJECT ||
  process.env.GOOGLE_CLOUD_PROJECT;

if (!projectId) {
  console.error("Informe o projeto: --project <projectId> (ou GCLOUD_PROJECT).");
  process.exit(1);
}
if (!SHOW_ONLY && ENABLE === DISABLE) {
  console.error("Informe exatamente um: --enable ou --disable (ou use --show).");
  process.exit(1);
}
if (ENABLE && (!Number.isInteger(year) || year < FIRST_YEAR || year > new Date().getFullYear())) {
  console.error(`Com --enable informe --year entre ${FIRST_YEAR} e o ano corrente.`);
  process.exit(1);
}

admin.initializeApp({projectId});
const db = admin.firestore();
const DOC_PATH = "appConfig/yearRecap";

async function run() {
  const snap = await db.doc(DOC_PATH).get();
  const data = snap.exists ? snap.data() : {};
  const currentEnabled = data.enabled === true;
  console.log(
    `\n${DOC_PATH} (${projectId}): ${currentEnabled ? "LIGADO" : "desligado"}` +
    (data.year ? ` · ano ${data.year}` : "") +
    (snap.exists ? "" : " (doc não existe)"),
  );
  if (SHOW_ONLY) return;

  const next = ENABLE ? {enabled: true, year} : {enabled: false};
  if (currentEnabled === next.enabled && (!ENABLE || data.year === year)) {
    console.log("Nada a fazer.");
    return;
  }
  console.log(`Vai gravar: ${JSON.stringify(next)}`);
  if (!APPLY) {
    console.log("\nDRY-RUN — rode de novo com --yes para gravar.");
    return;
  }
  await db.doc(DOC_PATH).set(
    {...next, updatedAt: admin.firestore.FieldValue.serverTimestamp()},
    {merge: true},
  );
  console.log("Gravado.");
}

run().then(() => process.exit(0)).catch((error) => {
  console.error(error);
  process.exit(1);
});
