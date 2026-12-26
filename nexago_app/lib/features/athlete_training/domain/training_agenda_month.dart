import '../../../core/time/nexago_event_timezone.dart';
import 'athlete_training.dart';
import 'class_presence.dart';

/// Calendário da aba Agenda de Meus treinos ("Mês vivo"): janela de dados,
/// grade do mês, marcas do dia, resumo e rótulos.
///
/// Tudo puro. Dias são `YYYY-MM-DD` e meses `YYYY-MM`, sempre no calendário de
/// São Paulo (a comparação de texto já é a cronológica).

/// Janela de `getMyClassAgenda` sem intervalo (`fetchMyClasses`).
const int kTrainingAgendaPastDays = 30;
const int kTrainingAgendaAheadDays = 35;

/// Até onde `getMyTrainingCenters` manda as aulas do centro
/// (`CENTER_AHEAD_DAYS` no servidor), menos que o resto da agenda.
const int kCenterAgendaAheadDays = 21;

// ── janela ───────────────────────────────────────────────────────────────

/// Dias que a agenda tem para mostrar.
class TrainingAgendaWindow {
  const TrainingAgendaWindow({required this.firstKey, required this.lastKey});

  final String firstKey;
  final String lastKey;

  bool contains(String dateKey) =>
      dateKey.compareTo(firstKey) >= 0 && dateKey.compareTo(lastKey) <= 0;

  /// [dateKey], ou a ponta mais próxima quando cai fora.
  String clamp(String dateKey) {
    if (dateKey.compareTo(firstKey) < 0) return firstKey;
    if (dateKey.compareTo(lastKey) > 0) return lastKey;
    return dateKey;
  }

  /// Meses que a janela toca, em ordem.
  List<String> get months {
    final out = <String>[];
    var d = _date('${agendaMonthOf(firstKey)}-01');
    final last = agendaMonthOf(lastKey);
    while (true) {
      final month = agendaMonthOf(_key(d));
      if (month.compareTo(last) > 0) return out;
      out.add(month);
      d = DateTime.utc(d.year, d.month + 1);
    }
  }
}

TrainingAgendaWindow trainingAgendaWindow(String todayKey) =>
    TrainingAgendaWindow(
      firstKey: agendaShiftDay(todayKey, -kTrainingAgendaPastDays),
      lastKey: agendaShiftDay(todayKey, kTrainingAgendaAheadDays),
    );

/// O que a agenda mostra: dentro da janela e sem aula cancelada.
List<TrainingSession> trainingsInAgenda(
  Iterable<TrainingSession> all,
  TrainingAgendaWindow window,
) => [
  for (final t in all)
    if (!t.isCanceled && window.contains(t.dateKey)) t,
];

/// O dia passa do que o servidor manda das aulas do centro: vazio ali não
/// quer dizer livre.
bool centerAgendaMayBeMissing(String dateKey, String todayKey) =>
    agendaDaysBetween(todayKey, dateKey) > kCenterAgendaAheadDays;

// ── grade ────────────────────────────────────────────────────────────────

/// `YYYY-MM` do dia.
String agendaMonthOf(String dateKey) => dateKey.substring(0, 7);

/// [dateKey] + [days] dias.
String agendaShiftDay(String dateKey, int days) {
  final d = _date(dateKey);
  return _key(DateTime.utc(d.year, d.month, d.day + days));
}

/// Dias de [fromKey] até [toKey] (negativo = passado).
int agendaDaysBetween(String fromKey, String toKey) =>
    _date(toKey).difference(_date(fromKey)).inDays;

/// 0 = segunda … 6 = domingo.
int agendaWeekdayIndex(String dateKey) => _date(dateKey).weekday - 1;

/// Os 7 dias (segunda a domingo) da semana de calendário de [dateKey].
List<String> trainingCalendarWeek(String dateKey) {
  final monday = agendaShiftDay(dateKey, -agendaWeekdayIndex(dateKey));
  return [for (var i = 0; i < 7; i++) agendaShiftDay(monday, i)];
}

/// Semanas inteiras (segunda a domingo) que cobrem o mês.
List<List<String>> trainingMonthGrid(String monthKey) {
  final weeks = <List<String>>[];
  var week = trainingCalendarWeek('$monthKey-01');
  while (agendaMonthOf(week.first).compareTo(monthKey) <= 0) {
    weeks.add(week);
    week = trainingCalendarWeek(agendaShiftDay(week.first, 7));
  }
  return weeks;
}

