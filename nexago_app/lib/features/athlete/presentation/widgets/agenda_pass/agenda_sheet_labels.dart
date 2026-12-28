import 'package:intl/intl.dart';

import '../../../domain/agenda/agenda_list_logic.dart';
import '../../../domain/agenda/agenda_pass_logic.dart';
import '../../../domain/agenda/athlete_agenda_logic.dart';
import '../../../domain/agenda/athlete_agenda_models.dart';

/// Textos das linhas da folha da Agenda, sem widget: título do bloco, coluna
/// do horário, subtítulo, estado e o botão que a linha oferece.

final _hm = DateFormat('HH:mm', 'pt_BR');
final _dayMonth = DateFormat('dd/MM', 'pt_BR');
final _weekdayLong = DateFormat('EEEE', 'pt_BR');
final _weekdayAbbr = DateFormat('EEE', 'pt_BR');
final _dayOfMonthLong = DateFormat("d 'de' MMMM", 'pt_BR');

String _capitalize(String text) =>
    text.isEmpty ? text : '${text[0].toUpperCase()}${text.substring(1)}';

/// "PRESENTE" → "Presente".
String _sentenceCase(String raw) => _capitalize(raw.trim().toLowerCase());

/// "sábado", "quinta" (sem o "-feira").
String _weekday(DateTime day) =>
    _weekdayLong.format(day).replaceAll('-feira', '').toLowerCase();

String _weekdayShort(DateTime day) =>
    _weekdayAbbr.format(day).replaceAll('.', '').toLowerCase();

DateTime _plusDays(DateTime day, int days) =>
    DateTime(day.year, day.month, day.day + days);

/// Título e data de um bloco: "Hoje" / "ter 12/01".
typedef AgendaSheetHeading = ({String title, String date});

/// Depois disto o nome dos dias não diz mais nada (liga de um mês).
const _maxNamedSpanDays = 7;

/// Blocos de Próximos: "Hoje · ter 12/01", "Quinta · 14/01" e, quando o bloco
/// só tem torneio de vários dias, "Sábado e domingo · 16 e 17/01". Histórico:
/// o mês e o resumo dele, como já vêm prontos.
AgendaSheetHeading agendaSheetHeading(
  AgendaListSection section, {
  required AthleteAgendaTimeTab tab,
  required DateTime now,
}) {
  if (tab == AthleteAgendaTimeTab.past) {
    return (title: section.title, date: section.subtitle);
  }
  final day = section.day;
  final span = _sharedSpanDays(section);
  final today = dateOnly(now);
  final isToday = isSameDay(day, today);
  final isTomorrow = isSameDay(day, _plusDays(today, 1));
  final last = _plusDays(day, span - 1);

  if (isToday && span == 2) {
    return (
      title: 'Hoje e amanhã',
      date:
          '${_weekdayShort(day)} ${day.day} e '
          '${_weekdayShort(last)} ${_dayMonth.format(last)}',
    );
  }
  if (isToday || isTomorrow) {
    return (
      title: isToday ? 'Hoje' : 'Amanhã',
      date: '${_weekdayShort(day)} ${_dayMonth.format(day)}',
    );
  }
  if (span > 1 && span <= _maxNamedSpanDays) {
    final joiner = span == 2 ? 'e' : 'a';
    final first = day.month == last.month
        ? '${day.day}'
        : _dayMonth.format(day);
    return (
      title: '${_capitalize(_weekday(day))} $joiner ${_weekday(last)}',
      date: '$first $joiner ${_dayMonth.format(last)}',
    );
  }
  return (title: _capitalize(_weekday(day)), date: _dayMonth.format(day));
}

/// Dias do bloco quando tudo nele começa junto e dura o mesmo tanto; senão 1.
int _sharedSpanDays(AgendaListSection section) {
  if (section.items.isEmpty) return 1;
  final span = agendaPassDayCount(section.items.first);
  final shared = section.items.every(
    (i) => isSameDay(i.startsAt, section.day) && agendaPassDayCount(i) == span,
  );
  return shared ? span : 1;
}

bool _isAllDay(AthleteAgendaItem item) =>
    item.kind == AthleteAgendaItemKind.tournament &&
    (agendaPassDayCount(item) > 1 ||
        isAgendaTournamentAllDayStart(item.startsAt));

