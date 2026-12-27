import 'arena_club_session.dart';

/// Rótulos de tempo da sessão do clubinho: quanto falta, até quando sai com
/// estorno e quando esses textos mudam.

/// Texto com o dado em destaque: "Começa em" + "4h20".
typedef ClubTimeLabel = ({String lead, String? value});

const _day = Duration(days: 1);
const _minute = Duration(minutes: 1);

DateTime _dayOf(DateTime d) => DateTime(d.year, d.month, d.day);

int _daysBetween(DateTime from, DateTime to) =>
    (_dayOf(to).difference(_dayOf(from)).inHours / 24).round();

String _hourMinute(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

String _dayMonth(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';

/// Minutos que faltam, arredondados para cima: nunca "0 min" antes da hora.
int _minutesLeft(Duration left) =>
    (left.inMicroseconds / _minute.inMicroseconds).ceil();

/// "2 dias", "4h20", "4h", "35 min".
String clubRemainingLabel(Duration left) {
  if (left > _day) {
    final days = left.inDays;
    return days == 1 ? '1 dia' : '$days dias';
  }
  final minutes = _minutesLeft(left);
  if (minutes < 60) return '$minutes min';
  final h = minutes ~/ 60;
  final m = minutes % 60;
  return m == 0 ? '${h}h' : '${h}h${m.toString().padLeft(2, '0')}';
}

/// "falta" para um só ("1 dia", "1h", "1 min"), "faltam" no resto.
String clubRemainingVerb(Duration left) =>
    const {'1 dia', '1h', '1 min'}.contains(clubRemainingLabel(left))
        ? 'falta'
        : 'faltam';

/// A pílula ao lado do horário. A lista segue aberta com o jogo rolando, então
/// começar e terminar são momentos diferentes.
///
/// Sem `startAt` não há conta a fazer, e a cancelada não vai começar: nulo.
ClubTimeLabel? clubSessionCountdown(
  ArenaClubSession session, {
  required DateTime now,
}) {
  final start = session.startAt;
  if (start == null || session.isCanceled) return null;
  if (now.isBefore(start)) {
    final left = start.difference(now);
    if (left > _day) {
      final days = _daysBetween(now, start);
      return days <= 1
          ? (lead: 'Começa', value: 'amanhã')
          : (lead: 'Começa em', value: '$days dias');
    }
    return (lead: 'Começa em', value: clubRemainingLabel(left));
  }
  final end = session.endAt;
  if (end == null || session.hasEnded(now)) {
    return (lead: 'Já terminou', value: null);
  }
  return (lead: 'Em jogo até', value: _hourMinute(end));
}

/// "hoje às 16:00", "amanhã às 16:00", "28/12 às 16:00".
String clubDeadlineLabel(DateTime deadline, {required DateTime now}) {
  final day = switch (_daysBetween(now, deadline)) {
    0 => 'hoje',
    1 => 'amanhã',
    _ => _dayMonth(deadline),
  };
  return '$day às ${_hourMinute(deadline)}';
}

/// Até quando dá para sair com estorno, na hora exata. Sem `startAt` não há
/// hora: fica a regra da arena. Na cancelada o estorno é automático: nulo.
ClubTimeLabel? clubRefundLabel(
  ArenaClubSession session, {
  required DateTime now,
}) {
  if (session.isCanceled) return null;
  final deadline = session.cancelDeadline;
  if (deadline == null) {
    final hours = session.cancelWindowHours;
    return (
      lead: hours > 0
          ? 'Sai com estorno até ${hours}h antes do início'
          : 'Sai com estorno até o início',
      value: null,
    );
  }
  final isToday = _daysBetween(now, deadline) == 0;
  if (session.canLeaveWithRefund(now)) {
    return (
      lead: 'Sai com estorno até',
      value: isToday
          ? _hourMinute(deadline)
          : clubDeadlineLabel(deadline, now: now),
    );
  }
  return isToday
      ? (lead: 'Estorno encerrado às', value: _hourMinute(deadline))
      : (
          lead: 'Estorno encerrado em',
          value: '${_dayMonth(deadline)} às ${_hourMinute(deadline)}',
        );
}

/// O próximo instante em que algum texto de tempo da tela muda: o minuto da
/// contagem (nas últimas 24h), o início, o fim, o prazo e a virada do
/// dia ("Hoje", "amanhã").
DateTime clubSessionNextChange(
  ArenaClubSession session, {
  required DateTime now,
}) {
  final deadline = session.cancelDeadline;
  final candidates = [
    DateTime(now.year, now.month, now.day + 1),
    _nextCountdownTick(session.startAt, now),
    _nextCountdownTick(deadline, now),
    session.endAt,
    // O prazo inclui o próprio instante: só vence logo depois dele.
    deadline?.add(const Duration(milliseconds: 1)),
  ];
  return candidates
      .whereType<DateTime>()
      .where((c) => c.isAfter(now))
      .reduce((a, b) => a.isBefore(b) ? a : b);
}

DateTime? _nextCountdownTick(DateTime? target, DateTime now) {
  if (target == null || !now.isBefore(target)) return null;
  final left = target.difference(now);
  if (left > _day) return target.subtract(_day);
  return target.subtract(_minute * (_minutesLeft(left) - 1));
}
