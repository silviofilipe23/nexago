import 'package:flutter/foundation.dart';
import 'package:nexago_app/features/ranking/domain/ranking_display_helpers.dart';
import 'package:nexago_app/features/tournaments/domain/compete_hub_card_labels.dart';
import 'package:nexago_app/features/tournaments/domain/compete_hub_models.dart';

/// O que a peça "Ranking" do Hub mostra: a posição do atleta ou uma frase.
@immutable
sealed class HubMosaicRankingView {
  const HubMosaicRankingView();

  /// [ranking] nulo = carregando, erro ou ninguém logado.
  factory HubMosaicRankingView.from(CompeteHubUserRanking? ranking) {
    if (ranking == null || ranking.isUnranked || ranking.rank <= 0) {
      return HubMosaicRankingMessage(
        message: competeHubRankingCardDescription(ranking),
        seasonLabel: ranking?.seasonLabel,
      );
    }
    return HubMosaicRankingPosition(ranking);
  }

  String get semanticsLabel;
}

/// Sem posição (ou sem dado ainda): só a frase.
class HubMosaicRankingMessage extends HubMosaicRankingView {
  const HubMosaicRankingMessage({required this.message, this.seasonLabel});

  final String message;
  final String? seasonLabel;

  @override
  String get semanticsLabel => 'Ranking. $message';
}

/// Posição, pontos e quanto falta para subir uma.
class HubMosaicRankingPosition extends HubMosaicRankingView {
  const HubMosaicRankingPosition(this._ranking);

  final CompeteHubUserRanking _ranking;

  String get rankLabel => _ranking.rankLabel;
  String get seasonLabel => _ranking.seasonLabel;
  bool get isSeasonMode => _ranking.isSeasonMode;
  String get pointsLabel => _withUnit(_ranking.points);

  bool get isLeader => _ranking.rank == 1;
  bool get canPromote => _ranking.canPromote && !isLeader;

  /// "#11", a posição logo acima.
  String get nextRankLabel => '#${_ranking.rank - 1}';

  int get _missing => _ranking.promotionPointsRemaining ?? 0;
  String get missingVerb => _missing == 1 ? 'falta' : 'faltam';
  String get missingLabel => _withUnit(_missing);

  /// 0 = colado em quem vem atrás; 1 = colado em quem está à frente.
  double get progress => _ranking.promotionProgress.clamp(0, 1).toDouble();

  static String _withUnit(int points) =>
      '${formatRankingPoints(points)} ${points == 1 ? 'pt' : 'pts'}';

  static String _spoken(int points) =>
      '${formatRankingPoints(points)} ${points == 1 ? 'ponto' : 'pontos'}';

  @override
  String get semanticsLabel {
    final scope = isSeasonMode ? 'na temporada' : 'no ranking geral';
    final position = 'Ranking. Número ${_ranking.rank} $scope, '
        '${_spoken(_ranking.points)}';
    if (!canPromote) return position;
    final verb = _missing == 1 ? 'Falta' : 'Faltam';
    return '$position. $verb ${formatRankingPoints(_missing)} '
        'para a número ${_ranking.rank - 1}';
  }
}
