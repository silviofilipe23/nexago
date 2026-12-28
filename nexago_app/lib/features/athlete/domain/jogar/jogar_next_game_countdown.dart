/// Quanto falta para o próximo jogo, em duas partes porque a faixa da aba
/// Jogar empilha as duas ("em" pequeno, "2h20" grande).
class JogarCountdown {
  const JogarCountdown(this.value, {this.lead});

  /// "em", quando o valor é uma distância; `null` em "agora", "hoje" e
  /// "amanhã".
  final String? lead;
  final String value;

  /// Uma linha só: "em 2h20", "agora", "amanhã".
  String get label => lead == null ? value : '$lead $value';
}

/// Contagem até [startsAt], vista em [now]:
///
/// - já começou e não acabou: "agora"; já acabou: `null`, sem contagem;
/// - menos de 1 h: "em 40 min"; menos de 24 h: "em 2h20", "em 3h";
/// - depois disso, em dias do calendário: "amanhã", "em 3 dias";
/// - [allDay] (torneio sem horário): "hoje", "amanhã", "em N dias". O fim não
///   conta: sem horário, o [endsAt] que chega é só um palpite.
JogarCountdown? jogarNextGameCountdown({
  required DateTime startsAt,
  required DateTime endsAt,
  required bool allDay,
  required DateTime now,
}) {
  final days = _calendarDaysBetween(now, startsAt);
  if (allDay) {
    return days <= 0 ? const JogarCountdown('hoje') : _inDays(days);
  }
  if (!now.isBefore(endsAt)) return null;
  if (!now.isBefore(startsAt)) return const JogarCountdown('agora');

  // Minuto começado conta inteiro: às 16h40m25 faltam "2h20" para as 19h, que
  // é a conta que o atleta faz olhando o relógio.
  final left = startsAt.difference(now);
  final minutes = (left.inMicroseconds / Duration.microsecondsPerMinute).ceil();
  if (minutes < Duration.minutesPerHour) {
    return JogarCountdown('$minutes min', lead: 'em');
  }
  if (minutes < Duration.minutesPerDay) {
    final hours = minutes ~/ Duration.minutesPerHour;
    final rest = minutes % Duration.minutesPerHour;
    return JogarCountdown(
      rest == 0 ? '${hours}h' : '${hours}h${rest.toString().padLeft(2, '0')}',
      lead: 'em',
    );
  }
  return _inDays(days);
}

JogarCountdown _inDays(int days) => days <= 1
    ? const JogarCountdown('amanhã')
    : JogarCountdown('$days dias', lead: 'em');

/// Dias de calendário, sem depender da hora nem do horário de verão.
int _calendarDaysBetween(DateTime from, DateTime to) =>
    DateTime.utc(to.year, to.month, to.day)
        .difference(DateTime.utc(from.year, from.month, from.day))
        .inDays;
