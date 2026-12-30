import '../../arena/domain/aulas/arena_class_logic.dart';
import '../../athlete/domain/agenda/class_agenda_entry.dart';
import 'athlete_training.dart';
import 'class_presence.dart';

/// "Escolher reposição" no desenho Turmas: as aulas soltas que o servidor
/// devolve viram uma pilha de turmas. Sem widget.

/// A luz da quadra na hora da aula; dá a cor do cartão.
enum MakeupLight { dawn, day, dusk, night }

const _dayStart = 8;
const _duskStart = 17;
const _nightStart = 20;

MakeupLight makeupLightOf(String startTime) {
  final hour = int.tryParse(startTime.split(':').first);
  if (hour == null) return MakeupLight.day;
  if (hour < _dayStart) return MakeupLight.dawn;
  if (hour < _duskStart) return MakeupLight.day;
  return hour < _nightStart ? MakeupLight.dusk : MakeupLight.night;
}

/// Uma turma com as aulas dela que cabem no crédito.
class MakeupClass {
  MakeupClass._(this.key, List<ClassMakeupOption> lessons)
    : lessons = List.unmodifiable(lessons),
      startTime = _commonStart(lessons),
      _weekdays = {
        for (final o in lessons) ?arenaClassDateKeyWeekday(o.date),
      }.toList()..sort();

  /// O que separa uma turma da outra; aula sem turma fica sozinha.
  final String key;

  /// Em ordem de data; nunca vazia.
  final List<ClassMakeupOption> lessons;

  /// A hora mais comum entre as aulas.
  final String startTime;
  final List<int> _weekdays;

  String get classId => lessons.first.classId;

  /// A próxima aula com vaga.
  ClassMakeupOption? get next => lessons.where((o) => !o.full).firstOrNull;

  /// A data que vem escolhida ao abrir o cartão.
  ClassMakeupOption get entryLesson => next ?? lessons.first;

  bool get hasSameTeacher => lessons.any((o) => o.sameTeacher);

  /// "Terças e quintas".
  String get longDays {
    final days = _joined([
      for (final day in _weekdays) _pluralDays[day - 1].toLowerCase(),
    ]);
    return days.isEmpty ? '' : '${days[0].toUpperCase()}${days.substring(1)}';
  }

  /// "ter e qui".
  String get shortDays => _joined([
    for (final day in _weekdays) arenaClassWeekdayShort(day).toLowerCase(),
  ]);

  static String _commonStart(List<ClassMakeupOption> lessons) {
    final count = <String, int>{};
    for (final o in lessons) {
      count.update(o.startTime, (n) => n + 1, ifAbsent: () => 1);
    }
    return count.entries.reduce((a, b) => b.value > a.value ? b : a).key;
  }
}

const _pluralDays = [
  'Segundas', 'Terças', 'Quartas', 'Quintas', 'Sextas', 'Sábados', //
  'Domingos',
];

String _joined(List<String> words) => words.length < 2
    ? words.join()
    : '${words.sublist(0, words.length - 1).join(', ')} e ${words.last}';

/// A que vem escolhida: a primeira com vaga do seu professor, senão a
/// primeira com vaga.
ClassMakeupOption? suggestedMakeup(Iterable<ClassMakeupOption> options) {
  final open = options.where((o) => !o.full);
  return open.where((o) => o.sameTeacher).firstOrNull ?? open.firstOrNull;
}

/// A pilha: a turma da sugerida, as do seu professor e as outras; em cada
/// grupo, a que tem vaga antes.
List<MakeupClass> buildMakeupStack(List<ClassMakeupOption> options) {
  final groups = <String, List<ClassMakeupOption>>{};
  for (final o in options) {
    (groups[_groupKey(o)] ??= []).add(o);
  }
  final suggested = suggestedMakeup(options);
  final first = suggested == null ? null : _groupKey(suggested);
  int weight(MakeupClass c) => c.key == first
      ? 0
      : c.hasSameTeacher
      ? 1
      : 2;
  String moment(MakeupClass c) =>
      '${c.entryLesson.date} ${c.entryLesson.startTime}';
  return [for (final e in groups.entries) MakeupClass._(e.key, e.value)]
    ..sort((a, b) {
      final byWeight = weight(a).compareTo(weight(b));
      return byWeight != 0 ? byWeight : moment(a).compareTo(moment(b));
    });
}

