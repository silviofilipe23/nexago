import 'dart:io';
import 'dart:ui' as ui;

import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/core/auth/auth_providers.dart';
import 'package:nexago_app/core/observability/analytics_service.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_text_scaler.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/core/ui/toast/app_toast_dock.dart';
import 'package:nexago_app/features/app_news/application/app_news_providers.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile_providers.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/home_pile/home_pile_dock.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/home_pile/home_pile_shelf.dart';
import 'package:nexago_app/features/athlete_plus/application/athlete_plus_providers.dart';
import 'package:nexago_app/features/athlete_training/application/athlete_training_providers.dart';
import 'package:nexago_app/features/birthday_gift/application/birthday_gift_providers.dart';
import 'package:nexago_app/features/birthday_gift/domain/birthday_gift.dart';
import 'package:nexago_app/features/blog/application/blog_providers.dart';
import 'package:nexago_app/features/blog/domain/blog_post.dart';
import 'package:nexago_app/features/home_banners/application/home_banners_providers.dart';
import 'package:nexago_app/features/home_banners/domain/home_banner.dart';
import 'package:nexago_app/features/organizer/domain/match_ops/match_ops_providers.dart';
import 'package:nexago_app/features/squad/application/squad_providers.dart';
import 'package:nexago_app/features/squad/domain/squad_models.dart';
import 'package:nexago_app/features/tournaments/domain/followed_match.dart';
import 'package:nexago_app/features/tournaments/domain/followed_matches_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_card_view_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_set.dart';
import 'package:nexago_app/features/year_recap/data/year_recap_repository.dart';

import '../../../support/recording_analytics.dart';

/// Apoio dos testes da prateleira e da doca: conteúdo inventado, a página
/// mínima em volta e a captura de tela.

/// `HOME_PILE_SHOTS=/pasta flutter test <arquivo>` grava as capturas.
final shelfShotsDir = Platform.environment['HOME_PILE_SHOTS'];

Future<void> setUpShelfTests() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('pt_BR');
  final sora = FontLoader('Sora')
    ..addFont(rootBundle.load('assets/fonts/Sora/Sora-Variable.ttf'));
  final icons = FontLoader('MaterialIcons')
    ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
  await Future.wait([sora.load(), icons.load(), _loadSystemFont()]);
}

/// A fonte do sistema (o cartão do nexaGO+ usa): o Roboto que vem com o SDK.
Future<void> _loadSystemFont() async {
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root == null) return;
  final loader = FontLoader('Roboto');
  for (final weight in ['Regular', 'Medium', 'Bold']) {
    final file = File(
      '$root/bin/cache/artifacts/material_fonts/Roboto-$weight.ttf',
    );
    if (!file.existsSync()) return;
    loader.addFont(
      file.readAsBytes().then((bytes) => ByteData.sublistView(bytes)),
    );
  }
  await loader.load();
}

class FakeNewsRepository implements HomeBannersRepository {
  FakeNewsRepository(this.banners);

  final List<HomeBanner> banners;
  final calls = <String>[];

  @override
  Stream<List<HomeBanner>> watchBanners() => Stream.value(banners);

  @override
  Stream<Map<String, HomeBannerMarks>> watchMarks(String uid) =>
      Stream.value(const {});

  @override
  Future<void> mark(String uid, String bannerId, HomeBannerMark mark) async {
    calls.add('$bannerId:${mark.name}');
  }
}

FollowedMatch shelfFollow(String id) => FollowedMatch(
  matchId: id,
  tournamentId: 'copa',
  categoryId: 'c1',
  source: 'manual',
  followedAt: DateTime.utc(2026, 12, 20),
);

TournamentMatchCardViewModel shelfMatchCard(
  String id, {
  bool live = true,
  DateTime? time,
  String teamA = 'Lia / Bia',
  String teamB = 'Nanda / Jô',
}) {
  TournamentMatchCardTeamViewModel team(String name) =>
      TournamentMatchCardTeamViewModel(displayName: name, players: const []);
  return TournamentMatchCardViewModel(
    match: TournamentMatch(
      id: id,
      tournamentId: 'copa',
      categoryId: 'c1',
      round: 1,
      matchType: 'knockout',
      poolId: '',
      teamAId: 'a',
      teamBId: 'b',
      status: live ? 'in_progress' : 'scheduled',
      resultA: '',
      resultB: '',
      isGroupMatch: false,
      matchNumber: 1,
      courtName: '2',
      scheduleTime: time,
      sets: live
          ? const [
              TournamentMatchSet(a: 21, b: 18),
              TournamentMatchSet(a: 14, b: 12),
            ]
          : const [],
      currentSetIndex: live ? 1 : null,
    ),
    teamA: team(teamA),
    teamB: team(teamB),
  );
}

