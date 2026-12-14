import {
  BRACKET_DEFINITIONS,
  bracketToMatchType,
  validateBracketDefinition,
  type MatchDefinition,
  type MatchInputSource,
} from "./bracket-definitions/bracket-definitions";

export interface BracketAdvanceSlot {
  matchNumber: number;
  teamSlot: "teamAId" | "teamBId";
  /** Rodada da partida destino — necessário quando matchNumber é por rodada (SE/grupos+mata-mata). */
  round?: number;
}

export interface QualifierSlot {
  poolId: string;
  place: number;
}

/**
 * Vaga decidida pela classificação ENTRE grupos: a `rank`-ésima melhor dupla
 * entre as que terminaram em `place` no próprio grupo ("2º melhor 1º").
 *
 * Só existe quando `grupos × classificados` não é potência de 2 (3 grupos × 2,
 * 5 × 2, 6 × 2…): aí o mata-mata precisa de folgas, e quem folga é quem foi
 * melhor na fase de grupos — o que nenhuma vaga fixa "1º do Grupo A" sabe dizer
 * antes dos jogos.
 */
export interface RankedQualifierSlot {
  place: number;
  rank: number;
}

/**
 * Vaga decidida pela classificação GERAL da fase de grupos: a `overall`-ésima
 * melhor campanha entre TODAS as duplas, sem olhar a colocação no próprio grupo
 * ("5ª melhor campanha"). É o modo "melhores campanhas" (`overallQualifiers`):
 * passam as K melhores do torneio, e um 3º de um grupo pode passar no lugar de
 * um 2º de outro.
 */
export interface OverallQualifierSlot {
  overall: number;
}

export type KnockoutQualifierSlot =
  | QualifierSlot
  | RankedQualifierSlot
  | OverallQualifierSlot;

export function isRankedQualifierSlot(
  slot: KnockoutQualifierSlot,
): slot is RankedQualifierSlot {
  return typeof (slot as RankedQualifierSlot).rank === "number";
}

export function isOverallQualifierSlot(
  slot: KnockoutQualifierSlot,
): slot is OverallQualifierSlot {
  return typeof (slot as OverallQualifierSlot).overall === "number";
}

export interface MatchDraft {
  round: number;
  matchType: string;
  poolId: string;
  teamAId: string;
  teamBId: string;
  isGroupMatch: boolean;
  matchNumber: number;
  winnerAdvance?: BracketAdvanceSlot;
  loserAdvance?: BracketAdvanceSlot;
  teamAQualifier?: KnockoutQualifierSlot;
  teamBQualifier?: KnockoutQualifierSlot;
  teamADescription?: string;
  teamBDescription?: string;
}

export function qualifierSlotDescription(slot: QualifierSlot): string {
  return `${slot.place}º Grupo ${slot.poolId}`;
}

/**
 * "1º · melhor campanha", "1º · 2ª melhor campanha", "2º · 3ª melhor campanha"…
 * — o que aparece no card da partida enquanto a fase de grupos não termina.
 *
 * A COLOCAÇÃO vem primeiro, e é de propósito: o app (builds já na loja) lê o
 * número antes do primeiro "º" como a colocação da vaga para orientar o
 * confronto (`crossingSlotPlace`, em `focus_journey_view.dart`). "2º melhor 1º"
 * seria lido como um 2º colocado. O ordinal da campanha é feminino ("2ª"), então
 * nunca se confunde com o da colocação.
 */
export function rankedQualifierDescription(slot: RankedQualifierSlot): string {
  return slot.rank === 1 ?
    `${slot.place}º · melhor campanha` :
    `${slot.place}º · ${slot.rank}ª melhor campanha`;
}

/**
 * "Melhor campanha", "2ª melhor campanha"… "16ª melhor campanha" — a vaga do
 * modo "melhores campanhas" enquanto a fase de grupos não termina.
 *
 * Sem "Nº" na frente de propósito: aqui não existe colocação de grupo, e o app
 * (builds na loja) lê o número antes do primeiro "º" como colocação — ver
 * `rankedQualifierDescription`. O ordinal feminino não casa com esse leitor.
 */
export function overallQualifierDescription(slot: OverallQualifierSlot): string {
  return slot.overall === 1 ? "Melhor campanha" : `${slot.overall}ª melhor campanha`;
}

export type OverallQualifiersIssue =
  | "invalid_overall_qualifiers"
  | "overall_qualifiers_exceed_teams";

/**
 * O total de "melhores campanhas" serve para esta categoria? Tem de ser potência
 * de 2 (a chave fecha sem folga: 1×K, 2×(K−1)…) e caber no número de duplas.
 */
export function overallQualifiersIssue(
  overallQualifiers: number,
  teamCount: number,
): OverallQualifiersIssue | null {
  if (!Number.isInteger(overallQualifiers) || !isBalancedQualifierTotal(overallQualifiers)) {
    return "invalid_overall_qualifiers";
  }
  return overallQualifiers > teamCount ? "overall_qualifiers_exceed_teams" : null;
}

/**
 * `qualifiersPerGroup` de COMPATIBILIDADE gravado na chave do modo "melhores
 * campanhas". O app nas lojas só conhece "N por grupo" (zona verde, "Top N de
 * cada grupo avançam", eliminação no Focus); o teto de K ÷ grupos é o N que
 * menos mente para ele. Os portais ignoram este número e leem `overallQualifiers`.
 */
