import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/auth/auth_providers.dart';
import '../../../arenas/domain/my_bookings_providers.dart';
import '../../../athlete_billing/application/athlete_billing_providers.dart';
import '../../../athlete_training/application/athlete_training_providers.dart';
import '../../../athlete_training/domain/athlete_training.dart';
import '../../../home_banners/application/home_banners_providers.dart';
import '../../../professor_links/application/professor_links_providers.dart';
import '../../../professor_mode/application/professor_lesson_plans_providers.dart';
import '../../../professor_mode/domain/professor_lesson_plans.dart';
import '../../../tournaments/data/my_tournament_registrations_repository.dart';
import '../../../tournaments/domain/athlete_tournament_day_logic.dart';
import '../../../tournaments/domain/athlete_tournament_day_providers.dart';
import '../../../tournaments/domain/tournament_discovery_providers.dart';
import '../../../tournaments/domain/tournament_partner_invite_providers.dart';
import '../../../tournaments/domain/tournament_review_providers.dart';
import '../athlete_booking_helpers.dart';
import '../athlete_home_pending_items.dart';
import '../athlete_home_registration_progress_providers.dart';
import '../booking_invite_providers.dart';
import 'home_pile_card.dart';
import 'home_pile_focus.dart';
import 'home_pile_logic.dart';
import 'home_pile_session.dart';
import 'home_pile_upcoming.dart';

/// O que a Início mostra no lugar da pilha.
enum HomePilePhase {
  /// Nada para mostrar ainda e alguma fonte carregando.
  loading,

  /// Nada para mostrar e alguma fonte falhou: não dá para dizer "Tudo em
  /// dia". Ver [HomePile.error] e [retryHomePile].
  unavailable,

  /// Há cartões.
  cards,

  /// Conta nova: [HomePile.cards] traz os primeiros passos.
  firstSteps,

  /// "Tudo em dia": todas as fontes responderam e a pilha está vazia.
  allClear,
}

/// Tudo o que a Início precisa saber da pilha, num valor só. Só muda quando o
/// que se desenha muda.
@immutable
class HomePile {
  const HomePile({
    required this.phase,
    this.cards = const [],
    this.upcoming = const [],
    this.error,
  });

  final HomePilePhase phase;

  /// Do cartão da frente para o do fundo.
  final List<HomePileCard> cards;

  /// Compromissos cientes, para "Tudo em dia · Próximos".
  final List<HomePileUpcomingRow> upcoming;

  /// O primeiro erro, só em [HomePilePhase.unavailable].
  final Object? error;

  int get count => cards.length;
  HomePileCard? get front => cards.firstOrNull;
  bool get isNewAccount => phase == HomePilePhase.firstSteps;

  /// Com um cartão só não há para onde mandar ("Só falta esta").
  bool get canDefer => count > 1;

  /// Linha de apoio do "Tudo em dia".
  String get headline => homePileUpcomingHeadline(upcoming);

  @override
  bool operator ==(Object other) =>
      other is HomePile &&
      other.phase == phase &&
      other.error == error &&
      listEquals(other.cards, cards) &&
      listEquals(other.upcoming, upcoming);

  @override
  int get hashCode =>
      Object.hash(phase, error, Object.hashAll(cards), upcoming.length);
}

/// Relógio da pilha; o padrão é o mesmo dos treinos. Os testes trocam.
final homePileClockProvider = Provider<DateTime Function()>(
  (ref) => ref.watch(professorLinksClockProvider),
);

/// A hora, virando junto com o minuto: a reserva que começa, o check-in que
/// abre e o "expira em 3 h" andam sozinhos. Contagem por segundo é do cartão.
final homePileMinuteProvider =
    NotifierProvider.autoDispose<HomePileMinute, DateTime>(HomePileMinute.new);

class HomePileMinute extends AutoDisposeNotifier<DateTime> {
  Timer? _timer;

  @override
  DateTime build() {
    final clock = ref.watch(homePileClockProvider);
    ref.onDispose(() => _timer?.cancel());
    _scheduleNext(clock);
    return clock();
  }

  void _scheduleNext(DateTime Function() clock) {
    _timer?.cancel();
    _timer = Timer(Duration(seconds: 60 - clock().second), () {
      state = clock();
      _scheduleNext(clock);
    });
  }
}

