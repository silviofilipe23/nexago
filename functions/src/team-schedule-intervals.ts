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
  const restMs = options.minRestMin * MINUTE_MS;
  const durationMs = options.durationMin * MINUTE_MS;
  // Início proibido no intervalo aberto (after, until): começar em `after`
  // termina a partida com o descanso exato antes do jogo fixo; começar em
  // `until` é o descanso exato depois dele.
  const blocked = teamIds
    .flatMap((id) => games[id] ?? [])
    .map(({start, end}) => ({
      after: start.getTime() - restMs - durationMs,
      until: end.getTime() + restMs,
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
