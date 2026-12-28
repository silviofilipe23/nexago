import 'dart:math' as math;

import '../../../core/formatting/app_date_format.dart';
import '../../arena/domain/aulas/arena_class_logic.dart'
    show arenaClassWeekdayShort;
import '../../arenas/domain/arena_booking_success_actions.dart';
import '../../athlete_training/domain/athlete_training.dart'
    show trainingDayTitle, trainingWeekdayName;
import '../../schedule_plans/domain/schedule_plan_logic.dart'
    show scheduleMonthLong;
import 'class_directory.dart';
import 'class_directory_logic.dart';
import 'class_trial.dart';

/// Regras da folha "Agendar experimental", em Dart puro: as semanas da régua,
/// a aula que entra escolhida, o que sobra depois de uma falha e os textos.
/// Datas são chaves `YYYY-MM-DD`, já no calendário de São Paulo.

/// Quantos dias, além de hoje, o servidor abre (`TRIAL_WINDOW_DAYS` em
/// `functions/src/class-trial-booking.ts`).
const int kTrialWindowDays = 21;

/// Pontos de vaga desenhados no cartão; daí em diante só o número conta.
const int kTrialMaxSpotDots = 6;

// ── régua ────────────────────────────────────────────────────────────────

/// Um dia da régua.
class TrialDay {
  const TrialDay({
    required this.date,
    required this.label,
    required this.number,
    required this.hasClass,
    required this.spots,
    required this.hasAthleteLevel,
    required this.semanticLabel,
  });

  factory TrialDay._of(
    DateTime day,
    List<ClassTrialOption> options, {
    required String today,
    required String? athleteLevel,
  }) {
    final date = calendarDateKey(day);
    final classes = trialOptionsOn(options, date);
    final spots = classes.fold(0, (sum, o) => sum + o.spotsLeft);
    final mine = classes.any((o) => isAthleteClassLevel(o.level, athleteLevel));
    final weekday = arenaClassWeekdayShort(day.weekday);
    if (classes.isEmpty) {
      return TrialDay(
        date: date,
        label: weekday,
        number: '${day.day}',
        hasClass: false,
        spots: 0,
        hasAthleteLevel: false,
        semanticLabel:
            '${trainingWeekdayName(date)}, ${day.day}, sem aula com vaga',
      );
    }
    return TrialDay(
      date: date,
      label: _nearName(date, today) ?? weekday,
      number: '${day.day}',
      hasClass: true,
      spots: spots,
      hasAthleteLevel: mine,
      semanticLabel: [
        trainingDayTitle(date, today),
        if (mine) 'seu nível',
        directorySpotsLabel(spots),
      ].join(', '),
    );
  }

  final String date;

  /// "Hoje", "Amanhã" ou "Qui"; dia sem aula leva sempre o nome curto.
  final String label;

  /// "28".
  final String number;

  /// Sem aula com vaga o dia aparece estreito e não é tocável.
  final bool hasClass;

  /// Soma das vagas das aulas do dia.
  final int spots;
  final bool hasAthleteLevel;

  /// "Hoje, seu nível, 3 vagas" ou "Quarta, 30, sem aula com vaga".
  final String semanticLabel;

  /// "3 vagas".
  String get signal => directorySpotsLabel(spots);
}

/// Uma página da régua: de segunda a domingo, cortada nas pontas da janela.
class TrialWeek {
  const TrialWeek({
    required this.title,
    required this.days,
    required this.endsWindowAlone,
  });

  /// "Esta semana", "Semana que vem", "11 a 17 de janeiro" ou, com um dia só,
  /// "Segunda, 18 de janeiro".
  final String title;
  final List<TrialDay> days;

  /// É a última e tem um dia só: sobra espaço para dizer até quando a janela
  /// vai.
  final bool endsWindowAlone;

  bool get hasAthleteLevel => days.any((d) => d.hasAthleteLevel);
}

/// As semanas de hoje ao último dia da janela. Uma aula fora da janela (o
/// relógio do aparelho pode estar adiantado ou atrasado) estica a régua, para
/// nunca ficar inalcançável.
List<TrialWeek> trialWeeks(
  List<ClassTrialOption> options, {
  required String today,
  String? athleteLevel,
}) {
  final now = _date(today);
  if (now == null) return const [];
  final dates = options.map((o) => _date(o.date)).nonNulls;
  final first = dates.fold(now, (a, b) => b.isBefore(a) ? b : a);
  final last = dates.fold(
    _plusDays(now, kTrialWindowDays),
    (a, b) => b.isAfter(a) ? b : a,
  );
  final weeks = <List<DateTime>>[];
  for (var d = first; !d.isAfter(last); d = _plusDays(d, 1)) {
    if (weeks.isEmpty || d.weekday == DateTime.monday) {
      weeks.add([d]);
    } else {
      weeks.last.add(d);
    }
  }
  return List.unmodifiable([
    for (final (i, week) in weeks.indexed)
      TrialWeek(
        title: _weekTitle(week, now),
        days: List.unmodifiable([
          for (final d in week)
            TrialDay._of(d, options, today: today, athleteLevel: athleteLevel),
        ]),
        endsWindowAlone: week.length == 1 && i > 0 && i == weeks.length - 1,
      ),
  ]);
}