export function overallCompatQualifiersPerGroup(
  overallQualifiers: number,
  groups: ReadonlyArray<{teamIds: readonly string[]}>,
): number {
  if (groups.length === 0) return 1;
  const smallestGroup = Math.min(...groups.map((group) => group.teamIds.length));
  const perGroup = Math.ceil(overallQualifiers / groups.length);
  return Math.max(1, Math.min(perGroup, smallestGroup));
}

export type ExtraQualifiersIssue =
  | "invalid_extra_qualifiers"
  | "extra_qualifiers_unbalanced"
  | "extra_qualifiers_group_too_small";

/**
 * O modo "N por grupo + os melhores X-ésimos" serve para esta chave?
 *
 * Com `extraQualifiers` = X > 0, `qualifiersPerGroup` = Q é a colocação MAIS
 * BAIXA que ainda pode passar: as colocações 1…Q−1 passam em todo grupo e só as
 * X melhores Q-ésimas passam (2 por grupo + 4 melhores 3ºs = Q 3, X 4). Q é
 * também o número que o app antigo lê como "Top Q de cada grupo" — o que menos
 * mente para ele (nenhum classificado aparece como eliminado).
 *
 * Regras: Q ≥ 2, 1 ≤ X < grupos (X = grupos é só "Q por grupo"), grupos × (Q−1)
 * + X é potência de 2 (a chave fecha sem folga), todo grupo tem ao menos Q−1
 * duplas e ao menos X grupos têm uma Q-ésima colocada.
 */
export function extraQualifiersIssue(
  qualifiersPerGroup: number,
  extraQualifiers: number,
  groups: ReadonlyArray<{teamIds: readonly string[]}>,
): ExtraQualifiersIssue | null {
  if (
    !Number.isInteger(qualifiersPerGroup) || qualifiersPerGroup < 2 ||
    !Number.isInteger(extraQualifiers) || extraQualifiers < 1 ||
    extraQualifiers >= groups.length
  ) {
    return "invalid_extra_qualifiers";
  }
  const direct = qualifiersPerGroup - 1;
  if (!isBalancedQualifierTotal(groups.length * direct + extraQualifiers)) {
    return "extra_qualifiers_unbalanced";
  }
  const sizes = groups.map((group) => group.teamIds.filter((id) => id.trim()).length);
  if (sizes.some((size) => size < direct)) return "extra_qualifiers_group_too_small";
  if (sizes.filter((size) => size >= qualifiersPerGroup).length < extraQualifiers) {
    return "extra_qualifiers_group_too_small";
  }
  return null;
}

/** Entrantes do modo "N por grupo + os melhores X-ésimos", em ordem de seed:
 *  todos os 1ºs, os 2ºs… até Q−1 (do melhor ao pior), depois as X melhores
 *  Q-ésimas. Mesma convenção de `rankedQualifierEntrants`. */
function extraQualifierEntrants(
  groupIds: string[],
  qualifiersPerGroup: number,
  extraQualifiers: number,
): KnockoutEntrant[] {
  const extras = Array.from({length: extraQualifiers}, (_, index) => {
    const qualifier: RankedQualifierSlot = {place: qualifiersPerGroup, rank: index + 1};
    return {teamId: "", qualifier, description: rankedQualifierDescription(qualifier)};
  });
  return [...rankedQualifierEntrants(groupIds, qualifiersPerGroup - 1), ...extras];
}

/** Entrantes do modo "melhores campanhas", em ordem de seed: a 1ª, a 2ª… a
 *  K-ésima da classificação geral. `standardSeedSlots` cruza 1×K, 2×(K−1)… */
function overallQualifierEntrants(overallQualifiers: number): KnockoutEntrant[] {
  return Array.from({length: overallQualifiers}, (_, index) => {
    const qualifier: OverallQualifierSlot = {overall: index + 1};
    return {
      teamId: "",
      qualifier,
      description: overallQualifierDescription(qualifier),
    };
  });
}

/**
 * Classificados em ordem de seed para o mata-mata com folgas: todos os 1ºs
 * (do melhor ao pior), depois todos os 2ºs, e assim por diante. É a
 * "classificação geral" da fase de grupos; `standardSeedSlots` espalha essa
 * ordem na chave e as folgas caem nos primeiros dela.
 */
function rankedQualifierEntrants(
  groupIds: string[],
  qualifiersPerGroup: number,
): KnockoutEntrant[] {
  const entrants: KnockoutEntrant[] = [];
  for (let place = 1; place <= qualifiersPerGroup; place++) {
    // Grupo único: não há "entre grupos" para comparar. A vaga é a colocação
    // no próprio grupo, com o texto de sempre ("1º Grupo A").
    if (groupIds.length === 1) {
      const qualifier: QualifierSlot = {poolId: groupIds[0]!, place};
      entrants.push({
        teamId: "",
        qualifier,
        description: qualifierSlotDescription(qualifier),
      });
      continue;
    }
    for (let rank = 1; rank <= groupIds.length; rank++) {
      const qualifier: RankedQualifierSlot = {place, rank};
      entrants.push({
        teamId: "",
        qualifier,
        description: rankedQualifierDescription(qualifier),
      });
    }
  }
  return entrants;
}

