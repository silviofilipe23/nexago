import 'package:intl/intl.dart';

import '../../../core/formatting/app_currency_format.dart';
import 'arena_club_session.dart';

/// Sair da lista: se pode, e o que a confirmação diz.
class ClubLeaveDecision {
  const ClubLeaveDecision({
    required this.canLeave,
    required this.message,
    this.refundDeadline,
  });

  final bool canLeave;
  final String message;

  /// Até quando o estorno vale. Só quando sair agora estorna o PIX.
  final DateTime? refundDeadline;
}

final _deadlineDay = DateFormat('EEE, dd/MM', 'pt_BR');

ClubLeaveDecision clubLeaveDecision({
  required ArenaClubSession session,
  required ClubParticipant? me,
  required DateTime now,
}) {
  if (me?.isConfirmed == true && me?.isOnsite == true) {
    // Vaga "paga na arena": sem dinheiro envolvido, sai até o início.
    final start = session.startAt;
    final canLeave = start == null || now.isBefore(start);
    return ClubLeaveDecision(
      canLeave: canLeave,
      message: canLeave
          ? 'Sair agora libera sua vaga. Confirmar?'
          : 'Esta sessão já começou — não dá mais para sair da lista. '
              'Fale com a arena.',
    );
  }
  final deadline = session.cancelDeadline;
  if (session.canLeaveWithRefund(now)) {
    return ClubLeaveDecision(
      canLeave: true,
      message: 'Você sai da lista desta sessão e o valor pago '
          '(${formatBRL(session.priceReais)}) é estornado '
          'automaticamente no PIX.',
      refundDeadline: deadline,
    );
  }
  final deadlineLabel = deadline == null
      ? ''
      : ' — até ${_deadlineDay.format(deadline)} às '
          '${deadline.hour.toString().padLeft(2, '0')}:'
          '${deadline.minute.toString().padLeft(2, '0')}';
  return ClubLeaveDecision(
    canLeave: false,
    message: 'O prazo para sair com estorno automático '
        '(${session.cancelWindowHours}h antes do início$deadlineLabel) '
        'já passou. Fale com a arena.',
  );
}
