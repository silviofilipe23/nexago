import 'dart:math' as math;

import '../../data/tournament_registration_service.dart';
import '../registration_partner_seat/partner_seat_person.dart';
import 'partner_invite_copy.dart';

/// O que falta pagar depois do aceite.
class PartnerInviteDue {
  const PartnerInviteDue._({
    required this.share,
    required this.note,
    this.minutes,
    this.segments = 0,
  });

  /// `null` quando o app não sabe o valor.
  final String? share;
  final String note;

  /// Minutos que restam; `null` quando não há prazo correndo.
  final int? minutes;

  /// Gomos acesos da barra, de [bar].
  final int segments;

  static const int bar = 30;

  String? get time => switch (minutes) {
    final minutes? => partnerInviteMinutesLabel(minutes),
    null => null,
  };
}

/// A tela depois do aceite: quem entrou onde e o que falta.
class PartnerInviteEnding {
  const PartnerInviteEnding._({
    required this.title,
    required this.body,
    required this.actionLabel,
    this.note,
    this.due,
  });

  /// [registration] chega depois do aceite. Até lá vale o prazo do torneio; com
  /// ela vale o que está gravado: quem convidou pode já ter pago tudo, e a
  /// equipe pode ainda esperar gente.
  factory PartnerInviteEnding.of(
    PartnerInviteCopy copy, {
    required String inviteeName,
    required String uid,
    required TournamentRegistrationSnapshot? registration,
    required DateTime now,
  }) {
    final isPaid =
        registration != null &&
        (registration.isPaid || registration.athleteSharePaid(uid));
    final owes = !copy.isFree && !copy.isSubstitution && !isPaid;
    final isWaitingTeam =
        copy.isTeam && (registration?.partnerPending ?? false);
    final left = _minutesLeft(copy, registration, now);
    final isOver = !isWaitingTeam && left != null && left <= 0;
    return PartnerInviteEnding._(
      title: switch (copy.kind) {
        PartnerInviteKind.pair => 'Sua dupla está formada',
        PartnerInviteKind.team => 'Você está na equipe',
        PartnerInviteKind.substitution => 'A vaga é sua',
      },
      body: copy.isSubstitution
          ? _substitution(copy)
          : _names(copy, inviteeName),
      note: isPaid && !copy.isSubstitution ? 'Sua parte já está paga.' : null,
      due: owes ? _due(copy, left, isWaitingTeam: isWaitingTeam) : null,
      actionLabel: owes && !isWaitingTeam && !isOver
          ? 'Ir para o pagamento'
          : 'Ver inscrição',
    );
  }

  final String title;
  final String body;

  /// Uma linha a mais, quando não há o que pagar.
  final String? note;
  final PartnerInviteDue? due;
  final String actionLabel;

  static String _substitution(PartnerInviteCopy copy) {
    final name = copy.replacedName ?? 'outra pessoa';
    final what = copy.isFree
        ? 'A vaga agora é sua.'
        : 'A vaga e o pagamento agora são seus.';
    return 'Você entrou no lugar de $name. $what';
  }

  static String _names(PartnerInviteCopy copy, String inviteeName) {
    final names = [
      copy.inviter,
      partnerSeatFirstName(inviteeName),
    ].where((name) => name.isNotEmpty).join(' e ');
    final place = copy.isTeam
        ? copy.teamName ?? copy.categoryName
        : copy.categoryName;
    return [names, ?place].where((part) => part.isNotEmpty).join(' · ');
  }

  static int? _minutesLeft(
    PartnerInviteCopy copy,
    TournamentRegistrationSnapshot? registration,
    DateTime now,
  ) {
    if (registration == null) {
      final isKnown = copy.hasHold && copy.kind == PartnerInviteKind.pair;
      return isKnown ? copy.holdMinutes : null;
    }
    final until = registration.holdExpiresAt;
    if (until == null) return null;
    return (until.difference(now).inSeconds / Duration.secondsPerMinute).ceil();
  }

  static PartnerInviteDue _due(
    PartnerInviteCopy copy,
    int? left, {
    required bool isWaitingTeam,
  }) {
    PartnerInviteDue still(String note) =>
        PartnerInviteDue._(share: copy.shareLabel, note: note);
    if (isWaitingTeam) {
      return still(
        copy.hasHold
            ? 'O prazo para pagar começa com a equipe completa.'
            : 'Falta só pagar sua parte.',
      );
    }
    if (left == null) return still('Falta só pagar sua parte.');
    if (left <= 0) {
      return still('O prazo para pagar acabou. Veja como ficou sua inscrição.');
    }
    final whole = math.max(copy.holdMinutes, left);
    return PartnerInviteDue._(
      share: copy.shareLabel,
      note: 'Pague nesse prazo para garantir a vaga.',
      minutes: left,
      segments: (PartnerInviteDue.bar * left / whole).ceil(),
    );
  }
}
