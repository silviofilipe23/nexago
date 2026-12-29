import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_text_scaler.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/arenas/data/lancar_placar_draft_store.dart';
import 'package:nexago_app/features/arenas/data/pelada_live_draft_store.dart';
import 'package:nexago_app/features/arenas/domain/arena_booking_waitlist_entry.dart';
import 'package:nexago_app/features/arenas/domain/arena_list_item.dart';
import 'package:nexago_app/features/arenas/domain/arenas_providers.dart';
import 'package:nexago_app/features/arenas/domain/booking_result.dart';
import 'package:nexago_app/features/arenas/domain/booking_story_providers.dart';
import 'package:nexago_app/features/arenas/domain/pelada_live/pelada_live_rules.dart';
import 'package:nexago_app/features/arenas/domain/pelada_live/pelada_live_session.dart';
import 'package:nexago_app/features/arenas/domain/waitlist_providers.dart';
import 'package:nexago_app/features/arenas/domain/waitlist_view_logic.dart';
import 'package:nexago_app/features/athlete/domain/agenda/agenda_pendencies.dart';
import 'package:nexago_app/features/athlete/domain/agenda/athlete_agenda_logic.dart';
import 'package:nexago_app/features/athlete/domain/agenda/athlete_agenda_models.dart';
import 'package:nexago_app/features/athlete/domain/agenda/athlete_agenda_providers.dart';
import 'package:nexago_app/features/athlete/domain/agenda/class_agenda_entry.dart';
import 'package:nexago_app/features/athlete/domain/arena_review.dart';
import 'package:nexago_app/features/athlete/domain/arena_review_providers.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile_providers.dart';
import 'package:nexago_app/features/athlete_billing/domain/athlete_billing.dart';
import 'package:nexago_app/features/schedule_plans/application/schedule_plans_providers.dart';

import '../../arenas/fake_lancar_placar_draft_store.dart';
import 'agenda_pass_test_support.dart';

/// Apoio dos testes da pilha, da barra de ações e da navegação da Agenda.

/// Marcação ao vivo guardada (ou não), igual para toda reserva.
class FakePeladaDrafts implements PeladaLiveDraftStore {
  FakePeladaDrafts([this.draft]);

  final PeladaLiveSession? draft;
  int loads = 0;

  @override
  Future<PeladaLiveSession?> load(String key) async {
    loads++;
    return draft;
  }

  @override
  Future<void> clear(String key) async {}
  @override
  Future<void> save(String key, PeladaLiveSession session) async {}
  @override
  Future<PeladaLiveRules?> lastRules(String sportKey) async => null;
  @override
  Future<void> saveRules(String sportKey, PeladaLiveRules rules) async {}
}

PeladaLiveSession agendaScoreDraft() => PeladaLiveSession.start(
  const BookingResult(
    teams: [
      ResultTeam(
        id: 0,
        players: [ResultPlayer(id: 'u1', name: 'Marina')],
      ),
      ResultTeam(
        id: 1,
        players: [ResultPlayer(id: 'u2', name: 'Renata')],
      ),
    ],
    games: [ResultGame(teamA: 0, teamB: 1)],
  ),
  PeladaLiveRules.forSport('beachVolleyball'),
  now: DateTime(2027, 1, 12),
);

/// Aula com a entrada de `getMyClassAgenda`, que o detalhe e o story pedem.
AthleteAgendaItem agendaClassWithEntry({
  String role = 'student',
  String? myMark,
  String status = 'scheduled',
}) {
  final item = mapClassEntryToAgendaItem(
    ClassAgendaEntry.fromMap({
      'sessionId': 'aula-1',
      'arenaId': 'ct-1',
      'arenaName': 'CT Saque Forte',
      'classId': 'c1',
      'className': 'Vôlei de praia · Intermediário',
      'teacherName': 'Renata',
      'courtName': 'Quadra 2',
      'date': '2027-01-12',
      'startTime': '07:00',
      'endTime': '08:00',
      'startAt': '2027-01-12T10:00:00.000Z',
      'status': status,
      'role': role,
      'kind': 'regular',
      'myMark': myMark,
    }),
  );
  return item!;
}

