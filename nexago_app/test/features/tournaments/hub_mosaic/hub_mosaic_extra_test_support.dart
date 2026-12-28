import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile_providers.dart';
import 'package:nexago_app/features/benefits_club/application/benefits_club_providers.dart';
import 'package:nexago_app/features/benefits_club/domain/partner.dart';
import 'package:nexago_app/features/blog/application/blog_providers.dart';
import 'package:nexago_app/features/blog/domain/blog_post.dart';
import 'package:nexago_app/features/ladder/application/ladder_providers.dart';
import 'package:nexago_app/features/ladder/domain/ladder.dart';
import 'package:nexago_app/features/ladder/domain/ladder_ranking.dart';
import 'package:nexago_app/features/raffle/application/raffle_providers.dart';
import 'package:nexago_app/features/raffle/domain/raffle.dart';
import 'package:nexago_app/features/tournaments/domain/compete_hub_models.dart';
import 'package:nexago_app/features/tournaments/domain/compete_hub_providers.dart';
import 'package:nexago_app/features/tournaments/domain/team_discover_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_team.dart';

import '../../benefits_club/support/benefits_club_fakes.dart';

/// Meia largura e largura inteira das peças numa tela de 390 pt.
const double halfTileWidth = 173;
const double wideTileWidth = 358;

CompeteHubAthletePreview athletePreview(
  String initials,
  int color, {
  bool online = false,
  String? avatarUrl,
}) =>
    CompeteHubAthletePreview(
      userId: 'id-$initials',
      name: 'Atleta $initials',
      categoryLabel: '',
      initials: initials,
      avatarColor: Color(color),
      avatarUrl: avatarUrl,
      isOnline: online,
    );

final List<CompeteHubAthletePreview> fiveAthletes = [
  athletePreview('TN', 0xFF2BA57A),
  athletePreview('CD', 0xFFE0568A, online: true),
  athletePreview('RL', 0xFF8E6BE8),
  athletePreview('DF', 0xFF3E8BFF, online: true),
  athletePreview('LP', 0xFFD9822B),
];

AthleteProfile profileOf(
  String id,
  String name, {
  String sport = 'Vôlei de praia',
  String level = '',
}) =>
    AthleteProfile(
      id: id,
      name: name,
      sport: sport,
      level: level,
      city: 'Porto Alegre',
    );

TeamDiscoverEntry teamEntry(
  String id, {
  AthleteProfile? player1,
  AthleteProfile? player2,
  String? name,
  bool solo = false,
}) =>
    TeamDiscoverEntry(
      teamId: id,
      team: TournamentTeam(
        id: id,
        player1Id: player1?.id ?? '$id-1',
        player2Id: solo ? (player1?.id ?? '$id-1') : (player2?.id ?? '$id-2'),
        teamName: name,
      ),
      player1: player1,
      player2: player2,
    );

final List<TeamDiscoverEntry> twoTeams = [
  teamEntry(
    't1',
    name: 'Saque e Areia',
    player1: profileOf('a', 'Nina Prates'),
    player2: profileOf('b', 'Carol Dias'),
  ),
  teamEntry(
    't2',
    name: 'Smash Sul',
    player1: profileOf('cc', 'Duda Farias', sport: 'Beach tennis'),
    player2: profileOf('dd', 'Leo Pires', sport: 'Beach tennis'),
  ),
];

const BlogPost latestPost = BlogPost(
  id: 'post-1',
  title: 'Cinco erros de saque que travam a sua evolução',
  categoryKey: 'treino',
);

MyLadder myLadder(
  String id,
  String name, {
  int? position,
  int round = 3,
  String status = 'running',
}) =>
    MyLadder(
      ladder: Ladder.fromMap(id, {
        'name': name,
        'sport': 'padel',
        'status': status,
        'currentRound': round,
        'firstRoundStartsOn': '2027-02-01',
      }),
      entry: LadderEntry.fromMap('eu', {
        'status': 'active',
        'position': position,
        'name': 'Eu',
      }),
    );

Raffle openRaffle(String id, String title, {String mode = 'everyone'}) =>
    Raffle.fromMap(id, {'title': title, 'status': 'open', 'entryMode': mode});

const Partner sponsorPartner = Partner(id: 'p1', name: 'Areia Sports');

