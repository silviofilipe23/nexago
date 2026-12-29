import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';

import '../../../../core/formatting/app_currency_format.dart';
import '../../../../core/time/nexago_event_timezone.dart';
import '../../../arenas/domain/my_booking_item.dart';
import '../../../athlete_billing/domain/athlete_billing.dart';
import '../../../athlete_training/domain/athlete_training.dart';
import '../../../athlete_training/domain/training_center.dart';
import '../../../home_banners/domain/home_banner.dart';
import '../../../professor_mode/domain/professor_lesson_plans.dart';
import '../../../tournaments/domain/registration_progress_logic.dart';
import '../../../tournaments/domain/tournament_discovery_models.dart';
import '../../../tournaments/domain/tournament_partner_invite.dart';
import '../../../tournaments/domain/tournament_review_models.dart';
import '../athlete_booking_helpers.dart';
import '../athlete_home_focus_card_logic.dart';
import '../athlete_home_now_logic.dart';
import '../athlete_home_pending_items.dart';
import '../booking_invite_model.dart';
import 'home_pile_focus.dart';

final _hm = DateFormat('HH:mm', 'pt_BR');

/// Cor por função: vermelho é atraso ou chamada, amarelo é pendente, azul é
/// convite, verde é tudo certo, laranja é a nexaGO, neutro é primeiro passo.
enum HomePileTone { alert, pending, invite, good, nexago, neutral }

/// Um cartão da pilha da Início: um assunto, com o modelo de origem que a tela
/// precisa para desenhar e agir.
///
/// Igualdade por conteúdo desenhado: a pilha é recalculada a cada minuto e só
/// avisa a tela quando algo mudou de verdade.
@immutable
sealed class HomePileCard {
  const HomePileCard();

  /// Estável enquanto o assunto for o mesmo (o estado da sessão usa).
  String get id;

  /// Título da aba ("Reserva", "Convite de dupla").
  String get label;

  /// Resumo da aba ("hoje, 19:00", "Duda Farias").
  String get summary;

  HomePileTone get tone;

  /// Em que pé o assunto está. Mudou, o "Depois" de antes deixa de valer
  /// quando o cartão pede ação.
  String get situation;

  /// Tem dia e hora (Focus, reserva, treino), peça ou não alguma ação agora.
  bool get isAppointment => false;

  /// Espera uma resposta do atleta agora.
  bool get needsAction => true;

  /// Compromisso já resolvido: só pode ficar para depois ou ser dado como
  /// ciente. O contrário é pendência, que só sai quando o dado some.
  bool get isCommitment => isAppointment && !needsAction;

  /// Início do compromisso; `null` no que não tem hora.
  DateTime? get startsAt => null;

  /// O que o cartão desenha, para a igualdade.
  List<Object?> get content;

  @override
  bool operator ==(Object other) =>
      other is HomePileCard &&
      other.runtimeType == runtimeType &&
      listEquals(other.content, content);

  @override
  int get hashCode => Object.hash(runtimeType, id);
}

/// "Hoje" dentro de uma frase: "hoje, 19:00".
String homePileInSentence(String label) =>
    label.isEmpty ? label : label[0].toLowerCase() + label.substring(1);

// ── Agora ────────────────────────────────────────────────────────────────

final class HomePileFocusCard extends HomePileCard {
  const HomePileFocusCard(this.focus);

  final HomePileFocus focus;

  @override
  String get id => 'focus:${focus.tournamentId}';

  @override
  String get label => 'Modo Focus';

  /// "10:20" no fuso do evento; vazio sem horário.
  String get timeLabel {
    final time = focus.match?.scheduleTime;
    return time == null ? '' : _hm.format(toNexagoEventLocal(time));
  }

  @override
  String get summary {
    final court = focus.courtLabel;
    final parts = switch (focus.mode) {
      HomeFocusCardMode.called => [
        court.isEmpty ? 'vá para a quadra' : 'vá para a $court',
      ],
      HomeFocusCardMode.live => ['rolando agora'],
      HomeFocusCardMode.waiting => const <String>[],
      _ => [court, timeLabel].where((s) => s.isNotEmpty),
    };
    return parts.isEmpty ? focus.tournamentName : parts.join(', ');
  }

  @override
  HomePileTone get tone =>
      focus.isCalled ? HomePileTone.alert : HomePileTone.nexago;