String _groupKey(ClassMakeupOption o) =>
    o.classId.isEmpty ? 'aula ${o.sessionId}' : o.classId;

bool makeupIsInClass(MakeupClass c, ClassMakeupOption? o) =>
    o != null && c.key == _groupKey(o);

// Datas ----------------------------------------------------------------------

int? _daysBetween(String from, String to) {
  final a = DateTime.tryParse(from);
  final b = DateTime.tryParse(to);
  if (a == null || b == null) return null;
  // Em UTC para a troca de horário não comer um dia.
  return DateTime.utc(
    b.year,
    b.month,
    b.day,
  ).difference(DateTime.utc(a.year, a.month, a.day)).inDays;
}

/// "Hoje", "Amanhã" ou "Sáb 2".
String makeupDayLabel(String date, String today) =>
    switch (_daysBetween(today, date)) {
      0 => 'Hoje',
      1 => 'Amanhã',
      null => date,
      _ => _capital(trainingWeekdayDay(date).toLowerCase()),
    };

/// A próxima aula no cartão fechado: "Qui 7", ou "Qui 7, 07:00" quando ela
/// foge da hora da turma.
String makeupNextLabel(MakeupClass c, ClassMakeupOption next, String today) {
  final day = makeupDayLabel(next.date, today);
  return next.startTime == c.startTime ? day : '$day, ${next.startTime}';
}

/// O alto de cada data: a hora, quando difere da turma, ou o dia.
String makeupDateTag(MakeupClass c, ClassMakeupOption o, String today) {
  if (o.startTime != c.startTime) return o.startTime;
  final weekday = arenaClassDateKeyWeekday(o.date);
  if (weekday == null) return '';
  return switch (_daysBetween(today, o.date)) {
    0 => 'HOJE',
    1 => 'AMANHÃ',
    _ => arenaClassWeekdayShort(weekday).toUpperCase(),
  };
}

/// "Sábado, 2 jan".
String makeupLongDate(String date) {
  final weekday = trainingWeekdayName(date);
  final day = classDayMonthLabel(date);
  return weekday.isEmpty ? day : '$weekday, $day';
}

String makeupSpotsLabel(ClassMakeupOption o) => o.full
    ? 'Lotada'
    : o.spotsLeft == 1
    ? '1 vaga'
    : '${o.spotsLeft} vagas';

String _capital(String text) =>
    text.isEmpty ? text : '${text[0].toUpperCase()}${text.substring(1)}';

// Linha do crédito -----------------------------------------------------------

/// Um ponto na linha, de 0 (hoje) a 1 (vence).
typedef MakeupTrackDot = ({double at, bool isFull});

class MakeupTrack {
  const MakeupTrack({
    required this.daysLeft,
    required this.dots,
    required this.pin,
  });

  final int daysLeft;

  /// As datas da turma aberta.
  final List<MakeupTrackDot> dots;

  /// A data escolhida.
  final ({double at, String label})? pin;

  String get daysLabel => switch (daysLeft) {
    0 => 'vence hoje',
    1 => '1 dia',
    _ => '$daysLeft dias',
  };
}

MakeupTrack buildMakeupTrack(
  ClassMakeupCredit credit, {
  required MakeupClass? makeupClass,
  required ClassMakeupOption? picked,
  required String today,
}) {
  final left = _daysBetween(today, credit.expiresOn) ?? 0;
  double at(String date) => left <= 0
      ? 0
      : ((_daysBetween(today, date) ?? 0) / left).clamp(0, 1).toDouble();
  return MakeupTrack(
    daysLeft: left < 0 ? 0 : left,
    dots: [
      for (final o in makeupClass?.lessons ?? const <ClassMakeupOption>[])
        (at: at(o.date), isFull: o.full),
    ],
    pin: picked == null
        ? null
        : (at: at(picked.date), label: makeupDayLabel(picked.date, today)),
  );
}

// Botão ----------------------------------------------------------------------

enum MakeupActionKind { book, joinQueue, pickOther, myClasses, retry }

