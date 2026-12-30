import 'package:flutter/foundation.dart';

import '../../../core/time/nexago_event_timezone.dart';
import '../../athlete/domain/agenda/class_ticket_logic.dart';
import 'athlete_training.dart';
import 'class_presence.dart';

/// Minhas aulas no desenho "Carteira": o que cada ingresso diz, as semanas da
/// lista e as cartelas do histórico. Só contas; os widgets desenham.

/// O papel do ingresso: de onde vem a aula, ou rascunho enquanto alguém ainda
/// vai confirmar.
enum WalletPaper { arena, private, center, draft }

/// O momento da aula para o atleta.
enum WalletPhase {
  /// Janela do check-in aberta: ganha de qualquer resposta.
  checkIn,
  checkedIn,

  /// Dá para responder e ainda não respondeu.
  awaiting,
  going,
  notGoing,

  /// O professor ou o centro ainda vai confirmar.
  waiting,

  /// Marcada, sem nada a responder aqui.
  settled,
}

@immutable
class WalletTicket {
  const WalletTicket({
    required this.training,
    required this.paper,
    required this.phase,
    required this.band,
    required this.stub,
    required this.note,
    required this.creditUntil,
    required this.canRespond,
  });

  final TrainingSession training;
  final WalletPaper paper;
  final WalletPhase phase;

  /// "A confirmar", "Presença confirmada"…
  final String band;

  /// O canhoto, com as mesmas regras do detalhe da aula. `null` fora da
  /// arena: ali não se responde por aqui.
  final ClassTicketStub? stub;

  /// O que o canhoto diz quando não há [stub].
  final String note;

  /// Validade do crédito ganho com o aviso ("3 fev"); `null` sem crédito.
  final String? creditUntil;
  final bool canRespond;

  String get id => training.id;
  bool get hasCredit => creditId != null;
  String? get creditId => switch (stub) {
    TicketStubAway(:final creditId) => creditId,
    _ => null,
  };
}

WalletTicket buildWalletTicket(
  TrainingSession t, {
  required DateTime now,
  Iterable<ClassMakeupCredit> credits = const [],
}) {
  final entry = t.classEntry;
  final phase = _phaseOf(t, now);
  final credit = phase == WalletPhase.notGoing
      ? creditForTraining(credits, t)
      : null;
  return WalletTicket(
    training: t,
    paper: phase == WalletPhase.waiting
        ? WalletPaper.draft
        : switch (t.origin) {
            TrainingOrigin.arena => WalletPaper.arena,
            TrainingOrigin.private => WalletPaper.private,
            TrainingOrigin.center => WalletPaper.center,
          },
    phase: phase,
    band: _bandOf(t, phase),
    stub: entry == null
        ? null
        : buildClassTicket(entry, now: now, credits: credits).stub,
    note: _noteOf(t, phase),
    creditUntil: credit == null || credit.expiresOn.isEmpty
        ? null
        : classDayMonthLabel(credit.expiresOn),
    canRespond: trainingCanRespond(t, now),
  );
}

WalletPhase _phaseOf(TrainingSession t, DateTime now) {
  if (t.state == TrainingState.awaitingProfessor ||
      t.state == TrainingState.awaitingCenter) {
    return WalletPhase.waiting;
  }
  return switch (trainingPresenceStatus(t, now)) {
    TrainingPresenceStatus.checkIn => WalletPhase.checkIn,
    TrainingPresenceStatus.checkedIn => WalletPhase.checkedIn,
    TrainingPresenceStatus.awaiting => WalletPhase.awaiting,
    TrainingPresenceStatus.going => WalletPhase.going,
    TrainingPresenceStatus.notGoing => WalletPhase.notGoing,
    // No centro a resposta é dada na aula de lá; aqui só aparece.
    null when t.centerSession?.myRsvp == 'not_going' => WalletPhase.notGoing,
    null => WalletPhase.settled,
  };
}

String _bandOf(TrainingSession t, WalletPhase phase) => switch (phase) {
  WalletPhase.checkIn => 'Check-in aberto',
  WalletPhase.checkedIn => 'Check-in feito',
  WalletPhase.awaiting => 'A confirmar',
  WalletPhase.going => 'Presença confirmada',
  WalletPhase.notGoing => 'Você avisou que não vai',
  WalletPhase.waiting =>
    t.state == TrainingState.awaitingCenter
        ? 'Aguardando o centro'
        : 'Aguardando o professor',
  WalletPhase.settled => walletStateLabel(t),
};

