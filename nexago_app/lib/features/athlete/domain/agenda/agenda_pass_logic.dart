import 'package:intl/intl.dart';

import '../../../arenas/domain/booking_story.dart';
import '../../../tournaments/domain/athlete_tournament_day_logic.dart';
import '../../../tournaments/domain/tournament_match_display.dart';
import 'agenda_card_context.dart';
import 'agenda_list_logic.dart';
import 'agenda_pass_actions.dart';
import 'agenda_pendencies.dart';
import 'athlete_agenda_logic.dart';
import 'athlete_agenda_models.dart';

export 'agenda_pass_actions.dart';

/// Agenda "B · Próximo": a tela é o próximo compromisso, num passe na cor do
/// tipo. Aqui fica o que o passe mostra e o que ele oferece, sem widget: o
/// baralho, o momento, o número grande, a linha do dia, os campos, o rodapé e
/// as ações.

/// Em que ponto do relógio o compromisso está.
enum AgendaPassMoment { upcoming, live, done }

AgendaPassMoment agendaPassMoment(
  AthleteAgendaItem item, {
  required DateTime now,
}) {
  if (isAgendaItemPast(item, now: now)) return AgendaPassMoment.done;
  final tournament = item.tournament;
  if (tournament != null) {
    if (tournament.isLive) return AgendaPassMoment.live;
    if (now.isBefore(item.startsAt)) return AgendaPassMoment.upcoming;
    // Torneio de dia inteiro "começa" à meia-noite só no papel: no primeiro
    // dia, enquanto o organizador não abre os jogos, ainda é "começa hoje".
    final firstDayWaiting =
        isAgendaTournamentAllDayStart(item.startsAt) &&
        isSameDay(now, item.startsAt);
    return firstDayWaiting ? AgendaPassMoment.upcoming : AgendaPassMoment.live;
  }
  return now.isBefore(item.startsAt)
      ? AgendaPassMoment.upcoming
      : AgendaPassMoment.live;
}

/// Os passes de Próximos, na ordem do relógio, e em qual a tela abre.
class AgendaPassDeck {
  const AgendaPassDeck({required this.items, required this.initialIndex});

  final List<AthleteAgendaItem> items;

  /// O primeiro que ainda não acabou; com tudo de hoje já feito, o último.
  final int initialIndex;

  bool get isEmpty => items.isEmpty;
}

/// Mesma lista e mesma ordem de "Próximos" ([buildUpcomingAgendaSections]):
/// o que não acabou mais tudo de hoje. O que já foi hoje fica à esquerda.
AgendaPassDeck buildAgendaPassDeck(
  List<AthleteAgendaItem> items, {
  required DateTime now,
}) {
  final ordered = [
    for (final section in buildUpcomingAgendaSections(items, now: now))
      ...section.items,
  ];
  final next = ordered.indexWhere(
    (i) => agendaPassMoment(i, now: now) != AgendaPassMoment.done,
  );
  return AgendaPassDeck(
    items: List.unmodifiable(ordered),
    initialIndex: next >= 0 ? next : (ordered.isEmpty ? 0 : ordered.length - 1),
  );
}

/// "Reserva", "Aula", "Experimental", "Torneio", "Clubinho", "Bora Jogar".
String agendaPassKindLabel(AthleteAgendaItem item) => switch (item.kind) {
  AthleteAgendaItemKind.rental => 'Reserva',
  AthleteAgendaItemKind.classSession =>
    item.classSession?.kind == 'trial' ? 'Experimental' : 'Aula',
  AthleteAgendaItemKind.tournament => 'Torneio',
  AthleteAgendaItemKind.clubSession => 'Clubinho',
  AthleteAgendaItemKind.friendlyMatch => 'Bora Jogar',
  AthleteAgendaItemKind.challenge => 'Desafio',
};

final _hm = DateFormat('HH:mm', 'pt_BR');
final _dayMonth = DateFormat('dd/MM', 'pt_BR');
final _weekday = DateFormat('EEE', 'pt_BR');