/// Página em que está o dia; a primeira quando não há dia aberto.
int trialWeekIndexOf(List<TrialWeek> weeks, String? date) =>
    math.max(0, weeks.indexWhere((w) => w.days.any((d) => d.date == date)));

String _weekTitle(List<DateTime> week, DateTime today) {
  DateTime monday(DateTime d) => _plusDays(d, DateTime.monday - d.weekday);
  final first = week.first;
  final last = week.last;
  switch (monday(first).difference(monday(today)).inDays) {
    case 0:
      return 'Esta semana';
    case DateTime.daysPerWeek:
      return 'Semana que vem';
  }
  if (first == last) {
    return '${trainingWeekdayName(calendarDateKey(first))}, ${_dayMonth(first)}';
  }
  return first.month == last.month
      ? '${first.day} a ${_dayMonth(last)}'
      : '${_dayMonth(first)} a ${_dayMonth(last)}';
}

/// Todos os dias da janela, de hoje ao último.
List<String> trialWindowDates(String today) {
  final now = _date(today);
  return [
    if (now != null)
      for (var i = 0; i <= kTrialWindowDays; i++)
        calendarDateKey(_plusDays(now, i)),
  ];
}

/// "Seg 18 jan": até onde a janela vai.
String trialWindowEndLabel(String today) {
  final now = _date(today);
  if (now == null) return '';
  final end = _plusDays(now, kTrialWindowDays);
  final month = _month(end).substring(0, 3);
  return '${arenaClassWeekdayShort(end.weekday)} ${end.day} $month';
}

// ── escolha ──────────────────────────────────────────────────────────────

/// O dia aberto, as aulas dele e a escolhida.
class TrialChoice {
  const TrialChoice({this.day, this.options = const [], this.selected});

  /// `null` sem aula nenhuma.
  final String? day;
  final List<ClassTrialOption> options;

  /// `null` sem aula, depois de uma falha e quando a escolhida saiu da lista:
  /// quem escolhe é o atleta.
  final ClassTrialOption? selected;

  bool isSameDayAs(ClassTrialOption o) => day == o.date;
}

/// O que a folha mostra. A aula tocada ([sessionId]) manda; se ela saiu da
/// lista, o dia continua aberto (vazio, vai ao da turma) e nada fica no lugar
/// dela: o botão não pode agendar o que o atleta não escolheu. Sem toque, entra
/// a da turma do detalhe ([classId]) ou, ao desmarcar, a que voltou
/// ([offeredId]), senão a primeira do dia. Com [failed] (a aula que não deu
/// para agendar) o dia dela fica aberto, ou o da próxima da mesma turma, e nada
/// entra escolhido.
TrialChoice trialChoice(
  List<ClassTrialOption> options, {
  String? classId,
  String? day,
  String? sessionId,
  String? offeredId,
  ClassTrialOption? failed,
}) {
  TrialChoice on(String date, ClassTrialOption? selected) => TrialChoice(
        day: date,
        options: trialOptionsOn(options, date),
        selected: selected,
      );

  if (options.isEmpty) return const TrialChoice();
  final wanted = sessionId ?? offeredId;
  final picked = options.where((o) => o.sessionId == wanted).firstOrNull;
  if (picked != null) return on(picked.date, picked);
  final open = options.any((o) => o.date == day) ? day : null;
  if (failed != null) return on(open ?? _nextAfter(options, failed).date, null);
  final gone = sessionId != null;
  if (open != null) {
    return on(open, gone ? null : trialOptionsOn(options, open).first);
  }
  final initial = initialTrialOption(options, classId);
  return initial == null
      ? const TrialChoice()
      : on(initial.date, gone ? null : initial);
}

/// Aula que entra escolhida ao tocar num dia: a do nível do atleta, senão a
/// primeira.
ClassTrialOption? trialPickOn(
  List<ClassTrialOption> options,
  String day,
  String? athleteLevel,
) {
  final classes = trialOptionsOn(options, day);
  return classes
          .where((o) => isAthleteClassLevel(o.level, athleteLevel))
          .firstOrNull ??
      classes.firstOrNull;
}

