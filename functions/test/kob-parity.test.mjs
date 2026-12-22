/**
 * O rodízio e a tabela do Rei/Rainha da Praia existem duas vezes: aqui, que é a
 * verdade, e em `frontend/shared/king-of-beach/`, para o portal mostrar prévia e
 * classificação ao vivo. Os dois lados rodam os MESMOS casos (`kob-cases.json`);
 * o lado do portal é `kob-shared.spec.ts`. Mudou a regra num lado, o caso novo
 * quebra o outro.
 *
 *   npm run build && node --test test/kob-parity.test.mjs
 */
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { DOUBLES_ROTATION_SIZES, doublesRotation, gamesPerAthlete } from '../lib/doubles-rotation.js';
import { KobBracketError, kobGroupSizes, kobSerpentineGroups } from '../lib/king-of-beach-builder.js';
import { kobStagesIssue } from '../lib/king-of-beach-config.js';
import {
  kobDivergence,
  kobQualifiers,
  kobTiedClusters,
  rankKobGroup,
  tallyKobGroup,
} from '../lib/king-of-beach-standings.js';

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..');
const CASES = JSON.parse(
  fs.readFileSync(path.join(ROOT, 'frontend/shared/king-of-beach/kob-cases.json'), 'utf8'),
);

/** O servidor lança; a cópia do portal devolve `null`. */
function groupSizesOrNull(athleteCount, groupCount) {
  try {
    return kobGroupSizes(athleteCount, groupCount);
  } catch (error) {
    assert.ok(error instanceof KobBracketError);
    return null;
  }
}

describe('kob-cases: rodízio', () => {
  test('os casos cobrem todos os tamanhos', () => {
    assert.deepEqual(CASES.rotation.map((c) => c.size), [...DOUBLES_ROTATION_SIZES]);
  });

  for (const c of CASES.rotation) {
    test(`grupo de ${c.size}`, () => {
      assert.deepEqual(doublesRotation(c.size), c.games);
      assert.equal(gamesPerAthlete(c.size), c.gamesPerAthlete);
    });
  }

  test('tamanho sem rodízio lança', () => {
    for (const size of CASES.invalidRotationSizes) {
      assert.throws(() => doublesRotation(size), /rodízio/);
    }
  });
});

describe('kob-cases: divisão em grupos', () => {
  for (const c of CASES.groupSizes) {
    test(`${c.athleteCount} atletas em ${c.groupCount} grupo(s)`, () => {
      assert.deepEqual(groupSizesOrNull(c.athleteCount, c.groupCount), c.expected);
    });
  }

  for (const c of CASES.serpentine) {
    test(`serpentina ${c.sizes.join('·')}`, () => {
      assert.deepEqual(kobSerpentineGroups(c.teamIds, c.sizes), c.expected);
    });
  }
});

describe('kob-cases: fases', () => {
  for (const c of CASES.stages) {
    test(c.name, () => assert.equal(kobStagesIssue(c.config) === null, c.valid));
  }
});

describe('kob-cases: tabela', () => {
  for (const c of CASES.standings) {
    test(c.name, () => {
      const rows = tallyKobGroup(c.athleteIds, c.games, c.pointsPerWin);
      assert.deepEqual(rows, c.expectedRows);
      assert.deepEqual(rankKobGroup(rows, c.seedOrder), c.expectedOrder);
      assert.deepEqual(kobTiedClusters(rows), c.expectedTies);
    });
  }

  for (const c of CASES.ranking) {
    test(c.name, () => {
      assert.deepEqual(rankKobGroup(c.rows, c.seedOrder), c.expectedOrder);
      assert.deepEqual(kobTiedClusters(c.rows), c.expectedTies);
    });
  }
});

describe('kob-cases: corte', () => {
  for (const c of CASES.qualifiers) {
    test(c.name, () => {
      assert.deepEqual(kobQualifiers(c.groups, c.count), {
        qualified: c.expectedQualified,
        cutTies: c.expectedCutTies,
      });
    });
  }
});

describe('kob-cases: divergência', () => {
  for (const c of CASES.divergence) {
    test(c.name, () => {
      assert.deepEqual(kobDivergence(c.snapshot, c.current), c.expected);
    });
  }
});