String _weekdayShort(DateTime day) =>
    _weekday.format(day).replaceAll('.', '').toLowerCase();

/// Dias civis de [from] a [to]. Em UTC, para a virada de horário de verão
/// não comer um dia.
int _daysBetween(DateTime from, DateTime to) => DateTime.utc(
  to.year,
  to.month,
  to.day,
).difference(DateTime.utc(from.year, from.month, from.day)).inDays;

/// Último dia civil do compromisso (torneio de vários dias; o resto, o dia
/// em que começa).
DateTime _lastDay(AthleteAgendaItem item) {
  final end = item.endsAt;
  if (item.kind != AthleteAgendaItemKind.tournament || end == null) {
    return dateOnly(item.startsAt);
  }
  final last = dateOnly(end);
  return last.isBefore(dateOnly(item.startsAt))
      ? dateOnly(item.startsAt)
      : last;
}

/// Quantos dias o compromisso ocupa (1 para tudo que não é torneio).
int agendaPassDayCount(AthleteAgendaItem item) =>
    _daysBetween(item.startsAt, _lastDay(item)) + 1;

/// Canto do passe: "Hoje · ter 12/01", "Amanhã · qua 13/01", "qui · 14/01";
/// torneio de vários dias: "Dia 1 de 2" enquanto rola, "sáb 16 a dom 17/01"
/// antes.
String agendaPassWhenLabel(AthleteAgendaItem item, {required DateTime now}) {
  final days = agendaPassDayCount(item);
  if (days > 1) {
    final today = dateOnly(now);
    final first = dateOnly(item.startsAt);
    final last = _lastDay(item);
    if (!today.isBefore(first) && !today.isAfter(last)) {
      return 'Dia ${_daysBetween(first, today) + 1} de $days';
    }
    return '${_weekdayShort(first)} ${first.day} a '
        '${_weekdayShort(last)} ${_dayMonth.format(last)}';
  }
  // Começou ontem e ainda rola (jogo que atravessa a meia-noite): é de hoje.
  final fromYesterday =
      dateOnly(item.startsAt).isBefore(dateOnly(now)) &&
      agendaPassMoment(item, now: now) != AgendaPassMoment.done;
  final day = fromYesterday ? now : item.startsAt;
  return formatSectionTitle(day, now: now);
}

/// O número grande do passe: [eyebrow] em cima ("COMEÇA EM"), [value] gigante
/// ("1h40", "15", "18:30", "Agora") e [unit] ao lado ("min", "dias").
/// [isWord] avisa que [value] é palavra, não número: o passe usa outra fonte
/// e encolhe até caber.
class AgendaPassHero {
  const AgendaPassHero({
    required this.eyebrow,
    required this.value,
    this.unit = '',
    this.isWord = false,
  });

  final String eyebrow;
  final String value;
  final String unit;
  final bool isWord;

  /// Leitura corrida, para a tira do topo e o leitor de tela: "1h40 min".
  String get spoken => unit.isEmpty ? value : '$value $unit';
}

/// [nextMatch] é a próxima partida do atleta no torneio (só no dia do evento).
/// [resultLaunched]: a reserva encerrada já tem placar? `null` quando não se
/// sabe: o passe não pergunta "E o placar?" sem ter certeza.
AgendaPassHero agendaPassHero(
  AthleteAgendaItem item, {
  required DateTime now,
  AthleteNextMatch? nextMatch,
  bool? resultLaunched,
}) {
  final moment = agendaPassMoment(item, now: now);
  return switch (moment) {
    AgendaPassMoment.upcoming => _upcomingHero(item, now),
    AgendaPassMoment.live => _liveHero(item, now, nextMatch),
    AgendaPassMoment.done => _doneHero(item, resultLaunched),
  };
}

