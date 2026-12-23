import { kobRoundLabel, kobSideOfAthlete, type KobMatchState } from '@nexago/king-of-beach';
import {
  buildGroupStandings,
  displaySetScoreOf,
  distinctPoolIds,
  isBracketMatch,
  isGamesGroup,
  isKingOfBeachMatch,
  matchClosedSets,
  matchIsCanceled,
  matchIsCompleted,
  matchIsLive,
  matchLiveCurrentSet,
  matchSetWins,
  type GroupStanding,
  type MatchSet,
  type TournamentMatch,
} from '../data/matches-repository';

/** Seletores puros da experiência "acompanhar o torneio". Nenhum deles toca Firestore nem
 *  Angular — recebem a lista de partidas já carregada pelo `TournamentLiveStore` e devolvem
 *  as derivações que as abas Hoje / Partidas e a tela de Partida consomem. Ficam separados do
 *  store justamente pra poderem ser testados direto. */

/** Fuso canônico dos eventos, igual ao resto do portal e do app. Comparação de dia é sempre
 *  feita pelos componentes locais de São Paulo — nunca por `toISOString()`, que desloca o dia. */
const SP_DATE_KEY = new Intl.DateTimeFormat('en-CA', {
  timeZone: 'America/Sao_Paulo',
  year: 'numeric',
  month: '2-digit',
  day: '2-digit',
});

export function saoPauloDateKey(date: Date): string {
  return SP_DATE_KEY.format(date);
}

export function isSameSaoPauloDay(a: Date, b: Date): boolean {
  return saoPauloDateKey(a) === saoPauloDateKey(b);
}

export type MatchSide = 'A' | 'B';

/** Os campos que dizem de quem é cada lado. `kob` é opcional porque a HOME reaproveita estas
 *  funções com `ArenaMatch`, um tipo mais magro do mesmo documento. */
export type MatchSideFields = Pick<TournamentMatch, 'teamAId' | 'teamBId'> & { kob?: KobMatchState | null };

/** De que lado da partida o atleta está, ou `null` se a partida não é dele.
 *
 *  No Rei/Rainha da Praia `teamAId`/`teamBId` são uma chave de lado que muda a cada rodada e não
 *  é a inscrição de ninguém: o lado sai do elenco da rodada (`kob.sideA`/`kob.sideB`), que guarda
 *  o id solo de cada atleta. Vaga (elenco vazio) nunca é de ninguém. */
export function sideOf(m: MatchSideFields, myTeamIds: ReadonlySet<string>): MatchSide | null {
  if (m.kob) return kobSideOfAthlete(m.kob, myTeamIds);
  if (m.teamAId && myTeamIds.has(m.teamAId)) return 'A';
  if (m.teamBId && myTeamIds.has(m.teamBId)) return 'B';
  return null;
}

export function isMyMatch(m: MatchSideFields, myTeamIds: ReadonlySet<string>): boolean {
  return sideOf(m, myTeamIds) !== null;
}

export type MatchOutcome = 'win' | 'loss' | null;

/** Resultado sob a ótica do atleta. `null` enquanto a partida não terminou.
 *
 *  O parâmetro é o subconjunto de campos que a função realmente lê, e não `TournamentMatch`
 *  inteiro, para que a HOME possa reaproveitá-la: lá as partidas chegam como `ArenaMatch`
 *  (`teams-repository`), um tipo mais magro do mesmo documento. Todos os chamadores que passam
 *  `TournamentMatch` continuam válidos. */
export function outcomeOf(
  m: Pick<TournamentMatch, 'status' | 'winnerId'> & MatchSideFields,
  myTeamIds: ReadonlySet<string>,
): MatchOutcome {
  if (!matchIsCompleted(m) || !m.winnerId) return null;
  const side = sideOf(m, myTeamIds);
  if (side === null) return null;
  const myTeamId = side === 'A' ? m.teamAId : m.teamBId;
  return m.winnerId === myTeamId ? 'win' : 'loss';
}

/** Uma partida ainda vai acontecer (não terminou nem foi cancelada). */
export function isPending(m: TournamentMatch): boolean {
  return !matchIsCompleted(m) && !matchIsCanceled(m);
}

/** Ordem cronológica com as sem horário no fim — usada em toda listagem por tempo. */
export function byScheduleTime(a: TournamentMatch, b: TournamentMatch): number {
  const ta = a.scheduleTime?.getTime();
  const tb = b.scheduleTime?.getTime();
  if (ta == null && tb == null) return a.matchNumber - b.matchNumber;
  if (ta == null) return 1;
  if (tb == null) return -1;
  return ta - tb || a.matchNumber - b.matchNumber;
}

export function myMatches(matches: readonly TournamentMatch[], myTeamIds: ReadonlySet<string>): TournamentMatch[] {
  return matches.filter((m) => isMyMatch(m, myTeamIds));
}

/** A partida que o atleta precisa ver agora: a que está em quadra ganha de qualquer agendada;
 *  entre as agendadas, a mais próxima. Partidas sem horário só entram se não houver nenhuma
 *  com horário — é o caso da chave que ainda não foi agendada. */
