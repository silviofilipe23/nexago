import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/compete_hub_card_labels.dart';
import 'package:nexago_app/features/tournaments/domain/compete_hub_models.dart';
import 'package:nexago_app/features/tournaments/domain/hub_mosaic/hub_mosaic_ranking_view.dart';

import 'hub_mosaic_tournaments_test_support.dart';

CompeteHubUserRanking _ranking({
  int rank = 12,
  int points = 1840,
  int? missing,
  bool isSeasonMode = true,
}) =>
    CompeteHubUserRanking(
      rank: rank,
      seasonLabel: isSeasonMode ? 'TEMPORADA 2026' : 'RANKING GERAL',
      subtitle: '',
      points: points,
      tournamentsCount: 1,
      promotionPointsRemaining: missing,
      isSeasonMode: isSeasonMode,
    );

HubMosaicRankingPosition _position(CompeteHubUserRanking ranking) =>
    HubMosaicRankingView.from(ranking) as HubMosaicRankingPosition;

void main() {
  test('com posição, traz pontos e quanto falta', () {
    final view = _position(hubRanking);

    expect(view.rankLabel, '#12');
    expect(view.pointsLabel, '1.840 pts');
    expect(view.canPromote, isTrue);
    expect(view.missingLabel, '160 pts');
    expect(view.nextRankLabel, '#11');
    expect(
      view.semanticsLabel,
      'Ranking. Número 12 na temporada, 1.840 pontos. '
      'Faltam 160 para a número 11',
    );
  });

  test('um ponto só fica no singular', () {
    final view = _position(_ranking(rank: 3, points: 1, missing: 1));
    expect(view.pointsLabel, '1 pt');
    expect('${view.missingVerb} ${view.missingLabel}', 'falta 1 pt');
    expect(view.semanticsLabel, endsWith('1 ponto. Falta 1 para a número 2'));
  });

  test('líder não tem para onde subir', () {
    final view = _position(_ranking(rank: 1));
    expect(view.isLeader, isTrue);
    expect(view.canPromote, isFalse);
    expect(
      view.semanticsLabel,
      'Ranking. Número 1 na temporada, 1.840 pontos',
    );
  });

  test('fora da temporada, fala em ranking geral', () {
    final view = _position(_ranking(isSeasonMode: false));
    expect(view.semanticsLabel, contains('no ranking geral'));
  });

  test('sem dado e sem posição viram frase', () {
    final loading = HubMosaicRankingView.from(null) as HubMosaicRankingMessage;
    expect(loading.message, competeHubRankingFallbackDescription);
    expect(loading.seasonLabel, isNull);

    final unranked = HubMosaicRankingView.from(
      CompeteHubUserRanking.unranked(seasonYear: 2026, isSeasonMode: true),
    ) as HubMosaicRankingMessage;
    expect(unranked.message, 'Jogue um torneio e entre no ranking');
    expect(unranked.seasonLabel, 'TEMPORADA 2026');
  });

  test('posição zero nunca aparece como dado', () {
    expect(
      HubMosaicRankingView.from(_ranking(rank: 0)),
      isA<HubMosaicRankingMessage>(),
    );
  });
}