AgendaPassHero _upcomingHero(AthleteAgendaItem item, DateTime now) {
  final days = _daysBetween(now, item.startsAt);
  final allDay =
      item.kind == AthleteAgendaItemKind.tournament &&
      isAgendaTournamentAllDayStart(item.startsAt);
  if (days >= 2) {
    return AgendaPassHero(eyebrow: 'FALTAM', value: '$days', unit: 'dias');
  }
  if (allDay) {
    return AgendaPassHero(
      eyebrow: 'COMEÇA',
      value: days == 1 ? 'Amanhã' : 'Hoje',
      isWord: true,
    );
  }
  final left = item.startsAt.difference(now);
  // Jogo à 00:30 visto às 23:50 é "em 40 min", não "amanhã".
  if (days == 1 && left > kAgendaPassCountdownAcrossMidnight) {
    return AgendaPassHero(
      eyebrow: 'AMANHÃ ÀS',
      value: _hm.format(item.startsAt),
    );
  }
  return AgendaPassHero(
    eyebrow: 'COMEÇA EM',
    value: agendaPassCountdown(left),
    unit: 'min',
  );
}

/// Até quanto tempo antes um jogo de depois da meia-noite já é contado em
/// minutos em vez de "amanhã às".
const kAgendaPassCountdownAcrossMidnight = Duration(hours: 3);

/// "45" até 59 minutos; daí em diante "1h40", "2h00". Arredonda para cima:
/// faltando 30 segundos ainda falta 1 minuto.
String agendaPassCountdown(Duration left) {
  final minutes = left.isNegative
      ? 0
      : (left.inMicroseconds / Duration.microsecondsPerMinute).ceil();
  if (minutes < 60) return '$minutes';
  return '${minutes ~/ 60}h${(minutes % 60).toString().padLeft(2, '0')}';
}

AgendaPassHero _liveHero(
  AthleteAgendaItem item,
  DateTime now,
  AthleteNextMatch? nextMatch,
) {
  if (item.kind == AthleteAgendaItemKind.tournament) {
    return _tournamentLiveHero(now, nextMatch);
  }
  final eyebrow = switch (item.kind) {
    AthleteAgendaItemKind.classSession => 'AULA EM ANDAMENTO',
    AthleteAgendaItemKind.clubSession => 'CLUBINHO EM ANDAMENTO',
    _ => 'JOGO EM ANDAMENTO',
  };
  return AgendaPassHero(eyebrow: eyebrow, value: 'Agora', isWord: true);
}

AgendaPassHero _tournamentLiveHero(DateTime now, AthleteNextMatch? next) {
  if (next == null) {
    return const AgendaPassHero(
      eyebrow: 'TORNEIO EM ANDAMENTO',
      value: 'Ao vivo',
      isWord: true,
    );
  }
  final eyebrow = agendaNextMatchLine(next, now: now).eyebrow;
  final court = matchCourtLabelForCard(next.match);
  if (next.isCourtCall) {
    return AgendaPassHero(
      eyebrow: eyebrow,
      value: court.isEmpty ? 'Sua vez' : court,
      isWord: true,
    );
  }
  final time = matchTimeForCard(next.match);
  if (time == null) {
    return AgendaPassHero(eyebrow: eyebrow, value: 'A definir', isWord: true);
  }
  final left = time.difference(now);
  if (left.inSeconds > 0 && left.inHours < 24) {
    return AgendaPassHero(
      eyebrow: eyebrow,
      value: agendaPassCountdown(left),
      unit: 'min',
    );
  }
  // Atrasada ou em outro dia: a hora marcada, sem conta. Com a data junto
  // ("17/01 · 10:00") é longa demais para a fonte de número.
  final label = matchTimeLabelForCard(next.match, reference: now);
  return AgendaPassHero(
    eyebrow: eyebrow,
    value: label,
    isWord: label.contains('/'),
  );
}

/// Status que contam como terminou. Os outros ("PAGAR PIX", "NA LISTA",
/// "AULA", "CONFIRMADO") falam de antes e não viram resultado.
const _outcomeStatuses = {
  'AVALIAR',
  'CANCELADA',
  'CANCELADO',
  'ENCERRADO',
  'FALTA',
  'FINALIZADO',
  'JUSTIFICADA',
  'NÃO CONFIRMADA',
  'REALIZADA',
  'RECUSADA',
};