// ── marcas e resumo ──────────────────────────────────────────────────────

/// O que a marca embaixo do número diz: no que passou, a forma é o estado;
/// no que vem ([ahead], [awaiting]), a forma é a origem.
enum TrainingAgendaMark { done, absent, excused, ahead, awaiting }

TrainingAgendaMark trainingAgendaMark(TrainingSession t) => switch (t.state) {
  TrainingState.present || TrainingState.done => TrainingAgendaMark.done,
  // Cancelada não chega aqui (`trainingsInAgenda`).
  TrainingState.absent || TrainingState.canceled => TrainingAgendaMark.absent,
  TrainingState.excused => TrainingAgendaMark.excused,
  TrainingState.scheduled => TrainingAgendaMark.ahead,
  TrainingState.awaitingProfessor ||
  TrainingState.awaitingCenter => TrainingAgendaMark.awaiting,
};

/// Contagem das marcas do período ([ahead] inclui as que aguardam).
class TrainingAgendaSummary {
  const TrainingAgendaSummary({
    this.done = 0,
    this.absent = 0,
    this.excused = 0,
    this.ahead = 0,
  });

  final int done;
  final int absent;
  final int excused;
  final int ahead;

  int get total => done + absent + excused + ahead;
}

TrainingAgendaSummary trainingAgendaSummary(Iterable<TrainingSession> list) {
  var done = 0, absent = 0, excused = 0, ahead = 0;
  for (final t in list) {
    switch (trainingAgendaMark(t)) {
      case TrainingAgendaMark.done:
        done++;
      case TrainingAgendaMark.absent:
        absent++;
      case TrainingAgendaMark.excused:
        excused++;
      case TrainingAgendaMark.ahead || TrainingAgendaMark.awaiting:
        ahead++;
    }
  }
  return TrainingAgendaSummary(
    done: done,
    absent: absent,
    excused: excused,
    ahead: ahead,
  );
}

// ── escolha do dia ───────────────────────────────────────────────────────

/// Dia que abre ao trocar para [monthKey]: hoje no mês de hoje, o último
/// treino num mês passado e o primeiro num mês futuro. Sem treino, a ponta do
/// mês mais perto de hoje.
String trainingAgendaInitialDay(
  String monthKey, {
  required Iterable<TrainingSession> trainings,
  required String todayKey,
  required TrainingAgendaWindow window,
}) {
  final order = monthKey.compareTo(agendaMonthOf(todayKey));
  if (order == 0) return todayKey;
  final days = [
    for (final t in trainings)
      if (agendaMonthOf(t.dateKey) == monthKey) t.dateKey,
  ]..sort();
  if (days.isNotEmpty) return order < 0 ? days.last : days.first;
  final first = '$monthKey-01';
  if (order > 0) return window.clamp(first);
  final d = _date(first);
  return window.clamp(_key(DateTime.utc(d.year, d.month + 1, 0)));
}

/// O primeiro treino por vir (sem falta avisada) depois do dia [dateKey].
TrainingSession? nextTrainingAfterDay(
  List<TrainingSession> list,
  String dateKey,
  DateTime now,
) {
  for (final t in upcomingTrainings(list, now)) {
    if (t.dateKey.compareTo(dateKey) > 0 &&
        trainingAgendaMark(t) != TrainingAgendaMark.excused) {
      return t;
    }
  }
  return null;
}

// ── rótulos ──────────────────────────────────────────────────────────────

/// "Janeiro".
String agendaMonthName(String monthKey) =>
    _monthNames[int.parse(monthKey.substring(5)) - 1];

/// "JAN".
String agendaMonthShort(String monthKey) =>
    agendaMonthName(monthKey).substring(0, 3).toUpperCase();

/// "SEMANA 11 A 17", ou "28 DEZ A 3 JAN" na virada do mês.
String trainingWeekLabel(String dateKey) {
  final week = trainingCalendarWeek(dateKey);
  final (a, b) = (week.first, week.last);
  final (da, db) = (_date(a).day, _date(b).day);
  if (agendaMonthOf(a) == agendaMonthOf(b)) return 'SEMANA $da A $db';
  return '$da ${agendaMonthShort(agendaMonthOf(a))} A '
      '$db ${agendaMonthShort(agendaMonthOf(b))}';
}

/// "quinta".
String agendaWeekdayName(String dateKey) =>
    _weekdayNames[agendaWeekdayIndex(dateKey)];