List<ClassTrialOption> trialOptionsWithout(
  List<ClassTrialOption> options,
  Set<String> sessionIds,
) =>
    [
      for (final o in options)
        if (!sessionIds.contains(o.sessionId)) o,
    ];

/// A próxima da mesma turma; sem ela, uma anterior dela; senão a primeira.
ClassTrialOption _nextAfter(
  List<ClassTrialOption> options,
  ClassTrialOption failed,
) {
  final same = options.where((o) => o.classId == failed.classId);
  return same.where((o) => o.date.compareTo(failed.date) >= 0).firstOrNull ??
      same.firstOrNull ??
      options.first;
}

// ── marcada ──────────────────────────────────────────────────────────────

/// A experimental que o atleta já tem neste local.
class TrialBooking {
  const TrialBooking({
    required this.option,
    required this.pending,
    required this.canCancel,
  });

  final ClassTrialOption option;

  /// O CT ainda vai confirmar.
  final bool pending;

  /// CT desmarca aqui; arena, em Treinos ("Não vou").
  final bool canCancel;
}

/// A marcada segundo o servidor ([data]) ou, enquanto ele não a devolve, a que
/// acabou de ser agendada ([justBooked]).
TrialBooking? trialBookingOf(
  ClassProviderDetail d,
  ClassTrialOptions? data, {
  ClassTrialOption? justBooked,
}) {
  final saved = data?.booked;
  if (data != null &&
      saved != null &&
      (justBooked == null || justBooked.sessionId == saved.sessionId)) {
    return TrialBooking(
      option: saved,
      pending: data.awaitingConfirmation,
      canCancel: d.isCenter && data.bookingId != null,
    );
  }
  if (justBooked == null) return null;
  return TrialBooking(
    option: justBooked,
    pending: d.isCenter,
    canCancel: d.isCenter,
  );
}

/// O que acontece daqui para a frente, embaixo da marcada. [asking]: a folha
/// está perguntando se desmarca mesmo.
String trialBookedNote(TrialBooking b, {bool asking = false}) {
  if (asking) {
    return 'Se desmarcar, a vaga volta para a turma e você pode escolher '
        'outra aula.';
  }
  if (b.pending) {
    return 'A vaga já está reservada. Você recebe um aviso quando o centro '
        'confirmar.';
  }
  return b.canCancel
      ? 'Se não puder ir, desmarque aqui. A vaga volta para a turma.'
      : 'Se não puder ir, desmarque em Treinos com “Não vou”. A vaga volta '
          'para a turma.';
}

// ── doca ─────────────────────────────────────────────────────────────────

/// O pé da folha enquanto o atleta escolhe.
class TrialDockState {
  const TrialDockState({
    required this.title,
    required this.subtitle,
    required this.actionLabel,
    required this.semanticLabel,
    required this.enabled,
    this.saving = false,
    this.viaWhatsApp = false,
    this.nothingChosen = false,
  });

  /// "Seg 28 · 19:00" ou "Escolha outra aula".
  final String title;
  final String subtitle;
  final String actionLabel;
  final String semanticLabel;
  final bool enabled;
  final bool saving;

  /// Servidor antigo: quem confirma é o local, pelo WhatsApp.
  final bool viaWhatsApp;

  /// O texto é um recado, e não a aula escolhida.
  final bool nothingChosen;
}

/// [unanswered]: não se sabe se o pedido entrou, e a doca não afirma que não.
TrialDockState trialDock(
  ClassTrialOption? selected, {
  required bool bookInApp,
  required bool hasPhone,
  bool saving = false,
  bool unanswered = false,
}) {
  final action = bookInApp ? 'Agendar' : 'Confirmar pelo WhatsApp';
  if (selected == null) {
    return TrialDockState(
      title: 'Escolha outra aula',
      subtitle: unanswered
          ? 'Confira em Treinos se a aula entrou'
          : 'Nada foi agendado',
      actionLabel: action,
      semanticLabel: '$action. Escolha outra aula antes',
      nothingChosen: true,
      enabled: false,
      viaWhatsApp: !bookInApp,
    );
  }
  final when = trialOptionWhen(selected);
  final reachable = bookInApp || hasPhone;
  return TrialDockState(
    title: when,
    subtitle: reachable ? selected.className : 'Sem contato publicado',
    actionLabel: saving ? 'Agendando' : action,
    semanticLabel: '${saving ? 'Agendando' : action} $when',
    enabled: reachable && !saving,
    saving: saving,
    viaWhatsApp: !bookInApp,
  );
}

// ── textos ───────────────────────────────────────────────────────────────

/// "Experimental grátis", "Experimental R$ 40" ou, já marcada, o estado dela.
String trialSheetTitle(ClassProviderDetail d, TrialBooking? booking) {
  if (booking != null) {
    return booking.pending
        ? 'Experimental agendada'
        : 'Experimental confirmada';
  }
  final trial = d.trial;
  return trial == null ? 'Aula experimental' : directoryTrialLabel(trial);
}

