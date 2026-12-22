import '../tournament_match_card_view_model.dart';

/// Nome e foto de cada atleta do Rei/Rainha da Praia, por id da EQUIPE SOLO.
///
/// Os cards vêm indexados por partida e por chave de lado; a tabela individual
/// e a final precisam do contrário: dado o atleta, quem é. O enriquecimento
/// monta cada lado na ordem do elenco (`kobSideViewModel`), então o jogador de
/// índice `i` do card é o atleta de índice `i` do lado.
class KobAthletes {
  const KobAthletes._(this._players);

  factory KobAthletes.fromCards(List<TournamentMatchCardViewModel> cards) {
    final players = <String, TournamentMatchCardPlayerViewModel>{};
    void collect(List<String> ids, TournamentMatchCardTeamViewModel side) {
      // Elenco incompleto no card (equipe solo ainda não carregada) não casa
      // posição com atleta: melhor esperar outro jogo do que trocar os nomes.
      if (ids.isEmpty || side.players.length != ids.length) return;
      for (var i = 0; i < ids.length; i++) {
        if (side.players[i].name.trim().isEmpty) continue;
        players.putIfAbsent(ids[i], () => side.players[i]);
      }
    }

    for (final card in cards) {
      final info = card.match.kob;
      if (info == null || info.isVacant) continue;
      collect(info.sideA, card.teamA);
      collect(info.sideB, card.teamB);
    }
    return KobAthletes._(players);
  }

  static const fallbackName = 'Atleta';

  final Map<String, TournamentMatchCardPlayerViewModel> _players;

  TournamentMatchCardPlayerViewModel? playerOf(String teamId) =>
      _players[teamId];

  String nameOf(String teamId) {
    final name = _players[teamId]?.name.trim() ?? '';
    return name.isEmpty ? fallbackName : name;
  }

  /// "Ana / Bia" para um lado ou uma lista de folga.
  String namesOf(Iterable<String> teamIds, {String separator = ' / '}) =>
      teamIds.map(nameOf).join(separator);
}
