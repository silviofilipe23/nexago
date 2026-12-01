import {
  standardSeedSlots,
  type BracketAdvanceSlot,
  type MatchDraft,
} from "./category-bracket-builders";

export interface QualifyBracketShape {
  sections: number;
  rounds: number;
  sectionSize: number;
}

export interface QualifyBracket {
  matches: MatchDraft[];
  /** Times que passam direto (sem jogar) quando a seção tem 1 rodada. */
  directQualifiers: string[];
  shape: QualifyBracketShape;
}

/** Forma do qualify: `spots` seções, cada uma um mata-mata de 2^rounds. */
export function qualifyBracketShape(
  teamCount: number,
  spots: number,
): QualifyBracketShape {
  if (!Number.isInteger(spots) || spots < 1) {
    throw new RangeError("spots deve ser um inteiro >= 1");
  }
  let rounds = 1;
  while (spots * 2 ** rounds < teamCount) rounds++;
  return {sections: spots, rounds, sectionSize: 2 ** rounds};
}

/** Seção do seed (0-based) em serpentina: 0..N-1, N-1..0, 0..N-1… */
function sectionOfSeed(seedIndex: number, sections: number): number {
  const cycle = Math.floor(seedIndex / sections);
  const pos = seedIndex % sections;
  return cycle % 2 === 0 ? pos : sections - 1 - pos;
}

interface Node {
  match?: MatchDraft;
  /** Time que já está nesta posição (folga da rodada 1). */
  teamId?: string;
}

/**
 * Chave do qualify: `spots` seções independentes de eliminação simples; o
 * vencedor de cada seção se classifica. Sem final nem disputa de 3º lugar.
 * `teamIds` já vem em ordem de seed.
 */
export function buildQualifyKnockoutMatches(
  teamIds: string[],
  spots: number,
): QualifyBracket {
  if (teamIds.length <= spots) {
    throw new RangeError("o qualify precisa de mais equipes do que vagas");
  }
  const shape = qualifyBracketShape(teamIds.length, spots);
  const {sections, rounds, sectionSize} = shape;

  const sectionTeams: string[][] = Array.from({length: sections}, () => []);
  teamIds.forEach((teamId, i) => {
    sectionTeams[sectionOfSeed(i, sections)]!.push(teamId);
  });

  const seedSlots = standardSeedSlots(sectionSize);

  // nodes[section][round-1][index]: posição da chave em cada rodada.
  const nodes: Node[][][] = sectionTeams.map((teams) => {
    const tree: Node[][] = [];
    const first: Node[] = [];
    for (let j = 0; j < sectionSize / 2; j++) {
      const a = teams[seedSlots[2 * j]! - 1];
      const b = teams[seedSlots[2 * j + 1]! - 1];
      if (a !== undefined && b !== undefined) {
        first.push({
          match: baseDraft(1, a, b),
        });
      } else {
        first.push({teamId: a ?? b});
      }
    }
    tree.push(first);
    for (let r = 2; r <= rounds; r++) {
      const count = sectionSize / 2 ** r;
      tree.push(
        Array.from({length: count}, () => ({match: baseDraft(r, "", "")})),
      );
    }
    return tree;
  });

  // Numeração contínua: rodada, depois seção.
  const matches: MatchDraft[] = [];
  let counter = 1;
  for (let r = 0; r < rounds; r++) {
    for (let s = 0; s < sections; s++) {
      for (const node of nodes[s]![r]!) {
        if (!node.match) continue;
        node.match.matchNumber = counter++;
        matches.push(node.match);
      }
    }
  }

  const directQualifiers: string[] = [];
  for (let s = 0; s < sections; s++) {
    const tree = nodes[s]!;
    for (let r = 0; r < rounds - 1; r++) {
      tree[r]!.forEach((node, i) => {
        const target = tree[r + 1]![Math.floor(i / 2)]!.match!;
        const side = i % 2 === 0 ? "A" : "B";
        if (node.match) {
          node.match.winnerAdvance = advance(target, side);
          const description = `Vencedor Jogo #${node.match.matchNumber}`;
          if (side === "A") target.teamADescription = description;
          else target.teamBDescription = description;
        } else if (side === "A") {
          target.teamAId = node.teamId!;
        } else {
          target.teamBId = node.teamId!;
        }
      });
    }
    if (rounds === 1) {
      for (const node of tree[0]!) {
        if (!node.match) directQualifiers.push(node.teamId!);
      }
    }
  }

  return {matches, directQualifiers, shape};
}

function baseDraft(round: number, teamAId: string, teamBId: string): MatchDraft {
  return {
    round,
    matchType: "knockout",
    poolId: "",
    teamAId,
    teamBId,
    isGroupMatch: false,
    matchNumber: 0,
  };
}

function advance(target: MatchDraft, side: "A" | "B"): BracketAdvanceSlot {
  return {
    matchNumber: target.matchNumber,
    teamSlot: side === "A" ? "teamAId" : "teamBId",
    round: target.round,
  };
}
