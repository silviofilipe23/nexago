import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_duel/duel_results_geometry.dart';

void main() {
  const geometry = DuelResultsGeometry(height: 844, topInset: 100, peek: 144);

  test('a rolagem sobe a folha do pé ao limite e para ali', () {
    expect(geometry.range, 600);
    expect(geometry.sheetTopAt(0), 700);
    expect(geometry.sheetTopAt(300), 400);
    expect(geometry.sheetTopAt(5000), 100);
    expect(geometry.sheetTopAt(-50), 700);
    expect(geometry.progressAt(300), 0.5);
  });

  test('subindo, 60 bastam; descendo, 90', () {
    expect(geometry.settleTarget(61, fromTop: false), 600);
    expect(geometry.settleTarget(59, fromTop: false), 0);
    expect(geometry.settleTarget(511, fromTop: true), 600);
    expect(geometry.settleTarget(509, fromTop: true), 0);
  });

  test('sem espaço para subir, a folha já conta como aberta', () {
    const tight = DuelResultsGeometry(height: 200, topInset: 100, peek: 144);
    expect(tight.range, 0);
    expect(tight.progressAt(0), 1);
  });
}
