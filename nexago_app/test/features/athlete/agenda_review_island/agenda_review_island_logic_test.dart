import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/athlete/domain/agenda/agenda_review_island_logic.dart';
import 'package:nexago_app/features/athlete/domain/arena_review.dart';

PendingArenaReview _review({
  String arena = 'Arena CFC',
  String court = 'Quadra 2',
  String date = '2026-12-27',
  String start = '18:00',
  String end = '19:00',
}) => PendingArenaReview(
  bookingId: 'b1',
  arenaId: 'a1',
  arenaName: arena,
  courtName: court,
  dateRaw: date,
  startTime: start,
  endTime: end,
);

void main() {
  group('dia relativo', () {
    final now = DateTime(2026, 12, 28, 0, 10);

    test('hoje, ontem e há N dias, pelo calendário e não por 24 horas', () {
      expect(agendaReviewDayLabel('2026-12-28', now: now), 'HOJE');
      expect(agendaReviewDayLabel('2026-12-27', now: now), 'ONTEM');
      expect(agendaReviewDayLabel('2026-12-24', now: now), 'HÁ 4 DIAS');
      expect(agendaReviewDayLabel('2026-12-27T22:00', now: now), 'ONTEM');
    });

    test('virada do ano', () {
      final newYear = DateTime(2027, 1, 1, 9);
      expect(agendaReviewDayLabel('2026-12-31', now: newYear), 'ONTEM');
    });

    test('data ilegível não escreve nada', () {
      expect(agendaReviewDayLabel('', now: now), '');
      expect(agendaReviewDayLabel('27/12/2026', now: now), '');
    });
  });

  group('nota pela posição do dedo', () {
    const track = Size(220, 44);

    int? at(double dx, [double dy = 22]) =>
        agendaReviewRatingAt(Offset(dx, dy), track);

    test('cada quinto da faixa é uma estrela', () {
      expect(
        [
          for (final dx in const [1.0, 50.0, 100.0, 150.0, 219.0]) at(dx),
        ],
        [1, 2, 3, 4, 5],
      );
    });

    test('passar do fim fica no 5; passar do começo desiste', () {
      expect(at(260), 5);
      expect(at(-10), 1);
      expect(at(-20), isNull);
    });

    test('subir ou descer para longe das estrelas desiste', () {
      expect(at(100, 80), 3);
      expect(at(100, 90), isNull);
      expect(at(100, -50), isNull);
    });
  });

  group('textos', () {
    test('nome curto fica inteiro na segunda linha', () {
      expect(
        agendaReviewQuestion('Arena CFC'),
        'Como foi jogar na\nArena\u00a0CFC?',
      );
      expect(
        agendaReviewQuestion(' Arena Beach Point Zona Sul '),
        'Como foi jogar na Arena Beach Point Zona Sul?',
      );
      expect(agendaReviewQuestion(''), 'Como foi jogar na\narena?');
    });

    test('horário sem o que a reserva não disser', () {
      expect(agendaReviewHours(_review()), '18:00 – 19:00');
      expect(agendaReviewHours(_review(end: '')), '18:00');
      expect(agendaReviewHours(_review(start: '', end: '')), '');
    });

    test('leitor de tela ouve a pergunta e a reserva', () {
      expect(
        agendaReviewSpoken(_review(), now: DateTime(2026, 12, 28)),
        'Como foi jogar na Arena CFC? Ontem, Quadra 2, 18:00 – 19:00',
      );
    });
  });

  group('medidas', () {
    AgendaReviewIslandMetrics metrics(
      double width, {
      double text = 1,
      bool below = false,
    }) => AgendaReviewIslandMetrics(
      width: width,
      textFactor: text,
      belowPendencies: below,
    );

    test('as do desenho em 390', () {
      expect(metrics(358).height, 88);
      expect(metrics(358, below: true).height, 80);
      expect(metrics(358).cell, 44);
      expect(metrics(358).xpBesideStars, isTrue);
    });

    test('em 360 o XP sai da linha para as estrelas ficarem com 44', () {
      expect(metrics(328).xpBesideStars, isFalse);
      expect(metrics(328).cell, greaterThanOrEqualTo(44));
    });

    test('as estrelas nunca passam da cápsula', () {
      for (final width in const [288.0, 328.0, 343.0, 358.0, 398.0, 528.0]) {
        final m = metrics(width);
        expect(
          AgendaReviewIslandMetrics.starsLeft + m.starsWidth,
          lessThanOrEqualTo(width),
        );
      }
    });

    test('cresce com a fonte, que tem teto', () {
      expect(metrics(358, text: 1.3).height, greaterThan(88));
      expect(metrics(358, text: 2).height, metrics(358, text: 1.3).height);
      expect(metrics(358, text: 0.8).height, 88);
    });

    test('sem largura para o apoio numa linha, o aviso ganha altura', () {
      expect(metrics(358).dismissedHeight, 52);
      expect(metrics(288).dismissedHeight, greaterThan(52));
    });
  });
}