export function nextMatchOf(matches: readonly TournamentMatch[], myTeamIds: ReadonlySet<string>): TournamentMatch | null {
  const mine = myMatches(matches, myTeamIds).filter(isPending);
  if (mine.length === 0) return null;
  const live = mine.filter(matchIsLive).sort(byScheduleTime);
  if (live.length > 0) return live[0]!;
  const scheduled = mine.filter((m) => m.scheduleTime != null).sort(byScheduleTime);
  if (scheduled.length > 0) return scheduled[0]!;
  return [...mine].sort((a, b) => a.matchNumber - b.matchNumber)[0] ?? null;
}

/**
 * Uma partida pertence ao dia de referência quando tem âncora de tempo nesse dia — horário
 * agendado OU início real —, ou quando não tem âncora nenhuma e o torneio está rolando hoje.
 *
 * As duas âncoras valem INDEPENDENTEMENTE, não em cascata: partida agendada pra ontem que só
 * entrou em quadra hoje pertence a hoje também. Torneio que atrasa e empurra jogo pro dia
 * seguinte é rotina, e a versão em cascata (`matchStartedAt` só quando não há `scheduleTime`)
 * prenderia esse jogo no dia em que ele não aconteceu.
 *
 * Ter âncora de outro dia, por outro lado, é resposta definitiva: sem isso a partida de ontem
 * reapareceria hoje em todo torneio de mais de um dia.
 *
 * Sem âncora nenhuma exige partida em aberto: não há evidência de que ela é de hoje além da
 * janela do torneio, e afirmar resultado de partida sem dia conhecido é pior que omitir.
 */
export function matchBelongsToDay(m: TournamentMatch, reference: Date, tournamentRunningToday: boolean): boolean {
  if (m.scheduleTime != null && isSameSaoPauloDay(m.scheduleTime, reference)) return true;
  if (m.matchStartedAt != null && isSameSaoPauloDay(m.matchStartedAt, reference)) return true;
  if (m.scheduleTime != null || m.matchStartedAt != null) return false;
  if (!tournamentRunningToday) return false;
  return !matchIsCompleted(m) && !matchIsCanceled(m);
}

/** Minhas partidas do dia de referência, em ordem cronológica — a timeline "Seu dia no torneio".
 *  As sem horário vão pro fim, por `matchNumber` (ver `byScheduleTime`).
 *
 *  `tournamentRunningToday` tem default `false` de propósito: preserva o comportamento antigo
 *  pra quem não sabe as datas do torneio. */
export function myDayTimeline(
  matches: readonly TournamentMatch[],
  myTeamIds: ReadonlySet<string>,
  reference: Date,
  tournamentRunningToday = false,
): TournamentMatch[] {
  return myMatches(matches, myTeamIds)
    .filter((m) => matchBelongsToDay(m, reference, tournamentRunningToday))
    .sort(byScheduleTime);
}

/** Partida de mata-mata: fora de grupo e fora do Rei/Rainha da Praia, que também não tem
 *  `poolId` mas não elimina ninguém a cada jogo. */
export function isKnockoutMatch(m: Pick<TournamentMatch, 'isGroupMatch' | 'poolId' | 'matchType' | 'kob'>): boolean {
  return !m.isGroupMatch && !m.poolId && !isKingOfBeachMatch(m);
}

/** Existe mata-mata pendente na categoria enquanto o atleta segue vivo? Serve pro rodapé
 *  "adversário e quadra saem ao fim dos grupos" — o protótipo mostra essa linha, mas os slots
 *  do bracket ainda não têm o teamId do atleta, então não dá pra tratá-la como partida dele. */
export function hasPendingKnockout(matches: readonly TournamentMatch[], categoryId: string): boolean {
  return matches.some((m) => m.categoryId === categoryId && isKnockoutMatch(m) && isPending(m));
}

/** O atleta já perdeu alguma partida do MATA-MATA desta categoria — eliminado, mesmo que a
 *  chave ainda tenha jogos pendentes de outras duplas (ver `hasPendingKnockout`). Mesma decisão
 *  de `winsToTitleOf` (`focus/focus-journey.ts`): NÃO tenta detectar eliminação que aconteceu só
 *  na fase de grupos (grupo encerrado, atleta não classificado) — exigiria simular o desempate,
 *  o mesmo custo que `qualificationOf` se recusa a pagar antes do grupo estar 100% encerrado. */
export function eliminatedFromKnockout(matches: readonly TournamentMatch[], categoryId: string, myTeamIds: ReadonlySet<string>): boolean {
  return matches.some(
    (m) => m.categoryId === categoryId && isKnockoutMatch(m) && sideOf(m, myTeamIds) !== null && outcomeOf(m, myTeamIds) === 'loss',
  );
}

/** Partidas em quadra agora. Sem `categoryId`, varre o torneio inteiro. */
export function liveMatchesOf(matches: readonly TournamentMatch[], categoryId?: string): TournamentMatch[] {
  return matches.filter((m) => matchIsLive(m) && (!categoryId || m.categoryId === categoryId)).sort(byScheduleTime);
}