AgendaPassHero _doneHero(AthleteAgendaItem item, bool? resultLaunched) {
  final rental = item.rental;
  if (rental != null && isBookingStoryShareable(rental.rawStatus)) {
    return switch (resultLaunched) {
      true => const AgendaPassHero(
        eyebrow: 'PLACAR LANÇADO',
        value: 'Feito',
        isWord: true,
      ),
      false => const AgendaPassHero(
        eyebrow: 'JOGO ENCERRADO',
        value: 'E o placar?',
        isWord: true,
      ),
      null => const AgendaPassHero(
        eyebrow: 'JOGO ENCERRADO',
        value: 'Encerrado',
        isWord: true,
      ),
    };
  }
  final klass = item.classSession;
  if (klass != null && klass.myMark == 'present') {
    return const AgendaPassHero(
      eyebrow: 'VOCÊ FOI À AULA',
      value: 'Presente',
      isWord: true,
    );
  }
  final hasOutcome = _outcomeStatuses.contains(
    item.statusLabel.trim().toUpperCase(),
  );
  return AgendaPassHero(
    eyebrow: klass != null ? 'AULA ENCERRADA' : 'ENCERRADO',
    value: hasOutcome
        ? _sentenceCase(item.statusLabel)
        : (klass != null ? 'Encerrada' : 'Encerrado'),
    isWord: true,
  );
}

/// "PRESENTE" → "Presente"; "EM 2H" → "Em 2h".
String _sentenceCase(String raw) {
  final text = raw.trim().toLowerCase();
  return text.isEmpty ? text : '${text[0].toUpperCase()}${text.substring(1)}';
}

/// Um trecho da linha do dia: de [start] a [end], em fração da largura.
class AgendaPassDayBlock {
  const AgendaPassDayBlock({
    required this.start,
    required this.end,
    required this.label,
    required this.isThis,
  });

  final double start;
  final double end;

  /// "07:00" (compromisso do dia) ou "sáb 16" (dia do torneio).
  final String label;

  /// É o compromisso deste passe (os outros do dia ficam apagados).
  final bool isThis;
}

/// A linha do dia do passe. Compromisso com hora: os compromissos daquele
/// dia sobre as horas, com o agora ([nowFraction]) quando o dia é hoje.
/// Torneio de dia inteiro ([isDaySpan]): um trecho por dia do evento.
class AgendaPassDayLine {
  const AgendaPassDayLine({
    required this.blocks,
    required this.nowFraction,
    required this.isDaySpan,
  });

  final List<AgendaPassDayBlock> blocks;
  final double? nowFraction;
  final bool isDaySpan;
}

/// A linha cobre pelo menos das 06h às 22h; jogo mais cedo ou mais tarde
/// estica a janela.
const _dayLineStartHour = 6;
const _dayLineEndHour = 22;

/// Dias desenhados na linha de um torneio longo (liga de um mês não vira 30
/// tracinhos).
const kAgendaPassMaxDayBlocks = 5;

