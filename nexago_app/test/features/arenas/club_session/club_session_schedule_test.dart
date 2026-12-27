import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/arenas/domain/arena_club_session.dart';
import 'package:nexago_app/features/arenas/domain/club_session_schedule.dart';

import 'club_session_test_support.dart';

String? _text(ClubTimeLabel? label) => label == null
    ? null
    : [label.lead, if (label.value != null) label.value].join(' ');

String? _countdown(DateTime now, [ArenaClubSession? session]) =>
    _text(clubSessionCountdown(session ?? testSession(), now: now));

String? _refund(DateTime now, [ArenaClubSession? session]) =>
    _text(clubRefundLabel(session ?? testSession(), now: now));

void main() {
  // Sábado 26/12/2026, 19h às 22h, estorno até 3h antes.
  DateTime at(int day, int hour, [int minute = 0, int second = 0]) =>
      DateTime(2026, 12, day, hour, minute, second);

  group('quanto falta', () {
    test('mais de um dia', () {
      expect(_countdown(at(23, 10)), 'Começa em 3 dias');
      expect(_countdown(at(25, 10)), 'Começa amanhã');
    });

    test('nas últimas 24 horas conta horas e minutos', () {
      expect(_countdown(testNow), 'Começa em 4h20');
      expect(_countdown(at(26, 15)), 'Começa em 4h');
      expect(_countdown(at(25, 23, 30)), 'Começa em 19h30');
    });

    test('menos de uma hora, sem chegar a 0 min antes do início', () {
      expect(_countdown(at(26, 18, 25)), 'Começa em 35 min');
      expect(_countdown(at(26, 18, 59, 40)), 'Começa em 1 min');
    });

    test('começou e a lista segue aberta', () {
      expect(_countdown(at(26, 19)), 'Em jogo até 22:00');
      expect(_countdown(at(26, 21, 59)), 'Em jogo até 22:00');
    });

    test('terminou', () => expect(_countdown(at(26, 22)), 'Já terminou'));

    test('sem início ou cancelada não há contagem', () {
      expect(_countdown(testNow, testSession(hasStartAt: false)), isNull);
      expect(_countdown(testNow, testSession(status: 'canceled')), isNull);
    });

    test('verbo no singular só para um', () {
      expect(clubRemainingVerb(const Duration(minutes: 80)), 'faltam');
      expect(clubRemainingVerb(const Duration(hours: 1)), 'falta');
      expect(clubRemainingVerb(const Duration(seconds: 30)), 'falta');
      expect(clubRemainingVerb(const Duration(days: 1, hours: 2)), 'falta');
    });
  });

  group('prazo de estorno', () {
    test('hoje mostra a hora, em outro dia mostra a data', () {
      expect(_refund(testNow), 'Sai com estorno até 16:00');
      expect(_refund(at(25, 12)), 'Sai com estorno até amanhã às 16:00');
      expect(_refund(at(20, 12)), 'Sai com estorno até 26/12 às 16:00');
    });

    test('o instante do prazo ainda vale; depois, venceu', () {
      expect(_refund(at(26, 16)), 'Sai com estorno até 16:00');
      expect(_refund(at(26, 16, 0, 1)), 'Estorno encerrado às 16:00');
    });

    test('vencido em outro dia leva a data', () {
      expect(
        _refund(testNow, testSession(cancelWindowHours: 24)),
        'Estorno encerrado em 25/12 às 19:00',
      );
    });

    test('sem início fica a regra da arena', () {
      expect(
        _refund(testNow, testSession(hasStartAt: false)),
        'Sai com estorno até 3h antes do início',
      );
      expect(
        _refund(testNow, testSession(hasStartAt: false, cancelWindowHours: 0)),
        'Sai com estorno até o início',
      );
    });

    test('cancelada não promete prazo', () {
      expect(_refund(testNow, testSession(status: 'canceled')), isNull);
    });
  });

  group('próxima mudança', () {
    DateTime next(DateTime now, [ArenaClubSession? session]) =>
        clubSessionNextChange(session ?? testSession(), now: now);

    test('nas últimas horas é a virada do minuto', () {
      expect(next(testNow), at(26, 14, 41));
      expect(next(at(26, 14, 40, 20)), at(26, 14, 41));
    });

    test('longe do jogo é a virada do dia', () {
      expect(next(at(20, 12)), at(21, 0));
    });

    test('com o jogo rolando é o fim', () {
      expect(next(at(26, 19)), at(26, 22));
    });

    test('é sempre depois de agora, e o texto muda nela', () {
      var now = at(26, 15, 58, 30);
      for (var i = 0; i < 400; i++) {
        final then = next(now);
        expect(then.isAfter(now), isTrue);
        now = then;
      }
      expect(_refund(next(at(26, 16))), 'Estorno encerrado às 16:00');
    });

    test('sem início ainda há a virada do dia', () {
      expect(next(testNow, testSession(hasStartAt: false)), at(27, 0));
    });
  });
}