export interface RoundGroup {
  round: number;
  /** Posição da rodada no grupo, 1-based. O campo `round` do Firestore é um índice interno que
   *  em muitos torneios começa em zero — "Rodada 0" não significa nada para o atleta. */
  displayNumber: number;
  matches: TournamentMatch[];
  /** Horário da rodada = o mais cedo entre as partidas dela. */
  startAt: Date | null;
  allCompleted: boolean;
  hasLive: boolean;
}

/** Partidas de fase de grupos agrupadas por rodada — a lista da sub-visão "Partidas".
 *  `poolId` nulo junta todos os grupos da categoria (o filtro "Todos"). */
export function roundGroupsOf(matches: readonly TournamentMatch[], poolId: string | null): RoundGroup[] {
  const pool = matches.filter((m) => (poolId == null ? m.poolId.length > 0 : m.poolId === poolId)).sort(byScheduleTime);
  const byRound = new Map<number, TournamentMatch[]>();
  for (const m of pool) {
    const list = byRound.get(m.round);
    if (list) list.push(m);
    else byRound.set(m.round, [m]);
  }
  return [...byRound.entries()]
    .sort((a, b) => a[0] - b[0])
    .map(([round, list], index) => {
      const times = list.map((m) => m.scheduleTime?.getTime()).filter((t): t is number => t != null);
      return {
        round,
        displayNumber: index + 1,
        matches: list,
        startAt: times.length > 0 ? new Date(Math.min(...times)) : null,
        allCompleted: list.every((m) => matchIsCompleted(m) || matchIsCanceled(m)),
        hasLive: list.some(matchIsLive),
      };
    });
}

/** Número da rodada como o atleta a enxerga (1-based), a partir do `round` cru da partida. */
export function roundDisplayNumberOf(matches: readonly TournamentMatch[], poolId: string, round: number): number {
  const groups = roundGroupsOf(matches, poolId);
  return groups.find((g) => g.round === round)?.displayNumber ?? round + 1;
}

/** A rodada que decide a classificação é a última do grupo. */
export function isDecidingRound(groups: readonly RoundGroup[], round: number): boolean {
  const last = groups[groups.length - 1];
  return last != null && last.round === round && !last.allCompleted;
}

export interface CampaignEntry {
  label: string;
  detail: string;
}

/** "Como a dupla chegou até aqui": desempenho no grupo + os mata-matas já vencidos.
 *  Tudo derivado das partidas da categoria — nenhum campo novo no Firestore.
 *
 *  `knockoutRoundsOfCategory` é repassado direto pra `knockoutLabelOf` — ver a doc dela sobre por
 *  que o parâmetro é obrigatório (`knockoutRounds`, `focus/focus-journey.ts`, é quem calcula). */
export function campaignOf(
  matches: readonly TournamentMatch[],
  teamId: string,
  opponentNameOf: (opponentTeamId: string) => string,
  knockoutRoundsOfCategory: readonly number[],
): CampaignEntry[] {
  if (!teamId) return [];
  // No Rei/Rainha da Praia o id do lado muda a cada rodada: "esta dupla" não tem campanha.
  const mine = matches.filter((m) => !isKingOfBeachMatch(m) && (m.teamAId === teamId || m.teamBId === teamId));
  const entries: CampaignEntry[] = [];

  const groupMatches = mine.filter((m) => m.poolId && matchIsCompleted(m));
  if (groupMatches.length > 0) {
    const wins = groupMatches.filter((m) => m.winnerId === teamId).length;
    entries.push({
      label: groupLabelOf(groupMatches[0]!.poolId, matches),
      detail: `${wins}V ${groupMatches.length - wins}D`,
    });
  }

  for (const m of mine.filter((k) => !k.poolId && matchIsCompleted(k) && k.winnerId === teamId).sort((a, b) => a.matchNumber - b.matchNumber)) {
    const opponentId = m.teamAId === teamId ? m.teamBId : m.teamAId;
    const [a, b] = matchSetWins(m);
    const mySets = m.teamAId === teamId ? a : b;
    const theirSets = m.teamAId === teamId ? b : a;
    entries.push({
      label: knockoutLabelOf(m, knockoutRoundsOfCategory),
      detail: `V ${mySets}–${theirSets} vs ${opponentNameOf(opponentId)}`,
    });
  }

  return entries;
}

/** Letra do grupo pela posição do poolId na ordem alfabética dos grupos da categoria. */
export function groupLabelOf(poolId: string, matches: readonly TournamentMatch[]): string {
  const pools = [...new Set(matches.filter((m) => m.poolId).map((m) => m.poolId))].sort();
  const index = pools.indexOf(poolId);
  return index >= 0 ? `Grupo ${String.fromCharCode(65 + index)}` : 'Grupo';
}

const KNOCKOUT_LABELS: Record<string, string> = {
  final: 'Final',
  'grand final': 'Grand final',
  'grand_final': 'Grand final',
  'third place': '3º lugar',
  'third_place': '3º lugar',
  'semi-final': 'Semifinal',
  semifinal: 'Semifinal',
  'quarter-final': 'Quartas',
  quarterfinal: 'Quartas',
  'round of 16': 'Oitavas',
  'round of 32': '16 avos',
  // WB/LB (dupla eliminação, `category-bracket-builders.ts`) entram no mapa como caminho
  // preferencial pelo mesmo motivo de 'final'/'third place': o round de cada lado numera a
  // própria chave (WB e LB recomeçam do 1), então "distância até a final" não tem sentido pra
  // eles — ver `knockoutLabelOf` abaixo.
  wb: 'WB',
  lb: 'LB',
};