AgendaPassDayLine? agendaPassDayLine(
  AthleteAgendaItem item, {
  required List<AthleteAgendaItem> deck,
  required DateTime now,
}) {
  final allDay =
      item.kind == AthleteAgendaItemKind.tournament &&
      (agendaPassDayCount(item) > 1 ||
          isAgendaTournamentAllDayStart(item.startsAt));
  if (allDay) return _daySpanLine(item, now);

  final day = dateOnly(item.startsAt);
  final sameDay = [
    for (final other in deck)
      if (other.kind != AthleteAgendaItemKind.tournament &&
          isSameDay(other.startsAt, day))
        other,
  ];
  if (!sameDay.any((o) => o.id == item.id)) sameDay.add(item);

  var from = day.add(const Duration(hours: _dayLineStartHour));
  var to = day.add(const Duration(hours: _dayLineEndHour));
  for (final other in sameDay) {
    final end = _endOf(other);
    if (other.startsAt.isBefore(from)) {
      from = DateTime(day.year, day.month, day.day, other.startsAt.hour);
    }
    if (end.isAfter(to)) to = end;
  }
  final span = to.difference(from).inSeconds;
  if (span <= 0) return null;
  double fraction(DateTime t) =>
      (t.difference(from).inSeconds / span).clamp(0.0, 1.0);

  final blocks = [
    for (final other in sameDay)
      AgendaPassDayBlock(
        start: fraction(other.startsAt),
        end: fraction(_endOf(other)),
        label: _hm.format(other.startsAt),
        isThis: other.id == item.id,
      ),
  ]..sort((a, b) => a.start.compareTo(b.start));
  return AgendaPassDayLine(
    blocks: List.unmodifiable(blocks),
    nowFraction: isSameDay(day, now) ? fraction(now) : null,
    isDaySpan: false,
  );
}

/// Sem hora de fim (todo Bora Jogar), as mesmas 2h de [isAgendaItemPast]:
/// enquanto o passe diz "Agora", o agora fica dentro do trecho.
DateTime _endOf(AthleteAgendaItem item) =>
    item.endsAt ?? item.startsAt.add(const Duration(hours: 2));

AgendaPassDayLine _daySpanLine(AthleteAgendaItem item, DateTime now) {
  final first = dateOnly(item.startsAt);
  final total = agendaPassDayCount(item);
  final shown = total > kAgendaPassMaxDayBlocks
      ? kAgendaPassMaxDayBlocks
      : total;
  final today = dateOnly(now);
  final dayIndex = _daysBetween(first, today);
  final running = !today.isBefore(first) && dayIndex < total;

  final blocks = [
    for (var i = 0; i < shown; i++)
      AgendaPassDayBlock(
        start: i / shown,
        end: (i + 1) / shown,
        label: _daySpanLabel(
          DateTime(first.year, first.month, first.day + i),
          i,
          shown,
          total,
        ),
        // Antes de começar (e depois de acabar) o evento inteiro é "este".
        isThis: !running || i == (dayIndex >= shown ? shown - 1 : dayIndex),
      ),
  ];
  double? nowFraction;
  if (running) {
    final dayProgress =
        now.difference(today).inSeconds / const Duration(days: 1).inSeconds;
    // O último trecho pode valer vários dias ("+26 dias"): o agora anda
    // dentro dele na proporção dos dias que ele representa.
    final lastBlock = shown - 1;
    final position = dayIndex < lastBlock
        ? dayIndex + dayProgress
        : lastBlock +
              (dayIndex - lastBlock + dayProgress) / (total - lastBlock);
    nowFraction = (position / shown).clamp(0.0, 1.0);
  }
  return AgendaPassDayLine(
    blocks: List.unmodifiable(blocks),
    nowFraction: nowFraction,
    isDaySpan: true,
  );
}

String _daySpanLabel(DateTime day, int index, int shown, int total) {
  // Torneio mais longo que a linha: o último trecho avisa quantos faltam.
  if (total > shown && index == shown - 1) return '+${total - shown + 1} dias';
  return '${_weekdayShort(day)} ${day.day}';
}

/// Um campo do canhoto do passe: "HORÁRIO" / "19:00 às 20:00".
class AgendaPassField {
  const AgendaPassField(this.label, this.value);

  final String label;
  final String value;
}

