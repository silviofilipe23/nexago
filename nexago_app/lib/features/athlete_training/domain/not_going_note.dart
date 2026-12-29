import '../../../core/time/nexago_event_timezone.dart';
import 'athlete_training.dart';
import 'class_presence.dart';

/// Tudo o que a folha "Não vou à aula" mostra, antes e depois de enviar
/// (canvas "Recado"). Puro: a regra do crédito é a de `class_presence.dart`.

/// A cor da faixa que sai de trás do recado.
enum NotGoingTone {
  /// O crédito que ele vai ganhar (ou que volta) se avisar agora.
  promise,

  /// O crédito já é dele.
  earned,

  /// Passou do prazo.
  late,

  /// Não há crédito em jogo, e isso não é um aviso.
  neutral,
}

enum NotGoingMark { plusOne, giveBack, clock, info }

/// A faixa do crédito.
class NotGoingStrip {
  const NotGoingStrip({
    required this.tone,
    required this.mark,
    required this.title,
    this.lines = const [],
  });

  final NotGoingTone tone;
  final NotGoingMark mark;
  final String title;
  final List<String> lines;
}

enum NotGoingActionKind { notify, notifyAndMakeup, close, pickMakeup }

class NotGoingAction {
  const NotGoingAction(
    this.kind,
    this.label, {
    this.hint,
    this.busyLabel = 'Enviando',
  });

  final NotGoingActionKind kind;
  final String label;

  /// O que a ação faz, em poucas palavras.
  final String? hint;

  /// O rótulo enquanto a resposta não chega.
  final String busyLabel;
}

/// O recado para o professor, a faixa do crédito e as saídas da folha.
class NotGoingNote {
  const NotGoingNote({
    required this.goesToTeacher,
    required this.title,
    required this.subtitle,
    required this.seal,
    required this.phrase,
    required this.classLine,
    required this.strip,
    required this.actions,
    this.isSent = false,
    this.announcement,
  });

  /// `true` na aula da turma: o recado fica na chamada, com motivo e mensagem.
  ///
  /// Na reposição e na experimental o servidor só tira o atleta da lista, sem
  /// guardar motivo nem mensagem: a folha não os pede nem promete aviso.
  final bool goesToTeacher;

  final String title;
  final String subtitle;

  /// O selo do cartão: quem vê o recado ou, enviado, o que aconteceu.
  /// `null` quando não há o que dizer ainda.
  final String? seal;

  /// "Bia não vai à aula" e, na linha de baixo, "de seg 28, 19:00".
  final String phrase;
  final String classLine;

  /// `null` quando não há nada a dizer sobre crédito.
  final NotGoingStrip? strip;
  final List<NotGoingAction> actions;
  final bool isSent;

  /// O que o leitor de tela diz quando o resultado chega.
  final String? announcement;
}

const _close = NotGoingAction(NotGoingActionKind.close, 'Fechar');
const _pickMakeup = NotGoingAction(
  NotGoingActionKind.pickMakeup,
  'Escolher horário',
);

/// A folha aberta, antes de enviar.
NotGoingNote buildNotGoingNote(
  TrainingSession t, {
  required DateTime now,
  required String athleteName,
}) {
  if (_isExtra(t)) return _leaveNote(t, athleteName);
  final teacher = _teacher(t);
  final fullName = t.professorName.trim();
  final givesCredit = trainingNoticeGivesCredit(t, now);
  return NotGoingNote(
    goesToTeacher: true,
    title: 'Para ${fullName.isEmpty ? 'o professor' : fullName}',
    subtitle: 'Aparece na chamada dele',
    seal: 'O ${teacher.toUpperCase()} VÊ',
    phrase: _phrase(t, athleteName),
    classLine: _classLine(t),
    strip: _stripBefore(t, now, givesCredit: givesCredit),
    actions: givesCredit
        ? const [
            NotGoingAction(
              NotGoingActionKind.notify,
              'Só avisar',
              hint: 'Guarda o crédito',
            ),
            NotGoingAction(
              NotGoingActionKind.notifyAndMakeup,
              'Avisar e repor',
              hint: 'E já escolhe outro horário',
            ),
          ]
        : [
            NotGoingAction(
              NotGoingActionKind.notify,
              'Só avisar',
              hint: 'O $teacher fica sabendo agora',
            ),
          ],
  );
}

