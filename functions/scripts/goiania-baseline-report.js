/* eslint-disable */
/**
 * Relatório SÓ DE LEITURA: ponto de partida da campanha de Goiânia e região.
 * Quantas arenas, CTs, professores e atletas existem e quantos já recebem pelo app
 * (volume e taxa NexaGO nos últimos N dias). Nada é gravado.
 *
 * Pré-requisitos: gcloud auth application-default login
 * Uso (na pasta functions/):
 *   node scripts/goiania-baseline-report.js --project volley-track-dev-4596c
 *   node scripts/goiania-baseline-report.js --project <id> --days 30 --cities "Goiânia,Anápolis"
 *
 * Fontes:
 *  - Arenas: `arenas.city`; recebido pelo app = créditos em `arenaWallets/{id}/ledger`
 *    (grossReais / platformFeeReais), que cobrem reservas, planos, aulas, CRM e clubinho.
 *  - CTs: `trainingCenters.city`; recebido = `invoices` com `status: approved` e
 *    `providerApprovedAt` (pago online pelo Asaas) no período. Taxa = 5% (CENTER_CHARGE_FEE_PERCENT).
 *  - Professores independentes: `professorPayoutAccounts` aprovadas e `professorCharges` pagas
 *    no período. Sem filtro de cidade: o professor não tem cidade própria no cadastro.
 *  - Atletas: `users.city`.
 */

const admin = require('firebase-admin');

function argValue(flag) {
  const i = process.argv.indexOf(flag);
  return i >= 0 && i + 1 < process.argv.length ? process.argv[i + 1] : undefined;
}

const DEFAULT_CITIES = [
  'Goiânia', 'Aparecida de Goiânia', 'Senador Canedo', 'Trindade', 'Goianira', 'Nerópolis',
  'Hidrolândia', 'Bela Vista de Goiás', 'Abadia de Goiás', 'Anápolis',
];
const CENTER_FEE_PERCENT = 5;

const projectId = argValue('--project') || process.env.GCLOUD_PROJECT || process.env.GOOGLE_CLOUD_PROJECT;
if (!projectId) {
  console.error('Informe o projeto: --project <projectId>');
  process.exit(1);
}
const days = Number(argValue('--days') ?? 30);
if (!Number.isInteger(days) || days <= 0) {
  console.error('--days precisa ser um inteiro positivo');
  process.exit(1);
}
const cities = (argValue('--cities') ?? DEFAULT_CITIES.join(',')).split(',').map((c) => c.trim()).filter(Boolean);

const norm = (s) => String(s ?? '').normalize('NFD').replace(/[̀-ͯ]/g, '').trim().toLowerCase();
const citySet = new Set(cities.map(norm));
const inRegion = (city) => citySet.has(norm(city));

const sinceMs = Date.now() - days * 24 * 60 * 60 * 1000;
const since = admin.firestore.Timestamp.fromMillis(sinceMs);

admin.initializeApp({ projectId });
const db = admin.firestore();

const num = (v) => (typeof v === 'number' && Number.isFinite(v) ? v : 0);
const brl = (reais) => `R$ ${reais.toFixed(2).replace('.', ',')}`;
const tsMs = (v) => (v && typeof v.toMillis === 'function' ? v.toMillis() : typeof v === 'number' ? v : null);

async function arenasReport() {
  const snap = await db.collection('arenas')
    .select('name', 'city', 'courtsCount', 'unclaimed', 'contactAthletesCount', 'contactClicksTotal').get();
  const arenas = snap.docs.filter((d) => inRegion(d.get('city')));
  const rows = [];
  for (const doc of arenas) {
    const ledger = await db.collection('arenaWallets').doc(doc.id).collection('ledger')
      .where('createdAt', '>=', since).get();
    let credits = 0;
    let gross = 0;
    let fee = 0;
    for (const l of ledger.docs) {
      if (l.get('type') !== 'credit') continue;
      credits += 1;
      gross += num(l.get('grossReais'));
      fee += num(l.get('platformFeeReais'));
    }
    rows.push({
      name: doc.get('name') || doc.id,
      city: doc.get('city'),
      unclaimed: doc.get('unclaimed') === true,
      contactAthletes: num(doc.get('contactAthletesCount')),
      contactClicks: num(doc.get('contactClicksTotal')),
      courts: num(doc.get('courtsCount')),
      credits,
      gross,
      fee,
    });
  }
  return rows.sort((a, b) => b.gross - a.gross || b.contactAthletes - a.contactAthletes);
}

async function centersReport() {
  const snap = await db.collection('trainingCenters').select('name', 'city', 'status', 'receivingConnected').get();
  const centers = snap.docs.filter((d) => inRegion(d.get('city')));
  const rows = [];
  for (const doc of centers) {
    const [invoices, enrollments] = await Promise.all([
      doc.ref.collection('invoices').where('status', '==', 'approved').get(),
      doc.ref.collection('enrollments').where('status', '==', 'active').get(),
    ]);
    let paid = 0;
    let gross = 0;
    for (const inv of invoices.docs) {
      const at = tsMs(inv.get('providerApprovedAt'));
      if (at == null || at < sinceMs) continue;
      paid += 1;
      gross += num(inv.get('amountCents')) / 100;
    }
    rows.push({
      name: doc.get('name') || doc.id,
      city: doc.get('city'),
      status: doc.get('status') || '?',
      receiving: doc.get('receivingConnected') === true,
      activeStudents: enrollments.size,
      paid,
      gross,
      fee: (gross * CENTER_FEE_PERCENT) / 100,
    });
  }
  return rows.sort((a, b) => b.gross - a.gross);
}

