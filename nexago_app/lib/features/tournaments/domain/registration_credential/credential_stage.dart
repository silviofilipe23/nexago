import '../tournament_uniform_selection.dart';
import 'credential_format.dart';
import 'credential_models.dart';

/// Em que pé está a inscrição. A ordem de decisão está em [credentialStage].
enum CredentialStage {
  /// Cancelada por quem está vendo.
  left,

  /// O organizador cancelou o torneio.
  tournamentCancelled,

  /// O torneio já foi.
  over,

  /// Na fila, mesmo com pagamento: ainda não há vaga.
  waitlist,

  /// Falta gente na dupla ou na equipe.
  openSeat,

  /// Ninguém pagou.
  unpaid,

  /// Alguém pagou; falta a minha parte.
  myShare,

  /// Paguei; falta outra pessoa.
  othersShare,

  /// Confirmada, em dia de torneio.
  today,

  /// Confirmada, com a chave publicada.
  bracket,

  /// Confirmada, sem chave ainda.
  confirmed;

  bool get isConfirmed => this == today || this == bracket || this == confirmed;

  /// Nada mais muda nela.
  bool get isClosed =>
      this == left || this == tournamentCancelled || this == over;

  bool get isPending =>
      this == openSeat ||
      this == unpaid ||
      this == myShare ||
      this == othersShare;
}

CredentialStage credentialStage(RegistrationCredential c, DateTime now) {
  if (c.hasLeft) return CredentialStage.left;
  if (c.isTournamentCancelled) return CredentialStage.tournamentCancelled;
  if (c.isTournamentOver || _hasEnded(c, now)) return CredentialStage.over;
  if (c.isWaitlist) return CredentialStage.waitlist;

  // Sem o elenco completo o app não deixa pagar: o próximo passo é convidar.
  if (c.isPartnerPending) return CredentialStage.openSeat;
  final hasPaid = c.isPaid || (c.me?.hasPaid ?? false);
  if (!hasPaid) {
    return c.hasAnyPayment ? CredentialStage.myShare : CredentialStage.unpaid;
  }
  if (!c.isPaid) return CredentialStage.othersShare;
  if (_isEventDay(c, now)) return CredentialStage.today;
  return c.isBracketPublished
      ? CredentialStage.bracket
      : CredentialStage.confirmed;
}

bool _hasEnded(RegistrationCredential c, DateTime now) {
  final last = c.end ?? c.start;
  return last != null && credentialDaysBetween(last, now) > 0;
}

bool _isEventDay(RegistrationCredential c, DateTime now) {
  final start = c.start;
  if (start == null) return false;
  return credentialDaysBetween(start, now) >= 0 && !_hasEnded(c, now);
}

/// O uniforme de quem está com o aparelho.
class CredentialUniformState {
  const CredentialUniformState({
    required this.rules,
    required this.isChosen,
    required this.isOpen,
    required this.deadline,
  });

  final CredentialUniformRules rules;
  final bool isChosen;

  /// Dá para escolher ou trocar.
  final bool isOpen;

  /// Último dia para trocar; nulo sem data do torneio.
  final DateTime? deadline;
}

/// Nulo quando não há uniforme para mostrar nesta inscrição.
///
/// Depois do prazo ainda dá para escolher quem não escolheu: há inscrição que
/// nasce dentro dos últimos dias.
CredentialUniformState? credentialUniform(
  RegistrationCredential c,
  CredentialStage stage,
  DateTime now,
) {
  final rules = c.uniformRules;
  final me = c.me;
  if (rules == null || me == null) return null;
  if (stage == CredentialStage.left ||
      stage == CredentialStage.tournamentCancelled ||
      (stage == CredentialStage.waitlist && !c.isPaid)) {
    return null;
  }
  final start = c.start;
  final deadline = start == null
      ? null
      : DateTime(
          start.year,
          start.month,
          start.day - kUniformChangeDeadlineDays,
        );
  final isOnTime =
      deadline == null || credentialDaysBetween(now, deadline) >= 0;
  return CredentialUniformState(
    rules: rules,
    isChosen: me.hasUniform,
    isOpen: !stage.isClosed && (isOnTime || !me.hasUniform),
    deadline: isOnTime ? deadline : null,
  );
}
