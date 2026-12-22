/**
 * Jogos que uma equipe já tem marcados e que a alocação NÃO vai mexer, guardados
 * como intervalos. Servem à cascata, que recalcula uma quadra só: o jogo que a
 * equipe fará mais tarde em outra quadra só atrapalha se os dois se sobrepõem.
 *
 * Contar "ocupada até o fim do último jogo do dia" (um instante só por equipe)
 * jogava a partida para depois desse último jogo, e a fila inteira da quadra ia
 * junto, mesmo sem conflito nenhum de horário.
 */

const MINUTE_MS = 60 * 1000;

export interface TeamGame {
  start: Date;
  end: Date;
}

/** Equipe → jogos fixos dela. */
export type TeamGames = Readonly<Record<string, readonly TeamGame[]>>;

interface RestRule {
  durationMin: number;
  /** Descanso entre o FIM desta partida e o começo do próximo jogo da equipe. */
  restBeforeNextMin: number;
  /** Descanso entre o fim de um jogo da equipe e o COMEÇO desta partida. */
  restAfterPreviousMin: number;
}

function firstFreeStart(
  games: TeamGames,
  teamIds: readonly string[],
  from: Date,
  rule: RestRule,
): Date {
  const durationMs = rule.durationMin * MINUTE_MS;
  // Início proibido no intervalo aberto (after, until): começar em `after`
  // termina a partida com o descanso exato antes do jogo fixo; começar em
  // `until` é o descanso exato depois dele.
  const blocked = teamIds
    .flatMap((id) => games[id] ?? [])
    .map(({start, end}) => ({
      after: start.getTime() - rule.restBeforeNextMin * MINUTE_MS - durationMs,
      until: end.getTime() + rule.restAfterPreviousMin * MINUTE_MS,
    }))
    .sort((a, b) => a.after - b.after);

  // Em ordem de `after`, uma passada basta: o início só avança, então quem já
  // ficou para trás não volta a conflitar.
  const start = blocked.reduce(
    (current, {after, until}) => (current > after && current < until ? until : current),
    from.getTime(),
  );
  return new Date(start);
}

/**
 * Primeiro horário a partir de `from` em que uma partida de `durationMin` cabe
 * sem encostar nos jogos fixos de `teamIds`, com `minRestMin` de descanso ANTES
 * e DEPOIS de cada um.
 */
export function teamFreeAt(
  games: TeamGames,
  teamIds: readonly string[],
  from: Date,
  options: {durationMin: number; minRestMin: number},
): Date {
  return firstFreeStart(games, teamIds, from, {
    durationMin: options.durationMin,
    restBeforeNextMin: options.minRestMin,
    restAfterPreviousMin: options.minRestMin,
  });
}

/**
 * Horário da partida na cascata, a partir de `from` (quadra livre e pisos).
 *
 * O descanso mínimo CEDE quando é o atraso que o consome: a partida que já
 * passou do horário publicado pode terminar colada no próximo jogo da equipe
 * em outra quadra. Só a sobreposição real a manda para depois dele, e aí o
 * descanso depois do jogo vale de novo. Segurar o descanso inteiro jogava a
 * partida, e a fila da quadra atrás dela, para o fim do dia por dez minutos de
 * atraso.
 *
 * Para ADIANTAR a partida o descanso inteiro continua valendo: a cascata não
 * tira descanso de ninguém por conta própria. Sem horário publicado não há
 * atraso a absorver, e a regra é a de `teamFreeAt`.
 */
export function cascadeTeamStart(
  games: TeamGames,
  teamIds: readonly string[],
  from: Date,
  options: {durationMin: number; minRestMin: number; publishedStart?: Date},
): Date {
  const rested = teamFreeAt(games, teamIds, from, options);
  const published = options.publishedStart;
  if (!published) return rested;

  const late = firstFreeStart(games, teamIds, from > published ? from : published, {
    durationMin: options.durationMin,
    restBeforeNextMin: 0,
    restAfterPreviousMin: options.minRestMin,
  });
  return rested < late ? rested : late;
}