/// Experimental pedida num CT: ainda não é aluno, o toque abre o centro.
final agendaTrialClass = AthleteAgendaItem(
  id: 'exp-1',
  kind: AthleteAgendaItemKind.classSession,
  startsAt: DateTime(2027, 1, 14, 9),
  endsAt: DateTime(2027, 1, 14, 10),
  title: 'Aula experimental',
  subtitle: 'CT Saque Forte',
  statusLabel: 'EXPERIMENTAL',
  accentColor: athleteAgendaClassSessionAccent,
  classSession: const AthleteAgendaClassPayload(
    sessionId: 'exp-1',
    arenaName: 'CT Saque Forte',
    className: 'Aula experimental',
    teacherName: '',
    courtName: '',
    isTeacher: false,
    kind: 'trial',
    trialCenterId: 'ct-1',
  ),
);

AthleteAgendaItem agendaItemWithoutPayload(AthleteAgendaItemKind kind) =>
    AthleteAgendaItem(
      id: 'vazio-${kind.name}',
      kind: kind,
      startsAt: DateTime(2027, 1, 13, 9),
      title: 'Sem dado',
      subtitle: '',
      statusLabel: '',
      accentColor: athleteAgendaRentalAccent,
    );

AgendaChargePendency agendaCharge(
  String id,
  String title,
  double amount, {
  AthleteChargeKind kind = AthleteChargeKind.classes,
  AthleteChargeState state = AthleteChargeState.due,
  String payee = 'CT Saque Forte',
  String? note,
  String? dueDate,
  AthleteChargeTarget target = const TrainingPlansTarget(),
}) => AgendaChargePendency(
  AthleteCharge(
    id: id,
    kind: kind,
    title: title,
    payee: payee,
    amountReais: amount,
    state: state,
    note: note,
    dueDate: dueDate,
    target: target,
  ),
);

/// As três pendências do desenho: R$ 205,00 ao todo.
final agendaThreePendencies = <AgendaPendency>[
  agendaCharge(
    'pix',
    'Pix do Clubinho',
    25,
    kind: AthleteChargeKind.booking,
    payee: 'Arena Litoral',
    note: 'aguardando o Pix',
  ),
  const AgendaInvitePendency(inviteId: 'inv-1', inviterName: 'Marina Prado'),
  agendaCharge('jan', 'Mensalidade de janeiro', 180, dueDate: '2027-01-15'),
];

const agendaPendingReview = PendingArenaReview(
  bookingId: 'reserva-09',
  arenaId: 'arena-litoral',
  arenaName: 'Arena Litoral',
  courtName: 'Quadra 1',
  dateRaw: '2027-01-09',
  startTime: '09:00',
  endTime: '10:00',
);

const _waitlistOffer = WaitlistView(
  offers: [
    ArenaBookingWaitlistEntry(
      id: 'w1',
      arenaId: 'arena-1',
      courtId: 'q1',
      dateKey: '2027-01-13',
      startTime: '19:00',
      endTime: '20:00',
      athleteId: 'u1',
      status: ArenaBookingWaitlistStatus.notified,
    ),
  ],
  waiting: [],
  closed: [],
);

/// Reserva avaliada ou dispensada some da fonte, como no app, e dá a vez a
/// [nextReview].
List<Override> agendaPendencyOverrides({
  List<AgendaPendency> pendencies = const [],
  int scheduleOffers = 0,
  bool waitlistOffer = false,
  PendingArenaReview? review,
  PendingArenaReview? nextReview,
}) => [
  athleteAgendaPendenciesProvider.overrideWith((ref) => pendencies),
  myScheduleOffersCountProvider.overrideWith(
    (ref) => Stream.value(scheduleOffers),
  ),
  myWaitlistViewProvider.overrideWith(
    (ref) => waitlistOffer ? _waitlistOffer : WaitlistView.empty,
  ),
  pendingReviewProvider.overrideWith((ref) async {
    final done = {
      ...ref.watch(dismissedArenaReviewsProvider),
      ...ref.watch(locallyReviewedBookingsProvider),
    };
    final waiting = [review, nextReview].nonNulls;
    return waiting.where((r) => !done.contains(r.bookingId)).firstOrNull;
  }),
  arenaReviewCoverProvider.overrideWith((ref, arenaId) async => null),
];

