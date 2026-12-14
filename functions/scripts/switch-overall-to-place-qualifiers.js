/* eslint-disable */
/**
 * Troca o mata-mata de uma categoria de grupos do modo "melhores campanhas"
 * (vagas `{overall: n}`) para "N por grupo + melhores X-ésimos" (vagas
 * `{place, rank}`), mantendo as partidas, os números e o desenho da chave.
 *
 * A semeadura é a de `rankedQualifierEntrants` (category-bracket-builders.ts):
 * todos os 1ºs do melhor ao pior, depois os 2ºs, depois os X-ésimos que passam.
 * A vaga `{overall: k}` ocupa a posição do seed k na chave, então basta trocar
 * cada uma pelo seed k da nova ordem. A comparação entre colocações é a de
 * `rankQualifiersAcrossGroups` (média por jogo), feita pelo trigger publicado
 * quando os grupos terminam — com `avoidGroupRematches` evitando reencontro.
 *
 * Recusa se alguma partida do mata-mata já tem dupla ou já começou.
 *
 * Uso:
 *   node scripts/switch-overall-to-place-qualifiers.js --project volley-track-dev-4596c \
 *     --tournament <id> --category <id> --per-group 2 --extra-place 3 --extra-count 4 [--yes]
 */
const admin = require("firebase-admin");
const fs = require("fs");
const path = require("path");

function argValue(flag) {
  const i = process.argv.indexOf(flag);
  return i >= 0 && i + 1 < process.argv.length ? process.argv[i + 1] : undefined;
}

const projectId = argValue("--project");
const tournamentId = argValue("--tournament");
const categoryId = argValue("--category");
const perGroup = Number(argValue("--per-group") ?? 2);
const extraPlace = Number(argValue("--extra-place") ?? perGroup + 1);
const extraCount = Number(argValue("--extra-count") ?? 0);
const apply = process.argv.includes("--yes");

if (!projectId || !tournamentId || !categoryId) {
  console.error("Informe --project, --tournament e --category.");
  process.exit(1);
}

admin.initializeApp({projectId});
const db = admin.firestore();
const matchesPath = `artifacts/${projectId}/public/data/matches`;

/** Mesmo texto de `rankedQualifierDescription` (category-bracket-builders.ts). */
function describe(slot) {
  return slot.rank === 1 ?
    `${slot.place}º · melhor campanha` :
    `${slot.place}º · ${slot.rank}ª melhor campanha`;
}

/** Ordem de seed: 1ºs, 2ºs… até `perGroup`, depois os `extraCount` melhores `extraPlace`. */
function seededSlots(groupCount) {
  const slots = [];
  for (let place = 1; place <= perGroup; place++) {
    for (let rank = 1; rank <= groupCount; rank++) slots.push({place, rank});
  }
  for (let rank = 1; rank <= extraCount; rank++) slots.push({place: extraPlace, rank});
  return slots;
}

function isStarted(m) {
  const s = String(m.status ?? "").toLowerCase();
  return s === "in progress" || s === "completed" || m.queueStatus === "on_court";
}