/// "Hoje, quinta 14", "Amanhã, sexta 15" ou "Sábado 16".
String trainingDayTitle(String dateKey, String todayKey) {
  final name = agendaWeekdayName(dateKey);
  final day = _date(dateKey).day;
  return switch (agendaDaysBetween(todayKey, dateKey)) {
    0 => 'Hoje, $name $day',
    1 => 'Amanhã, $name $day',
    _ => '${name[0].toUpperCase()}${name.substring(1)} $day',
  };
}

/// "2 TREINOS · EM 2 DIAS" (hoje e amanhã já estão no título).
String trainingDayCaption(int count, String dateKey, String todayKey) {
  final delta = agendaDaysBetween(todayKey, dateKey);
  return [
    if (count > 0) '$count ${count == 1 ? 'TREINO' : 'TREINOS'}',
    if (delta == -1) 'ONTEM',
    if (delta > 1) 'EM $delta DIAS',
    if (delta < -1) 'HÁ ${-delta} DIAS',
  ].join(' · ');
}

/// "em 3 h 12", "em 12 min", "amanhã", "em 2 dias" ou "agora" (começou).
String trainingCountdown(TrainingSession t, DateTime now) {
  final minutes = trainingMinutesToStart(t, now);
  if (minutes <= 0) return 'agora';
  if (minutes < 60) return 'em $minutes min';
  if (minutes < 24 * 60) {
    final rest = minutes % 60;
    final tail = rest == 0 ? '' : ' ${rest.toString().padLeft(2, '0')}';
    return 'em ${minutes ~/ 60} h$tail';
  }
  final days = agendaDaysBetween(nexagoEventDayKey(now), t.dateKey);
  return days <= 1 ? 'amanhã' : 'em $days dias';
}

/// Título do card: a particular leva o nome de quem dá a aula.
String trainingAgendaTitle(TrainingSession t) {
  final title = t.title.trim().isEmpty ? 'Treino' : t.title.trim();
  final first = trainingFirstName(t.professorName);
  return t.isPrivate && first.isNotEmpty ? '$title com $first' : title;
}

/// "20:30", ou `null` quando a fonte não diz a que horas acaba (o modelo
/// completa com 1 h só para saber se já passou).
String? trainingEndLabel(TrainingSession t) {
  final entry = t.classEntry;
  final trial = t.centerTrial;
  if (entry != null && entry.endTime.trim().isEmpty) return null;
  if (trial != null && trial.endTime.trim().isEmpty) return null;
  return wallClockLabel(t.endAt);
}

/// A célula do dia para o leitor de tela:
/// "quinta 14, hoje, 2 treinos, 1 feito, 1 pela frente".
String trainingDaySpoken(
  String dateKey,
  String todayKey,
  Iterable<TrainingSession> trainings,
) {
  final s = trainingAgendaSummary(trainings);
  final awaiting = trainings
      .where((t) => trainingAgendaMark(t) == TrainingAgendaMark.awaiting)
      .length;
  final ahead = s.ahead - awaiting;
  return [
    '${agendaWeekdayName(dateKey)} ${_date(dateKey).day}',
    if (dateKey == todayKey) 'hoje',
    if (s.total == 0)
      'livre'
    else
      '${s.total} ${s.total == 1 ? 'treino' : 'treinos'}',
    if (s.done > 0) '${s.done} ${s.done == 1 ? 'feito' : 'feitos'}',
    if (s.absent > 0) '${s.absent} ${s.absent == 1 ? 'falta' : 'faltas'}',
    if (s.excused > 0)
      '${s.excused} ${s.excused == 1 ? 'falta avisada' : 'faltas avisadas'}',
    if (ahead > 0) '$ahead pela frente',
    if (awaiting > 0) '$awaiting aguardando confirmação',
  ].join(', ');
}

// ── auxiliares ───────────────────────────────────────────────────────────

const List<String> _monthNames = [
  'Janeiro', 'Fevereiro', 'Março', 'Abril', 'Maio', 'Junho', //
  'Julho', 'Agosto', 'Setembro', 'Outubro', 'Novembro', 'Dezembro',
];

const List<String> _weekdayNames = [
  'segunda', 'terça', 'quarta', 'quinta', 'sexta', 'sábado', 'domingo', //
];

/// Meia-noite UTC: conta de dias sem horário de verão no caminho.
DateTime _date(String dateKey) {
  final d = DateTime.parse(dateKey);
  return DateTime.utc(d.year, d.month, d.day);
}

String _key(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';