/// Coluna da esquerda: em Próximos, início e fim ("Dia" / "todo" no torneio);
/// no Histórico, o dia e o dia da semana ("19" / "e 20" em dois dias).
({String top, String bottom}) agendaSheetTimeColumn(
  AthleteAgendaItem item, {
  required AthleteAgendaTimeTab tab,
}) {
  if (tab == AthleteAgendaTimeTab.past) {
    final days = agendaPassDayCount(item);
    final last = _plusDays(item.startsAt, days - 1).day;
    return (
      top: _twoDigits(item.startsAt.day),
      bottom: switch (days) {
        1 => _weekdayShort(item.startsAt),
        2 => 'e ${_twoDigits(last)}',
        _ => 'a ${_twoDigits(last)}',
      },
    );
  }
  if (_isAllDay(item)) return (top: 'Dia', bottom: 'todo');
  final end = item.endsAt;
  return (
    top: _hm.format(item.startsAt),
    bottom: end == null ? '' : _hm.format(end),
  );
}

String _twoDigits(int day) => day.toString().padLeft(2, '0');

/// "Reserva · Quadra 3"; no Histórico entra a hora, que a coluna da esquerda
/// não mostra. O subtítulo do item às vezes já traz o tipo ("Clubinho · Arena
/// Litoral"): ele não se repete.
String agendaSheetSubtitle(
  AthleteAgendaItem item, {
  required AthleteAgendaTimeTab tab,
  bool short = false,
}) {
  final kind = agendaPassKindLabel(item);
  final details = [
    for (final part in item.subtitle.split(' · '))
      if (part.trim().isNotEmpty &&
          part.trim().toLowerCase() != kind.toLowerCase())
        part.trim(),
  ];
  return [
    kind,
    if (!short) ...details,
    if (tab == AthleteAgendaTimeTab.past && !_isAllDay(item))
      _hm.format(item.startsAt),
  ].join(' · ');
}

/// O que a cor do estado diz.
enum AgendaSheetTone { positive, negative, pending, kind, muted }

typedef AgendaSheetStatus = ({String label, AgendaSheetTone tone});

const _positiveLabels = {
  'CONFIRMADO',
  'CONFIRMADA',
  'INSCRITO',
  'INSCRITA',
  'NA LISTA',
};

/// Estado da linha, ou `null` quando ele só repetiria o que já está nela.
AgendaSheetStatus? agendaSheetStatus(
  AthleteAgendaItem item, {
  required DateTime now,
}) {
  if (item.isCanceled) {
    // A reserva guarda "Cancelado"; o resto da tela fala no feminino.
    final label = item.rental != null
        ? 'Cancelada'
        : _sentenceCase(item.statusLabel);
    return (label: label, tone: AgendaSheetTone.negative);
  }
  return switch (agendaPassMoment(item, now: now)) {
    AgendaPassMoment.live => (
      label: agendaPassHero(item, now: now).spoken,
      tone: AgendaSheetTone.negative,
    ),
    AgendaPassMoment.done => _doneStatus(item),
    AgendaPassMoment.upcoming => _upcomingStatus(item, now),
  };
}

AgendaSheetStatus? _upcomingStatus(AthleteAgendaItem item, DateTime now) {
  final today = isSameDay(item.startsAt, now);
  if (today && !_isAllDay(item)) {
    final left = agendaPassHero(item, now: now).spoken;
    return (label: 'em $left', tone: AgendaSheetTone.kind);
  }
  if (item.rental != null) {
    // O statusLabel da reserva é uma contagem em horas ("Em 25h 40min"). De
    // amanhã o bloco já diz; dali em diante, os dias.
    if (item.startsAt.isBefore(_plusDays(dateOnly(now), 2))) return null;
    final left = agendaPassHero(item, now: now).spoken;
    return (label: 'em $left', tone: AgendaSheetTone.muted);
  }
  return _labelStatus(item);
}

AgendaSheetStatus _doneStatus(AthleteAgendaItem item) {
  final raw = item.statusLabel.trim().toUpperCase();
  switch (raw) {
    case 'PRESENTE':
      return (label: 'Presente', tone: AgendaSheetTone.positive);
    case 'FALTA':
      return (label: 'Falta', tone: AgendaSheetTone.negative);
    case 'AVALIAR':
      return (label: 'Avaliar', tone: AgendaSheetTone.pending);
  }
  // "Inscrito", "Na lista" e "Pagar Pix" eram verdade antes do jogo.
  final stale =
      _positiveLabels.contains(raw) ||
      _isPendingLabel(raw) ||
      item.clubSession?.pendingPayment == true ||
      _repeatsKind(item);
  final feminine = item.kind == AthleteAgendaItemKind.classSession;
  return (
    label: stale
        ? (feminine ? 'Finalizada' : 'Finalizado')
        : _sentenceCase(item.statusLabel),
    tone: AgendaSheetTone.muted,
  );
}

