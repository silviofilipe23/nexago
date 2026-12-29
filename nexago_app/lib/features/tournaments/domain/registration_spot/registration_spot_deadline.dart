import '../tournament_discovery_labels.dart';

/// A faixa do prazo: o que conta em destaque e a data por extenso ao lado.
class RegistrationSpotDeadline {
  const RegistrationSpotDeadline({
    required this.title,
    this.eyebrow,
    this.highlight,
    this.note,
  });

  /// "FALTAM" e "15 dias". Nulos quando o prazo já passou.
  final String? eyebrow;
  final String? highlight;
  final String title;
  final String? note;
}

const _today = 'hoje';

/// No convite ([inviteExpiresAt]) o que conta é a validade dele; as inscrições
/// vão para a linha de apoio. `null` quando não há prazo nenhum.
RegistrationSpotDeadline? registrationSpotDeadline({
  required DateTime? closesAt,
  required DateTime now,
  DateTime? inviteExpiresAt,
}) {
  if (inviteExpiresAt != null) {
    return _inviteDeadline(inviteExpiresAt, closesAt: closesAt, now: now);
  }
  if (closesAt == null) return null;
  final days = registrationDaysLeft(closesAt, now);
  return RegistrationSpotDeadline(
    eyebrow: switch (days) {
      null => null,
      0 => 'FECHAM',
      1 => 'FALTA',
      _ => 'FALTAM',
    },
    highlight: switch (days) {
      null => null,
      0 => _today,
      1 => '1 dia',
      _ => '$days dias',
    },
    title: 'Inscrições até ${tournamentRegistrationClosesLabel(closesAt)}',
    note: 'Depois desse prazo a chave é sorteada',
  );
}

RegistrationSpotDeadline _inviteDeadline(
  DateTime expiresAt, {
  required DateTime? closesAt,
  required DateTime now,
}) => RegistrationSpotDeadline(
  eyebrow: 'CONVITE ATÉ',
  highlight: _daysBetween(now, expiresAt) == 0
      ? _today
      : _dayMonth(expiresAt.toLocal()),
  title: 'Responda até ${tournamentRegistrationClosesLabel(expiresAt)}',
  note: closesAt == null
      ? null
      : 'Inscrições até ${tournamentRegistrationClosesLabel(closesAt)}. '
            'Depois a chave é sorteada',
);

/// Dias de calendário até [closesAt]: 0 no último dia, `null` depois do prazo.
int? registrationDaysLeft(DateTime closesAt, DateTime now) =>
    now.isAfter(closesAt) ? null : _daysBetween(now, closesAt);

/// "hoje, 09h00", "ontem, 21h05" ou "20 dez, 07h00".
String inviteSentLabel(DateTime sentAt, DateTime now) {
  final local = sentAt.toLocal();
  final day = switch (_daysBetween(sentAt, now)) {
    0 => _today,
    1 => 'ontem',
    _ => _dayMonth(local),
  };
  return '$day, ${_two(local.hour)}h${_two(local.minute)}';
}

String _dayMonth(DateTime local) =>
    '${local.day} ${tournamentShortMonth(local.month)}';

String _two(int value) => value.toString().padLeft(2, '0');

/// Imune a horário de verão: compara só o calendário.
int _daysBetween(DateTime from, DateTime to) =>
    _calendarDay(to).difference(_calendarDay(from)).inDays;

DateTime _calendarDay(DateTime instant) {
  final local = instant.toLocal();
  return DateTime.utc(local.year, local.month, local.day);
}