/// No máximo 3 campos, do mais importante para o menos. [rain] é o selo de
/// chuva da reserva (só nas 48h antes); [nextMatch], a próxima partida do
/// torneio no dia do evento.
List<AgendaPassField> agendaPassFields(
  AthleteAgendaItem item, {
  required DateTime now,
  AgendaRainBadge? rain,
  AthleteNextMatch? nextMatch,
}) {
  final fields = switch (item.kind) {
    AthleteAgendaItemKind.rental => [
      _timeField(item),
      _courtField(item.rental?.courtName),
      if (rain != null)
        AgendaPassField('PREVISÃO', rain.rainy ? 'Pode chover' : 'Sem chuva'),
    ],
    AthleteAgendaItemKind.classSession => _classFields(item),
    AthleteAgendaItemKind.clubSession => [
      _timeField(item),
      AgendaPassField(
        'VAGA',
        item.clubSession?.pendingPayment == true ? 'Falta o Pix' : 'Garantida',
      ),
    ],
    AthleteAgendaItemKind.friendlyMatch => [
      _timeField(item),
      _field('COM', item.friendlyMatch?.otherName),
    ],
    AthleteAgendaItemKind.challenge => [_timeField(item)],
    AthleteAgendaItemKind.tournament => _tournamentFields(item, now, nextMatch),
  };
  return fields.whereType<AgendaPassField>().take(3).toList(growable: false);
}

AgendaPassField? _field(String label, String? value) {
  final text = value?.trim() ?? '';
  return text.isEmpty ? null : AgendaPassField(label, text);
}

/// Reserva sem nome de quadra chega como "Quadra": o campo repetiria o rótulo.
AgendaPassField? _courtField(String? courtName) =>
    courtName?.trim() == 'Quadra' ? null : _field('QUADRA', courtName);

AgendaPassField _timeField(AthleteAgendaItem item) {
  final end = item.endsAt;
  final start = _hm.format(item.startsAt);
  return AgendaPassField(
    'HORÁRIO',
    end == null ? start : '$start às ${_hm.format(end)}',
  );
}

List<AgendaPassField?> _classFields(AthleteAgendaItem item) {
  final klass = item.classSession;
  final court = klass?.courtName.trim() ?? '';
  // Na experimental em centro, `courtName` guarda o lugar, não a quadra.
  final isCenterTrial = klass?.trialCenterId != null;
  return [
    _timeField(item),
    court.isNotEmpty
        ? _field(isCenterTrial ? 'LOCAL' : 'QUADRA', court)
        : _field('LOCAL', agendaItemVenueName(item)),
    if (klass?.isTeacher == true)
      _field('ALUNOS', klass?.studentCount?.toString())
    else
      _field('PROFESSOR', klass?.teacherName),
  ];
}

List<AgendaPassField?> _tournamentFields(
  AthleteAgendaItem item,
  DateTime now,
  AthleteNextMatch? nextMatch,
) {
  final category = _field('CATEGORIA', item.tournament?.categoryLabel);
  if (nextMatch != null) {
    return [
      _field('HORÁRIO', matchTimeLabelForCard(nextMatch.match, reference: now)),
      _field('QUADRA', matchCourtLabelForCard(nextMatch.match)),
      category,
    ];
  }
  final days = agendaPassDayCount(item);
  final allDay = isAgendaTournamentAllDayStart(item.startsAt);
  return [
    AgendaPassField(
      'QUANDO',
      days > 1
          ? 'Dia todo, $days dias'
          : (allDay ? 'Dia todo' : _hm.format(item.startsAt)),
    ),
    category,
  ];
}

/// Rodapé do passe: as bolinhas de quem vai ([initials], "VC" é o atleta),
/// a frase ao lado e, se houver, um selo curto à direita.
class AgendaPassFooter {
  const AgendaPassFooter({
    this.initials = const [],
    required this.note,
    this.badge,
  });

  final List<String> initials;
  final String note;
  final String? badge;
}

/// Bolinha do próprio atleta no rodapé.
const kAgendaPassSelfInitials = 'VC';