/// A folha de quem está de encaixe na aula: não é recado, é saída.
NotGoingNote _leaveNote(TrainingSession t, String athleteName) => NotGoingNote(
  goesToTeacher: false,
  title: t.isMakeup ? 'Sair desta reposição' : 'Sair desta aula experimental',
  subtitle: 'Sua vaga é liberada',
  seal: null,
  phrase: _phrase(t, athleteName),
  classLine: _classLine(t),
  strip: _leaveStrip(t),
  actions: [
    NotGoingAction(
      NotGoingActionKind.notify,
      t.isMakeup ? 'Sair da reposição' : 'Sair da aula',
      hint: t.isMakeup ? 'O crédito volta para você' : 'Sua vaga é liberada',
      busyLabel: 'Saindo',
    ),
  ],
);

/// A mesma folha com a resposta do servidor.
NotGoingNote buildNotGoingResult(
  TrainingSession t,
  ClassRsvpResult outcome, {
  required String athleteName,
}) {
  if (_isExtra(t)) return _leaveResult(t, outcome, athleteName);
  final teacher = _teacher(t);
  return NotGoingNote(
    goesToTeacher: true,
    title: 'Você avisou que não vai',
    subtitle: 'Está na chamada do $teacher',
    seal: 'Enviado ao $teacher',
    phrase: _phrase(t, athleteName),
    classLine: _classLine(t),
    strip: _stripAfter(t, outcome),
    actions: [_close, if (outcome.granted) _pickMakeup],
    isSent: true,
    announcement: _announcement(outcome),
  );
}

NotGoingNote _leaveResult(
  TrainingSession t,
  ClassRsvpResult outcome,
  String athleteName,
) {
  final title = t.isMakeup
      ? 'Reposição desmarcada'
      : 'Aula experimental desmarcada';
  final isReturned = outcome.credit == 'returned';
  return NotGoingNote(
    goesToTeacher: false,
    title: title,
    subtitle: 'Você saiu da lista desta aula',
    seal: 'Desmarcada',
    phrase: _phrase(t, athleteName),
    classLine: _classLine(t),
    strip: isReturned ? _returnedStrip : null,
    actions: const [_close],
    isSent: true,
    announcement: isReturned ? notGoingResultMessage(outcome) : '$title.',
  );
}

/// "faltam 1 h 48", "faltam 2 dias" ou, no fim do prazo, "último minuto".
String notGoingTimeLeft(Duration left) {
  final minutes = left.inMinutes;
  if (minutes < 1) return 'último minuto';
  final verb = minutes == 1 || minutes == 60 || left.inDays == 1
      ? 'falta'
      : 'faltam';
  return '$verb ${_amount(left)}';
}

String _amount(Duration left) {
  final days = left.inDays;
  if (days > 0) return days == 1 ? '1 dia' : '$days dias';
  final hours = left.inHours;
  final minutes = left.inMinutes % Duration.minutesPerHour;
  if (hours == 0) return '$minutes min';
  if (minutes == 0) return '$hours h';
  return '$hours h ${minutes.toString().padLeft(2, '0')}';
}

/// Encaixe na aula: reposição ou experimental.
bool _isExtra(TrainingSession t) => t.isMakeup || t.isTrial;

/// "Bruno" ou, sem o nome, "professor": entra depois de "o", "do" e "ao".
String _teacher(TrainingSession t) {
  final first = trainingFirstName(t.professorName);
  return first.isEmpty ? 'professor' : first;
}

String _place(TrainingSession t) {
  final arena = t.arenaName.trim();
  return arena.isEmpty ? 'na arena' : 'na $arena';
}

String _classLine(TrainingSession t) =>
    [t.title.trim(), t.arenaName.trim()].where((s) => s.isNotEmpty).join(' · ');

