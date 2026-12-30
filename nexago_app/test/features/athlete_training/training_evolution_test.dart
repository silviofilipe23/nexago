import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/time/nexago_event_timezone.dart';
import 'package:nexago_app/features/athlete_training/domain/athlete_training.dart';
import 'package:nexago_app/features/athlete_training/domain/training_evolution.dart';
import 'package:nexago_app/features/athlete_training/presentation/widgets/evolution/evolution_geometry.dart';
import 'package:nexago_app/features/athlete_training/presentation/widgets/evolution/evolution_radar.dart';
import 'package:nexago_app/features/professor_mode/domain/professor_evaluations.dart';

ProfessorEvaluation _evaluation({
  String professor = 'cd',
  String period = '2026-12',
  String sport = 'beachVolleyball',
  Map<String, double> scores = const {},
  Map<String, double>? previous,
}) =>
    ProfessorEvaluation(
      id: '${professor}_me_$period',
      professorUid: professor,
      athleteId: 'me',
      period: period,
      sport: sport,
      scores: scores,
      previousScores: previous,
      overall: 7,
      status: ProfessorEvaluationStatus.sent,
    );

TrainingSession _training(String date, TrainingState state) {
  final start = DateTime.parse('${date}T22:00:00Z');
  return TrainingSession(
    id: date,
    source: TrainingSource.arenaClass,
    title: 'Turma',
    professorName: 'Camila Duarte',
    dateKey: date,
    startTime: '19:00',
    startAt: start,
    endAt: start.add(const Duration(hours: 1)),
    state: state,
  );
}

