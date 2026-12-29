import 'dart:math' as math;

import '../tournament_partner_invite.dart';

/// O tempo do convite como a tela de espera o desenha: um gomo por hora das 48
/// que ele vale.
class WaitingRingTime {
  const WaitingRingTime._({
    required this.lit,
    required this.label,
    required this.isLow,
    required this.sentLabel,
  });

  factory WaitingRingTime.of({
    required DateTime createdAt,
    required DateTime expiresAt,
    required DateTime now,

    /// Sem a data no documento, [createdAt] é um chute: a validade vira a
    /// padrão e a tela não diz quando o convite saiu.
    bool hasCreatedAt = true,
  }) {
    final remaining = expiresAt.difference(now);
    final validity = hasCreatedAt
        ? (expiresAt.difference(createdAt).inMinutes / _minutesPerHour).round()
        : 0;
    return WaitingRingTime._(
      lit: _lit(remaining, validity > 0 ? validity : segments),
      label: _remainingLabel(remaining),
      isLow: remaining.inMinutes <= _lowMinutes,
      sentLabel: hasCreatedAt ? _sentLabel(now.difference(createdAt)) : null,
    );
  }

  factory WaitingRingTime.ofInvite(
    TournamentPartnerInvite invite,
    DateTime now,
  ) => WaitingRingTime.of(
    createdAt: invite.createdAt,
    expiresAt: invite.expiresAt,
    now: now,
    hasCreatedAt: invite.hasCreatedAt,
  );

  /// Gomos do anel, e as horas que um convite vale.
  static const int segments = 48;
  static const int _minutesPerHour = 60;
  static const int _lowMinutes = 6 * _minutesPerHour;

  /// Gomos acesos, de 1 a [segments]: arredonda como [label].
  final int lit;

  /// "48 horas", "1 hora", "poucos minutos".
  final String label;

  /// Restam 6 horas ou menos.
  final bool isLow;

  /// "agora", "há 12 min", "há 45 h"; `null` sem a data do envio.
  final String? sentLabel;

  static int _lit(Duration remaining, int validityHours) =>
      (_hoursUp(remaining) * segments / validityHours).ceil().clamp(
        1,
        segments,
      );

  static int _hoursUp(Duration remaining) =>
      math.max(0, (remaining.inMinutes / _minutesPerHour).ceil());

  static String _remainingLabel(Duration remaining) {
    if (remaining.inMinutes <= 0) return 'poucos minutos';
    final hours = _hoursUp(remaining);
    return hours <= 1 ? '1 hora' : '$hours horas';
  }

  static String _sentLabel(Duration elapsed) {
    if (elapsed.inMinutes < 1) return 'agora';
    if (elapsed.inHours < 1) return 'há ${elapsed.inMinutes} min';
    return 'há ${elapsed.inHours} h';
  }
}

/// Quanto ainda resta do convite, em texto: "48 horas", "3 horas", "1 hora".
///
/// O que interessa a quem espera é o que sobra da validade (`expiresAt`), não
/// o tamanho original dela.
String partnerInviteRemainingLabel(
  TournamentPartnerInvite invite, {
  DateTime? now,
}) => WaitingRingTime.ofInvite(invite, now ?? DateTime.now()).label;