String _noteOf(TrainingSession t, WalletPhase phase) => switch (t.state) {
  TrainingState.awaitingProfessor =>
    'O professor ainda vai confirmar o horário.',
  TrainingState.awaitingCenter =>
    'O centro ainda vai confirmar a experimental.',
  _ when phase == WalletPhase.notGoing => 'Você avisou que não vai.',
  _ when t.isCenter && t.centerName.isNotEmpty =>
    'Marcada pelo ${t.centerName}.',
  _ when t.isPrivate && t.professorName.trim().isNotEmpty =>
    'Marcada com ${t.professorName.trim()}.',
  _ => 'Aula marcada.',
};

/// "Agendada", "Presente", "Falta avisada".
String walletStateLabel(TrainingSession t) {
  final label = trainingStateLabel(t).toLowerCase();
  return '${label[0].toUpperCase()}${label.substring(1)}';
}

/// [trainings] com "Vou" nas aulas de [going], cuja resposta ainda não voltou
/// do servidor.
List<TrainingSession> applyGoing(
  List<TrainingSession> trainings,
  Set<String> going,
  DateTime now,
) => going.isEmpty
    ? trainings
    : [
        for (final t in trainings)
          if (going.contains(t.id)) _asGoing(t, now) ?? t else t,
      ];

TrainingSession? _asGoing(TrainingSession t, DateTime now) {
  final entry = t.classEntry;
  return entry == null ? null : trainingFromClass(entry.asGoing(), now);
}

// ── tempo ────────────────────────────────────────────────────────────────

/// "Hoje", "Amanhã" ou "Seg 4"; com [withMonth], "Seg 4 jan" quando o mês não
/// é o de hoje. Sem [todayKey], sempre o dia da semana.
String walletDay(String dateKey, String todayKey, {bool withMonth = false}) {
  final day = todayKey.isEmpty
      ? trainingWeekdayDay(dateKey)
      : trainingRelativeDay(dateKey, todayKey);
  if (day == 'Hoje' || day == 'Amanhã' || day.length < 2) return day;
  final pretty = '${day[0]}${day.substring(1).toLowerCase()}';
  final other = _monthOf(dateKey) != _monthOf(todayKey);
  return withMonth && other ? '$pretty ${walletMonthShort(dateKey)}' : pretty;
}

/// "começa em 3 h 48", "em 5 dias"; `null` quando o dia já diz tudo.
String? walletCountdown(TrainingSession t, DateTime now) {
  if (!t.startAt.isAfter(now)) return 'já começou';
  final days = _daysBetween(nexagoEventDayKey(now), t.dateKey);
  if (days > 1) return 'em $days dias';
  if (days == 1) return null;
  final minutes = trainingMinutesToStart(t, now);
  if (minutes < 1) return 'começa agora';
  if (minutes < 60) return 'começa em $minutes min';
  final rest = minutes % 60;
  final hours = minutes ~/ 60;
  return rest == 0
      ? 'começa em $hours h'
      : 'começa em $hours h ${rest.toString().padLeft(2, '0')}';
}

String walletMonthShort(String dateKey) =>
    classDayMonthLabel('${_monthOf(dateKey)}-01').split(' ').last;

const _monthNames = [
  'Janeiro', 'Fevereiro', 'Março', 'Abril', 'Maio', 'Junho', //
  'Julho', 'Agosto', 'Setembro', 'Outubro', 'Novembro', 'Dezembro',
];

/// "Dezembro" de `YYYY-MM` ou `YYYY-MM-DD`.
String walletMonthName(String key) {
  final month = key.length < 7 ? null : int.tryParse(key.substring(5, 7));
  return month == null || month < 1 || month > 12
      ? key
      : _monthNames[month - 1];
}

String _monthOf(String dateKey) =>
    dateKey.length < 7 ? dateKey : dateKey.substring(0, 7);

DateTime? _utcDay(String key) {
  final d = DateTime.tryParse(key);
  return d == null ? null : DateTime.utc(d.year, d.month, d.day);
}

int _daysBetween(String from, String to) {
  final a = _utcDay(from), b = _utcDay(to);
  return a == null || b == null ? 0 : b.difference(a).inDays;
}

String _keyOf(DateTime d) => d.toIso8601String().substring(0, 10);

// ── semanas ──────────────────────────────────────────────────────────────

@immutable
class WalletWeek {
  const WalletWeek({
    required this.title,
    required this.range,
    required this.tickets,
  });

  /// "Esta semana", "Semana que vem" ou "11 a 17 jan".
  final String title;

  /// "28 dez a 3 jan"; `null` quando já é o título.
  final String? range;
  final List<WalletTicket> tickets;

  /// As que "Vou nas N" confirma.
  List<WalletTicket> get awaiting => [
    for (final t in tickets)
      if (t.phase == WalletPhase.awaiting) t,
  ];
}