/** Rótulo por distância até a final (1 = final, 2 = semifinal…) — só usado quando o `matchType`
 *  não bate com nenhuma chave do mapa acima. `buildSingleEliminationMatches`/
 *  `buildGroupsKnockoutMatches` (`functions/src/category-bracket-builders.ts`) gravam `'knockout'`
 *  pra toda rodada que não é a final, sem distinguir quartas de semifinal por `matchType` — só o
 *  `round` carrega essa informação, junto da lista de rounds de mata-mata da categoria.
 *
 *  Vai até distância 7 (64 avos, ~128 duplas): o gerador não tem teto de duplas
 *  (`organizer-category-ops.ts`), e uma categoria de 33-64 duplas já produz 6 rodadas (achado do
 *  round 1 de fix — a tabela parava em 5 e a 1ª rodada dessas chaves caía no fallback genérico). */
const POSITIONAL_KNOCKOUT_LABELS: Record<number, string> = {
  1: 'Final',
  2: 'Semifinal',
  3: 'Quartas',
  4: 'Oitavas',
  5: '16 avos',
  6: '32 avos',
  7: '64 avos',
};

/** `null` quando o round da partida não está em `knockoutRoundsOfCategory` (dado inconsistente)
 *  ou a distância não tem rótulo definido (chave maior que 64 avos, hoje só teórico) — quem chama
 *  cai pro fallback final de `knockoutLabelOf`, nunca pro `matchType` cru. */
function positionalKnockoutLabelOf(round: number, knockoutRoundsOfCategory: readonly number[]): string | null {
  const index = knockoutRoundsOfCategory.indexOf(round);
  if (index < 0) return null;
  const distanceFromFinal = knockoutRoundsOfCategory.length - index;
  return POSITIONAL_KNOCKOUT_LABELS[distanceFromFinal] ?? null;
}

/**
 * Rótulo em pt-BR da fase de mata-mata de uma partida.
 *
 * Caminho preferencial: o mapa acima, quando `matchType` bate com um valor conhecido — inclui
 * 'Final'/'Third Place'/'WB'/'LB', que carregam significado que a posição sozinha não dá (WB/LB
 * numeram rounds pela própria chave, não por distância até a final).
 *
 * Fallback posicional: quando `matchType` não resolve pelo mapa — hoje, só o `'knockout'` que o
 * gerador de eliminatória simples grava pra toda rodada que não é a final (achado do bug: ver
 * `category-bracket-builders.ts`) — a fase vira a distância da partida até a final dentro de
 * `knockoutRoundsOfCategory` (rodadas de mata-mata da categoria, em ordem — `knockoutRounds` em
 * `focus/focus-journey.ts`). O parâmetro é OBRIGATÓRIO de propósito: opcional aqui deixaria fácil
 * esquecer de passar a lista e cair de volta no "Knockout" em inglês, calado.
 *
 * Último fallback: `Rodada ${round}` — NUNCA o `matchType` cru capitalizado (removido no round 1
 * de fix). Os três geradores só gravam valores do mapa ou `'knockout'`, então nada real precisa de
 * um terceiro caminho; manter a capitalização vazava "Knockout" (ou qualquer outro `matchType`
 * bruto) sempre que a posição também não resolvesse — chave maior que a tabela acima cobre, ou um
 * `matchType` desconhecido dentro de dupla eliminação, onde `knockoutRoundsOfCategory` mistura as
 * rodadas independentes de WB e LB e uma posição "resolvida" ali seria só coincidência, nunca um
 * dado confiável.
 */
export function knockoutLabelOf(
  m: Pick<TournamentMatch, 'matchType' | 'round' | 'qualify' | 'kob'>,
  knockoutRoundsOfCategory: readonly number[],
): string {
  // Rei/Rainha da Praia não é mata-mata, mas chega aqui por não ter grupo (`poolId` vazio): a
  // fase vem do próprio jogo. A posição rotularia a última rodada do rodízio como "Final".
  if (m.kob) return kobRoundLabel(m.kob, m.round);
  if (isKingOfBeachMatch(m)) return `Rodada ${m.round}`;
  // Qualify nunca tem Final: a distância até a última rodada o rotularia "Final"/"Semifinal".
  if (m.qualify) return `Qualify · Rodada ${m.round}`;
  const key = m.matchType.trim().toLowerCase();
  const mapped = KNOCKOUT_LABELS[key];
  if (mapped) return mapped;
  return positionalKnockoutLabelOf(m.round, knockoutRoundsOfCategory) ?? `Rodada ${m.round}`;
}

/** Sets já fechados + o set em andamento (mesa ponto a ponto ou `liveScore` agregado — ver
 *  `matchLiveCurrentSet`), prontos pra renderizar em coluna. */
export interface DisplaySet {
  index: number;
  a: number;
  b: number;
  inProgress: boolean;
  /** Partida de games: ponto do game em andamento (0/15/30/40/AD ou pontos do tie-break). */
  game?: { a: string; b: string };
}