/// O dia de torneio para o cartão do Focus; `null` fora do dia do evento.
///
/// Mesmas leituras do card de hoje: a chamada vem do stream ao vivo, a
/// próxima partida da leitura do dia, e os nomes dos cards do torneio.
final homePileFocusProvider = Provider.autoDispose<HomePileFocus?>((ref) {
  final target = ref.watch(athleteFocusHomeTargetProvider).valueOrNull;
  if (target == null) return null;
  final tournamentId = target.tournamentId;

  AthleteNextMatch? ofTarget(AthleteNextMatch? m) =>
      m?.tournamentId == tournamentId ? m : null;
  final picked =
      ofTarget(ref.watch(athleteCourtCallMatchProvider).valueOrNull) ??
      ofTarget(ref.watch(athleteNextMatchProvider).valueOrNull);
  final registrations =
      ref.watch(athleteEventDayContextProvider).valueOrNull?.registrations ??
      const [];

  return homePileFocusOf(
    target: target,
    match: picked?.match,
    cards: picked == null
        ? const []
        : ref.watch(tournamentMatchCardsProvider(tournamentId)).valueOrNull ??
              const [],
    myTeamIds: {
      for (final r in registrations)
        if (r.tournamentId == tournamentId) r.teamId?.trim() ?? '',
    }..remove(''),
  );
});

/// As pendências de "Pra resolver", das mesmas fontes da faixa de hoje.
final _pendingItemsProvider = Provider.autoDispose<List<HomePendingItem>>((
  ref,
) {
  final now = ref.watch(homePileMinuteProvider);
  return buildHomePendingItems(
    overdueCharges: [
      for (final c in ref.watch(athleteOpenChargesProvider) ?? const [])
        if (c.isOverdue) c,
    ],
    bookingInvites:
        ref.watch(pendingBookingInvitesProvider).valueOrNull ?? const [],
    receivedPartnerInvites:
        ref.watch(pendingTournamentPartnerInvitesProvider).valueOrNull ??
        const [],
    pendingReviews:
        ref.watch(pendingTournamentReviewsProvider).valueOrNull ?? const [],
    ongoingPartnerInvites:
        ref.watch(ongoingTournamentPartnerInvitesHomeProvider).valueOrNull ??
        const [],
    currentUid: ref.watch(_uidProvider),
    centerInvites:
        ref.watch(athleteTrainingCentersDataProvider).valueOrNull?.invites ??
        const [],
    freshFeedback: _freshFeedback(
      ref.watch(athleteLessonPlanViewsProvider).valueOrNull ?? const [],
      now,
    ),
    now: now,
  );
});

LessonPlanView? _freshFeedback(List<LessonPlanView> views, DateTime now) {
  final latest = trainingFeedbacks(views).firstOrNull;
  return latest != null && trainingFeedbackIsNew(latest, now) ? latest : null;
}

final _uidProvider = Provider.autoDispose<String>(
  (ref) => ref.watch(authProvider).valueOrNull?.uid.trim() ?? '',
);

/// A pilha na ordem natural, antes dos gestos da sessão.
final _naturalCardsProvider = Provider.autoDispose<List<HomePileCard>>((ref) {
  final now = ref.watch(homePileMinuteProvider);
  final training = nextTraining(
    ref.watch(athleteTrainingsProvider) ?? const [],
    now,
  );
  final views =
      ref.watch(athleteLessonPlanViewsProvider).valueOrNull ?? const [];
  return buildHomePileCards(
    focus: ref.watch(homePileFocusProvider),
    booking: findNextAthleteBooking(
      ref.watch(myBookingsStreamProvider).valueOrNull ?? const [],
      now: now,
    ),
    training: training,
    trainingPlan: training == null
        ? null
        : lessonPlanViewFor(views, training.planKind, training.id),
    pending: ref.watch(_pendingItemsProvider),
    registrations:
        ref.watch(athleteHomeInProgressRegistrationsProvider).valueOrNull ??
        const [],
    now: now,
  );
});

/// Se dá para confiar numa pilha vazia: carregando, com erro, ou tudo chegou.
typedef _Sources = ({bool loading, Object? error});

