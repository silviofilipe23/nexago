import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/features/arenas/domain/club_session_leave.dart';

import 'club_session_test_support.dart';

void main() {
  setUpAll(() => initializeDateFormatting('pt_BR'));

  final started = DateTime(2026, 12, 26, 19, 5);

  ClubLeaveDecision decide({
    String paymentMethod = 'pix',
    DateTime? now,
    bool hasStartAt = true,
  }) =>
      clubLeaveDecision(
        session: testSession(hasStartAt: hasStartAt),
        me: testMe(paymentMethod: paymentMethod),
        now: now ?? testNow,
      );

  test('paga na arena, antes do início: sai sem falar em dinheiro', () {
    final decision = decide(paymentMethod: 'onsite');
    expect(decision.canLeave, isTrue);
    expect(decision.message, 'Sair agora libera sua vaga. Confirmar?');
    expect(decision.refundDeadline, isNull);
  });

  test('paga na arena, já começou: não sai', () {
    final decision = decide(paymentMethod: 'onsite', now: started);
    expect(decision.canLeave, isFalse);
    expect(
      decision.message,
      'Esta sessão já começou — não dá mais para sair da lista. '
      'Fale com a arena.',
    );
  });

  test('PIX no prazo: sai com estorno', () {
    final decision = decide();
    expect(decision.canLeave, isTrue);
    expect(decision.message, contains('é estornado automaticamente no PIX.'));
    expect(decision.message, contains('25,00'));
    expect(decision.refundDeadline, DateTime(2026, 12, 26, 16));
  });

  test('PIX fora do prazo: não sai, com a janela e a hora no texto', () {
    final decision = decide(now: DateTime(2026, 12, 26, 17));
    expect(decision.canLeave, isFalse);
    expect(
      decision.message,
      'O prazo para sair com estorno automático (3h antes do início — até '
      'sáb., 26/12 às 16:00) já passou. Fale com a arena.',
    );
    expect(decision.refundDeadline, isNull);
  });

  test('PIX sem horário de início: vale a janela, sem inventar data', () {
    final decision = decide(hasStartAt: false);
    expect(decision.canLeave, isFalse);
    expect(
      decision.message,
      'O prazo para sair com estorno automático (3h antes do início) '
      'já passou. Fale com a arena.',
    );
  });
}