AgendaPassFooter agendaPassFooter(AthleteAgendaItem item) {
  switch (item.kind) {
    case AthleteAgendaItemKind.rental:
      final rental = item.rental;
      final partner = rental?.partnerName?.trim() ?? '';
      final confirmed = rental?.confirmedParticipants ?? 0;
      return AgendaPassFooter(
        initials: [
          kAgendaPassSelfInitials,
          if (partner.isNotEmpty) rental?.partnerInitials ?? _initials(partner),
        ],
        note: confirmed > 1
            ? '$confirmed confirmados'
            : (partner.isNotEmpty ? 'Você e $partner' : 'Só você por enquanto'),
        badge: rental?.needsPayment == true ? 'Falta pagar' : null,
      );
    case AthleteAgendaItemKind.classSession:
      final klass = item.classSession;
      final teacher = klass?.teacherName.trim() ?? '';
      if (klass?.isTeacher == true) {
        return const AgendaPassFooter(
          initials: [kAgendaPassSelfInitials],
          note: 'Você dá esta aula',
        );
      }
      return AgendaPassFooter(
        initials: [if (teacher.isNotEmpty) _initials(teacher)],
        note: teacher.isEmpty
            ? _sentenceCase(item.statusLabel)
            : 'Prof. $teacher',
      );
    case AthleteAgendaItemKind.clubSession:
      return AgendaPassFooter(
        note: item.clubSession?.pendingPayment == true
            ? 'A vaga só fica sua depois do Pix'
            : 'Você está na lista',
      );
    case AthleteAgendaItemKind.friendlyMatch:
      final other = item.friendlyMatch?.otherName.trim() ?? '';
      return AgendaPassFooter(
        initials: [
          kAgendaPassSelfInitials,
          if (other.isNotEmpty) _initials(other),
        ],
        note: _sentenceCase(item.statusLabel),
      );
    case AthleteAgendaItemKind.tournament:
    case AthleteAgendaItemKind.challenge:
      return AgendaPassFooter(note: _sentenceCase(item.statusLabel));
  }
}

/// "Marina Prado" → "MP"; "Renata" → "R".
String _initials(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
  if (parts.isEmpty) return '';
  String head(String word) => String.fromCharCode(word.runes.first);
  final last = parts.length > 1 ? head(parts.last) : '';
  return '${head(parts.first)}$last'.toUpperCase();
}

/// A pilha "Precisa de você" fechada: quantas coisas, quanto em dinheiro e a
/// frase da mais urgente.
class AgendaPendencySummary {
  const AgendaPendencySummary({
    required this.count,
    required this.totalReais,
    required this.headline,
  });

  final int count;

  /// Soma das cobranças em aberto; zero quando só há convite ou vaga.
  final double totalReais;
  final String headline;
}

/// [scheduleOffer]: abriu vaga num plano de horário. [waitlistOffer]: abriu
/// vaga numa lista de espera. As duas vencem, então sobem para o topo da
/// pilha. `null` quando não há nada esperando o atleta.
AgendaPendencySummary? agendaPendencySummary(
  List<AgendaPendency> pendencies, {
  bool scheduleOffer = false,
  bool waitlistOffer = false,
}) {
  final count =
      pendencies.length + (scheduleOffer ? 1 : 0) + (waitlistOffer ? 1 : 0);
  if (count == 0) return null;
  var total = 0.0;
  for (final p in pendencies) {
    if (p is AgendaChargePendency) total += p.charge.amountReais;
  }
  final String headline;
  if (scheduleOffer) {
    headline = 'Abriu vaga no seu horário';
  } else if (waitlistOffer) {
    headline = 'Abriu vaga na lista de espera';
  } else {
    headline = switch (pendencies.first) {
      AgendaChargePendency(:final charge) =>
        charge.isOverdue ? '${charge.title} venceu' : charge.title,
      AgendaInvitePendency(:final inviterName) =>
        inviterName.trim().isEmpty
            ? 'Convite de dupla'
            : 'Convite de dupla de ${inviterName.trim()}',
    };
  }
  return AgendaPendencySummary(
    count: count,
    totalReais: total,
    headline: headline,
  );
}

/// O que a folha fechada espia em "Depois": o primeiro compromisso depois do
/// passe da frente. `null` no último passe.
AthleteAgendaItem? agendaPassPeekItem(AgendaPassDeck deck, int currentIndex) {
  final next = currentIndex + 1;
  return next >= 0 && next < deck.items.length ? deck.items[next] : null;
}
