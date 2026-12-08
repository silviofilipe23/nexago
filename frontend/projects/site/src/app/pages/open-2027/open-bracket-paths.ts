/**
 * Geometria da chave desenhada em `OpenBracket`: 16 duplas, quatro rodadas até a final da chave
 * dos vencedores. Só contas, sem DOM, para o caminho de cada dupla poder ser testado.
 */

export const BRACKET_TEAMS = 16;
export const BRACKET_ROUNDS = 4;
export const BRACKET_WIDTH = 1000;
export const BRACKET_HEIGHT = 650;

const FIRST_SLOT_Y = 56;
const SLOT_GAP = 38;
const SLOT_X = 150;
/** Onde cada rodada junta as duas duplas; a última coluna é a ponta da final. */
export const ROUND_X: readonly number[] = [230, 400, 570, 740];
export const FINAL_X = 900;

export function slotY(team: number): number {
  return FIRST_SLOT_Y + team * SLOT_GAP;
}

/** Jogo (a partir de 0) que a dupla disputa na rodada `round` se vencer todos até lá. */
export function matchOf(team: number, round: number): number {
  return team >> (round + 1);
}

/** Altura do jogo `match` da rodada `round`: o meio das duplas que podem chegar nele. */
export function matchY(round: number, match: number): number {
  const size = 2 ** (round + 1);
  return slotY(match * size + (size - 1) / 2);
}

/** Caminho SVG de uma dupla, da vaga até a final, vencendo todos os jogos. */
export function teamPath(team: number): string {
  const turns = ROUND_X.map((x, round) => `H${x} V${matchY(round, matchOf(team, round))}`);
  return `M${SLOT_X} ${slotY(team)} ${turns.join(' ')} H${FINAL_X}`;
}