DiscoveryTournament shelfTournament(
  String id, {
  String name = 'Open de Verão',
  TournamentListingStatus status = TournamentListingStatus.open,
  int inDays = 26,
  int spotsLeft = 12,
  String sport = 'beachVolleyball',
}) {
  final now = DateTime.now();
  return DiscoveryTournament(
    id: id,
    name: name,
    location: 'Arena Litoral',
    city: 'Goiânia',
    dateLabel: '',
    startDate: DateTime.utc(now.year, now.month, now.day + inDays, 12),
    endDate: DateTime.utc(now.year, now.month, now.day + inDays + 1, 12),
    categories: const [TournamentGenderCat.m],
    format: TournamentFormat.dupla,
    priceLabel: r'R$ 100',
    priceValue: 100,
    spotsLeft: spotsLeft,
    spotsTotal: 32,
    status: status,
    featured: false,
    enrolledCount: 0,
    liveMatchesNow: 0,
    sport: sport,
  );
}

HomeBanner shelfNews(String id, {String title = 'Bora Jogar chegou'}) =>
    HomeBanner(
      id: id,
      format: HomeBannerFormat.carousel,
      title: title,
      description: 'Ache parceiro para jogar hoje mesmo, perto de você.',
      ctaLabel: 'Abrir',
      destination: HomeBannerDestination.boraJogar,
      audience: HomeBannerAudience.all,
      dismissible: true,
    );

BlogPost shelfPost(String id, {String title = 'Como ler o vento no saque'}) =>
    BlogPost(id: id, title: title, categoryKey: 'dicas', readMinutes: 4);

BirthdayGift shelfGift() => BirthdayGift(
  id: '2026',
  year: 2026,
  status: BirthdayGiftStatus.sent,
  birthday: DateTime(2026, 12, 28),
  title: 'Feliz aniversário!',
  body: '',
  coupon: BirthdayCoupon(
    code: 'X',
    percent: 15,
    minOrderCents: null,
    expiresOn: DateTime(2027, 1, 7),
  ),
  openedAt: null,
);

/// O que existe para o atleta do teste. Vazio, a prateleira some.
class ShelfScenario {
  ShelfScenario({
    this.matches = const {},
    this.tournaments = const [],
    this.tournamentStream,
    this.leagueStream,
    this.gift,
    this.recapYear,
    this.showsPlus = false,
    List<HomeBanner> news = const [],
    this.posts = const [],
    this.trainingBadge = 0,
    this.squad = MySquad.none,
  }) : news = FakeNewsRepository(news);

  /// Tudo de uma vez, para as capturas.
  factory ShelfScenario.full() => ShelfScenario(
    matches: {
      'live': shelfMatchCard('live'),
      'next': shelfMatchCard(
        'next',
        live: false,
        time: DateTime.now().add(const Duration(days: 1)),
        teamA: 'Caio / Duda',
        teamB: 'Téo / Guga',
      ),
    },
    tournaments: [
      shelfTournament('open'),
      shelfTournament(
        'copa',
        name: 'Copa Litoral',
        status: TournamentListingStatus.live,
        inDays: 0,
      ),
      shelfTournament(
        'desafio',
        name: 'Desafio de Duplas do Litoral',
        inDays: 40,
        spotsLeft: 3,
        sport: 'beachTennis',
      ),
    ],
    gift: shelfGift(),
    recapYear: 2026,
    showsPlus: true,
    news: [
      shelfNews('n1'),
      shelfNews('n2', title: 'Palpites agora valem pontos na liga'),
    ],
    posts: [
      shelfPost('p1'),
      shelfPost('p2', title: 'Cinco treinos curtos para voltar bem das férias'),
    ],
    trainingBadge: 2,
  );

  final Map<String, TournamentMatchCardViewModel> matches;
  final List<DiscoveryTournament> tournaments;
  final Stream<List<DiscoveryTournament>> Function()? tournamentStream;
  final Stream<List<DiscoveryLeague>> Function()? leagueStream;
  final BirthdayGift? gift;
  final int? recapYear;
  final bool showsPlus;
  final FakeNewsRepository news;
  final List<BlogPost> posts;
  final int trainingBadge;
  final MySquad squad;
  final analytics = RecordingAnalytics();

  /// À parte porque os primeiros passos da pilha leem o mesmo catálogo.
  List<Override> get catalogOverrides => [
    discoveryTournamentsProvider.overrideWith(
      (ref) => tournamentStream?.call() ?? Stream.value(tournaments),
    ),
  ];

  List<Override> get overrides => [
    authProvider.overrideWith((ref) => Stream.value(MockUser(uid: 'u1'))),
    athleteProfileProvider.overrideWith((ref) => Stream.value(null)),
    analyticsServiceProvider.overrideWithValue(analytics),
    followedMatchesProvider.overrideWith(
      (ref) => Stream.value([for (final id in matches.keys) shelfFollow(id)]),
    ),
    organizerMatchCardsByIdProvider.overrideWith(
      (ref, id) => Stream.value(matches),
    ),
    ...catalogOverrides,
    discoveryLeaguesProvider.overrideWith(
      (ref) => leagueStream?.call() ?? Stream.value(const []),
    ),
    activeBirthdayGiftProvider.overrideWithValue(gift),
    birthdayGiftClockProvider.overrideWithValue(() => DateTime(2026, 12, 28)),
    yearRecapActiveYearProvider.overrideWithValue(recapYear),
    athletePlusCardVisibleProvider.overrideWithValue(showsPlus),
    homeBannersRepositoryProvider.overrideWithValue(news),
    appNewsProvider.overrideWithValue(null),
    blogHomePostsProvider.overrideWith((ref) => Stream.value(posts)),
    athleteTrainingNewFeedbackCountProvider.overrideWithValue(trainingBadge),
    squadEntryProvider.overrideWithValue(squad),
  ];
}