/** Cruzamento padrão 2 grupos: 1A×2B, 1B×2A, 2A×1B, 2B×1A… */
export function crossoverFirstRoundPairings(
  groupIds: string[],
  qualifiersPerGroup: number,
): Array<{a: QualifierSlot; b: QualifierSlot}> {
  const safeQ = Math.max(1, qualifiersPerGroup);
  if (groupIds.length === 2) {
    const [gA, gB] = groupIds;
    const pairs: Array<{a: QualifierSlot; b: QualifierSlot}> = [];
    for (let place = 1; place <= safeQ; place++) {
      pairs.push({
        a: {poolId: gA, place},
        b: {poolId: gB, place: safeQ - place + 1},
      });
    }
    return pairs;
  }

  // n grupos: espelha grupo i com grupo n+1-i (A×D, B×C, C×B, D×A…).
  const n = groupIds.length;
  const pairs: Array<{a: QualifierSlot; b: QualifierSlot}> = [];
  const halfBands = Math.floor(safeQ / 2);
  for (let k = 1; k <= halfBands; k++) {
    const oppPlace = safeQ - k + 1;
    for (let i = 0; i < n; i++) {
      pairs.push({
        a: {poolId: groupIds[i]!, place: k},
        b: {poolId: groupIds[n - 1 - i]!, place: oppPlace},
      });
    }
  }
  // Banda do MEIO quando q é ímpar (o floor acima a descarta): posições k×k
  // entre grupos espelhados, cada par uma vez só (i < n/2). É o que faz q=1
  // funcionar (ex.: 4 grupos × 1 classificado → 1ºA×1ºD, 1ºB×1ºC); sem isso o
  // mata-mata saía VAZIO pra q=1 com mais de 2 grupos.
  if (safeQ % 2 === 1) {
    const mid = (safeQ + 1) / 2;
    for (let i = 0; i < Math.floor(n / 2); i++) {
      pairs.push({
        a: {poolId: groupIds[i]!, place: mid},
        b: {poolId: groupIds[n - 1 - i]!, place: mid},
      });
    }
  }
  return pairs;
}

/**
 * O total de classificados fecha uma chave SEM folga? Potência de 2 (2, 4, 8,
 * 16…). É o que separa os dois desenhos do mata-mata pós-grupos: fechou, cruza
 * os grupos em vagas fixas; não fechou (3, 6, 10…), vira eliminatória semeada
 * pela classificação entre grupos — ver `buildGroupsKnockoutMatches`.
 *
 * O teste antigo (`total >> 1` ser potência de 2) aceitava totais ÍMPARES por
 * causa do arredondamento. O app ainda usa esta regra para BLOQUEAR o que não
 * fecha (`isBalancedKnockoutQualifierCount`); o portal web já publica os dois.
 */
export function isBalancedQualifierTotal(totalQualifiers: number): boolean {
  return totalQualifiers >= 2 && (totalQualifiers & (totalQualifiers - 1)) === 0;
}

/**
 * Rodadas de um rodízio (round-robin) pelo "circle method": em cada rodada todo
 * time joga no máximo uma vez, então listar os jogos rodada a rodada distribui o
 * descanso de forma uniforme dentro do grupo. Com nº ímpar de times, um BYE
 * folga a cada rodada (pares com BYE são descartados).
 */
export function roundRobinRounds(ids: string[]): Array<[string, string]>[] {
  const teams = ids.filter((id) => id.trim().length > 0);
  if (teams.length < 2) return [];

  const BYE = "";
  const arr = [...teams];
  if (arr.length % 2 === 1) arr.push(BYE);

  const n = arr.length;
  const rounds: Array<[string, string]>[] = [];
  // O primeiro elemento fica fixo; os demais giram a cada rodada.
  const order = [...arr];
  for (let r = 0; r < n - 1; r++) {
    const round: Array<[string, string]> = [];
    for (let i = 0; i < n / 2; i++) {
      const a = order[i];
      const b = order[n - 1 - i];
      if (a !== BYE && b !== BYE) round.push([a, b]);
    }
    if (round.length > 0) rounds.push(round);
    // Rotaciona mantendo o índice 0 fixo.
    order.splice(1, 0, order.pop() as string);
  }
  return rounds;
}

