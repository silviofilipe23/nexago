import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/substitution_turn/substitution_turn_time.dart';

void main() {
  final sentAt = DateTime(2027, 1, 12, 14, 20);

  SubstitutionTurnTime after(
    int minutes, {
    Duration validity = const Duration(hours: 48),
    bool hasCreatedAt = true,
  }) => SubstitutionTurnTime.of(
    createdAt: hasCreatedAt ? sentAt : sentAt.add(Duration(minutes: minutes)),
    expiresAt: sentAt.add(validity),
    now: sentAt.add(Duration(minutes: minutes)),
    hasCreatedAt: hasCreatedAt,
  );

  group('prazo do convite', () {
    test('escreve o que resta como no desenho', () {
      expect(after(1080).label, '30 horas');
      expect(after(4).label, '48 horas');
      expect(after(2715).label, '2 h 45');
      expect(after(2700).label, '3 horas');
      expect(after(2820).label, '1 h 00');
      expect(after(2821).label, '59 min');
      expect(after(2879).label, '1 min');
    });

    test('segundos arredondam para cima: nunca mostra zero', () {
      final time = SubstitutionTurnTime.of(
        createdAt: sentAt,
        expiresAt: sentAt.add(const Duration(hours: 48)),
        now: sentAt.add(const Duration(hours: 47, minutes: 59, seconds: 40)),
      );
      expect(time.label, '1 min');
      expect(time.lit, 1);
    });

    test('os 48 gomos dividem o intervalo real do convite', () {
      expect(after(0).lit, 48);
      expect(after(1080).lit, 30);
      expect(after(2715).lit, 3);
      expect(after(2880).lit, 0);
      // Um convite de 24 h na metade acende metade do anel.
      expect(after(720, validity: const Duration(hours: 24)).lit, 24);
    });

    test('sem createdAt vale a validade padrão', () {
      expect(after(1080, hasCreatedAt: false).lit, 30);
    });
  });

  group('hora por extenso', () {
    final now = DateTime(2027, 1, 13, 8, 20);
    String at(DateTime when) => substitutionWhenLabel(when, now);

    test('hoje, ontem, amanhã, dia da semana e data', () {
      expect(at(DateTime(2027, 1, 13, 12, 20)), 'hoje às 12:20');
      expect(at(DateTime(2027, 1, 12, 19, 45)), 'ontem às 19:45');
      expect(at(DateTime(2027, 1, 14, 0, 5)), 'amanhã às 00:05');
      expect(at(DateTime(2027, 1, 10, 9)), 'domingo às 09:00');
      expect(at(DateTime(2027, 1, 19, 9)), 'terça às 09:00');
      expect(at(DateTime(2027, 1, 6, 9)), '6 Jan às 09:00');
      expect(at(DateTime(2026, 12, 3, 9)), '3 Dez às 09:00');
    });

    test('conta dias de calendário, não 24 horas', () {
      expect(
        substitutionWhenLabel(
          DateTime(2027, 1, 12, 23, 59),
          DateTime(2027, 1, 13, 0, 1),
        ),
        'ontem às 23:59',
      );
    });

    test('hora em UTC sai no horário do aparelho', () {
      final local = DateTime(2027, 1, 13, 7, 5);
      expect(at(local.toUtc()), 'hoje às 07:05');
    });
  });

  group('intervalo entre lembretes (espelho do servidor)', () {
    test('sem lembrete anterior já dá, mesmo recém-enviado', () {
      expect(substitutionNextReminderAt(null, sentAt), isNull);
    });

    test('libera nas 6 horas em ponto', () {
      final next = sentAt.add(const Duration(hours: 6));
      DateTime? check(Duration left) =>
          substitutionNextReminderAt(sentAt, next.subtract(left));
      expect(check(const Duration(milliseconds: 1)), next);
      expect(check(Duration.zero), isNull);
    });
  });
}