/// Altura da barra de abas no aparelho (cápsula mais área segura).
const double shelfTabBarHeight = 100;

void setShelfSurface(
  WidgetTester tester, {
  Size size = const Size(390, 844),
  double textScale = 1,
  bool reducesMotion = false,
}) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  const insets = FakeViewPadding(top: 50, bottom: 34);
  tester.view.padding = insets;
  tester.view.viewPadding = insets;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  if (reducesMotion) {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  }
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

/// A página como o integrador deve montar: véu, prateleira, doca e, por cima
/// de tudo, a barra de abas.
class ShelfTestPage extends StatelessWidget {
  const ShelfTestPage({
    super.key,
    required this.controller,
    this.hideNews = false,
    this.onReserveTap,
    this.onPileTap,
  });

  final HomePileShelfController controller;
  final bool hideNews;
  final VoidCallback? onReserveTap;
  final VoidCallback? onPileTap;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            key: const Key('pile'),
            behavior: HitTestBehavior.opaque,
            onTap: onPileTap,
          ),
        ),
        Positioned.fill(child: HomePileShelfScrim(controller: controller)),
        Positioned.fill(
          child: HomePileShelf(controller: controller, hideNews: hideNews),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: HomePileShelfMetrics.dockBottom(shelfTabBarHeight),
          child: HomePileDock(onReserveTap: onReserveTap ?? () {}),
        ),
        Positioned(
          left: 16,
          right: 16,
          bottom: 30,
          height: shelfTabBarHeight - 30,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(35),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

/// As rotas de destino mostram só o próprio nome e os parâmetros.
GoRouter shelfRouter(Widget home) {
  GoRoute stub(String path, String name) => GoRoute(
    path: path,
    name: name,
    builder: (_, state) => Text(
      [name, ...state.pathParameters.values].join(' '),
      textDirection: TextDirection.ltr,
    ),
  );
  return GoRouter(
    routes: [
      GoRoute(path: '/', builder: (_, _) => home),
      stub(AppRoutes.athleteRanking, AppRouteNames.athleteRanking),
      stub(AppRoutes.athleteTrainings, AppRouteNames.athleteTrainings),
      stub(AppRoutes.myTournaments, AppRouteNames.myTournaments),
      stub(AppRoutes.squad, AppRouteNames.squad),
      stub(AppRoutes.friendlyMatchHub, AppRouteNames.friendlyMatchHub),
      stub(AppRoutes.squadInvite, AppRouteNames.squadInvite),
      stub(AppRoutes.tournamentDetail, AppRouteNames.tournamentDetail),
      stub(AppRoutes.athleteMatchDetail, AppRouteNames.athleteMatchDetail),
      stub(
        AppRoutes.tournamentDiscoveryList,
        AppRouteNames.tournamentDiscoveryList,
      ),
    ],
  );
}

Future<HomePileShelfController> pumpShelf(
  WidgetTester tester,
  ShelfScenario scenario, {
  Brightness brightness = Brightness.dark,
  bool hideNews = false,
  VoidCallback? onReserveTap,
  VoidCallback? onPileTap,
}) async {
  final anchor = Object();
  AppToastDock.instance.report(anchor, shelfTabBarHeight);
  addTearDown(() => AppToastDock.instance.report(anchor, null));
  final controller = HomePileShelfController();
  addTearDown(controller.dispose);
  final router = shelfRouter(
    ShelfTestPage(
      controller: controller,
      hideNews: hideNews,
      onReserveTap: onReserveTap,
      onPileTap: onPileTap,
    ),
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: scenario.overrides,
      child: MaterialApp.router(
        debugShowCheckedModeBanner: false,
        theme: brightness == Brightness.dark ? AppTheme.dark : AppTheme.light,
        builder: (_, app) => AppTextScale(child: app ?? const SizedBox()),
        routerConfig: router,
      ),
    ),
  );
  // Sessão, listas e marcas: um quadro por stream.
  for (var i = 0; i < 5; i++) {
    await tester.pump();
  }
  return controller;
}

/// Grava a tela em `$HOME_PILE_SHOTS/<name>.png`.
Future<void> saveShelfShot(WidgetTester tester, String name) async {
  final dir = shelfShotsDir;
  if (dir == null) return;
  await tester.runAsync(() async {
    for (final element in find.byType(Image).evaluate()) {
      await precacheImage((element.widget as Image).image, element);
    }
  });
  await tester.pumpAndSettle();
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