export function buildGroupsKnockoutMatches(
  teamIds: string[],
  groups: Array<{id: string; teamIds: string[]}>,
  qualifiersPerGroup = 2,
  /** Modo "melhores campanhas": as K melhores da classificação geral passam,
   *  e `qualifiersPerGroup` deixa de valer. 0 = classificação por grupo. */
  overallQualifiers = 0,
  /** Modo "N por grupo + os melhores X-ésimos" (`extraQualifiersIssue`): com X
   *  > 0, `qualifiersPerGroup` é a colocação das X vagas extras. 0 = desligado. */
  extraQualifiers = 0,
): MatchDraft[] {
  const safeGroups =
    groups.length > 0
      ? groups
      : [
          {
            id: "A",
            teamIds: teamIds.slice(0, Math.ceil(teamIds.length / 2)),
          },
          {id: "B", teamIds: teamIds.slice(Math.ceil(teamIds.length / 2))},
        ];

  // Melhor sequência de jogos: cada grupo vira uma FILA de confrontos em ordem
  // de rodízio (circle method → descanso uniforme dentro do grupo); depois
  // intercalamos os grupos em rodízio simples (1 jogo de cada por vez, pulando
  // grupos esgotados). Assim jogos do mesmo grupo nunca ficam adjacentes →
  // nenhum time joga em matchNumber consecutivos.
  const groupQueues = safeGroups.map((group) => ({
    poolId: group.id,
    pairs: roundRobinRounds(group.teamIds).flat(),
  }));

  const groupMatches: MatchDraft[] = [];
  let matchNumber = 1;
  let remaining = true;
  while (remaining) {
    remaining = false;
    for (const queue of groupQueues) {
      const pair = queue.pairs.shift();
      if (!pair) continue;
      remaining = true;
      groupMatches.push({
        round: 0,
        matchType: "group",
        poolId: queue.poolId,
        teamAId: pair[0],
        teamBId: pair[1],
        isGroupMatch: true,
        matchNumber: matchNumber++,
      });
    }
  }

  // Melhores campanhas: eliminatória semeada pela classificação GERAL. K é
  // potência de 2 (`overallQualifiersIssue`), então não há folga.
  if (overallQualifiers > 0) {
    return [
      ...groupMatches,
      ...buildSingleEliminationKnockoutMatches(
        [],
        1,
        undefined,
        groupMatches.length + 1,
        overallQualifierEntrants(overallQualifiers),
      ),
    ];
  }

  const groupIds = safeGroups.map((g) => g.id);
  // N por grupo + os melhores X-ésimos: eliminatória semeada (1ºs, 2ºs…, depois
  // as X melhores Q-ésimas). O total é potência de 2 (`extraQualifiersIssue`),
  // então não há folga; o preenchimento usa as vagas `{place, rank}` de sempre.
  if (extraQualifiers > 0) {
    return [
      ...groupMatches,
      ...buildSingleEliminationKnockoutMatches(
        [],
        1,
        undefined,
        groupMatches.length + 1,
        extraQualifierEntrants(groupIds, qualifiersPerGroup, extraQualifiers),
      ),
    ];
  }

  const safeQualifiers = Math.max(1, qualifiersPerGroup);
  // Total fora de potência de 2 (3 grupos × 2 = 6…): não existe cruzamento
  // fixo que feche a chave. O mata-mata vira uma eliminatória semeada pela
  // classificação geral, com folga para os melhores — mesma planta e mesma
  // convenção de bye da eliminatória simples.
  if (!isBalancedQualifierTotal(groupIds.length * safeQualifiers)) {
    return [
      ...groupMatches,
      ...buildSingleEliminationKnockoutMatches(
        [],
        1,
        undefined,
        groupMatches.length + 1,
        rankedQualifierEntrants(groupIds, safeQualifiers),
      ),
    ];
  }

  const pairings = crossoverFirstRoundPairings(groupIds, qualifiersPerGroup);
  // matchNumberStart = total de jogos da fase de grupos + 1 → o mata-mata
  // continua a numeração sequencialmente (ex.: grupos terminam em #24, QF1 = #25).
  const knockoutMatches = buildSingleEliminationKnockoutMatches(
    [],
    1,
    pairings.map((pair) => ({
      teamAId: "",
      teamBId: "",
      teamAQualifier: pair.a,
      teamBQualifier: pair.b,
      teamADescription: qualifierSlotDescription(pair.a),
      teamBDescription: qualifierSlotDescription(pair.b),
    })),
    groupMatches.length + 1,
  );

  return [...groupMatches, ...knockoutMatches];
}

/** Identificador do grupo único do "todos contra todos". */
const ROUND_ROBIN_POOL_ID = "A";

/**
 * "Todos contra todos": uma tabela só, com todo o elenco, e em cima dela a
 * final (1º × 2º) e a disputa de 3º (3º × 4º).
 *
 * Estruturalmente é o `groups_knockout` degenerado — UM grupo, dois
 * classificados — e é de propósito: os jogos da tabela nascem `isGroupMatch`
 * no pool "A", então `computePoolStandings` monta a classificação e
 * `fillQualifierSlots` preenche os quatro nomes sozinho quando o último jogo da
 * tabela termina. O pódio também sai de graça: `Final` premia 1º/2º e
 * `Third Place` premia 3º/4º em `league-ranking`.
 *
 * O que NÃO é reaproveitado é `crossoverFirstRoundPairings`: com um grupo só o
 * cruzamento não tem o que cruzar, e a final é a única partida da chave.
 */
export function buildRoundRobinMatches(teamIds: string[]): MatchDraft[] {
  const teams = teamIds.map((id) => id.trim()).filter((id) => id.length > 0);
  const matches: MatchDraft[] = [];
  let matchNumber = 1;
  for (const [a, b] of roundRobinRounds(teams).flat()) {
    matches.push({
      round: 0,
      matchType: "group",
      poolId: ROUND_ROBIN_POOL_ID,
      teamAId: a,
      teamBId: b,
      isGroupMatch: true,
      matchNumber: matchNumber++,
    });
  }

  const teamA: QualifierSlot = {poolId: ROUND_ROBIN_POOL_ID, place: 1};
  const teamB: QualifierSlot = {poolId: ROUND_ROBIN_POOL_ID, place: 2};
  matches.push({
    round: 1,
    matchType: "Final",
    poolId: "",
    teamAId: "",
    teamBId: "",
    isGroupMatch: false,
    matchNumber: matchNumber++,
    teamAQualifier: teamA,
    teamBQualifier: teamB,
    teamADescription: qualifierSlotDescription(teamA),
    teamBDescription: qualifierSlotDescription(teamB),
  });

  // Disputa de 3º só existe quando a tabela tem 4º colocado: com 3 duplas a
  // vaga `{A,4}` nunca seria preenchida e a partida ficaria pendurada.
  if (teams.length >= 4) {
    const thirdA: QualifierSlot = {poolId: ROUND_ROBIN_POOL_ID, place: 3};
    const thirdB: QualifierSlot = {poolId: ROUND_ROBIN_POOL_ID, place: 4};
    matches.push({
      round: 1,
      matchType: "Third Place",
      poolId: "",
      teamAId: "",
      teamBId: "",
      isGroupMatch: false,
      matchNumber: matchNumber++,
      teamAQualifier: thirdA,
      teamBQualifier: thirdB,
      teamADescription: qualifierSlotDescription(thirdA),
      teamBDescription: qualifierSlotDescription(thirdB),
    });
  }

  return matches;
}

