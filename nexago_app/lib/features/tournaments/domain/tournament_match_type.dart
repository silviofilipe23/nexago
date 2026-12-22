/// Tipo de partida — espelho Dart de `functions/src/match-status.ts`.
///
/// A coleção `matches` é COMPARTILHADA: no mesmo torneio convivem categorias de
/// duelo (grupos, mata-mata, dupla eliminatória) e categorias King of the Court,
/// onde a unidade não é uma partida de dois lados e sim uma RODADA com 3 a 5
/// duplas e uma tabela de pontos (`docs/business-rules/king-of-court.md`).
///
/// Só o `matchType` separa as duas coisas, então todo consumidor que lê
/// `teamAId`/`teamBId` precisa passar por [TournamentMatchType.isDuel].
/// Troca entre rodadas King of the Court, em minutos.
///
/// A duração configurada é o tempo de JOGO; o slot de quadra precisa da troca
/// também. Espelha `KOC_CHANGEOVER_MIN` de
/// `functions/src/match-schedule-allocation.ts`, que é quem impõe a janela ao
/// gravar — aqui é só pra prévia e grade do app não mostrarem outro número.
const int kocChangeoverMin = 5;

abstract final class TournamentMatchType {
  TournamentMatchType._();

  static const kocRound = 'koc_round';
  static const kocSemifinal = 'koc_semifinal';
  static const kocFinal = 'koc_final';

  /// Rei/Rainha da Praia: jogos do rodízio (fases 1 e 2) e a final.
  static const kobRound = 'kob_round';
  static const kobFinal = 'kob_final';

  /// Caixa baixa com `_` virando espaço — mesma normalização do backend.
  static String canonicalKey(String matchType) =>
      matchType.trim().toLowerCase().replaceAll('_', ' ');

  /// Rodada King of the Court.
  ///
  /// Testa o PREFIXO, não uma lista fechada, para que um tipo KOTC novo já
  /// nasça blindado em vez de vazar até alguém lembrar de atualizar esta linha.
  static bool isKingOfCourt(String matchType) =>
      canonicalKey(matchType).startsWith('koc ');

  /// Partida do Rei/Rainha da Praia (`docs/business-rules/king-of-beach.md`).
  ///
  /// É um duelo (dois lados e um vencedor), mas cada lado é uma dupla montada
  /// só para aquele jogo: `teamAId`/`teamBId` guardam uma chave sintética
  /// (`kobside_…`) SEM doc em `teams`, e as pessoas estão no elenco da partida.
  /// Testa o prefixo pelo mesmo motivo de [isKingOfCourt].
  static bool isKingOfBeach(String matchType) =>
      canonicalKey(matchType).startsWith('kob ');

  /// A final do Rei/Rainha da Praia. O grupo "F" também existe na
  /// classificatória (6+ grupos), então só o tipo identifica a final.
  static bool isKingOfBeachFinal(String matchType) =>
      canonicalKey(matchType) == 'kob final';

  /// Partida de duelo: dois lados e um vencedor.
  static bool isDuel(String matchType) => !isKingOfCourt(matchType);
}