final _sourcesProvider = Provider.autoDispose<_Sources>((ref) {
  final sources = <AsyncValue<Object?>>[
    for (final source in _asyncSources) ref.watch(source),
  ];
  // Recarregar com valor em mãos não conta: "Tudo em dia" não pisca. Erro com
  // valor anterior também não: o que se sabia continua valendo.
  final missing = sources.where((source) => !source.hasValue);
  return (
    loading:
        missing.any((source) => !source.hasError) ||
        ref.watch(athleteOpenChargesProvider) == null ||
        ref.watch(athleteTrainingsProvider) == null,
    error: missing.map((source) => source.error).nonNulls.firstOrNull,
  );
});

/// As fontes que a pilha precisa ter ouvido antes de dizer "Tudo em dia".
/// Cobranças e treinos entram à parte: já juntam as próprias fontes e dão
/// `null` enquanto carregam (origem com erro ali conta como vazia).
final List<ProviderBase<AsyncValue<Object?>>> _asyncSources = [
  athleteFocusHomeTargetProvider,
  myBookingsStreamProvider,
  myTournamentRegistrationsProvider,
  athleteHomeInProgressRegistrationsProvider,
  pendingBookingInvitesProvider,
  pendingTournamentPartnerInvitesProvider,
  ongoingTournamentPartnerInvitesHomeProvider,
  pendingTournamentReviewsProvider,
  athleteTrainingCentersDataProvider,
  athleteLessonPlanViewsProvider,
];

/// A pilha da Início: o único valor que a tela assiste.
final homePileProvider = Provider.autoDispose<HomePile>((ref) {
  // Sem sessão os providers respondem listas vazias, que não querem dizer nada.
  if (ref.watch(_uidProvider).isEmpty) {
    return const HomePile(phase: HomePilePhase.loading);
  }
  final natural = ref.watch(_naturalCardsProvider);
  final sources = ref.watch(_sourcesProvider);
  final session = ref.watch(homePileSessionProvider);

  final cards = applyHomePileSession(natural, session);
  final upcoming = buildHomePileUpcoming([
    for (final card in natural)
      if (isHomePileAcknowledged(card, session)) card,
  ]);
  if (cards.isNotEmpty) {
    return HomePile(
      phase: HomePilePhase.cards,
      cards: cards,
      upcoming: upcoming,
    );
  }
  if (sources.loading) {
    return HomePile(phase: HomePilePhase.loading, upcoming: upcoming);
  }
  if (sources.error != null) {
    return HomePile(
      phase: HomePilePhase.unavailable,
      upcoming: upcoming,
      error: sources.error,
    );
  }
  if (!_isNewAccount(ref, natural)) {
    return HomePile(phase: HomePilePhase.allClear, upcoming: upcoming);
  }
  return HomePile(
    phase: HomePilePhase.firstSteps,
    cards: applyHomePileSession(ref.watch(_firstStepsProvider), session),
  );
});

bool _isNewAccount(Ref ref, List<HomePileCard> natural) => isHomePileNewAccount(
  naturalCards: natural,
  bookings: ref.watch(myBookingsStreamProvider).valueOrNull,
  hasRegistrations: ref.watch(
    myTournamentRegistrationsProvider.select(
      (registrations) => registrations.valueOrNull?.isNotEmpty,
    ),
  ),
);

/// Só assistido em conta nova: o catálogo e as novidades não são lidos por
/// causa da pilha nas outras.
final _firstStepsProvider = Provider.autoDispose<List<HomePileCard>>(
  (ref) => buildHomePileFirstSteps(
    tournaments:
        ref.watch(discoveryTournamentsProvider).valueOrNull ?? const [],
    news: ref.watch(homeBannerSlotProvider)?.banners.firstOrNull,
    now: ref.watch(homePileMinuteProvider),
  ),
);

/// "Tentar de novo" em [HomePilePhase.unavailable]: refaz só o que falhou.
void retryHomePile(WidgetRef ref) {
  // O alvo do Focus deriva do contexto do dia: é nele que o erro mora.
  if (ref.read(athleteEventDayContextProvider).hasError) {
    ref.invalidate(athleteEventDayContextProvider);
  }
  for (final source in _asyncSources) {
    if (ref.read(source).hasError) ref.invalidate(source);
  }
}