/// O que as telas de destino (placar, story, detalhe) leem ao abrir.
List<Override> agendaActionOverrides({
  FakePeladaDrafts? drafts,
  ArenaListItem? arena,
  String bookingId = 'reserva-12',
}) => [
  athleteProfileProvider.overrideWith((ref) => Stream.value(null)),
  bookingStorySourceProvider(bookingId).overrideWith((ref) => null),
  peladaLiveDraftStoreProvider.overrideWithValue(drafts ?? FakePeladaDrafts()),
  lancarPlacarDraftStoreProvider.overrideWithValue(
    MemoryLancarPlacarDraftStore(),
  ),
  arenaByIdProvider.overrideWith((ref, id) => Stream.value(arena)),
];

/// Rota de destino que só diz onde o toque caiu.
GoRoute _destination(String path, {String? name}) => GoRoute(
  path: path,
  name: name,
  builder: (_, state) => Scaffold(body: Text('destino ${state.uri}')),
);

/// Monta [child] na rota inicial, com os destinos da Agenda.
Future<void> pumpAgendaRouterHost(
  WidgetTester tester,
  Widget child, {
  List<Override> overrides = const [],
  Brightness brightness = Brightness.dark,
}) async {
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => Scaffold(body: child),
      ),
      _destination(AppRoutes.clubSession),
      _destination(AppRoutes.friendlyMatchDetail),
      _destination(AppRoutes.mySchedulePlans),
      _destination(
        AppRoutes.athleteWaitlist,
        name: AppRouteNames.athleteWaitlist,
      ),
      _destination(
        AppRoutes.classDirectoryCenter,
        name: AppRouteNames.classDirectoryCenter,
      ),
      _destination(
        AppRoutes.tournamentPartnerInvite,
        name: AppRouteNames.tournamentPartnerInvite,
      ),
      _destination(
        '/teste/torneio/:tournamentId',
        name: AppRouteNames.tournamentDetail,
      ),
      _destination(
        '/teste/chave/:tournamentId/:categoryId',
        name: AppRouteNames.tournamentDoubleEliminationBracket,
      ),
      _destination(
        '/teste/planos-de-treino',
        name: AppRouteNames.athleteTrainingPlans,
      ),
      _destination(
        '/teste/avaliar/:bookingId',
        name: AppRouteNames.bookingArenaReview,
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides,
      child: MaterialApp.router(
        debugShowCheckedModeBanner: false,
        theme: brightness == Brightness.dark ? AppTheme.dark : AppTheme.light,
        builder: (_, app) => AppTextScale(child: app ?? const SizedBox()),
        routerConfig: router,
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
}

/// Passa por uma transição de rota sem `pumpAndSettle` (que trava com
/// animação infinita na tela de destino).
Future<void> pumpAgendaTransition(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pump(const Duration(milliseconds: 100));
}

/// Links abertos pelo app, no lugar do sistema. [succeeds] falso imita o
/// aparelho sem app para o link.
List<String> captureAgendaLinks(WidgetTester tester, {bool succeeds = true}) {
  const channel = MethodChannel('plugins.flutter.io/url_launcher');
  final links = <String>[];
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
    call,
  ) async {
    if (call.method != 'launch') return null;
    links.add((call.arguments as Map)['url'] as String);
    return succeeds;
  });
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      null,
    ),
  );
  return links;
}

/// Tamanhos, escalas e temas em que nada pode estourar.
const agendaFitScenarios = [
  (size: Size(390, 844), scale: 1.0),
  (size: Size(390, 844), scale: 1.3),
  (size: Size(320, 568), scale: 1.0),
  (size: Size(320, 568), scale: 1.3),
];

void setAgendaFitScenario(
  WidgetTester tester,
  ({Size size, double scale}) scenario,
) => setAgendaPassSurface(
  tester,
  size: scenario.size,
  textScale: scenario.scale,
);