export function displaySetsOf(m: TournamentMatch): DisplaySet[] {
  const closed: MatchSet[] = matchClosedSets(m);
  // Super tie-break fechado (gravado 1×0) entra com os pontos dele.
  const sets: DisplaySet[] = closed.map((s, i) => ({ index: i + 1, ...displaySetScoreOf(m, i, s), inProgress: false }));
  // O set em andamento só existe enquanto a partida roda (e só aparece com ponto marcado):
  // depois de encerrada, `sets` já o contém.
  const live = matchLiveCurrentSet(m);
  if (live?.superTiebreak) {
    // Super tie-break em andamento: o set fica 0-0; os pontos dele são o placar do set.
    const game = m.currentGame ?? { a: 0, b: 0 };
    if (game.a > 0 || game.b > 0) sets.push({ index: sets.length + 1, a: game.a, b: game.b, inProgress: true });
  } else if (live && (live.a > 0 || live.b > 0 || (live.game != null && (live.game.a !== '0' || live.game.b !== '0')))) {
    const set: DisplaySet = { index: sets.length + 1, a: live.a, b: live.b, inProgress: true };
    sets.push(live.game ? { ...set, game: live.game } : set);
  }
  return sets;
}

/** Duplas já escaladas em alguma partida de mata-mata. Recebe as partidas da CATEGORIA. No modo
 *  "melhores campanhas" é o único sinal confiável de quem classificou: o servidor só preenche as
 *  vagas quando todos os grupos terminam. */
export function knockoutTeamIdsOf(matches: readonly TournamentMatch[]): ReadonlySet<string> {
  return new Set(
    matches
      .filter(isBracketMatch)
      .flatMap((m) => [m.teamAId, m.teamBId])
      .filter((id) => id.length > 0),
  );
}

/** Toda vaga da 1ª rodada do mata-mata já tem dono. No modo "melhores campanhas" não há folga
 *  (K é potência de 2), então rodada cheia = classificados definidos. */
function knockoutFirstRoundFilled(matches: readonly TournamentMatch[]): boolean {
  const knockout = matches.filter(isBracketMatch);
  if (knockout.length === 0) return false;
  const firstRound = Math.min(...knockout.map((m) => m.round));
  return knockout.filter((m) => m.round === firstRound).every((m) => m.teamAId.length > 0 && m.teamBId.length > 0);
}

export interface QualificationInfo {
  rank: number;
  qualifies: boolean;
  /** Dá pra afirmar `qualifies`. Por grupo: o grupo terminou e a posição é definitiva. Melhores
   *  campanhas: o mata-mata já diz quem passou — o fim do grupo sozinho (`remainingMatches === 0`)
   *  NÃO basta, porque a vaga depende dos outros grupos. */
  decided: boolean;
  remainingMatches: number;
  qualifiersPerGroup: number;
}

/** Situação do atleta no grupo. Deliberadamente conservador: só afirma classificação quando
 *  todas as partidas do grupo acabaram. Antes disso, dizer "você já está classificado" exigiria
 *  simular cenário a cenário com os critérios de desempate — e errar isso num app de torneio
 *  é pior do que informar a posição parcial. */
export function qualificationOf(
  matches: readonly TournamentMatch[],
  poolId: string,
  myTeamId: string | null,
  standings: readonly { teamId: string }[],
  qualifiersPerGroup: number,
  /** K do modo "melhores campanhas"; 0 = por grupo. */
  overallQualifiers = 0,
  /** X das vagas extras ("2 por grupo + os X melhores 3ºs"); 0 = por grupo puro. Ignorado com
   *  `overallQualifiers` > 0. */
  extraQualifiers = 0,
): QualificationInfo | null {
  if (!myTeamId || !poolId) return null;
  const index = standings.findIndex((s) => s.teamId === myTeamId);
  if (index < 0) return null;
  const poolMatches = matches.filter((m) => m.poolId === poolId);
  const remaining = poolMatches.filter((m) => isPending(m)).length;
  const info = { rank: index + 1, remainingMatches: remaining, qualifiersPerGroup };
  // Vagas extras ("2 por grupo + os 4 melhores 3ºs"): só a Q-ésima colocada foge da regra por
  // grupo — 1…Q−1 passam e abaixo de Q fica fora, como sempre. A Q-ésima depende dos outros grupos.
  if (overallQualifiers <= 0 && extraQualifiers > 0 && index === qualifiersPerGroup - 1) {
    const categoryId = poolMatches.find((m) => m.teamAId === myTeamId || m.teamBId === myTeamId)?.categoryId ?? '';
    const extra = extraQualifiersOf(matches, categoryId, qualifiersPerGroup, extraQualifiers);
    const qualifies = extra.teamIds.has(myTeamId);
    return { ...info, qualifies, decided: qualifies || (remaining === 0 && extra.decided) };
  }
  if (overallQualifiers <= 0) return { ...info, qualifies: index < qualifiersPerGroup, decided: remaining === 0 };

  // Melhores campanhas: a colocação no grupo não decide nada. Classificou quem o servidor já pôs
  // no mata-mata; ficou fora quem terminou o grupo e viu a 1ª rodada fechar sem ele; no resto,
  // indefinido. O mata-mata é o da categoria deste grupo — sem achá-la, fica indefinido.
  const categoryId = poolMatches.find((m) => m.teamAId === myTeamId || m.teamBId === myTeamId)?.categoryId;
  const categoryMatches = matches.filter((m) => m.categoryId === categoryId);
  const qualifies = knockoutTeamIdsOf(categoryMatches).has(myTeamId);
  return { ...info, qualifies, decided: qualifies || (remaining === 0 && knockoutFirstRoundFilled(categoryMatches)) };
}