class MakeupAction {
  const MakeupAction(this.kind, this.label, {this.hint, this.busyLabel = ''});

  final MakeupActionKind kind;
  final String label;
  final String? hint;
  final String busyLabel;

  static const myClasses = MakeupAction(
    MakeupActionKind.myClasses,
    'Ver minhas aulas',
  );
  static const retry = MakeupAction(MakeupActionKind.retry, 'Tentar de novo');
  static const otherCredit = MakeupAction(
    MakeupActionKind.pickOther,
    'Usar outro crédito',
  );

  /// A aula escolhida saiu da lista: escolher de novo é um toque à parte,
  /// para o crédito não ir para uma aula que ninguém escolheu.
  factory MakeupAction.pickAgain(ClassMakeupOption next) => MakeupAction(
    MakeupActionKind.pickOther,
    'Escolher outra aula',
    hint: next.full
        ? '${makeupOptionWhen(next)} está lotada'
        : '${makeupOptionWhen(next)} tem ${makeupSpotsLabel(next)}',
  );
}

/// O que o botão faz com a aula escolhida. [isWaiting]: já entrou na fila
/// desta turma.
MakeupAction buildMakeupAction(
  ClassMakeupOption? picked, {
  required ClassMakeupOption? suggested,
  bool isWaiting = false,
}) {
  if (picked == null) return MakeupAction.myClasses;
  final when = makeupOptionWhen(picked);
  if (!picked.full) {
    final teacher = trainingFirstName(picked.teacherName);
    return MakeupAction(
      MakeupActionKind.book,
      'Repor em $when',
      hint: [picked.className, teacher].where((s) => s.isNotEmpty).join(' · '),
      busyLabel: 'Marcando $when',
    );
  }
  if (!isWaiting) {
    return MakeupAction(
      MakeupActionKind.joinQueue,
      'Entrar na fila da turma',
      hint: '$when está lotada',
      busyLabel: 'Entrando na fila',
    );
  }
  if (suggested == null) return MakeupAction.myClasses;
  return MakeupAction.pickAgain(suggested);
}

/// A mensagem do servidor; só a de vaga se resolve escolhendo outra aula.
String makeupBookingError(String message) =>
    message.toLowerCase().contains('sem vaga')
    ? '$message Escolha outra.'
    : message;

// Comprovante ----------------------------------------------------------------

/// A reposição marcada.
class MakeupReceipt {
  const MakeupReceipt({
    required this.credit,
    required this.lesson,
    required this.remaining,
  });

  final ClassMakeupCredit credit;
  final ClassMakeupOption lesson;

  /// Os créditos que sobraram, do que vence antes.
  final List<ClassMakeupCredit> remaining;

  /// "Da aula de seg, 28 dez".
  String get sourceLabel {
    final weekday = arenaClassDateKeyWeekday(credit.sourceDate);
    final day = classDayMonthLabel(credit.sourceDate);
    return weekday == null
        ? 'Da aula de $day'
        : 'Da aula de ${arenaClassWeekdayShort(weekday).toLowerCase()}, $day';
  }

  String get footnote => [
    ?_leftover,
    'Se não puder ir, toque em Não vou em Minhas aulas e o crédito volta.',
  ].join(' ');

  String? get _leftover {
    if (remaining.isEmpty) return null;
    final until = classDayMonthLabel(remaining.first.expiresOn);
    return remaining.length == 1
        ? 'Você ainda tem 1 crédito, até $until.'
        : 'Você ainda tem ${remaining.length} créditos, o primeiro até $until.';
  }

  /// A aula marcada, para os atalhos do mapa e do calendário.
  ClassAgendaEntry get entry => ClassAgendaEntry(
    sessionId: lesson.sessionId,
    arenaId: credit.arenaId,
    arenaName: credit.arenaName,
    classId: lesson.classId,
    className: lesson.className,
    teacherName: lesson.teacherName,
    courtName: lesson.courtName,
    date: lesson.date,
    startTime: lesson.startTime,
    endTime: lesson.endTime,
    startAt: null,
    status: 'scheduled',
    role: 'student',
    kind: 'makeup',
  );
}