/// "Arena CFC · 1,2 km".
String trialSheetSubtitle(ClassProviderDetail d) {
  final km = d.places.firstOrNull?.distanceKm;
  return [d.name, if (km != null) directoryDistance(km)].join(' · ');
}

/// "Hoje, 28 de dezembro".
String trialLongDay(String date, String today) {
  final d = _date(date);
  if (d == null) return date;
  return '${_nearName(date, today) ?? trainingWeekdayName(date)}, '
      '${_dayMonth(d)}';
}

/// "Intermediário · seu nível"; vazio quando a turma não diz o nível.
String trialLevelTag(ClassTrialOption o, String? athleteLevel) => [
      if (o.level.isNotEmpty) directoryLevelLabel(o.level),
      if (isAthleteClassLevel(o.level, athleteLevel)) 'seu nível',
    ].join(' · ');

/// "19:00 às 20:30".
String trialHours(ClassTrialOption o) =>
    [o.startTime, o.endTime].where((s) => s.isNotEmpty).join(' às ');

/// O cartão inteiro numa frase para o leitor de tela.
String trialOptionSemanticLabel(
  ClassTrialOption o, {
  required String today,
  String? athleteLevel,
  bool withSpots = true,
}) =>
    [
      '${trialLongDay(o.date, today)}, ${trialHours(o)}',
      [
        o.className,
        if (o.level.isNotEmpty) 'nível ${directoryLevelLabel(o.level)}',
        if (isAthleteClassLevel(o.level, athleteLevel)) 'seu nível',
      ].join(', '),
      [o.teacherName, o.place].where((s) => s.isNotEmpty).join(', '),
      if (withSpots) directorySpotsLabel(o.spotsLeft),
    ].where((s) => s.isNotEmpty).join('. ');

// ── onde é ───────────────────────────────────────────────────────────────

/// O local da aula: o da arena é um só; no CT vale o que tem o nome gravado na
/// aula. `null` quando não dá para saber qual é.
DirectoryPlace? trialPlaceOf(ClassProviderDetail d, ClassTrialOption o) {
  if (!d.isCenter || d.places.length == 1) return d.places.firstOrNull;
  return d.places.where((p) => p.name == o.place).firstOrNull;
}

/// Linha do endereço; sem endereço, o nome do local.
String trialPlaceLine(ClassProviderDetail d, ClassTrialOption o) {
  final place = trialPlaceOf(d, o);
  final onlyName = d.isCenter && o.place.isNotEmpty ? o.place : d.name;
  if (place == null) return onlyName;
  return place.address.isEmpty ? place.name : place.address;
}

/// O mesmo mapa que a Agenda abre em "Como chegar".
String trialDirectionsUrl(ClassProviderDetail d, ClassTrialOption o) =>
    ArenaBookingSuccessActions.buildMapsSearchUrl(_destination(d, o));

/// O mesmo evento que a Agenda monta em "Pôr no calendário"; sem hora de fim
/// ele ocupa uma hora.
String? trialCalendarUrl(ClassProviderDetail d, ClassTrialOption o) =>
    ArenaBookingSuccessActions.buildGoogleCalendarEventUrl(
      title: 'Aula experimental · ${o.className}',
      dateKey: o.date,
      startTime: o.startTime,
      endTime: o.endTime.isEmpty ? o.startTime : o.endTime,
      details: [o.teacherName, o.place].where((s) => s.isNotEmpty).join(' · '),
      location: _destination(d, o),
    );

String _destination(ClassProviderDetail d, ClassTrialOption o) {
  final place = trialPlaceOf(d, o);
  if (place != null) {
    return ArenaBookingSuccessActions.mapsQueryFromArena(
      arenaName: place.name,
      addressLine: place.address,
    );
  }
  return [d.name, if (d.city.isNotEmpty) d.city].join(', ');
}

// ── auxiliares ───────────────────────────────────────────────────────────

/// Em UTC, para somar dias sem tropeçar em horário de verão.
DateTime? _date(String key) {
  final d = DateTime.tryParse(key);
  return d == null ? null : DateTime.utc(d.year, d.month, d.day);
}

DateTime _plusDays(DateTime d, int days) => d.add(Duration(days: days));

String? _nearName(String date, String today) {
  final title = trainingDayTitle(date, today);
  return title == 'Hoje' || title == 'Amanhã' ? title : null;
}

String _month(DateTime d) => scheduleMonthLong(d.month).toLowerCase();

String _dayMonth(DateTime d) => '${d.day} de ${_month(d)}';