void main() {
  setUpAll(() async {
    await initializeNexagoEventTimezone();
  });

  group('geometria do radar', () {
    const center = Offset(100, 100);

    test('escala 2–10 com clamp', () {
      expect(radarFraction(2), 0);
      expect(radarFraction(6), 0.5);
      expect(radarFraction(10), 1);
      expect(radarFraction(0), 0);
      expect(radarFraction(11), 1);
    });

    void at(Offset actual, double x, double y) {
      expect(actual.dx, closeTo(x, 0.01));
      expect(actual.dy, closeTo(y, 0.01));
    }

    test('6 eixos: o primeiro para cima, sentido horário', () {
      at(radarPoint(center, 80, 10, 0, 6), 100, 20);
      at(radarPoint(center, 80, 10, 1, 6), 169.28, 60);
      at(radarPoint(center, 80, 6, 3, 6), 100, 140);
      at(radarPoint(center, 80, 1, 5, 6), 100, 100);
    });

    test('4 eixos: cima, direita, baixo, esquerda', () {
      at(radarPoint(center, 80, 10, 0, 4), 100, 20);
      at(radarPoint(center, 80, 10, 1, 4), 180, 100);
      at(radarPoint(center, 80, 10, 2, 4), 100, 180);
      at(radarPoint(center, 80, 6, 3, 4), 60, 100);
    });

    // Largura da tela − 20; chips do menor ao maior rótulo.
    for (final axes in [4, 6]) {
      for (final width in [300.0, 370.0, 440.0]) {
        test('herói com $axes chips em $width: nada se cobre', () {
          for (var wide = 0; wide < axes; wide++) {
            const overall = Rect.fromLTWH(10, 4, 92, 84);
            final legend = Rect.fromLTWH(width - 105, 4, 95, 60);
            final layout = EvolutionHeroLayout(
              width: width,
              chips: [
                for (var i = 0; i < axes; i++) Size(i == wide ? 125 : 84, 48),
              ],
              overall: overall,
              legend: legend,
            );
            final vertices = [
              for (var i = 0; i < axes; i++)
                radarPoint(layout.center, layout.radius, 10, i, axes),
            ];
            final radar = Path()..addPolygon(vertices, true);
            for (final (i, chip) in layout.chips.indexed) {
              expect(chip.left, greaterThanOrEqualTo(0));
              expect(chip.right, lessThanOrEqualTo(width));
              expect(chip.bottom, lessThanOrEqualTo(layout.height));
              expect(chip.overlaps(overall), isFalse);
              expect(chip.overlaps(legend), isFalse);
              for (final corner in [
                chip.topLeft,
                chip.topRight,
                chip.bottomLeft,
                chip.bottomRight,
              ]) {
                expect(radar.contains(corner), isFalse, reason: 'chip $i');
              }
              for (final v in vertices) {
                expect(chip.contains(v), isFalse, reason: 'chip $i');
              }
              for (final other in layout.chips.skip(i + 1)) {
                expect(chip.overlaps(other), isFalse, reason: 'chip $i');
              }
            }
          }
        });
      }
    }

    test('troca de avaliação interpola; troca de esporte não', () {
      const a = EvolutionRadarShape(sport: 'padel', values: [4, 6]);
      const b = EvolutionRadarShape(sport: 'padel', values: [8, 6]);
      const c = EvolutionRadarShape(sport: 'other', values: [8, 6]);
      expect(EvolutionRadarShape.lerp(a, b, 0.5).values, [6, 6]);
      expect(EvolutionRadarShape.lerp(a, c, 0.5), c);
    });
  });

  group('fundamentos', () {
    test('marca todo o que caiu e só a maior subida (empate: o primeiro)', () {
      final items = evolutionFundamentals(_evaluation(
        scores: {
          'saque': 7.5,
          'recepcao': 6.5,
          'levantamento': 7,
          'ataque': 8,
          'bloqueio': 5.5,
          'defesa': 6,
        },
        previous: {
          'saque': 7,
          'recepcao': 6.5,
          'levantamento': 6,
          'ataque': 7,
          'bloqueio': 6,
          'defesa': 6.5,
        },
      ));
      expect([for (final f in items) f.delta], [0.5, 0, 1, 1, -0.5, -0.5]);
      expect([for (final f in items) f.mark], [
        EvolutionMark.none,
        EvolutionMark.none,
        EvolutionMark.topRise,
        EvolutionMark.none,
        EvolutionMark.fell,
        EvolutionMark.fell,
      ]);
      expect(evolutionFundamentalSpoken(items[4]),
          'Bloqueio, nota 5,5, caiu 0,5');
      expect(evolutionFundamentalSpoken(items[1]),
          'Recepção, nota 6,5, igual à avaliação anterior');
    });

    test('sem mês anterior não há delta nem marca', () {
      final e = _evaluation(sport: 'other', scores: {'tecnica': 7});
      final items = evolutionFundamentals(e);
      expect(items, hasLength(4));
      expect(items.every((f) => f.delta == null), isTrue);
      expect(items.every((f) => f.mark == EvolutionMark.none), isTrue);
      expect(evolutionFundamentalSpoken(items.first), 'Técnica, nota 7,0');
      expect(evolutionPreviousValues(e), isNull);
    });

    test('mês anterior de outro esporte não vira polígono', () {
      final e = _evaluation(sport: 'other', previous: {'saque': 7});
      expect(evolutionPreviousValues(e), isNull);
    });
  });

  test('formatos em pt-BR', () {
    expect(evolutionScoreLabel(6.9), '6,9');
    expect(evolutionDeltaLabel(0.5), '+0,5');
    expect(evolutionDeltaLabel(-0.5), '\u22120,5');
    expect(evolutionDeltaLabel(0), 'igual');
    expect(evolutionOverallDeltaLabel(0.3, '2026-12'), '+0,3 vs. nov');
    expect(evolutionOverallDeltaLabel(-0.3, '2026-01'), '\u22120,3 vs. dez');
    expect(evolutionOverallDeltaLabel(0, '2026-12'), 'igual a nov');
    expect(evolutionMonthName('2026-12'), 'Dezembro');
    expect(evolutionMonthShort('2026-03'), 'Mar');
  });

  test('foco casa sem acento, sem caixa e do começo da palavra', () {
    const focus = [
      'RECEPCAO de saque flutuante',
      'Tempo de salto no bloqueio',
      'Preparo fundamental',
    ];
    expect(evolutionFocusFor(focus, 'Recepção'), [focus[0]]);
    expect(evolutionFocusFor(focus, 'Saque'), [focus[0]]);
    expect(evolutionFocusFor(focus, 'Bloqueio'), [focus[1]]);
    expect(evolutionFocusFor(focus, 'Mental'), isEmpty);
    // Acento combinante.
    expect(evolutionFocusFor(['recepc\u0327a\u0303o'], 'Recepção'),
        hasLength(1));
  });

  test('série: mesmo professor e esporte, até a selecionada, 6 pontos', () {
    ProfessorEvaluation month(int m, {String prof = 'cd', String? sport}) =>
        _evaluation(
          professor: prof,
          period: '2026-${m.toString().padLeft(2, '0')}',
          sport: sport ?? 'beachVolleyball',
          scores: {'saque': m / 2},
        );
    final selected = month(11);
    final all = [
      month(12),
      selected,
      month(10, prof: 'outro'),
      month(9, sport: 'indoorVolleyball'),
      for (var m = 8; m >= 2; m--) month(m),
    ];
    expect(
      [for (final p in evolutionSeries(all, selected, 'saque')) p.period],
      ['2026-04', '2026-05', '2026-06', '2026-07', '2026-08', '2026-11'],
    );
    expect(evolutionSeries(all, selected, 'ataque'), isEmpty);
  });

  group('presença do mês', () {
    final now = DateTime.utc(2026, 10, 21, 15);
    final trainings = [
      _training('2026-09-08', TrainingState.present),
      _training('2026-09-15', TrainingState.done),
      _training('2026-09-22', TrainingState.absent),
      _training('2026-10-06', TrainingState.present),
      _training('2026-10-08', TrainingState.present),
      _training('2026-10-13', TrainingState.excused),
      // Passou sem chamada: fora da conta, como em `presencePercent`.
      _training('2026-10-15', TrainingState.done),
      for (final d in ['22', '27', '29'])
        _training('2026-10-$d', TrainingState.scheduled),
    ];

    test('mês corrente ignora as aulas que ainda vão acontecer', () {
      const expected = (percent: 67, attended: 2, total: 3);
      expect(evolutionPresence(trainings, now, period: '2026-10'), expected);
      expect(evolutionPresence(trainings, now), expected);
      expect(expected.percent,
          trainingMonthStats(trainings, now).presencePercent);
    });

    test('mês passado: feitas sobre previstas', () {
      expect(
        evolutionPresence(trainings, now, period: '2026-09'),
        (percent: 67, attended: 2, total: 3),
      );
    });

    test('o mês corrente é o de São Paulo', () {
      // 1º/11 01:00 UTC ainda é 31/10 em São Paulo.
      final late = DateTime.utc(2026, 11, 1, 1);
      expect(evolutionPresence(trainings, late)?.total, 3);
    });

    test('sem aula: nulo', () {
      expect(evolutionPresence(const [], now), isNull);
      expect(evolutionPresence(trainings, now, period: '2026-08'), isNull);
      expect(evolutionPresence(trainings, now, period: '2026-01'), isNull);
      expect(
        evolutionPresence(
          [_training('2026-10-27', TrainingState.scheduled)],
          now,
        ),
        isNull,
      );
    });
  });

  test('barra da sequência: segmentos até 12, contínua acima', () {
    expect(evolutionStreakBar(streak: 5, best: 11).segments, 11);
    expect(evolutionStreakBar(streak: 12, best: 12).segments, 12);
    expect(evolutionStreakBar(streak: 0, best: 0),
        (segments: 1, fraction: 0.0));
    expect(evolutionStreakBar(streak: 12, best: 20),
        (segments: null, fraction: 0.6));
    expect(evolutionStreakBar(streak: 15, best: 15),
        (segments: null, fraction: 1.0));
  });
}