/** Chave eliminatória simples (sem fase de grupos). */
export function buildSingleEliminationMatches(teamIds: string[]): MatchDraft[] {
  return buildSingleEliminationKnockoutMatches(teamIds, 1);
}

/**
 * Ordem de seeding padrão de um bracket de tamanho `size` (potência de 2).
 * Retorna os números de seed (1-based) na ordem dos slots, de modo que seed 1
 * fique no topo e enfrente o pior seed, seed 2 no extremo oposto, etc. Quando
 * há menos equipes do que `size`, os seeds maiores (que não existem) viram
 * "byes" — e por construção cada bye cai numa partida distinta, contra um dos
 * melhores seeds, nunca dois byes na mesma partida.
 */
export function standardSeedSlots(size: number): number[] {
  if (size < 2) return [1];
  let slots = [1, 2];
  while (slots.length < size) {
    const sum = slots.length * 2 + 1;
    const next: number[] = [];
    for (const s of slots) {
      next.push(s);
      next.push(sum - s);
    }
    slots = next;
  }
  return slots;
}

/**
 * Quem ocupa uma posição da chave na largada: uma equipe já conhecida ou uma
 * vaga que a fase de grupos ainda vai decidir (aí `teamId` fica vazio).
 */
interface KnockoutEntrant {
  teamId: string;
  qualifier?: KnockoutQualifierSlot;
  description?: string;
}

type MatchSide = "A" | "B";

function entrantOnSide(match: MatchDraft, side: MatchSide): KnockoutEntrant | null {
  const teamId = (side === "A" ? match.teamAId : match.teamBId).trim();
  const qualifier = side === "A" ? match.teamAQualifier : match.teamBQualifier;
  if (!teamId && !qualifier) return null;
  const description =
    side === "A" ? match.teamADescription : match.teamBDescription;
  return {teamId, qualifier, description};
}

function placeEntrant(
  match: MatchDraft,
  side: MatchSide,
  entrant: KnockoutEntrant | undefined,
): void {
  if (!entrant) return;
  if (side === "A") {
    match.teamAId = entrant.teamId;
    if (entrant.qualifier) match.teamAQualifier = entrant.qualifier;
    if (entrant.description) match.teamADescription = entrant.description;
    return;
  }
  match.teamBId = entrant.teamId;
  if (entrant.qualifier) match.teamBQualifier = entrant.qualifier;
  if (entrant.description) match.teamBDescription = entrant.description;
}

interface FirstRoundOverride {
  teamAId?: string;
  teamBId?: string;
  teamAQualifier?: QualifierSlot;
  teamBQualifier?: QualifierSlot;
  teamADescription?: string;
  teamBDescription?: string;
}