/// Tira as peças do Firebase; cada teste troca só o que importa para ele.
List<Override> hubPeopleOverrides({
  Future<List<CompeteHubAthletePreview>> Function()? athletes,
  Future<List<TeamDiscoverEntry>> Function()? teams,
  Stream<List<BlogPost>> Function()? posts,
  AthleteProfile? viewer,
  List<MyLadder> ladders = const [],
  AsyncValue<List<MyLadder>>? laddersState,
  List<Raffle> raffles = const [],
  bool benefitsVisible = false,
  Partner? sponsor,
  FakeBenefitsClubService? benefitsService,
}) =>
    [
      competeHubAthletesPreviewProvider
          .overrideWith((ref) => athletes?.call() ?? Future.value(const [])),
      competeHubTeamDiscoverPreviewProvider
          .overrideWith((ref) => teams?.call() ?? Future.value(const [])),
      blogHomePostsProvider
          .overrideWith((ref) => posts?.call() ?? Stream.value(const [])),
      blogTaxonomyProvider.overrideWithValue(BlogTaxonomy.defaults),
      athleteProfileProvider.overrideWith((ref) => Stream.value(viewer)),
      myLaddersProvider.overrideWithValue(laddersState ?? AsyncData(ladders)),
      openRafflesProvider.overrideWithValue(raffles),
      benefitsHubCardVisibleProvider.overrideWithValue(benefitsVisible),
      benefitsHubSponsorProvider.overrideWithValue(sponsor),
      benefitsClubServiceProvider
          .overrideWithValue(benefitsService ?? FakeBenefitsClubService()),
    ];

/// Rotas de destino das peças: cada uma escreve o próprio nome e o que veio
/// no endereço.
GoRouter hubPeopleRouter(
  Widget home, {
  Map<String, WidgetBuilder> pages = const {},
}) {
  GoRoute route(String path, String name) => GoRoute(
        path: path,
        name: name,
        // Assíncrono como o `redirect` do app: o filtro tem de sobreviver.
        redirect: (_, _) async {
          await Future<void>.delayed(const Duration(milliseconds: 40));
          return null;
        },
        builder: (context, state) =>
            pages[name]?.call(context) ??
            Scaffold(
              body: Text(
                ['ROTA', name, ...state.pathParameters.values].join(':') +
                    (state.uri.hasQuery ? '?${state.uri.query}' : ''),
              ),
            ),
      );
  return GoRouter(
    routes: [
      GoRoute(path: '/', builder: (_, _) => Scaffold(body: home)),
      route(AppRoutes.athleteDiscover, AppRouteNames.athleteDiscover),
      route(AppRoutes.teamDiscover, AppRouteNames.teamDiscover),
      route(AppRoutes.athleteRanking, AppRouteNames.athleteRanking),
      route(AppRoutes.classDirectory, AppRouteNames.classDirectory),
      route(AppRoutes.blog, AppRouteNames.blog),
      route(AppRoutes.blogSaved, AppRouteNames.blogSaved),
      route(AppRoutes.blogPost, AppRouteNames.blogPost),
      route(AppRoutes.organizersDirectory, AppRouteNames.organizersDirectory),
      route(AppRoutes.ladders, AppRouteNames.ladders),
      route(AppRoutes.ladderDetail, AppRouteNames.ladderDetail),
      route(AppRoutes.raffles, AppRouteNames.raffles),
      route(AppRoutes.raffleDetail, AppRouteNames.raffleDetail),
      route(AppRoutes.benefitsClub, AppRouteNames.benefitsClub),
      route(AppRoutes.benefitsMine, AppRouteNames.benefitsMine),
      route(AppRoutes.benefitsSearch, AppRouteNames.benefitsSearch),
    ],
  );
}

/// Monta [tile] na largura real, no meio da tela, com as rotas de destino.
Future<ProviderContainer> pumpHubTile(
  WidgetTester tester,
  Widget tile, {
  required List<Override> overrides,
  double width = halfTileWidth,
  Brightness brightness = Brightness.dark,
  double textScale = 1,
  Map<String, WidgetBuilder> pages = const {},
}) async {
  final router = hubPeopleRouter(
    Center(child: SizedBox(width: width, child: tile)),
    pages: pages,
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides,
      child: MaterialApp.router(
        theme: brightness == Brightness.dark ? AppTheme.dark : AppTheme.light,
        routerConfig: router,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child ?? const SizedBox.shrink(),
        ),
      ),
    ),
  );
  for (var i = 0; i < 4; i++) {
    await tester.pump();
  }
  return ProviderScope.containerOf(tester.element(find.byWidget(tile)));
}

/// Abre o menu pelo "⋯" e toca na linha [label].
Future<void> tapShortcut(
  WidgetTester tester, {
  required String tile,
  required String label,
}) async {
  await openShortcuts(tester, tile);
  await tester.tap(find.text(label));
  await tester.pumpAndSettle();
}

Future<void> openShortcuts(WidgetTester tester, String tile) async {
  await tester.tap(find.bySemanticsLabel('Atalhos de $tile'));
  await tester.pumpAndSettle();
}

/// Contraste WCAG entre [text] e [background].
double contrastOf(Color text, Color background) {
  final a = text.computeLuminance() + 0.05;
  final b = background.computeLuminance() + 0.05;
  return a > b ? a / b : b / a;
}

/// A cor com que [text] foi pintado (o `Text` achado na tela).
Color textColorOf(WidgetTester tester, String text) {
  final color = tester.widget<Text>(find.text(text)).style?.color;
  if (color == null) fail('"$text" sem cor');
  return color;
}