String _phrase(TrainingSession t, String athleteName) {
  final first = trainingFirstName(athleteName);
  final who = first.isEmpty ? 'Você' : first;
  final what = t.isMakeup
      ? 'sai da reposição'
      : t.isTrial
      ? 'sai da aula experimental'
      : 'não vai à aula';
  final when = [
    trainingWeekdayDay(t.dateKey).toLowerCase(),
    t.startTime.trim(),
  ].where((s) => s.isNotEmpty).join(', ');
  return '$who $what${when.isEmpty ? '' : '\nde $when'}';
}

/// "17:00" ou, em outro dia, "amanhã, 17:00" e "qua 21, 17:00".
String _deadlineLabel(DateTime deadline, DateTime now) {
  final time = wallClockLabel(deadline);
  final day = trainingRelativeDay(
    nexagoEventDayKey(deadline),
    nexagoEventDayKey(now),
  ).toLowerCase();
  return day == 'hoje' ? time : '$day, $time';
}

NotGoingStrip _leaveStrip(TrainingSession t) => t.isMakeup
    ? const NotGoingStrip(
        tone: NotGoingTone.promise,
        mark: NotGoingMark.giveBack,
        title: 'O crédito volta para você',
        lines: [
          'Você sai desta reposição e o crédito volta para usar em outro '
              'horário.',
        ],
      )
    : const NotGoingStrip(
        tone: NotGoingTone.neutral,
        mark: NotGoingMark.info,
        title: 'Você sai desta aula experimental',
      );

const _returnedStrip = NotGoingStrip(
  tone: NotGoingTone.earned,
  mark: NotGoingMark.giveBack,
  title: 'O crédito voltou para você',
  lines: ['Use em outro horário'],
);

NotGoingStrip _stripBefore(
  TrainingSession t,
  DateTime now, {
  required bool givesCredit,
}) {
  final deadline = t.startAt.subtract(Duration(hours: trainingNoticeHours(t)));
  final until = _deadlineLabel(deadline, now);
  if (!givesCredit) {
    return NotGoingStrip(
      tone: NotGoingTone.late,
      mark: NotGoingMark.clock,
      title: 'Sem crédito de reposição',
      lines: [
        'O crédito valia para avisos até $until',
        'O ${_teacher(t)} recebe o seu aviso do mesmo jeito',
      ],
    );
  }
  return NotGoingStrip(
    tone: NotGoingTone.promise,
    mark: NotGoingMark.plusOne,
    title: 'Você ganha 1 crédito de reposição',
    lines: [
      'Avisando até $until · ${notGoingTimeLeft(deadline.difference(now))}',
      'Vale em turmas do seu nível ${_place(t)}',
    ],
  );
}

NotGoingStrip? _stripAfter(TrainingSession t, ClassRsvpResult outcome) {
  final expires = _expiryLabel(outcome);
  return switch (outcome.credit) {
    'granted' => NotGoingStrip(
      tone: NotGoingTone.earned,
      mark: NotGoingMark.plusOne,
      title: 'crédito de reposição',
      lines: [
        if (expires != null) 'Vale até $expires',
        'Em turmas do seu nível ${_place(t)}',
      ],
    ),
    'returned' => _returnedStrip,
    'late' => NotGoingStrip(
      tone: NotGoingTone.late,
      mark: NotGoingMark.clock,
      title: 'Em cima da hora não gera crédito',
      lines: ['O seu aviso está na chamada do ${_teacher(t)}'],
    ),
    'limit' => const NotGoingStrip(
      tone: NotGoingTone.neutral,
      mark: NotGoingMark.info,
      title: 'Sem crédito desta vez',
      lines: ['Seu plano já usou as reposições deste mês'],
    ),
    _ => null,
  };
}

String? _expiryLabel(ClassRsvpResult outcome) {
  final expiresOn = outcome.expiresOn;
  return expiresOn == null ? null : classDayMonthLabel(expiresOn);
}

String _announcement(ClassRsvpResult outcome) {
  final message = notGoingResultMessage(outcome);
  final expires = _expiryLabel(outcome);
  return outcome.credit == 'granted' && expires != null
      ? '$message Vale até $expires.'
      : message;
}