  // Com o jogo junto: a chamada do segundo jogo é outra chamada.
  @override
  String get situation => '${focus.mode.name}:${focus.match?.id ?? ''}';

  @override
  bool get isAppointment => true;

  @override
  bool get needsAction => focus.isCalled;

  @override
  DateTime? get startsAt => focus.match?.scheduleTime;

  @override
  List<Object?> get content => [focus];
}

final class HomePileBookingCard extends HomePileCard {
  const HomePileBookingCard({
    required this.booking,
    required this.startsAt,
    required this.dayLabel,
  });

  factory HomePileBookingCard.of(
    MyBookingItem booking, {
    required DateTime now,
  }) {
    final start = parseBookingStart(booking) ?? now;
    return HomePileBookingCard(
      booking: booking,
      startsAt: start,
      dayLabel: homeNowDayLabel(start, now),
    );
  }

  final MyBookingItem booking;

  @override
  final DateTime startsAt;

  /// "Hoje", "Amanhã", "Terça" ou "15 abr".
  final String dayLabel;

  HomeBookingHeroStatus get status =>
      homeBookingHeroStatusOf(booking.rawStatus);

  @override
  String get id => 'booking:${booking.id}';

  @override
  String get label => 'Reserva';

  @override
  String get summary => '${homePileInSentence(dayLabel)}, ${booking.startTime}';

  @override
  HomePileTone get tone => switch (status) {
    HomeBookingHeroStatus.pendingPayment ||
    HomeBookingHeroStatus.processing ||
    HomeBookingHeroStatus.payAtArena => HomePileTone.pending,
    _ => HomePileTone.good,
  };

  @override
  String get situation => status.name;

  @override
  bool get isAppointment => true;

  @override
  bool get needsAction => homeBookingIsUrgent(booking);

  @override
  List<Object?> get content => [booking, startsAt, dayLabel];
}

final class HomePileTrainingCard extends HomePileCard {
  const HomePileTrainingCard({
    required this.training,
    required this.state,
    required this.dayLabel,
    this.plan,
  });

  factory HomePileTrainingCard.of(
    TrainingSession training, {
    required DateTime now,
    LessonPlanView? plan,
  }) => HomePileTrainingCard(
    training: training,
    state: homeTrainingHeroStateOf(training, now),
    // `startAt` pode vir em UTC, e a aula das 22:00 cairia no dia seguinte.
    dayLabel: homeNowDayLabel(
      DateTime.tryParse(training.dateKey) ?? training.startAt,
      now,
    ),
    plan: plan,
  );

  final TrainingSession training;
  final HomeTrainingHeroState state;

  /// "Hoje", "Amanhã", "Terça" ou "15 abr".
  final String dayLabel;

  /// Plano da aula publicado pelo professor, quando há.
  final LessonPlanView? plan;

  String get title {
    final title = training.title.trim();
    return title.isEmpty ? 'Treino' : title;
  }

  // Aula de turma e particular vêm de coleções diferentes: o id pode repetir.
  @override
  String get id => 'training:${training.source.name}:${training.id}';

  @override
  String get label => 'Treino';

  @override
  String get summary =>
      '${homePileInSentence(dayLabel)}, ${training.startTime}';

  @override
  HomePileTone get tone => HomePileTone.pending;

  @override
  String get situation => state.name;

  @override
  bool get isAppointment => true;

  @override
  bool get needsAction =>
      state == HomeTrainingHeroState.awaitsResponse ||
      state == HomeTrainingHeroState.checkIn;

  @override
  DateTime get startsAt => training.startAt;

  @override
  List<Object?> get content => [training, state, dayLabel, plan];
}

// ── Pra resolver ─────────────────────────────────────────────────────────

/// Um item de "Pra resolver"; [item] traz o tipo, os textos e a origem.
final class HomePilePendingCard extends HomePileCard {
  const HomePilePendingCard(this.item);

  final HomePendingItem item;

  HomePendingKind get kind => item.kind;

  /// Só em [HomePendingKind.overdueCharges]; vazio nos outros.
  List<AthleteCharge> get charges => switch (item.source) {
    final List<AthleteCharge> charges => charges,
    _ => const [],
  };

  double get chargesTotal =>
      charges.fold(0, (sum, charge) => sum + charge.amountReais);

  @override
  String get id => 'pending:${item.id}';

