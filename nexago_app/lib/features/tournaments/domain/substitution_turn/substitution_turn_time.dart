/// O tempo do convite de substituição como a tela o mostra: o anel, o prazo,
/// a hora por extenso e quando dá para lembrar de novo.
library;

import 'dart:math' as math;

import '../substitution_journey_logic.dart';

const List<String> _weekdays = [
  'segunda',
  'terça',
  'quarta',
  'quinta',
  'sexta',
  'sábado',
  'domingo',
];

const List<String> _months = [
  'Jan',
  'Fev',
  'Mar',
  'Abr',
  'Mai',
  'Jun',
  'Jul',
  'Ago',
  'Set',
  'Out',
  'Nov',
  'Dez',
];

/// "hoje às 12:20", "ontem às 19:45", "terça às 19:45", "12 Jan às 14:20",
/// sempre no horário do aparelho.
String substitutionWhenLabel(DateTime when, DateTime now) {
  final at = when.toLocal();
  final days = _dayOf(at).difference(_dayOf(now.toLocal())).inDays;
  final day = switch (days) {
    0 => 'hoje',
    -1 => 'ontem',
    1 => 'amanhã',
    // A mais de seis dias o nome do dia já serviria para dois.
    > -7 && < 7 => _weekdays[at.weekday - 1],
    _ => '${at.day} ${_months[at.month - 1]}',
  };
  return '$day às ${_two(at.hour)}:${_two(at.minute)}';
}

/// O dia, sem a hora: em UTC todo dia tem 24 horas.
DateTime _dayOf(DateTime at) => DateTime.utc(at.year, at.month, at.day);

String _two(int value) => value.toString().padLeft(2, '0');

/// Quanto resta do convite. O prazo é dele, e não da vaga.
class SubstitutionTurnTime {
  const SubstitutionTurnTime({required this.lit, required this.label});

  factory SubstitutionTurnTime.of({
    required DateTime createdAt,
    required DateTime expiresAt,
    required DateTime now,

    /// Sem a data no documento, [createdAt] é um chute: vale a validade
    /// padrão.
    bool hasCreatedAt = true,
  }) {
    final sentAt = hasCreatedAt ? createdAt : expiresAt.subtract(_validity);
    final left = 1 - substitutionTtlProgress(sentAt, expiresAt, now);
    return SubstitutionTurnTime(
      lit: (left * segments - _rounding).ceil().clamp(0, segments),
      label: _label(expiresAt.difference(now)),
    );
  }

  /// Gomos do anel.
  static const int segments = 48;
  static const Duration _validity = Duration(hours: 48);

  /// A conta em ponto flutuante não pode acender um gomo a mais.
  static const double _rounding = 1e-9;

  static const int _minutesPerHour = 60;
  static const int _shortMinutes = 3 * _minutesPerHour;

  /// Gomos acesos, de 0 a [segments].
  final int lit;

  /// "30 horas", "2 h 45", "12 min".
  final String label;

  static String _label(Duration left) {
    final minutes = math.max(
      1,
      (left.inSeconds / Duration.secondsPerMinute).ceil(),
    );
    if (minutes < _minutesPerHour) return '$minutes min';
    if (minutes < _shortMinutes) {
      return '${minutes ~/ _minutesPerHour} h '
          '${_two(minutes % _minutesPerHour)}';
    }
    return '${(minutes / _minutesPerHour).ceil()} horas';
  }

  @override
  bool operator ==(Object other) =>
      other is SubstitutionTurnTime && other.lit == lit && other.label == label;

  @override
  int get hashCode => Object.hash(lit, label);
}

/// O intervalo entre lembretes. Espelha `SUBSTITUTION_REMINDER_COOLDOWN_MS`
/// (functions/src/tournament-substitution.ts): mudou lá, mude aqui.
const Duration substitutionReminderCooldown = Duration(hours: 6);

/// Quando dá para lembrar de novo; `null` quando já dá.
///
/// O servidor conta só de `lastReminderAt`: o primeiro lembrete pode sair logo
/// depois do convite, e o seguinte vale a partir das 6 horas em ponto.
DateTime? substitutionNextReminderAt(DateTime? lastReminderAt, DateTime now) {
  final next = lastReminderAt?.add(substitutionReminderCooldown);
  return next != null && now.isBefore(next) ? next : null;
}