async function main() {
  const tRef = db.doc(`tournaments/${tournamentId}`);
  const t = (await tRef.get()).data();
  if (!t) throw new Error("Torneio não existe.");
  const ops = t.categoryOps?.[categoryId];
  if (!ops) throw new Error("Categoria sem categoryOps (chave não publicada?).");
  const groups = ops.groupsPreview ?? [];
  const seeds = seededSlots(groups.length);

  const snap = await db.collection(matchesPath)
    .where("tournamentId", "==", tournamentId)
    .where("categoryId", "==", categoryId)
    .get();
  const all = snap.docs.map((d) => ({ref: d.ref, id: d.id, data: d.data()}));
  const group = all.filter((m) => m.data.isGroupMatch === true);
  const knockout = all.filter((m) => m.data.isGroupMatch !== true && m.data.round >= 1);
  const pendingGroup = group.filter((m) => String(m.data.status).toLowerCase() !== "completed");

  console.log(`${t.name} · ${groups.length} grupos (${groups.map((g) => `${g.id}:${g.teamIds.length}`).join(" ")})`);
  console.log(`Grupos: ${group.length - pendingGroup.length}/${group.length} encerrados` +
    (pendingGroup.length ? ` · faltam #${pendingGroup.map((m) => `${m.data.matchNumber} (${m.data.status})`).join(", #")}` : ""));
  console.log("bracketConfig atual:", JSON.stringify(ops.bracketConfig));

  const overallSlots = knockout.flatMap((m) =>
    [m.data.teamAQualifier, m.data.teamBQualifier].filter((q) => q && typeof q.overall === "number"));
  if (overallSlots.length !== seeds.length) {
    throw new Error(`A chave tem ${overallSlots.length} vagas {overall}; a regra nova pede ${seeds.length}.`);
  }

  const blocked = knockout.filter((m) => m.data.teamAId || m.data.teamBId || isStarted(m.data));
  if (blocked.length) {
    throw new Error("Mata-mata já tem dupla ou já começou em: #" +
      blocked.map((m) => `${m.data.matchNumber} (${m.data.teamAId || "-"} × ${m.data.teamBId || "-"}, ${m.data.status})`).join(", #") +
      ". Esvazie com cuidado antes (não feito por este script).");
  }

  const updates = [];
  for (const m of knockout.sort((a, b) => a.data.matchNumber - b.data.matchNumber)) {
    const patch = {};
    for (const side of ["A", "B"]) {
      const q = m.data[`team${side}Qualifier`];
      if (!q || typeof q.overall !== "number") continue;
      const slot = seeds[q.overall - 1];
      patch[`team${side}Qualifier`] = slot;
      patch[`team${side}Description`] = describe(slot);
    }
    if (Object.keys(patch).length === 0) continue;
    updates.push({m, patch});
    console.log(`#${m.data.matchNumber}: ${m.data.teamADescription} × ${m.data.teamBDescription}  →  ` +
      `${patch.teamADescription} × ${patch.teamBDescription}`);
  }

  const newConfig = {...ops.bracketConfig, qualifiersPerGroup: perGroup};
  delete newConfig.overallQualifiers;
  console.log("bracketConfig novo:", JSON.stringify(newConfig));

  if (!apply) {
    console.log("\nDry-run. Rode com --yes para gravar.");
    return;
  }

  const backupDir = path.join(__dirname, "data");
  fs.mkdirSync(backupDir, {recursive: true});
  const backupFile = path.join(backupDir,
    `backup-qualifiers-${tournamentId}-${categoryId}-${Date.now()}.json`);
  fs.writeFileSync(backupFile, JSON.stringify({
    bracketConfig: ops.bracketConfig,
    matches: updates.map(({m}) => ({
      id: m.id,
      teamAQualifier: m.data.teamAQualifier ?? null,
      teamBQualifier: m.data.teamBQualifier ?? null,
      teamADescription: m.data.teamADescription ?? null,
      teamBDescription: m.data.teamBDescription ?? null,
    })),
  }, null, 2));
  console.log("Backup:", backupFile);

  // Transação: relê as partidas e desiste se o trigger preencheu alguma no meio.
  await db.runTransaction(async (tx) => {
    const fresh = await Promise.all(updates.map(({m}) => tx.get(m.ref)));
    for (const doc of fresh) {
      const d = doc.data();
      if (d.teamAId || d.teamBId || isStarted(d)) {
        throw new Error(`#${d.matchNumber} foi preenchida/iniciada durante o script; nada gravado.`);
      }
    }
    for (const {m, patch} of updates) {
      tx.update(m.ref, {...patch, updatedAt: admin.firestore.FieldValue.serverTimestamp()});
    }
    tx.update(tRef, {
      [`categoryOps.${categoryId}.bracketConfig.qualifiersPerGroup`]: perGroup,
      [`categoryOps.${categoryId}.bracketConfig.overallQualifiers`]: admin.firestore.FieldValue.delete(),
      [`categoryOps.${categoryId}.updatedAt`]: admin.firestore.FieldValue.serverTimestamp(),
    });
  });
  console.log(`Gravado: ${updates.length} partidas + bracketConfig.`);
}

main().catch((e) => {
  console.error("ERRO:", e.message);
  process.exit(1);
});