/// De segunda a domingo, na ordem em que as aulas vêm.
List<WalletWeek> buildWalletWeeks(List<WalletTicket> tickets, String todayKey) {
  final byMonday = <String, List<WalletTicket>>{};
  for (final t in tickets) {
    byMonday.putIfAbsent(_mondayOf(t.training.dateKey), () => []).add(t);
  }
  final thisMonday = _mondayOf(todayKey);
  return [
    for (final MapEntry(:key, :value) in byMonday.entries)
      _weekOf(key, value, _daysBetween(thisMonday, key) ~/ 7),
  ];
}

WalletWeek _weekOf(String monday, List<WalletTicket> tickets, int weeksAhead) {
  final range = _rangeOf(monday);
  final title = switch (weeksAhead) {
    0 => 'Esta semana',
    1 => 'Semana que vem',
    _ => range,
  };
  return WalletWeek(
    title: title,
    range: title == range ? null : range,
    tickets: List.unmodifiable(tickets),
  );
}

String _mondayOf(String key) {
  final d = _utcDay(key);
  return d == null ? key : _keyOf(d.subtract(Duration(days: d.weekday - 1)));
}

String _rangeOf(String monday) {
  final start = _utcDay(monday);
  if (start == null) return monday;
  final end = _keyOf(start.add(const Duration(days: 6)));
  return _monthOf(monday) == _monthOf(end)
      ? '${start.day} a ${classDayMonthLabel(end)}'
      : '${classDayMonthLabel(monday)} a ${classDayMonthLabel(end)}';
}

// ── histórico ────────────────────────────────────────────────────────────

/// O carimbo de uma aula que já passou.
enum WalletMark {
  present('presença', 'presenças'),
  done('realizada', 'realizadas'),
  excused('falta avisada', 'faltas avisadas'),
  absent('falta', 'faltas'),
  canceled('cancelada', 'canceladas');

  const WalletMark(this._one, this._many);

  final String _one;
  final String _many;

  String count(int n) => '$n ${n == 1 ? _one : _many}';
}

WalletMark walletMarkOf(TrainingSession t) => switch (t.state) {
  TrainingState.present => WalletMark.present,
  TrainingState.excused => WalletMark.excused,
  TrainingState.absent => WalletMark.absent,
  TrainingState.canceled ||
  TrainingState.awaitingProfessor ||
  TrainingState.awaitingCenter => WalletMark.canceled,
  TrainingState.done || TrainingState.scheduled => WalletMark.done,
};

@immutable
class WalletMonth {
  const WalletMonth({required this.key, required this.classes});

  /// `YYYY-MM`.
  final String key;

  /// Do começo ao fim do mês.
  final List<TrainingSession> classes;

  String get name => walletMonthName(key);
  String get short {
    final s = walletMonthShort('$key-01');
    return '${s[0].toUpperCase()}${s.substring(1)}';
  }

  /// Só os carimbos que o mês tem.
  List<(WalletMark, int)> get counts => [
    for (final m in WalletMark.values)
      if (classes.where((t) => walletMarkOf(t) == m).length case final n
          when n > 0)
        (m, n),
  ];
}

@immutable
class WalletHistory {
  const WalletHistory({
    required this.months,
    required this.streak,
    required this.streakSince,
  });

  final List<WalletMonth> months;

  /// As aulas da sequência atual, sem as canceladas.
  final Set<String> streak;

  /// "sáb 19 dez"; `null` sem sequência.
  final String? streakSince;

  int get total => months.fold(0, (sum, m) => sum + m.classes.length);
}

/// As cartelas de [past]. [monthsOf] são todas as aulas que passaram: com o
/// filtro de professor, os meses continuam os mesmos.
WalletHistory buildWalletHistory(
  List<TrainingSession> past, {
  required List<TrainingSession> monthsOf,
  required DateTime now,
}) {
  final keys = {for (final t in monthsOf) _monthOf(t.dateKey)}.toList()..sort();
  final n = trainingCurrentStreak(past, now);
  final streak = pastTrainings(past, now).where((t) => t.attended).take(n);
  final first = streak.lastOrNull?.dateKey;
  return WalletHistory(
    months: [
      for (final key in keys)
        WalletMonth(
          key: key,
          classes: List.unmodifiable(
            [
              for (final t in past)
                if (_monthOf(t.dateKey) == key) t,
            ]..sort((a, b) => a.startAt.compareTo(b.startAt)),
          ),
        ),
    ],
    streak: {for (final t in streak) t.id},
    streakSince: first == null
        ? null
        : '${trainingWeekdayDay(first).toLowerCase()} '
              '${walletMonthShort(first)}',
  );
}