AgendaSheetStatus? _labelStatus(AthleteAgendaItem item) {
  if (_repeatsKind(item)) return null;
  final raw = item.statusLabel.trim().toUpperCase();
  final tone = _positiveLabels.contains(raw)
      ? AgendaSheetTone.positive
      : _isPendingLabel(raw)
      ? AgendaSheetTone.pending
      : AgendaSheetTone.muted;
  return (label: _sentenceCase(raw), tone: tone);
}

/// "Pagamento pendente", "Aguardando organizador", "Na fila".
bool _isPendingLabel(String raw) =>
    raw.contains('PENDENTE') ||
    raw.startsWith('AGUARDANDO') ||
    raw == 'NA FILA';

/// "AULA" numa linha que já diz "Aula" não informa nada.
bool _repeatsKind(AthleteAgendaItem item) {
  final label = item.statusLabel.trim().toLowerCase();
  return label.isEmpty || label == agendaPassKindLabel(item).toLowerCase();
}

typedef AgendaSheetRowAction = ({AgendaPassActionKind kind, String label});

/// O botão da linha: pagar (o que ainda não começou) ou, no Histórico, lançar
/// o placar. A regra é a mesma do botão laranja do passe.
AgendaSheetRowAction? agendaSheetRowAction(
  AthleteAgendaItem item, {
  required AthleteAgendaTimeTab tab,
  required DateTime now,
}) {
  if (item.isCanceled) return null;
  final kind = agendaPassActions(item, now: now).primary?.kind;
  if (kind == AgendaPassActionKind.pay) {
    return (
      kind: AgendaPassActionKind.pay,
      label: item.clubSession != null ? 'Pagar Pix' : 'Pagar',
    );
  }
  // Só no jogo recente: com o botão em toda reserva antiga, o Histórico
  // vira uma coluna de botões.
  final isRecent = now.difference(item.startsAt) <= kAgendaSheetScoreWindow;
  if (kind == AgendaPassActionKind.launchScore &&
      tab == AthleteAgendaTimeTab.past &&
      isRecent) {
    return (kind: AgendaPassActionKind.launchScore, label: 'Lançar placar');
  }
  return null;
}

/// Até quando a linha do Histórico oferece "Lançar placar". Depois disso o
/// placar continua a um toque: a linha abre o passe usado, com as ações.
const kAgendaSheetScoreWindow = Duration(days: 7);

/// Segunda linha da espiada: "Amanhã · qua 13/01 · 18:30".
String agendaSheetPeekHint(AthleteAgendaItem item, {required DateTime now}) => [
  agendaPassWhenLabel(item, now: now),
  if (!_isAllDay(item)) _hm.format(item.startsAt),
].join(' · ');

/// Leitura da linha inteira: "Reserva, Arena Pé na Areia, hoje 19:00, em 1h40
/// min".
String agendaSheetSpokenRow(
  AthleteAgendaItem item, {
  required DateTime now,
  String? status,
}) => [
  agendaPassKindLabel(item),
  item.title,
  _spokenWhen(item, now),
  if (status != null && status.isNotEmpty) status,
].join(', ');

String _spokenWhen(AthleteAgendaItem item, DateTime now) {
  final start = item.startsAt;
  final days = agendaPassDayCount(item);
  if (days > 1) {
    final last = _plusDays(start, days - 1);
    final first = start.month == last.month
        ? '${start.day}'
        : _dayOfMonthLong.format(start);
    return '$first a ${_dayOfMonthLong.format(last)}, dia todo';
  }
  final today = dateOnly(now);
  final day = isSameDay(start, today)
      ? 'hoje'
      : isSameDay(start, _plusDays(today, 1))
      ? 'amanhã'
      : '${_weekday(start)}, ${_dayOfMonthLong.format(start)}';
  return _isAllDay(item) ? '$day, dia todo' : '$day ${_hm.format(start)}';
}
