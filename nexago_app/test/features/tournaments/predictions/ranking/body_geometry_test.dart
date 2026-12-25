import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_ranking/ranking_body_geometry.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_ranking/ranking_body_notch.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_ranking/ranking_capsule.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_ranking/ranking_dock.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_ranking/ranking_metrics.dart';

import 'ranking_view_fixtures.dart';

/// Respiro entre o que o repouso mostra e a cápsula.
const double _gap = 12;

double _capsuleTop(RankingBodyGeometry geometry) =>
    geometry.height -
    RankingDock.actionHeight(geometry.bottomInset) -
    RankingCapsule.height;

void main() {
  const geometry = RankingBodyGeometry(
    height: 844,
    topInset: 115,
    bottomInset: 34,
    lineup: false,
  );
  final rows = fixtureStandingsView().rows;

  test('a folha vai do repouso à faixa e não passa dela', () {
    expect(geometry.sheetTopAt(0), 115 + 412);
    expect(geometry.sheetTopAt(geometry.range), 115 + 72);
    expect(geometry.sheetTopAt(5000), 115 + 72);
    expect(geometry.sheetTopAt(-30), 115 + 412 + 30);
    expect(geometry.collapseAt(-30), 0);
    expect(geometry.collapseAt(geometry.range / 2), 0.5);
    expect(geometry.collapseAt(5000), 1);
  });

  test('no iPhone comum a primeira linha inteira fica acima da cápsula', () {
    const phone = RankingBodyGeometry(
      height: 844,
      topInset: 115,
      bottomInset: 34,
      lineup: false,
      firstRowExtent: 64,
    );

    final rowBottom = phone.restTop + RankingMetrics.sheetHeader + 64;

    expect(rowBottom, _capsuleTop(phone) - _gap);
  });

  test('no Focus o cabeçalho fica inteiro, com respiro até a cápsula', () {
    const focus = RankingBodyGeometry(
      height: 729,
      topInset: 56,
      bottomInset: 114,
      lineup: false,
      firstRowExtent: 64,
    );

    final headerBottom = focus.restTop + RankingMetrics.sheetHeader;

    expect(headerBottom, _capsuleTop(focus) - _gap);
  });

  test('na largada o título e as duas regras ficam livres', () {
    const lineup = RankingBodyGeometry(
      height: 844,
      topInset: 115,
      bottomInset: 34,
      lineup: true,
      firstRowExtent: 64,
    );

    expect(
      _capsuleTop(lineup) - _gap - lineup.restTop,
      RankingBodyGeometry.lineupIntro,
    );
  });

  test('em tela alta o palco fica cheio', () {
    const tall = RankingBodyGeometry(
      height: 932,
      topInset: 115,
      bottomInset: 34,
      lineup: false,
      firstRowExtent: 64,
    );

    expect(tall.restTop, 115 + RankingMetrics.stageBody);
  });

  test('em tela baixa o palco não passa do mínimo', () {
    const tiny = RankingBodyGeometry(
      height: 480,
      topInset: 56,
      bottomInset: 114,
      lineup: false,
      firstRowExtent: 64,
    );

    expect(tiny.restTop, 56 + RankingMetrics.minStageBody);
  });

  test('solta no meio, assenta para o lado mais perto', () {
    expect(geometry.settleTarget(1), isNull);
    expect(geometry.settleTarget(geometry.range * 0.39), 0);
    expect(geometry.settleTarget(geometry.range * 0.41), geometry.range);
    expect(geometry.settleTarget(geometry.range - 1), isNull);
    expect(geometry.settleTarget(geometry.range + 200), isNull);
  });

  test('ir até uma linha a deixa inteira à vista, com a folha em cima', () {
    for (var index = 0; index < rows.length; index++) {
      final offset = geometry.offsetToRow(rows, index);
      expect(offset, greaterThanOrEqualTo(geometry.range));
      expect(geometry.isRowSeen(rows, index, offset), isTrue, reason: '$index');
    }
  });

  test('linha sob a ação ou sob o cabeçalho não conta como vista', () {
    expect(geometry.isRowSeen(rows, 20, geometry.range), isFalse);
    expect(geometry.isRowSeen(rows, 0, geometry.range + 60), isFalse);
  });

  test('o recorte tira do palco só o alto arredondado da folha', () {
    const size = Size(390, 500);
    const sheetTop = 500 - RankingMetrics.sheetCorner;
    final path = const RankingSheetNotchClipper().getClip(size);

    expect(path.contains(const Offset(195, sheetTop - 1)), isTrue);
    expect(path.contains(const Offset(195, sheetTop + 2)), isFalse);
    expect(path.contains(const Offset(1, sheetTop + 2)), isTrue);
    expect(path.contains(const Offset(389, sheetTop + 2)), isTrue);
  });
}