function buildSingleEliminationKnockoutMatches(
  teamIds: string[],
  roundStart: number,
  firstRoundOverrides?: FirstRoundOverride[],
  matchNumberStart = 1,
  /** Entrantes já em ordem de seed (vagas de grupo por ranking). Sem isto, os
   *  entrantes são as próprias `teamIds`. */
  seededEntrants?: KnockoutEntrant[],
): MatchDraft[] {
  const entrants: KnockoutEntrant[] =
    seededEntrants ?? teamIds.map((teamId) => ({teamId}));
  const n = firstRoundOverrides?.length
    ? firstRoundOverrides.length * 2
    : entrants.length;
  if (n < 2) return [];

  const bracketSize = 1 << Math.ceil(Math.log2(n));
  // Posiciona as equipes nos slots pela ordem de seeding padrão: byes (slots
  // sem equipe) ficam distribuídos contra os melhores seeds, um por partida —
  // nunca agrupados numa partida "vazia × vazia" injogável.
  const padded: Array<KnockoutEntrant | undefined> = firstRoundOverrides
    ? []
    : standardSeedSlots(bracketSize).map((seed) => entrants[seed - 1]);

  const totalRounds = Math.log2(bracketSize);
  const rounds: MatchDraft[][] = [];

  for (let r = 0; r < totalRounds; r++) {
    const matchesInRound = bracketSize / (1 << (r + 1));
    const isFinal = r === totalRounds - 1;

    rounds[r] = [];
    for (let m = 0; m < matchesInRound; m++) {
      const isFirstRound = r === 0;
      const override = firstRoundOverrides?.[m];

      const draft: MatchDraft = {
        round: roundStart + r,
        matchType: isFinal ? "Final" : "knockout",
        poolId: "",
        teamAId: isFirstRound ? (override?.teamAId ?? "") : "",
        teamBId: isFirstRound ? (override?.teamBId ?? "") : "",
        isGroupMatch: false,
        // matchNumber definitivo é atribuído depois (numeração GLOBAL).
        matchNumber: 0,
      };

      if (isFirstRound && !override) {
        placeEntrant(draft, "A", padded[m * 2]);
        placeEntrant(draft, "B", padded[m * 2 + 1]);
      }

      if (isFirstRound && override) {
        if (override.teamAQualifier) {
          draft.teamAQualifier = override.teamAQualifier;
        }
        if (override.teamBQualifier) {
          draft.teamBQualifier = override.teamBQualifier;
        }
        if (override.teamADescription) {
          draft.teamADescription = override.teamADescription;
        }
        if (override.teamBDescription) {
          draft.teamBDescription = override.teamBDescription;
        }
      }

      rounds[r].push(draft);
    }
  }

  // Propaga byes APENAS da 1ª rodada para a 2ª. Com o seeding padrão, byes só
  // existem na 1ª rodada (cada um é uma partida "time × vazio" distinta), então
  // um único nível basta. Propagar além disso seria errado: uma partida da 2ª
  // rodada com um slot vazio normalmente está esperando o vencedor de um jogo
  // futuro — não é um bye — e empurrar o time adiante "pularia" essa partida.
  if (totalRounds > 1) {
    for (let i = 0; i < rounds[0]!.length; i++) {
      const match = rounds[0]![i]!;
      const a = entrantOnSide(match, "A");
      const b = entrantOnSide(match, "B");
      // Folga = exatamente um lado ocupado. Vale tanto para a equipe conhecida
      // quanto para a vaga de grupo: quem folga leva a vaga INTEIRA (regra e
      // descrição) para a rodada seguinte, e o preenchimento resolve os dois
      // lugares de uma vez quando os grupos terminam.
      const solo = a && !b ? a : !a && b ? b : null;
      if (!solo) continue;
      const nextIdx = Math.floor(i / 2);
      const next = rounds[1]?.[nextIdx];
      if (!next) continue;
      placeEntrant(next, slotForIndex(i) === "teamAId" ? "A" : "B", solo);
    }
  }

  // Disputa de 3º lugar: perdedores das semifinais (n >= 4 equipes reais).
  let thirdPlace: MatchDraft | null = null;
  if (n >= 4 && totalRounds >= 2) {
    thirdPlace = {
      round: roundStart + totalRounds - 1,
      matchType: "Third Place",
      poolId: "",
      teamAId: "",
      teamBId: "",
      isGroupMatch: false,
      matchNumber: 0,
    };
  }

  // Numeração GLOBAL: rodada 0 → ... → final → 3º lugar. O caller informa onde
  // a sequência começa (`matchNumberStart`) para que matchNumbers continuem a
  // contagem da fase de grupos quando existir.
  let counter = matchNumberStart;
  for (let r = 0; r < totalRounds; r++) {
    for (const m of rounds[r]!) {
      m.matchNumber = counter++;
    }
  }
  if (thirdPlace) thirdPlace.matchNumber = counter++;

  // Fia explicitamente o avanço de TODAS as rodadas. Antes a propagação era
  // implícita (por round+ceil(matchNumber/2)) e dependia de matchNumber por
  // rodada começar em 1 — incompatível com numeração global.
  for (let r = 0; r < totalRounds - 1; r++) {
    const cur = rounds[r]!;
    const nxt = rounds[r + 1]!;
    for (let i = 0; i < cur.length; i++) {
      const match = cur[i]!;
      const target = nxt[Math.floor(i / 2)]!;
      const slot = slotForIndex(i);
      match.winnerAdvance = advanceToSlot(
        target.matchNumber,
        slot,
        target.round,
      );
    }
  }

  if (thirdPlace) {
    const semis = rounds[totalRounds - 2]!;
    for (let i = 0; i < semis.length; i++) {
      const semi = semis[i]!;
      const slot = slotForIndex(i);
      semi.loserAdvance = advanceToSlot(
        thirdPlace.matchNumber,
        slot,
        thirdPlace.round,
      );
    }
  }

  // Placeholders "Vencedor Jogo #N" para slots à espera de uma partida anterior.
  // Pulamos slots já preenchidos por bye (1ª rodada → 2ª) ou por overrides (ex.:
  // qualifier de grupo). 3º lugar usa "Perdedor Jogo #N" das semifinais.
  for (let r = 1; r < totalRounds; r++) {
    const cur = rounds[r]!;
    const prev = rounds[r - 1]!;
    for (let i = 0; i < cur.length; i++) {
      const match = cur[i]!;
      const predA = prev[2 * i];
      const predB = prev[2 * i + 1];
      if (
        predA &&
        !match.teamAId.trim() &&
        !match.teamADescription
      ) {
        match.teamADescription = `Vencedor Jogo #${predA.matchNumber}`;
      }
      if (
        predB &&
        !match.teamBId.trim() &&
        !match.teamBDescription
      ) {
        match.teamBDescription = `Vencedor Jogo #${predB.matchNumber}`;
      }
    }
  }
  if (thirdPlace) {
    const semis = rounds[totalRounds - 2]!;
    if (semis[0] && !thirdPlace.teamADescription) {
      thirdPlace.teamADescription = `Perdedor Jogo #${semis[0].matchNumber}`;
    }
    if (semis[1] && !thirdPlace.teamBDescription) {
      thirdPlace.teamBDescription = `Perdedor Jogo #${semis[1].matchNumber}`;
    }
  }

  const result = rounds.flat();
  if (thirdPlace) result.push(thirdPlace);

  return result;
}