  @override
  String get label => switch (kind) {
    HomePendingKind.overdueCharges =>
      charges.length > 1 ? 'Cobranças vencidas' : 'Cobrança vencida',
    HomePendingKind.bookingInvite => 'Convite para jogar',
    HomePendingKind.partnerInviteReceived => 'Convite de dupla',
    HomePendingKind.tournamentReview => 'Avaliação',
    HomePendingKind.partnerInviteWaiting => 'Convite enviado',
    HomePendingKind.partnerInvitePayment => 'Pagamento da dupla',
    HomePendingKind.trainingCenterInvite => 'Convite de CT',
    HomePendingKind.trainingFeedback => 'Feedback',
  };

  @override
  String get summary {
    final text = switch (item.source) {
      List<AthleteCharge>() => formatBRL(chargesTotal),
      final BookingInvite invite => invite.invitedByName,
      final TournamentPartnerInvite invite
          when kind == HomePendingKind.partnerInviteReceived =>
        invite.inviterName,
      final TournamentReviewInvite review => review.tournamentName,
      final List<CenterInvite> invites when invites.length == 1 =>
        invites.first.centerName,
      final List<CenterInvite> invites => '${invites.length} convites',
      final LessonPlanView view => view.professorName,
      _ => item.title,
    }.trim();
    return text.isEmpty ? item.title : text;
  }

  @override
  HomePileTone get tone => switch (item.tone) {
    HomePendingTone.overdue => HomePileTone.alert,
    HomePendingTone.pending => HomePileTone.pending,
    HomePendingTone.invite => HomePileTone.invite,
    HomePendingTone.good => HomePileTone.good,
    HomePendingTone.nexago => HomePileTone.nexago,
  };

  // Mais uma cobrança vencida, ou o parceiro que confirmou, é assunto novo.
  @override
  String get situation => '${kind.name}:${charges.length}';

  @override
  List<Object?> get content => [
    kind,
    item.id,
    item.title,
    item.subtitle,
    item.actionLabel,
    // A lista de cobranças é refiltrada a cada cálculo: compara o conteúdo.
    if (item.source case final List<Object?> many) ...many else item.source,
  ];
}

// ── Inscrição em andamento ───────────────────────────────────────────────

final class HomePileRegistrationCard extends HomePileCard {
  const HomePileRegistrationCard(this.progress);

  final RegistrationProgress progress;

  @override
  String get id => 'registration:${progress.registrationId}';

  @override
  String get label => 'Inscrição';

  @override
  String get summary => progress.tournamentName;

  @override
  HomePileTone get tone => HomePileTone.pending;

  // O passo em que parou: dupla confirmada, a vez é do pagamento.
  @override
  String get situation =>
      progress.steps
          .where((step) => step.state == RegistrationStepState.current)
          .firstOrNull
          ?.label ??
      progress.pendingLabel;

  @override
  List<Object?> get content => [progress];
}

// ── Primeiros passos da conta nova ───────────────────────────────────────

/// "Reserve sua primeira quadra".
final class HomePileFirstReserveCard extends HomePileCard {
  const HomePileFirstReserveCard();

  @override
  String get id => 'first:reserve';

  @override
  String get label => 'Primeiro jogo';

  @override
  String get summary => 'reserve uma quadra';

  @override
  HomePileTone get tone => HomePileTone.neutral;

  @override
  String get situation => '';

  @override
  List<Object?> get content => const [];
}

/// O próximo torneio com inscrição aberta. [tournament] `null` = nenhum
/// aberto (ou o catálogo ainda não chegou): o cartão convida a ver a lista.
final class HomePileFirstTournamentCard extends HomePileCard {
  const HomePileFirstTournamentCard(this.tournament);

  final DiscoveryTournament? tournament;

  @override
  String get id => 'first:tournament';

  @override
  String get label => 'Primeiro torneio';

  @override
  String get summary => tournament?.name ?? 'veja os torneios';

  @override
  HomePileTone get tone => HomePileTone.nexago;

  @override
  String get situation => '';

  @override
  List<Object?> get content => [tournament];
}

/// A novidade do backoffice que a Início já mostra em "Novidades no app".
final class HomePileNewsCard extends HomePileCard {
  const HomePileNewsCard(this.banner);

  final HomeBanner banner;

  @override
  String get id => 'first:news:${banner.id}';

  @override
  String get label => 'Novidade';

  @override
  String get summary => banner.title;

  @override
  HomePileTone get tone => HomePileTone.invite;

  @override
  String get situation => '';

  @override
  List<Object?> get content => [banner];
}
