import 'package:intl/intl.dart';

import '../../../../core/formatting/app_date_format.dart';
import '../../../arenas/domain/arena_booking_success_actions.dart';
import '../../../arenas/domain/booking_story.dart';
import 'agenda_pass_logic.dart';
import 'athlete_agenda_logic.dart';
import 'athlete_agenda_models.dart';
import 'class_story.dart';

/// O que o passe da Agenda oferece: a ação do polegar e as secundárias, por
/// tipo de compromisso e por momento. Sem widget; a tela decide como executar.

final _hm = DateFormat('HH:mm', 'pt_BR');

/// O que um botão do passe faz. A tela decide como executar (rota, link).
enum AgendaPassActionKind {
  /// Detalhe do compromisso (o mesmo do toque no passe).
  openDetail,

  /// Pagar a reserva ou o Pix do Clubinho.
  pay,
  directions,
  addToCalendar,

  /// Story da reserva que ainda vai acontecer.
  postBookingStory,

  /// Story do resultado, depois do jogo.
  postResultStory,
  postClassStory,
  scoreLive,
  continueScoring,
  scoreTyped,
  launchScore,
  tournamentBracket,
  tournamentDetail,
}

class AgendaPassAction {
  const AgendaPassAction(this.kind, this.label);

  final AgendaPassActionKind kind;

  /// Texto do botão laranja; nos redondos vira a dica e a leitura de tela.
  final String label;
}

/// A ação laranja do polegar ([primary], pode não haver) e até dois botões
/// redondos ao lado ([secondary]).
class AgendaPassActions {
  const AgendaPassActions({this.primary, this.secondary = const []});

  final AgendaPassAction? primary;
  final List<AgendaPassAction> secondary;
}

/// Até quando "Como chegar" é a ação principal; mais longe que isso o que
/// ajuda é pôr no calendário.
const kAgendaPassDirectionsWindow = Duration(hours: 48);

const _directions = AgendaPassAction(
  AgendaPassActionKind.directions,
  'Como chegar',
);
const _calendar = AgendaPassAction(
  AgendaPassActionKind.addToCalendar,
  'Pôr no calendário',
);

/// As ações do passe conforme o tipo e o momento. [hasScoreDraft]: há uma
/// marcação ao vivo guardada para esta reserva.
AgendaPassActions agendaPassActions(
  AthleteAgendaItem item, {
  required DateTime now,
  bool hasScoreDraft = false,
}) {
  final moment = agendaPassMoment(item, now: now);
  return switch (item.kind) {
    AthleteAgendaItemKind.rental => _rentalActions(
      item,
      moment,
      now,
      hasScoreDraft,
    ),
    AthleteAgendaItemKind.classSession => _classActions(item, moment, now),
    AthleteAgendaItemKind.clubSession => _clubActions(item, moment, now),
    AthleteAgendaItemKind.friendlyMatch => AgendaPassActions(
      primary: const AgendaPassAction(
        AgendaPassActionKind.openDetail,
        'Ver jogo',
      ),
      secondary: [
        if (moment == AgendaPassMoment.upcoming &&
            agendaItemCalendarUrl(item) != null)
          _calendar,
      ],
    ),
    AthleteAgendaItemKind.challenge => const AgendaPassActions(
      primary: AgendaPassAction(AgendaPassActionKind.openDetail, 'Ver desafio'),
    ),
    AthleteAgendaItemKind.tournament => _tournamentActions(item, moment),
  };
}

/// Perto do jogo, o caminho; longe, o calendário. O outro vira botão redondo.
AgendaPassActions _wayActions(
  AthleteAgendaItem item,
  DateTime now, {
  List<AgendaPassAction> extra = const [],
}) {
  final hasVenue = agendaItemHasVenue(item);
  final hasCalendar = agendaItemCalendarUrl(item) != null;
  final near = !item.startsAt.isAfter(now.add(kAgendaPassDirectionsWindow));
  final ordered = [
    if (near && hasVenue) _directions,
    if (hasCalendar) _calendar,
    if (!near && hasVenue) _directions,
    ...extra,
  ];
  if (ordered.isEmpty) return const AgendaPassActions();
  return AgendaPassActions(
    primary: ordered.first,
    secondary: ordered.skip(1).take(2).toList(growable: false),
  );
}

AgendaPassActions _rentalActions(
  AthleteAgendaItem item,
  AgendaPassMoment moment,
  DateTime now,
  bool hasScoreDraft,
) {
  final rental = item.rental!;
  final shareable = isBookingStoryShareable(rental.rawStatus);
  const detail = AgendaPassAction(
    AgendaPassActionKind.openDetail,
    'Ver reserva',
  );
  if (moment == AgendaPassMoment.upcoming) {
    if (rental.needsPayment) {
      return AgendaPassActions(
        primary: AgendaPassAction(
          AgendaPassActionKind.pay,
          agendaRentalPaymentButtonLabel(rental.amountReais) ?? 'Pagar',
        ),
        secondary: [
          if (agendaItemHasVenue(item)) _directions,
          if (agendaItemCalendarUrl(item) != null) _calendar,
        ],
      );
    }
    return _wayActions(
      item,
      now,
      extra: [
        if (shareable)
          const AgendaPassAction(
            AgendaPassActionKind.postBookingStory,
            'Postar no story',
          ),
      ],
    );
  }
  if (!shareable) return const AgendaPassActions(primary: detail);
  const typed = AgendaPassAction(
    AgendaPassActionKind.scoreTyped,
    'Digitar o placar',
  );
  if (hasScoreDraft) {
    return const AgendaPassActions(
      primary: AgendaPassAction(
        AgendaPassActionKind.continueScoring,
        'Continuar marcação',
      ),
      secondary: [typed],
    );
  }
  if (moment == AgendaPassMoment.live) {
    return const AgendaPassActions(
      primary: AgendaPassAction(
        AgendaPassActionKind.scoreLive,
        'Marcar ao vivo',
      ),
      secondary: [typed],
    );
  }
  return const AgendaPassActions(
    primary: AgendaPassAction(
      AgendaPassActionKind.launchScore,
      'Lançar placar',
    ),
    secondary: [
      AgendaPassAction(AgendaPassActionKind.postResultStory, 'Postar no story'),
    ],
  );
}

