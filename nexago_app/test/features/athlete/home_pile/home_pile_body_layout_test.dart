import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/home_pile/home_pile_body_layout.dart';

HomePileSlot _slot(
  String name, {
  required double height,
  double? min,
  double? max,
  double gap = 0,
  int? drop,
}) => HomePileSlot(
  height: height,
  minHeight: min,
  maxHeight: max,
  gap: gap,
  drop: drop,
  child: SizedBox(key: ValueKey(name)),
);

/// Hora (76, até 40), arena (20) e quadra (104, até 76, sai primeiro).
final _slots = [
  _slot('hora', height: 76, min: 40, max: 92),
  _slot('arena', height: 20, gap: 4, drop: 2),
  _slot('quadra', height: 104, min: 76, gap: 6, drop: 1),
];

Map<String, double> _heights(double available) => {
  for (final p in placeHomePileSlots(_slots, available))
    (p.slot.child.key! as ValueKey<String>).value: p.height,
};

void main() {
  test('na altura do desenho cada faixa tem a sua medida', () {
    expect(homePileSlotsHeight(_slots), 210);
    expect(_heights(210), {'hora': 76, 'arena': 20, 'quadra': 104});
  });

  test('faltando pouco, encolhe sem tirar ninguém', () {
    final heights = _heights(178);
    expect(heights.keys, ['hora', 'arena', 'quadra']);
    expect(heights['hora'], lessThan(76));
    expect(heights['quadra'], lessThan(104));
    expect(heights['arena'], 20);
  });

  test('faltando mais, a quadra sai antes do texto', () {
    expect(_heights(120).keys, ['hora', 'arena']);
    expect(_heights(120)['hora'], greaterThanOrEqualTo(76));
    expect(_heights(50).keys, ['hora']);
  });

  test('o que não pode sair encolhe até caber', () {
    expect(_heights(24), {'hora': 24});
    expect(_heights(0), {'hora': 0});
  });

  test('nunca passa da altura dada', () {
    for (var available = 0.0; available <= 600; available += 7) {
      final placed = placeHomePileSlots(_slots, available);
      final last = placed.last;
      expect(last.top + last.height, lessThanOrEqualTo(available + 0.001));
      for (var i = 1; i < placed.length; i++) {
        expect(
          placed[i].top,
          greaterThanOrEqualTo(placed[i - 1].top + placed[i - 1].height),
        );
      }
    }
  });

  test('sobrando altura, cresce quem pode', () {
    expect(_heights(400)['hora'], 92);
    expect(_heights(400)['quadra'], 104);
  });

  test('no tablet o desenho cresce, a linha de texto não', () {
    final placed = placeHomePileSlots(_slots, 900, growth: 1.5);
    expect(placed.map((p) => p.height), [92 * 1.5, 20, 104]);
    expect(placed.last.top + placed.last.height, lessThanOrEqualTo(900));
  });

  test('crescimento: nenhum no celular, com teto em tela enorme', () {
    expect(HomePileBodyMetrics.growthFor(const Size(358, 360)), 1);
    expect(HomePileBodyMetrics.growthFor(const Size(700, 250)), 1);
    final tablet = HomePileBodyMetrics.growthFor(const Size(700, 760));
    expect(tablet, inExclusiveRange(1.4, 1.75));
    expect(HomePileBodyMetrics.growthFor(const Size(2000, 2000)), 1.75);
  });
}