/** Fecho da nota de grupo ENCERRADO no modo "melhores campanhas", pra quem não está no mata-mata:
 *  só diz que ficou fora quando a chave já fechou sem a dupla. */
export function overallOutcomeTextOf(info: Pick<QualificationInfo, 'decided'>, overallQualifiers: number): string {
  return info.decided
    ? `Passavam as ${overallQualifiers} melhores campanhas entre todos os grupos.`
    : 'A vaga sai da classificação geral entre os grupos.';
}

/** Resultado das vagas extras de uma categoria ("N por grupo + os X melhores Q-ésimos"). */
export interface ExtraQualifiersOutcome {
  /** Todos os grupos da categoria terminaram: as vagas extras estão definidas. Antes disso toda
   *  Q-ésima colocada está "em disputa" — nunca eliminada. */
  decided: boolean;
  /** As Q-ésimas colocadas que levaram uma vaga extra (vazio enquanto não decidido, salvo quem o
   *  servidor já escalou no mata-mata). */
  teamIds: ReadonlySet<string>;
}

/** Linha de campanha usada na comparação entre grupos — mesma base de `PoolTableRow` do servidor. */
type CampaignRow = Pick<GroupStanding, 'teamId' | 'wins' | 'losses' | 'setsWon' | 'setsLost' | 'gamesWon' | 'gamesLost'>;

/** `x/px` maior primeiro, sem divisão (jogo zerado conta como 1) — `compareAverageDesc` do servidor. */
function compareAverageDesc(x: number, px: number, y: number, py: number): number {
  return y * Math.max(px, 1) - x * Math.max(py, 1);
}

/** Campanha de `a` contra a de `b`, melhor primeiro — espelha `compareCampaignDesc` de
 *  `functions/src/group-standings.ts`: tudo por MÉDIA por jogo (aproveitamento; só em esporte de
 *  sets o saldo de sets; saldo de pontos; pontos feitos). 0 = empate total. */
function compareCampaignDesc(a: CampaignRow, b: CampaignRow, usesSets: boolean): number {
  const playedA = a.wins + a.losses;
  const playedB = b.wins + b.losses;
  const byWins = compareAverageDesc(a.wins, playedA, b.wins, playedB);
  if (byWins !== 0) return byWins;
  if (usesSets) {
    const bySets = compareAverageDesc(a.setsWon - a.setsLost, playedA, b.setsWon - b.setsLost, playedB);
    if (bySets !== 0) return bySets;
  }
  const byDiff = compareAverageDesc(a.gamesWon - a.gamesLost, playedA, b.gamesWon - b.gamesLost, playedB);
  if (byDiff !== 0) return byDiff;
  return compareAverageDesc(a.gamesWon, playedA, b.gamesWon, playedB);
}

/**
 * Quem levou as vagas extras do grupos + mata-mata (`extraQualifiers` = X > 0, Q =
 * `qualifiersPerGroup`): as X melhores Q-ésimas colocadas entre todos os grupos da categoria.
 *
 * O mata-mata é a fonte de verdade: se o servidor já escalou alguma Q-ésima nele, valem as que
 * estão lá. Sem isso, e só com TODOS os grupos encerrados, a ordem sai da mesma comparação do
 * servidor (`rankQualifiersAcrossGroups`), com a ordem dos grupos (A antes de B) no empate total.
 * Com grupo em andamento, nada está decidido.
 */
export function extraQualifiersOf(
  matches: readonly TournamentMatch[],
  categoryId: string,
  qualifiersPerGroup: number,
  extraQualifiers: number,
): ExtraQualifiersOutcome {
  const categoryMatches = matches.filter((m) => m.categoryId === categoryId);
  const poolMatches = categoryMatches.filter((m) => m.poolId);
  if (extraQualifiers <= 0 || qualifiersPerGroup < 1 || poolMatches.length === 0) return { decided: false, teamIds: new Set() };

  // Grupos em ordem (A, B, C…): a ordem é o último desempate.
  const placed = distinctPoolIds(poolMatches)
    .map((poolId) => buildGroupStandings(categoryMatches, categoryId, poolId)[qualifiersPerGroup - 1])
    .filter((row): row is GroupStanding => row !== undefined);
  const knockout = knockoutTeamIdsOf(categoryMatches);
  const inKnockout = new Set(placed.map((row) => row.teamId).filter((id) => knockout.has(id)));
  const decided = !poolMatches.some(isPending);
  if (!decided || inKnockout.size > 0) return { decided, teamIds: inKnockout };

  const usesSets = isGamesGroup(poolMatches);
  const ranked = placed
    .map((row, groupIndex) => ({ row, groupIndex }))
    .sort((a, b) => compareCampaignDesc(a.row, b.row, usesSets) || a.groupIndex - b.groupIndex);
  return { decided, teamIds: new Set(ranked.slice(0, extraQualifiers).map(({ row }) => row.teamId)) };
}

