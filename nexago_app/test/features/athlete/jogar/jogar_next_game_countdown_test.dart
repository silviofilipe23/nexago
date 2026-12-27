import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/athlete/domain/jogar/jogar_next_game_countdown.dart';

void main() {
  final now = DateTime(2026, 12, 26, 16, 40);

  String? label(
    DateTime startsAt, {
    Duration duration = const Duration(hours: 1),
    bool allDay = false,
    DateTime? at,
  }) =>
      jogarNextGameCountdown(
        startsAt: startsAt,
        endsAt: startsAt.add(duration),
        allDay: allDay,
        now: at ?? now,
      )?.label;

  group('com hora marcada', () {
    test('começou e não acabou: agora', () {
      expect(label(DateTime(2026, 12, 26, 16, 40)), 'agora');
      expect(label(DateTime(2026, 12, 26, 16)), 'agora');
    });

    test('já acabou: sem contagem', () {
      expect(label(DateTime(2026, 12, 26, 15, 40)), isNull);
      expect(label(DateTime(2026, 12, 26, 9)), isNull);
    });

    test('menos de 1 h: minutos', () {
      expect(label(DateTime(2026, 12, 26, 16, 41)), 'em 1 min');
      expect(label(DateTime(2026, 12, 26, 17, 20)), 'em 40 min');
      expect(label(DateTime(2026, 12, 26, 17, 39)), 'em 59 min');
    });

    test('menos de 24 h: horas, com os minutos só quando há', () {
      expect(label(DateTime(2026, 12, 26, 17, 40)), 'em 1h');
      expect(label(DateTime(2026, 12, 26, 17, 45)), 'em 1h05');
      expect(label(DateTime(2026, 12, 26, 19)), 'em 2h20');
      expect(label(DateTime(2026, 12, 26, 19, 40)), 'em 3h');
      expect(label(DateTime(2026, 12, 27, 16, 39)), 'em 23h59');
    });

    test('minuto começado conta inteiro, como no relógio', () {
      final at = DateTime(2026, 12, 26, 16, 40, 25);
      expect(label(DateTime(2026, 12, 26, 19), at: at), 'em 2h20');
      expect(label(DateTime(2026, 12, 26, 16, 41), at: at), 'em 1 min');
      expect(label(DateTime(2026, 12, 26, 17, 40), at: at), 'em 1h');
      expect(label(DateTime(2026, 12, 27, 16, 40), at: at), 'amanhã');
    });

    test('24 h ou mais: dias do calendário', () {
      expect(label(DateTime(2026, 12, 27, 16, 40)), 'amanhã');
      expect(label(DateTime(2026, 12, 27, 23)), 'amanhã');
      expect(label(DateTime(2026, 12, 28, 7)), 'em 2 dias');
      expect(label(DateTime(2026, 12, 29, 9)), 'em 3 dias');
      expect(label(DateTime(2027, 1, 2, 9)), 'em 7 dias');
    });
  });

  group('dia inteiro', () {
    test('hoje, amanhã e em N dias', () {
      expect(label(DateTime(2026, 12, 26), allDay: true), 'hoje');
      expect(label(DateTime(2026, 12, 27), allDay: true), 'amanhã');
      expect(label(DateTime(2026, 12, 29), allDay: true), 'em 3 dias');
    });

    test('torneio de vários dias em andamento segue hoje', () {
      expect(label(DateTime(2026, 12, 25), allDay: true), 'hoje');
    });

    test('às 23h de hoje, o de amanhã é amanhã, não "em 1h"', () {
      expect(
        label(
          DateTime(2026, 12, 27),
          allDay: true,
          at: DateTime(2026, 12, 26, 23),
        ),
        'amanhã',
      );
    });
  });

  test('separa o "em" do valor', () {
    final countdown = jogarNextGameCountdown(
      startsAt: DateTime(2026, 12, 26, 19),
      endsAt: DateTime(2026, 12, 26, 20),
      allDay: false,
      now: now,
    )!;
    expect(countdown.lead, 'em');
    expect(countdown.value, '2h20');
    expect(const JogarCountdown('agora').lead, isNull);
  });
}
