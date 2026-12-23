import '../tournament_match.dart';
import '../tournament_matches_logic.dart';
import '../tournament_podium_logic.dart';
import 'podium_campaign.dart';
import 'podium_match_reading.dart';

/// Onde o atleta logado ficou numa categoria. [teamId] vazio = deslogado ou
/// sem inscrição nela.
class PodiumViewerStanding {
  PodiumViewerStanding({
    required this.teamId,
    required this.matches,
    required this.podium,
    required this.finalistIds,
  });

  final String teamId;
  final List<TournamentMatch> matches;
  final TournamentCategoryPodium podium;
  final List<String> finalistIds;

  bool isMe(String otherTeamId) =>
      teamId.isNotEmpty && otherTeamId.trim() == teamId;

  /// Partidas encerradas dele.
  late final List<TournamentMatch> played = podiumMatchesOf(matches, teamId);

  /// 1, 2 ou 3; `null` se não subiu.
  late final int? place = podium.places
      .where((p) => isMe(p.teamId))
      .firstOrNull
      ?.place;

  bool get isFinalist => finalistIds.any(isMe);

  /// Jogou, ou está escalado em chave ainda em disputa. Inscrição sem partida
  /// não destaca a categoria.
  late final bool hasPlayed =
      played.isNotEmpty ||
      place != null ||
      (!podium.isDecided &&
          matches.any((m) => !m.isCanceled && matchInvolvesTeam(m, teamId)));

  late final TournamentMatch? _thirdPlaceMatch = matches
      .where(isPodiumThirdPlace)
      .where((m) => !m.isCanceled && matchInvolvesTeam(m, teamId))
      .firstOrNull;

  /// Só quem PERDEU a disputa de 3º é 4º com certeza.
  bool get isFourth {
    final match = _thirdPlaceMatch;
    return place == null &&
        match != null &&
        wasPlayedBy(match, teamId) &&
        !wasWonBy(match, teamId);
  }

  bool get hasThirdPlacePending => !(_thirdPlaceMatch?.isCompleted ?? true);

  /// Quanto menor, melhor a campanha; `null` se não jogou. O finalista já
  /// garantiu o 2º lugar: vem depois de quem subiu e antes de quem parou.
  late final int? rank = switch (place) {
    final place? => place,
    null when !hasPlayed => null,
    null when isFinalist => 4,
    null when !podium.isDecided => 7,
    null when isFourth => 5,
    null => 6,
  };

  /// "Parou nas quartas". Só vale com [played] preenchido.
  String get stoppedAt {
    if (hasThirdPlacePending) return 'Falta jogar a disputa de 3º lugar';
    // A final jogada como parceiro não é a fase em que a pessoa parou.
    final last =
        played.where((m) => !isFinalPartner(m, teamId)).lastOrNull ??
        played.last;
    return podiumPhaseOf(last, matches).stoppedAt;
  }
}
