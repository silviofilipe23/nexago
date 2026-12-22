/**
 * Lado do portal da paridade do Rei/Rainha da Praia: os mesmos casos rodam contra
 * o servidor em `functions/test/kob-parity.test.mjs`.
 */
import casesJson from '../../../../../../shared/king-of-beach/kob-cases.json';
import {
  DOUBLES_ROTATION_SIZES,
  doublesRotation,
  gamesPerAthlete,
  kobDivergence,
  kobGroupSizes,
  kobQualifiers,
  kobSerpentineGroups,
  kobStagesIssue,
  kobTiedClusters,
  rankKobGroup,
  tallyKobGroup,
} from '../../../../../../shared/king-of-beach';
import type {
  DoublesGame,
  KobDivergence,
  KobGame,
  KobGroup,
  KobGroupTable,
  KobRow,
} from '../../../../../../shared/king-of-beach';

interface KobCases {
  stages: { name: string; config: Parameters<typeof kobStagesIssue>[0]; valid: boolean }[];
  rotation: { size: number; gamesPerAthlete: number; games: DoublesGame[] }[];
  invalidRotationSizes: number[];
  standings: {
    name: string;
    athleteIds: string[];
    games: KobGame[];
    pointsPerWin: number;
    seedOrder: string[];
    expectedOrder: string[];
    expectedRows: KobRow[];
    expectedTies: string[][];
  }[];
  ranking: {
    name: string;
    rows: KobRow[];
    seedOrder: string[];
    expectedOrder: string[];
    expectedTies: string[][];
  }[];
  qualifiers: {
    name: string;
    groups: KobGroupTable[];
    count: number;
    expectedQualified: string[];
    expectedCutTies: string[][];
  }[];
  divergence: {
    name: string;
    snapshot: string[];
    current: string[];
    expected: KobDivergence | null;
  }[];
  groupSizes: { athleteCount: number; groupCount: number; expected: number[] | null }[];
  serpentine: { teamIds: string[]; sizes: number[]; expected: KobGroup[] }[];
}

// O JSON infere `number[]` e `string` onde o tipo é par e união.
const CASES = casesJson as unknown as KobCases;

describe('kob-cases (portal)', () => {
  it('rodízio: os casos cobrem todos os tamanhos', () => {
    expect(CASES.rotation.map((c) => c.size)).toEqual([...DOUBLES_ROTATION_SIZES]);
  });

  for (const c of CASES.rotation) {
    it(`rodízio: grupo de ${c.size}`, () => {
      expect(doublesRotation(c.size)).toEqual(c.games);
      expect(gamesPerAthlete(c.size)).toBe(c.gamesPerAthlete);
    });
  }

  it('rodízio: tamanho sem rodízio lança', () => {
    for (const size of CASES.invalidRotationSizes) {
      expect(() => doublesRotation(size)).toThrowError(/rodízio/);
    }
  });

  for (const c of CASES.groupSizes) {
    it(`grupos: ${c.athleteCount} atletas em ${c.groupCount} grupo(s)`, () => {
      expect(kobGroupSizes(c.athleteCount, c.groupCount)).toEqual(c.expected);
    });
  }

  for (const c of CASES.serpentine) {
    it(`grupos: serpentina ${c.sizes.join('·')}`, () => {
      expect(kobSerpentineGroups(c.teamIds, c.sizes)).toEqual(c.expected);
    });
  }

  for (const c of CASES.standings) {
    it(`tabela: ${c.name}`, () => {
      const rows = tallyKobGroup(c.athleteIds, c.games, c.pointsPerWin);
      expect(rows).toEqual(c.expectedRows);
      expect(rankKobGroup(rows, c.seedOrder)).toEqual(c.expectedOrder);
      expect(kobTiedClusters(rows)).toEqual(c.expectedTies);
    });
  }

  for (const c of CASES.stages) {
    it(`fases: ${c.name}`, () => expect(kobStagesIssue(c.config) === null).toBe(c.valid));
  }

  for (const c of CASES.ranking) {
    it(`tabela: ${c.name}`, () => {
      expect(rankKobGroup(c.rows, c.seedOrder)).toEqual(c.expectedOrder);
      expect(kobTiedClusters(c.rows)).toEqual(c.expectedTies);
    });
  }

  for (const c of CASES.qualifiers) {
    it(`corte: ${c.name}`, () => {
      expect(kobQualifiers(c.groups, c.count)).toEqual({
        qualified: c.expectedQualified,
        cutTies: c.expectedCutTies,
      });
    });
  }

  for (const c of CASES.divergence) {
    it(`divergência: ${c.name}`, () => {
      expect(kobDivergence(c.snapshot, c.current)).toEqual(c.expected);
    });
  }
});
