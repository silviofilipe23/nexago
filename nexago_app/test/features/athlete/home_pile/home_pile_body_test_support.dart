import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/core/profiles/app_user_profile.dart';
import 'package:nexago_app/core/profiles/users_repository.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_text_scaler.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/arenas/domain/my_booking_item.dart';
import 'package:nexago_app/features/arenas/domain/my_booking_payment.dart';
import 'package:nexago_app/features/athlete/domain/athlete_home_pending_items.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile_providers.dart';
import 'package:nexago_app/features/athlete/domain/home_pile/home_pile_card.dart';
import 'package:nexago_app/features/athlete/domain/home_pile/home_pile_focus.dart';
import 'package:nexago_app/features/athlete/domain/home_pile/home_pile_providers.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/booking_details/booking_details_team_providers.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/home_pile/home_pile_card_body.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/home_pile/home_pile_palette.dart';
import 'package:nexago_app/features/athlete_billing/domain/athlete_billing.dart';
import 'package:nexago_app/features/tournaments/domain/registration_progress_logic.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_card_view_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_review_models.dart';

import 'home_pile_test_support.dart';

/// Apoio dos testes dos miolos da pilha: fontes reais, uma moldura simples no
/// lugar da do app, um cartão de cada tipo e a captura.

/// Pasta das capturas: `HOME_PILE_SHOTS=/caminho flutter test <arquivo>`.
final homePileShotsDir = Platform.environment['HOME_PILE_SHOTS'];

const kPileHeader = 44.0;

/// Fontes reais: a de teste é mais larga e acusa estouro que não existe.
Future<void> setUpHomePileBodyTests() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('pt_BR');
  final sora = FontLoader('Sora')
    ..addFont(rootBundle.load('assets/fonts/Sora/Sora-Variable.ttf'));
  final icons = FontLoader('MaterialIcons')
    ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
  await Future.wait([sora.load(), icons.load()]);
}

BookingDetailsTeamState pileTeam({
  int confirmed = 4,
  bool viewerIsOwner = true,
  (String, String) viewer = ('Lia Prado', 'LP'),
}) {
  final names = [viewer, ('Duda', 'DF'), ('Téo', 'TM'), ('', 'GR')];
  return BookingDetailsTeamState(
    confirmedCount: confirmed,
    totalSlots: 4,
    viewerIsOwner: viewerIsOwner,
    ownerUid: 'me',
    participantUids: const ['u2'],
    members: [
      for (var i = 0; i < 4; i++)
        BookingDetailsTeamMember(
          displayName: names[i].$1,
          subtitle: '',
          initials: names[i].$2,
          isViewer: i == 0,
          isEmptySlot: i >= confirmed,
        ),
    ],
  );
}

TournamentMatchCardTeamViewModel _team(String name, List<String> initials) =>
    TournamentMatchCardTeamViewModel(
      displayName: name,
      players: [
        for (final i in initials)
          TournamentMatchCardPlayerViewModel(
            initials: i,
            avatarColor: Colors.teal,
            name: i,
          ),
      ],
    );

HomePileFocusCard pileFocusCard({
  TournamentMatch? match,
  String tournament = 'Open de Verão',
  String mine = 'Lia Prado e Duda Farias',
  String theirs = 'Téo Lima e Guga Reis',
}) {
  final focus = pileFocus(match: match);
  return HomePileFocusCard(
    HomePileFocus(
      tournamentId: 't1',
      tournamentName: tournament,
      mode: focus.mode,
      match: focus.match,
      myTeam: match == null ? null : _team(mine, const ['LP', 'DF']),
      opponent: match == null ? null : _team(theirs, const ['TL', 'GR']),
    ),
  );
}

final pileMatchSoon = pileMatch(time: pileNow.add(const Duration(minutes: 25)));

HomePilePendingCard pileChargesCard([int count = 1]) => HomePilePendingCard(
  pilePending(
    HomePendingKind.overdueCharges,
    source: <AthleteCharge>[
      for (var i = 0; i < count; i++) pileCharge('c$i', 120.0 + i * 15),
    ],
  ),
);

HomePilePendingCard pilePendingCard(
  HomePendingKind kind, {
  Object? source,
  String title = 'Título',
  String subtitle = 'Apoio',
}) => HomePilePendingCard(
  HomePendingItem(
    kind: kind,
    id: 'p1',
    title: title,
    subtitle: subtitle,
    source: source ?? Object(),
  ),
);

TournamentReviewInvite pileReview({String name = 'Open de Verão'}) =>
    TournamentReviewInvite(
      tournamentId: 't1',
      tournamentName: name,
      closesAt: pileNow.add(const Duration(days: 3)),
      status: TournamentReviewInviteStatus.pending,
    );