function slotForIndex(index: number): "teamAId" | "teamBId" {
  return index % 2 === 0 ? "teamAId" : "teamBId";
}

function advanceToSlot(
  matchNumber: number,
  teamSlot: "teamAId" | "teamBId",
  round?: number,
): BracketAdvanceSlot {
  return round !== undefined ?
    {matchNumber, teamSlot, round} :
    {matchNumber, teamSlot};
}

function advanceTo(
  target: MatchDraft,
  teamSlot: "teamAId" | "teamBId",
): BracketAdvanceSlot {
  return advanceToSlot(target.matchNumber, teamSlot);
}

/**
 * Gera a chave de dupla eliminação no modelo de SEMIFINAIS PARALELAS:
 *
 * - WB (winners) é uma eliminatória simples → produz campeão WB + vice WB
 *   (os dois finalistas da WB).
 * - LB (losers) recebe os perdedores das rodadas da WB EXCETO a final da WB e
 *   se resolve sozinha → produz campeão LB + vice LB.
 * - Grande Final: campeão WB × campeão LB.
 * - 3º lugar: vice WB (perdedor da final WB) × vice LB (perdedor da final LB).
 *   O perdedor da final da WB NÃO cai mais na LB (sem "reset").
 *
 * Os `matchNumber` seguem a ordem cronológica de jogo, intercalando WB e LB por
 * rodada (WB R1, LB R1, WB R2, LB R2, LB R3, WB R3, …, final WB, final LB,
 * 3º lugar, grande final).
 *
 * NOTA: a estrutura é exata para potências de 2 (4, 8, 16, 32…). Para outras
 * contagens usa-se preenchimento com BYE (slots vazios) que precisam ser
 * resolvidos no seeding/walkover — passo ainda não automatizado para a DE.
 */
/** Texto de placeholder ("Vencedor Jogo #N" / "Perdedor Jogo #N"). */
function sourceDescription(src: MatchInputSource): string {
  switch (src.type) {
    case "WINNER":
      return `Vencedor Jogo #${src.matchNumber}`;
    case "LOSER":
      return `Perdedor Jogo #${src.matchNumber}`;
    case "BYE":
      return "BYE";
    case "SEED":
      return "";
  }
}

/**
 * Materializa uma planta declarativa (`MatchDefinition[]`) em `MatchDraft[]`:
 * resolve SEED → teamId (pelo seeding), preenche placeholders para WINNER/LOSER
 * e conecta os avanços (`winnerAdvance`/`loserAdvance`) da partida de ORIGEM
 * para o slot da partida de DESTINO.
 */
export function buildMatchesFromDefinition(
  definition: MatchDefinition[],
  teamIds: string[],
): MatchDraft[] {
  validateBracketDefinition(definition);

  const drafts = new Map<number, MatchDraft>();

  const applySource = (
    draft: MatchDraft,
    slot: "teamAId" | "teamBId",
    src: MatchInputSource,
  ): void => {
    if (src.type === "SEED") {
      draft[slot] = teamIds[src.seed - 1] ?? "";
      return;
    }
    const descSlot = slot === "teamAId" ? "teamADescription" : "teamBDescription";
    const desc = sourceDescription(src);
    if (desc) draft[descSlot] = desc;
  };

  for (const def of definition) {
    const draft: MatchDraft = {
      round: def.round,
      matchType: bracketToMatchType(def.bracket),
      poolId: "",
      teamAId: "",
      teamBId: "",
      isGroupMatch: false,
      matchNumber: def.matchNumber,
    };
    applySource(draft, "teamAId", def.teamA);
    applySource(draft, "teamBId", def.teamB);
    drafts.set(def.matchNumber, draft);
  }

  const wire = (
    destMatchNumber: number,
    slot: "teamAId" | "teamBId",
    src: MatchInputSource,
  ): void => {
    if (src.type !== "WINNER" && src.type !== "LOSER") return;
    const source = drafts.get(src.matchNumber);
    if (!source) return;
    const advance: BracketAdvanceSlot = {matchNumber: destMatchNumber, teamSlot: slot};
    if (src.type === "WINNER") {
      source.winnerAdvance = advance;
    } else {
      source.loserAdvance = advance;
    }
  };

  for (const def of definition) {
    wire(def.matchNumber, "teamAId", def.teamA);
    wire(def.matchNumber, "teamBId", def.teamB);
  }

  return definition.map((def) => drafts.get(def.matchNumber)!);
}