/**
 * Destaque de "classifica" de cada linha da tabela de um grupo, nos três modos:
 *  - melhores campanhas: só quem já está no mata-mata (a posição no grupo não garante nada);
 *  - vagas extras: 1…Q−1 sempre; a Q-ésima só se levou uma das X vagas (`extraQualifiersOf`);
 *  - por grupo: os Q primeiros.
 * `matches` são as partidas da categoria (ou do torneio — recorta por `categoryId`).
 */
export function tableQualifierOf(
  matches: readonly TournamentMatch[],
  categoryId: string,
  qualifiersPerGroup: number,
  overallQualifiers = 0,
  extraQualifiers = 0,
): (teamId: string, index: number) => boolean {
  if (overallQualifiers > 0) {
    const knockout = knockoutTeamIdsOf(matches.filter((m) => m.categoryId === categoryId));
    return (teamId) => knockout.has(teamId);
  }
  if (extraQualifiers > 0) {
    const extra = extraQualifiersOf(matches, categoryId, qualifiersPerGroup, extraQualifiers).teamIds;
    return (teamId, index) => index < qualifiersPerGroup - 1 || (index === qualifiersPerGroup - 1 && extra.has(teamId));
  }
  return (_teamId, index) => index < qualifiersPerGroup;
}

/** "os 4 melhores 3ºs" / "o melhor 3º". */
function bestPlacedOf(qualifiersPerGroup: number, extraQualifiers: number): string {
  const place = `${qualifiersPerGroup}º`;
  return extraQualifiers === 1 ? `o melhor ${place}` : `os ${extraQualifiers} melhores ${place}s`;
}

/** "2 por grupo + os 4 melhores 3ºs" — a regra das vagas extras, sem verbo. */
export function extraQualifiersRuleOf(qualifiersPerGroup: number, extraQualifiers: number): string {
  const direct = qualifiersPerGroup - 1;
  const extra = bestPlacedOf(qualifiersPerGroup, extraQualifiers);
  return direct > 0 ? `${direct} por grupo + ${extra}` : extra;
}

/** "2 por grupo + os 4 melhores 3ºs avançam." */
export function extraQualifiersAdvanceTextOf(qualifiersPerGroup: number, extraQualifiers: number): string {
  const rule = extraQualifiersRuleOf(qualifiersPerGroup, extraQualifiers);
  const singular = qualifiersPerGroup <= 1 && extraQualifiers === 1;
  return `${rule.charAt(0).toUpperCase()}${rule.slice(1)} ${singular ? 'avança' : 'avançam'}.`;
}

/** Fecho da nota de grupo ENCERRADO com vagas extras, pra quem não avançou. A Q-ésima colocada
 *  com outro grupo em andamento ainda está em disputa — nunca "ficou fora"; decidido, diz a regra
 *  no passado. */
export function extraOutcomeTextOf(
  info: Pick<QualificationInfo, 'decided' | 'rank' | 'qualifiersPerGroup'>,
  extraQualifiers: number,
): string {
  const extra = bestPlacedOf(info.qualifiersPerGroup, extraQualifiers);
  if (info.rank === info.qualifiersPerGroup && !info.decided) {
    const slot = extraQualifiers === 1 ? `A vaga de melhor ${info.qualifiersPerGroup}º` : `A vaga entre ${extra}`;
    return `${slot} sai quando todos os grupos terminarem.`;
  }
  const direct = info.qualifiersPerGroup - 1;
  return direct > 0 ? `Passavam ${direct} por grupo e ${extra}.` : `Passavam ${extra}.`;
}

/** Fecho da nota de grupo ENCERRADO pra quem não avançou (ou ainda não sabe), conforme o modo. */
export function groupClosedOutcomeTextOf(
  info: Pick<QualificationInfo, 'decided' | 'rank' | 'qualifiersPerGroup'>,
  overallQualifiers: number,
  extraQualifiers: number,
): string {
  if (overallQualifiers > 0) return overallOutcomeTextOf(info, overallQualifiers);
  if (extraQualifiers > 0) return extraOutcomeTextOf(info, extraQualifiers);
  return `Passavam os ${info.qualifiersPerGroup} primeiros.`;
}

export type TournamentTabId = 'visao-geral' | 'categorias' | 'equipes' | 'minha-inscricao' | 'palpites';

export interface TabVisibilityInput {
  /** Não decide mais aba nenhuma aqui — o dia do atleta em jogo virou o Modo Focus, uma casca
   *  própria fora destas abas. O campo continua existindo porque o botão de entrada do Focus
   *  (Task 11) decide se aparece a partir dele. */
  hasMyMatchToday: boolean;
  isRegistered: boolean;
  /** Existe ao menos um confronto definido? Antes disso não há em quem palpitar. */
  hasDefinedMatchups: boolean;
  /** O organizador expõe o roster (`tournaments/{id}.enrolledTeamsVisible`)? Esta aba é a única
   *  que não depende do estado do atleta: quem decide é quem criou o torneio. */
  enrolledTeamsVisible: boolean;
}