RegistrationProgress pileThreeSteps({
  String name = 'Open de Verão',
  String category = 'Misto B',
  bool canCancel = true,
}) => RegistrationProgress(
  registrationId: 'r1',
  tournamentId: 't1',
  categoryId: 'c1',
  tournamentName: name,
  categoryName: category,
  waitlist: false,
  steps: const [
    RegistrationProgressStep(
      label: 'Dupla',
      caption: '',
      state: RegistrationStepState.done,
    ),
    RegistrationProgressStep(
      label: 'Pagamento',
      caption: '',
      state: RegistrationStepState.current,
    ),
    RegistrationProgressStep(
      label: 'Confirmação',
      caption: '',
      state: RegistrationStepState.todo,
    ),
  ],
  pendingLabel: 'Falta o pagamento',
  currentStep: 2,
  totalSteps: 3,
  paymentPending: true,
  canCancel: canCancel,
);

/// Um cartão de cada desenho, pelo nome da captura.
Map<String, HomePileCard> pileCardGallery() => {
  'focus': pileFocusCard(match: pileMatchSoon),
  'focus_chamou': pileFocusCard(
    match: pileMatch(time: pileNow, queueStatus: 'on_court'),
  ),
  'focus_espera': pileFocusCard(),
  'reserva': pileBookingCard(),
  'reserva_pagar': pileBookingCard(
    pileBooking(status: 'PENDING_PAYMENT', amount: 160),
  ),
  'treino': pileTrainingCard(),
  'treino_vou': pileTrainingCard(pileTraining(rsvp: 'going')),
  'cobranca': pileChargesCard(),
  'cobrancas': pileChargesCard(4),
  'convite': pilePendingCard(
    HomePendingKind.partnerInviteReceived,
    source: pilePartnerInvite(),
    title: 'Duda Farias quer jogar o Open de Verão com você',
    subtitle: 'Falta só você · expira em 2 dias',
  ),
  'convite_enviado': pilePendingCard(
    HomePendingKind.partnerInviteWaiting,
    source: pilePartnerInvite(inviterUid: 'me'),
    title: 'Aguardando Lia',
    subtitle: 'Convite enviado · toque para ver',
  ),
  'avaliacao': pilePendingCard(
    HomePendingKind.tournamentReview,
    source: pileReview(),
    title: 'Como foi o Open de Verão?',
    subtitle: '10 s · fecha 26/12 · +50 XP',
  ),
  'convite_jogo': pilePendingCard(
    HomePendingKind.bookingInvite,
    title: 'Duda Farias te chamou para jogar',
    subtitle: 'Arena Pé na Areia · Hoje, 19:00',
  ),
  'feedback': pilePendingCard(
    HomePendingKind.trainingFeedback,
    title: 'Feedback novo do Renata',
    subtitle: '“Boa evolução no saque, falta firmar o passe na esquerda.”',
  ),
  'inscricao': HomePileRegistrationCard(pileThreeSteps()),
  'primeira_quadra': const HomePileFirstReserveCard(),
  'primeiro_torneio': HomePileFirstTournamentCard(pileTournament()),
  'novidade': HomePileNewsCard(pileNews()),
};

const _long = 'Complexo Esportivo Internacional das Dunas Douradas do Litoral';

/// Os mesmos assuntos com os nomes mais compridos que aparecem.
Map<String, HomePileCard> pileLongNameGallery() => {
  'focus': pileFocusCard(
    match: pileMatch(
      time: pileNow.add(const Duration(minutes: 25)),
      court: 'Quadra Central Patrocinador Master',
    ),
    tournament: 'Campeonato $_long',
    mine: 'Maximiliano Albuquerque e Bartolomeu Vasconcelos',
    theirs: 'Wellingtonjúniordasilva e Constantinopolitano',
  ),
  'focus_chamou': pileFocusCard(
    match: pileMatch(
      time: pileNow,
      queueStatus: 'on_court',
      court: 'Quadra Central Patrocinador Master',
    ),
    tournament: 'Campeonato $_long',
  ),
  'reserva': pileBookingCard(
    const MyBookingItem(
      id: 'b1',
      arenaName: _long,
      courtName: 'Quadra Central Patrocinador Master',
      dateRaw: '2026-12-23',
      startTime: '19:00',
      endTime: '20:00',
      rawStatus: 'CONFIRMED',
      paymentDisplay: MyBookingPaymentDisplay(label: 'PIX'),
    ),
  ),
  'convite': pilePendingCard(
    HomePendingKind.partnerInviteReceived,
    source: pilePartnerInvite(),
    title: 'Maximiliano Albuquerque quer jogar o Campeonato $_long com você',
    subtitle: 'Falta só você · expira em 2 dias',
  ),
  'avaliacao': pilePendingCard(
    HomePendingKind.tournamentReview,
    title: 'Como foi o Campeonato $_long?',
  ),
  'inscricao': HomePileRegistrationCard(
    pileThreeSteps(
      name: 'Campeonato $_long',
      category: 'Dupla mista intermediária avançada até 45 anos',
    ),
  ),
};

const pilePartnerPhoto = 'https://x/parceiro.jpg';