async function professorsReport() {
  const [accounts, charges] = await Promise.all([
    db.collection('professorPayoutAccounts').select('status').get(),
    db.collection('professorCharges').where('status', '==', 'paid').get(),
  ]);
  const approved = accounts.docs.filter((d) => d.get('status') === 'approved').length;
  const byProfessor = new Map();
  for (const c of charges.docs) {
    const at = tsMs(c.get('paidAt'));
    if (at == null || at < sinceMs) continue;
    const key = c.get('professorUid') || '?';
    const row = byProfessor.get(key) ?? { name: c.get('professorName') || key, paid: 0, gross: 0, fee: 0 };
    const amount = num(c.get('amountReais'));
    row.paid += 1;
    row.gross += amount;
    row.fee += (amount * num(c.get('feePercent') ?? 5)) / 100;
    byProfessor.set(key, row);
  }
  return { accounts: accounts.size, approved, rows: [...byProfessor.values()].sort((a, b) => b.gross - a.gross) };
}

async function athletesReport() {
  const snap = await db.collection('users').select('city').get();
  const byCity = new Map();
  for (const d of snap.docs) {
    if (!inRegion(d.get('city'))) continue;
    const key = norm(d.get('city'));
    const row = byCity.get(key) ?? { label: String(d.get('city')).trim(), count: 0 };
    byCity.set(key, { ...row, count: row.count + 1 });
  }
  return { total: snap.size, byCity: [...byCity.values()].map((r) => [r.label, r.count]).sort((a, b) => b[1] - a[1]) };
}

function sum(rows, key) {
  return rows.reduce((acc, r) => acc + r[key], 0);
}

async function main() {
  console.log(`Projeto ${projectId} · região: ${cities.join(', ')} · últimos ${days} dias\n`);
  const [arenas, centers, professors, athletes] = await Promise.all([
    arenasReport(), centersReport(), professorsReport(), athletesReport(),
  ]);

  console.log(`== ARENAS na região: ${arenas.length}`);
  console.log(`   pré-cadastradas sem dono (unclaimed): ${arenas.filter((a) => a.unclaimed).length}`);
  console.log(`   com quadra cadastrada: ${arenas.filter((a) => a.courts > 0).length}`);
  console.log(`   atletas que clicaram em "Entre em contato": ${sum(arenas, 'contactAthletes')} (${sum(arenas, 'contactClicks')} cliques)`);
  console.log(`   recebendo pelo app no período: ${arenas.filter((a) => a.credits > 0).length}`);
  console.log(`   volume: ${brl(sum(arenas, 'gross'))} · taxa NexaGO: ${brl(sum(arenas, 'fee'))}`);
  console.table(arenas.map((a) => ({ arena: a.name, cidade: a.city, dono: a.unclaimed ? 'não' : 'sim', 'atletas procuraram': a.contactAthletes, quadras: a.courts, pagamentos: a.credits, volume: brl(a.gross), taxa: brl(a.fee) })));

  console.log(`\n== CENTROS DE TREINAMENTO na região: ${centers.length}`);
  console.log(`   ativos: ${centers.filter((c) => c.status === 'active').length} · com recebimento conectado: ${centers.filter((c) => c.receiving).length}`);
  console.log(`   recebendo pelo app no período: ${centers.filter((c) => c.paid > 0).length}`);
  console.log(`   alunos ativos: ${sum(centers, 'activeStudents')} · volume: ${brl(sum(centers, 'gross'))} · taxa NexaGO: ${brl(sum(centers, 'fee'))}`);
  console.table(centers.map((c) => ({ ct: c.name, cidade: c.city, status: c.status, recebimento: c.receiving ? 'sim' : 'não', alunos: c.activeStudents, pagos: c.paid, volume: brl(c.gross), taxa: brl(c.fee) })));

  console.log(`\n== PROFESSORES INDEPENDENTES (todas as cidades)`);
  console.log(`   contas de recebimento: ${professors.accounts} · aprovadas: ${professors.approved}`);
  console.log(`   cobrando pelo app no período: ${professors.rows.length}`);
  console.log(`   volume: ${brl(sum(professors.rows, 'gross'))} · taxa NexaGO: ${brl(sum(professors.rows, 'fee'))}`);
  if (professors.rows.length) {
    console.table(professors.rows.map((p) => ({ professor: p.name, cobrancas: p.paid, volume: brl(p.gross), taxa: brl(p.fee) })));
  }

  console.log(`\n== ATLETAS na região: ${athletes.byCity.reduce((a, [, n]) => a + n, 0)} (de ${athletes.total} usuários)`);
  console.table(athletes.byCity.map(([cidade, atletas]) => ({ cidade, atletas })));
}

main().catch((e) => {
  console.error(e);
  process.exit(1);
});