/** Abas adaptativas: "Visão geral" e "Categorias" são o esqueleto fixo; as outras só aparecem
 *  quando têm conteúdo real, pra quem só está olhando o torneio não encarar abas vazias.
 *  Partidas, grupos e chave não são abas do torneio: vivem DENTRO da categoria, senão trocar de
 *  aba trocava a categoria que o atleta estava acompanhando.
 *
 *  "Palpites" fica por último — é a aba de torcida, não de operação — e NÃO some quando o
 *  torneio acaba: é justamente aí que o ranking de palpiteiros e o "você acertou" importam. */
export function visibleTabsOf(input: TabVisibilityInput): TournamentTabId[] {
  const tabs: TournamentTabId[] = ['visao-geral', 'categorias'];
  // Logo depois de Categorias, como no app: quem está olhando o torneio quer ver quem vai jogar
  // antes de qualquer coisa que dependa de estar inscrito.
  if (input.enrolledTeamsVisible) tabs.push('equipes');
  if (input.isRegistered) tabs.push('minha-inscricao');
  if (input.hasDefinedMatchups) tabs.push('palpites');
  return tabs;
}

/** Sub-visões da categoria — o segmentado que substituiu as abas Partidas/Chaves. */
export type CategoryViewId = 'partidas' | 'grupos' | 'chave' | 'tabela' | 'fases';

export interface CategoryViewInput {
  hasMatches: boolean;
  hasGroups: boolean;
  /** Rei/Rainha da Praia: sem chave nem grupo de duplas — as fases têm visão própria. */
  isKingOfBeach?: boolean;
}

/** "Grupos" só existe em categoria com fase de grupos; "Partidas" só depois que o organizador
 *  publica os jogos. "Chave" fica sempre — é onde a mensagem de "ainda não sorteada" aparece.
 *  No Rei/Rainha da Praia a pontuação é individual: "Tabela" vem primeiro, e "Fases" (os grupos,
 *  a final e o pódio) fica no lugar da chave. */
export function categoryViewsOf(input: CategoryViewInput): CategoryViewId[] {
  const views: CategoryViewId[] = [];
  if (input.isKingOfBeach) return input.hasMatches ? ['tabela', 'partidas', 'fases'] : ['fases'];
  if (input.hasMatches) views.push('partidas');
  if (input.hasGroups) views.push('grupos');
  views.push('chave');
  return views;
}

/** Sub-visão de entrada da categoria: a primeira, que é a tabela no Rei/Rainha da Praia, os jogos
 *  quando existem, senão a chave. Com a final do Rei/Rainha já montada a tabela não muda mais: a
 *  entrada passa a ser "Fases", onde estão a final e o pódio. */
export function defaultCategoryViewOf(views: readonly CategoryViewId[], isKobFinalSet = false): CategoryViewId {
  if (isKobFinalSet && views.includes('fases')) return 'fases';
  return views[0] ?? 'chave';
}

/** Existe confronto em que dá para palpitar? O Rei/Rainha da Praia fica de fora: o servidor
 *  recusa palpite nele (o "vencedor" é um lado que só existe naquela rodada). */
export function hasPredictableMatchup(matches: readonly TournamentMatch[]): boolean {
  return matches.some((m) => !isKingOfBeachMatch(m) && m.teamAId.length > 0 && m.teamBId.length > 0);
}

/** Aba de entrada: inscrito abre em "Minha inscrição"; quem só está olhando cai na visão geral.
 *  Quem tem jogo hoje é levado ao Modo Focus por outro caminho, não por estas abas. */
export function defaultTabOf(isRegistered: boolean): TournamentTabId {
  return isRegistered ? 'minha-inscricao' : 'visao-geral';
}

/** Placar do set em andamento na ótica de um lado, pro número grande da lista de jogos. No
 *  super tie-break o set fica 0-0 e os pontos correm em `currentGame` — o número é o deles.
 *  `null` sem set em andamento. */
export function liveSideScoreOf(m: TournamentMatch, side: 'A' | 'B'): { mine: number; theirs: number } | null {
  const live = matchLiveCurrentSet(m);
  if (!live) return null;
  const score = live.superTiebreak ? (m.currentGame ?? { a: 0, b: 0 }) : live;
  return side === 'A' ? { mine: score.a, theirs: score.b } : { mine: score.b, theirs: score.a };
}

/**
 * Legenda da live do YouTube ("Quadra 1"): o nome sai das partidas daquela quadra, porque o
 * resumo do torneio do portal não traz a lista de quadras. Live do torneio inteiro, ou quadra
 * sem partida nenhuma ainda, fica sem legenda — melhor nada que um id cru.
 */
export function liveStreamCourtLabel(
  stream: { courtId: string | null } | null,
  matches: readonly TournamentMatch[],
): string {
  const courtId = stream?.courtId;
  if (!courtId) return '';
  return matches.find((m) => m.courtId === courtId && m.courtName)?.courtName ?? '';
}