/// Tira os testes do Firebase: perfis, elenco da reserva e o relógio.
List<Override> pileBodyOverrides({
  BookingDetailsTeamState? team,
  DateTime? now,
  List<HomePileCard> pile = const [],
  Map<String, String> photos = const {},
}) => [
  homePileClockProvider.overrideWithValue(() => now ?? pileNow),
  athleteProfileProvider.overrideWith(
    (ref) => Stream.value(
      const AthleteProfile(
        id: 'me',
        name: 'Lia Prado',
        city: '',
        level: '',
        sport: '',
      ),
    ),
  ),
  bookingDetailsTeamProvider.overrideWith(
    (ref, id) async => team ?? pileTeam(),
  ),
  homePileProvider.overrideWith(
    (ref) => HomePile(phase: HomePilePhase.cards, cards: pile),
  ),
  appUserPublicProfileProvider.overrideWith(
    (ref, uid) async => AppUserProfile(
      uid: uid,
      profilePhotoUrl: photos[uid],
    ),
  ),
];

void setPileSurface(
  WidgetTester tester, {
  Size size = const Size(390, 844),
  double textScale = 1,
}) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

/// A moldura do app em miniatura: fundo no tom e o cabeçalho por cima.
class PileTestFrame extends StatelessWidget {
  const PileTestFrame({
    super.key,
    required this.card,
    required this.size,
    this.canDefer = true,
  });

  final HomePileCard card;

  /// Do cartão inteiro, com o cabeçalho.
  final Size size;
  final bool canDefer;

  @override
  Widget build(BuildContext context) {
    final palette = homePilePaletteOf(context, card.tone);
    return SizedBox.fromSize(
      size: size,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(30),
        child: DecoratedBox(
          decoration: BoxDecoration(gradient: palette.gradient),
          child: Stack(
            children: [
              Positioned.fill(
                top: kPileHeader,
                child: HomePileCardBody(card: card, canDefer: canDefer),
              ),
              Positioned(
                left: 16,
                top: 0,
                height: kPileHeader,
                child: Row(
                  spacing: 8,
                  children: [
                    Icon(homePileIconOf(card), size: 18, color: palette.accent),
                    Text(
                      card.label,
                      style: TextStyle(
                        fontFamily: 'Sora',
                        fontWeight: FontWeight.w600,
                        color: palette.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Rota de destino que só diz onde o toque caiu.
GoRoute _destination(String path, {String? name}) => GoRoute(
  path: path,
  name: name,
  builder: (_, state) => Scaffold(body: Text('destino ${state.uri}')),
);

final _destinations = <GoRoute>[
  _destination(AppRoutes.bookingInvite),
  for (final (path, name) in [
    ('/focus/:tournamentId', AppRouteNames.tournamentFocus),
    ('/torneio/:tournamentId', AppRouteNames.tournamentDetail),
    ('/avaliar/:tournamentId', AppRouteNames.tournamentReview),
    ('/inscricao/:tournamentId', AppRouteNames.tournamentRegistration),
    ('/convite/:inviteId', AppRouteNames.tournamentPartnerInvite),
    ('/torneios', AppRouteNames.tournamentDiscoveryList),
    ('/treinos', AppRouteNames.athleteTrainings),
    ('/treinos/adicionar', AppRouteNames.athleteTrainingAdd),
    ('/checkin/:sessionId', AppRouteNames.athleteTrainingCheckIn),
    ('/plano/:viewId', AppRouteNames.athleteLessonPlan),
    ('/cobrancas', AppRouteNames.athleteBilling),
    ('/bora-jogar', AppRouteNames.friendlyMatchHub),
  ])
    _destination('/teste$path', name: name),
];

/// Monta [child] com o tema, a escala de texto e as rotas de destino.
Future<void> pumpPileHost(
  WidgetTester tester,
  Widget child, {
  Brightness brightness = Brightness.dark,
  List<Override>? overrides,
}) async {
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => Scaffold(body: Center(child: child)),
      ),
      ..._destinations,
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides ?? pileBodyOverrides(),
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

/// Passa por uma transição sem `pumpAndSettle` (a chamada da mesa respira sem
/// parar).
Future<void> pumpPileTransition(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pump(const Duration(milliseconds: 100));
}

/// Decodifica as fotos antes da captura.
Future<void> loadPileImages(WidgetTester tester) async {
  await tester.runAsync(() async {
    for (final element in find.byType(Image).evaluate()) {
      await precacheImage((element.widget as Image).image, element);
    }
  });
  await tester.pump();
}

Future<void> savePileShot(WidgetTester tester, String name) async {
  final dir = homePileShotsDir;
  if (dir == null) return;
  await tester.pump(const Duration(seconds: 1));
  final layer = tester.binding.rootElement?.renderObject?.debugLayer;
  final view = tester.binding.renderViews.first;
  if (layer is! OffsetLayer) return;
  await tester.runAsync(() async {
    final image = await layer.toImage(Offset.zero & view.size, pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await Directory(dir).create(recursive: true);
    if (bytes != null) {
      await File('$dir/$name.png').writeAsBytes(bytes.buffer.asUint8List());
    }
    image.dispose();
  });
}