export function buildDoubleEliminationMatches(teamIds: string[]): MatchDraft[] {
  const n = teamIds.length;
  if (n < 2) return [];

  // Quando existe uma planta estática para esse nº de equipes, usa-a (estrutura
  // desenhada à mão, com 3º lugar). Senão, cai no gerador algorítmico.
  const definition = BRACKET_DEFINITIONS[n];
  if (definition) return buildMatchesFromDefinition(definition, teamIds);

  const bracketSize = 1 << Math.ceil(Math.log2(n));
  const padded = [...teamIds];
  while (padded.length < bracketSize) padded.push("");

  const wbRoundCount = Math.log2(bracketSize);

  // ── Winners bracket ──
  const wb: MatchDraft[][] = [];
  let wbCount = bracketSize / 2;
  for (let j = 0; j < wbRoundCount; j++) {
    const bucket: MatchDraft[] = [];
    for (let i = 0; i < wbCount; i++) {
      bucket.push({
        round: j + 1,
        matchType: "WB",
        poolId: "",
        teamAId: j === 0 ? (padded[i * 2] ?? "") : "",
        teamBId: j === 0 ? (padded[i * 2 + 1] ?? "") : "",
        isGroupMatch: false,
        matchNumber: 0,
      });
    }
    wb.push(bucket);
    wbCount = wbCount / 2;
  }

  // ── Losers bracket (auto-contida; não recebe o perdedor da final da WB) ──
  // Tamanhos: B/4, B/4, B/8, B/8, … até 1. Rodadas pares (0-based) são "minor"
  // (sobreviventes da LB se enfrentam); ímpares são "major" (sobrevivente da LB
  // × perdedor que desce da WB). L = 2k-3 rodadas.
  const lb: MatchDraft[][] = [];
  if (bracketSize >= 4) {
    const lbRoundCount = 2 * wbRoundCount - 3;
    let count = bracketSize / 4;
    for (let r = 0; r < lbRoundCount; r++) {
      const bucket: MatchDraft[] = [];
      for (let i = 0; i < count; i++) {
        bucket.push({
          round: r + 1,
          matchType: "LB",
          poolId: "",
          teamAId: "",
          teamBId: "",
          isGroupMatch: false,
          matchNumber: 0,
        });
      }
      lb.push(bucket);
      if (r % 2 === 1 && count > 1) count = count / 2;
    }
  }

  const hasLosers = lb.length > 0;
  const thirdPlace: MatchDraft = {
    round: 1,
    matchType: "Third Place",
    poolId: "",
    teamAId: "",
    teamBId: "",
    isGroupMatch: false,
    matchNumber: 0,
  };
  const grandFinal: MatchDraft = {
    round: 1,
    matchType: "Final",
    poolId: "",
    teamAId: "",
    teamBId: "",
    isGroupMatch: false,
    matchNumber: 0,
  };

  // ── Numeração cronológica (intercalada por rodada) ──
  const ordered: MatchDraft[] = [];
  let matchNumber = 1;
  const emit = (bucket?: MatchDraft[]): void => {
    if (!bucket) return;
    for (const match of bucket) {
      match.matchNumber = matchNumber++;
      ordered.push(match);
    }
  };

  emit(wb[0]); // WB R1
  if (hasLosers) emit(lb[0]); // LB R1 (perdedores da WB R1)
  let nextLb = 1;
  for (let j = 1; j <= wbRoundCount - 2; j++) {
    emit(wb[j]); // WB R(j+1) intermediária
    if (nextLb < lb.length) emit(lb[nextLb++]); // major (recebe perdedores)
    if (nextLb < lb.length - 1) emit(lb[nextLb++]); // minor seguinte (não a final)
  }
  emit(wb[wbRoundCount - 1]); // final da WB
  while (nextLb < lb.length) emit(lb[nextLb++]); // final da LB (e restantes)
  if (hasLosers) emit([thirdPlace]);
  emit([grandFinal]);

  // ── Fiação de avanço (vencedor/perdedor), já com matchNumber atribuído ──
  // WB: vencedores avançam na WB.
  for (let j = 0; j < wbRoundCount - 1; j++) {
    for (let i = 0; i < wb[j].length; i++) {
      wb[j][i].winnerAdvance = advanceTo(wb[j + 1][Math.floor(i / 2)], slotForIndex(i));
    }
  }
  const wbFinal = wb[wbRoundCount - 1][0];
  wbFinal.winnerAdvance = advanceTo(grandFinal, "teamAId");
  if (hasLosers) wbFinal.loserAdvance = advanceTo(thirdPlace, "teamAId");

  if (hasLosers) {
    // Perdedores da WB R1 → primeira rodada (minor) da LB.
    for (let i = 0; i < wb[0].length; i++) {
      wb[0][i].loserAdvance = advanceTo(lb[0][Math.floor(i / 2)], slotForIndex(i));
    }
    // Perdedores das WB intermediárias R(j+1) → rodada "major" lb[2j-1] (teamB).
    for (let j = 1; j <= wbRoundCount - 2; j++) {
      const major = lb[2 * j - 1];
      if (!major) continue;
      for (let i = 0; i < wb[j].length; i++) {
        if (!major[i]) continue;
        wb[j][i].loserAdvance = advanceTo(major[i], "teamBId");
      }
    }

    // LB → LB: minor→major (mesma contagem, vencedor ocupa teamA) ou
    // major→minor (metade da contagem).
    for (let r = 0; r < lb.length - 1; r++) {
      const cur = lb[r];
      const nxt = lb[r + 1];
      if (cur.length === nxt.length) {
        for (let i = 0; i < cur.length; i++) {
          cur[i].winnerAdvance = advanceTo(nxt[i], "teamAId");
        }
      } else {
        for (let i = 0; i < cur.length; i++) {
          cur[i].winnerAdvance = advanceTo(nxt[Math.floor(i / 2)], slotForIndex(i));
        }
      }
    }

    // Final da LB: vencedor → grande final; perdedor → 3º lugar.
    const lbFinal = lb[lb.length - 1][0];
    lbFinal.winnerAdvance = advanceTo(grandFinal, "teamBId");
    lbFinal.loserAdvance = advanceTo(thirdPlace, "teamBId");
  }

  return ordered;
}