AgendaPassActions _classActions(
  AthleteAgendaItem item,
  AgendaPassMoment moment,
  DateTime now,
) {
  final klass = item.classSession;
  final entry = klass?.entry;
  if (klass?.trialCenterId != null) {
    return const AgendaPassActions(
      primary: AgendaPassAction(
        AgendaPassActionKind.openDetail,
        'Ver no centro',
      ),
    );
  }
  final student = entry != null && !entry.isTeacher;
  const detail = AgendaPassAction(AgendaPassActionKind.openDetail, 'Ver aula');
  if (entry != null && isClassStoryShareable(entry, now)) {
    return AgendaPassActions(
      primary: const AgendaPassAction(
        AgendaPassActionKind.postClassStory,
        'Postar no story',
      ),
      secondary: [if (student) detail],
    );
  }
  if (moment == AgendaPassMoment.upcoming) {
    final way = _wayActions(item, now, extra: [if (student) detail]);
    if (way.primary != null) return way;
  }
  return AgendaPassActions(primary: student ? detail : null);
}

AgendaPassActions _clubActions(
  AthleteAgendaItem item,
  AgendaPassMoment moment,
  DateTime now,
) {
  const detail = AgendaPassAction(
    AgendaPassActionKind.openDetail,
    'Ver Clubinho',
  );
  if (moment != AgendaPassMoment.upcoming) {
    return const AgendaPassActions(primary: detail);
  }
  if (item.clubSession?.pendingPayment == true) {
    final way = _wayActions(item, now);
    return AgendaPassActions(
      primary: const AgendaPassAction(AgendaPassActionKind.pay, 'Pagar Pix'),
      secondary: [
        ?way.primary,
        ...way.secondary,
      ].take(2).toList(growable: false),
    );
  }
  final way = _wayActions(item, now, extra: const [detail]);
  return way.primary == null ? const AgendaPassActions(primary: detail) : way;
}

AgendaPassActions _tournamentActions(
  AthleteAgendaItem item,
  AgendaPassMoment moment,
) {
  const bracket = AgendaPassAction(
    AgendaPassActionKind.tournamentBracket,
    'Ver chave',
  );
  const detail = AgendaPassAction(
    AgendaPassActionKind.tournamentDetail,
    'Ver torneio',
  );
  final hasBracket = (item.tournament?.categoryId.trim() ?? '').isNotEmpty;
  if (moment == AgendaPassMoment.live && hasBracket) {
    return const AgendaPassActions(primary: bracket, secondary: [detail]);
  }
  return AgendaPassActions(
    primary: detail,
    secondary: [if (hasBracket && moment == AgendaPassMoment.upcoming) bracket],
  );
}

/// Onde é o compromisso, para o mapa: a arena da reserva, da aula ou do
/// Clubinho. `null` quando o item não traz o lugar (torneio, Bora Jogar).
/// Dá para traçar o caminho: o local tem nome, ou a reserva aponta para uma
/// arena cadastrada (reserva antiga pode vir só com "Arena" no nome).
bool agendaItemHasVenue(AthleteAgendaItem item) =>
    agendaItemVenueName(item) != null ||
    (item.rental?.arenaId ?? '').isNotEmpty;

String? agendaItemVenueName(AthleteAgendaItem item) {
  final name =
      (item.rental?.arenaName ??
              item.classSession?.arenaName ??
              item.clubSession?.arenaName ??
              '')
          .trim();
  return name.isEmpty || name == 'Arena' ? null : name;
}

/// Evento no Google Agenda para qualquer compromisso com hora marcada (o
/// mesmo link da reserva). `null` para torneio. Sem hora de fim (todo jogo do
/// Bora Jogar), o evento ocupa uma hora.
String? agendaItemCalendarUrl(AthleteAgendaItem item) {
  if (item.kind == AthleteAgendaItemKind.tournament) return null;
  final end = item.endsAt ?? item.startsAt.add(const Duration(hours: 1));
  final venue = agendaItemVenueName(item);
  return ArenaBookingSuccessActions.buildGoogleCalendarEventUrl(
    title: '${agendaPassKindLabel(item)} · ${item.title}',
    dateKey: calendarDateKey(item.startsAt),
    startTime: _hm.format(item.startsAt),
    endTime: _hm.format(end),
    details: item.subtitle,
    location: venue,
  );
}
