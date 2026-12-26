import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart' show User;
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/core/auth/auth_providers.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_text_scaler.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/core/time/nexago_event_timezone.dart';
import 'package:nexago_app/features/arenas/domain/booking_result.dart';
import 'package:nexago_app/features/arenas/domain/booking_result_record.dart';
import 'package:nexago_app/features/arenas/domain/booking_result_record_providers.dart';
import 'package:nexago_app/features/athlete/data/athlete_follow_service.dart';
import 'package:nexago_app/features/athlete/domain/athlete_follow_providers.dart';
import 'package:nexago_app/features/athlete/domain/athlete_podiums.dart';
import 'package:nexago_app/features/athlete/domain/athlete_privacy_preferences.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile_providers.dart';
import 'package:nexago_app/features/athlete/domain/athlete_public_profile_models.dart';
import 'package:nexago_app/features/athlete/domain/athlete_public_profile_providers.dart';
import 'package:nexago_app/features/athlete/domain/gamification_models.dart';
import 'package:nexago_app/features/athlete/domain/gamification_providers.dart';
import 'package:nexago_app/features/athlete/domain/match_history/athlete_match_history_models.dart';
import 'package:nexago_app/features/athlete/domain/sand_rank/sand_rank_models.dart';
import 'package:nexago_app/features/athlete/domain/sand_rank/sand_rank_providers.dart';
import 'package:nexago_app/features/athlete/presentation/public_profile/athlete_public_profile_page.dart';
import 'package:nexago_app/features/athlete/presentation/public_profile/widgets/public_profile_sheet_controller.dart';
import 'package:nexago_app/features/athlete/presentation/public_profile/widgets/public_profile_stage.dart';
import 'package:nexago_app/features/tournament_voting/application/tournament_voting_providers.dart';
import 'package:nexago_app/features/tournament_voting/domain/tournament_voting.dart';

import '../../arenas/fake_booking_result_repository.dart' show savedResult;

const testAthleteId = 'rafael';

/// A temporada dos dados é a corrente: a tela lê o ano do relógio.
final testYear = DateTime.now().year;

/// Datas em português (o `main` do app faz o mesmo) e as fontes reais: a fonte
/// de teste é bem mais larga e acusaria estouro que não existe no aparelho.
/// Chamar no `setUpAll`.
Future<void> setUpPublicProfileTests() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('pt_BR');
  final sora = FontLoader('Sora')
    ..addFont(rootBundle.load('assets/fonts/Sora/Sora-Variable.ttf'));
  final mono = FontLoader('JetBrains Mono');
  for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
    mono.addFont(
      rootBundle.load('assets/fonts/JetBrainsMono/JetBrainsMono-$weight.ttf'),
    );
  }
  final icons = FontLoader('MaterialIcons')
    ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
  await Future.wait([sora.load(), mono.load(), icons.load()]);
}

/// Tela com áreas seguras de iPhone. Com 50 em cima, a barra começa em 54, como
/// no desenho.
void usePublicProfileScreen(
  WidgetTester tester, {
  Size size = const Size(390, 844),
  double textScale = 1,
}) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  final insets = FakeViewPadding(top: 50, bottom: 34);
  tester.view.padding = insets;
  tester.view.viewPadding = insets;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

/// O atleta do desenho.
AthleteProfile testProfile({
  String name = 'Rafael Monteiro',
  String? nickname = 'rafamonteiro',
  String? avatarUrl,
  String? coverPhotoUrl,
  List<String> highlights = const [],
  AthletePrivacyPreferences privacy = AthletePrivacyPreferences.defaults,
}) =>
    AthleteProfile(
      id: testAthleteId,
      name: name,
      nickname: nickname,
      sport: 'Vôlei de praia',
      level: 'AVANCADO_1',
      city: 'Porto Alegre',
      state: 'RS',
      avatarUrl: avatarUrl,
      coverPhotoUrl: coverPhotoUrl,
      highlightPhotoUrls: highlights,
      primarySportFirestoreId: 'VOLEI_PRAIA',
      secondarySportFirestoreIds: const ['BEACH_TENNIS', 'FUTEVOLEI'],
      levelsBySportFirestore: const {
        'VOLEI_PRAIA': 'AVANCADO_1',
        'BEACH_TENNIS': 'INTERMEDIARIO_2',
        'FUTEVOLEI': 'INICIANTE_2',
      },
      bio: 'Bloqueador canhoto. Treino na Arena Guaíba de terça a quinta e '
          'jogo torneio quase todo fim de semana. Procuro dupla para o '
          'circuito gaúcho 2027.',
      privacyPreferences: privacy,
    );

final testRanking = AthletePublicRankingSnapshot(
  rank: 12,
  points: 1840,
  tournamentsCount: 9,
  seasonYear: testYear,
);

const testPartners = [
  AthletePublicPartnerEntry(
    userId: 'bruno',
    name: 'Bruno Lacerda',
    initials: 'BL',
    avatarUrl: null,
    subtitle: 'Masculino',
  ),
  AthletePublicPartnerEntry(
    userId: 'thiago',
    name: 'Thiago Cardoso',
    initials: 'TC',
    avatarUrl: null,
    subtitle: 'Masculino',
  ),
  AthletePublicPartnerEntry(
    userId: 'mateus',
    name: 'Mateus Azevedo',
    initials: 'MA',
    avatarUrl: null,
    subtitle: 'Masculino',
  ),
];

AthleteMatchHistoryItem testMatch(
  String id, {
  required int month,
  required int day,
  int hour = 12,
  bool won = true,
  String competition = 'Etapa',
  String? phase,
  String? team,
  String opponent = 'Rival 1 / Rival 2',
  String score = '21-10, 21-12',
}) =>
    AthleteMatchHistoryItem(
      id: id,
      playedAt: nexagoEventDateTime(
        year: testYear,
        month: month,
        day: day,
        hour: hour,
      ),
      result: won ? AthleteMatchResult.win : AthleteMatchResult.loss,
      opponentLabel: opponent,
      competitionLabel: competition,
      scoreDisplay: score,
      teamLabel: team,
      phaseLabel: phase,
    );

/// 34 jogos na temporada, 23 vitórias, e os últimos cinco em V V D V V.
AthleteMatchHistoryBundle testHistory() => AthleteMatchHistoryBundle(
      matches: [
        testMatch(
          'open-final',
          month: 12,
          day: 20,
          hour: 16,
          competition: 'Open de Verão Guaíba',
          phase: 'Final',
          team: 'Rafael / Bruno',
          opponent: 'Dutra / Paiva',
          score: '21-18, 17-21, 15-12',
        ),
        testMatch(
          'open-semi',
          month: 12,
          day: 20,
          competition: 'Open de Verão Guaíba',
          phase: 'Semifinal',
          team: 'Rafael / Bruno',
          opponent: 'Kessler / Brum',
          score: '21-16, 21-19',
        ),
        testMatch(
          'gaucho-quartas',
          month: 12,
          day: 13,
          won: false,
          competition: 'Circuito Gaúcho · Etapa 6',
          phase: 'Quartas',
          team: 'Rafael / Thiago',
          opponent: 'Nunes / Farias',
          score: '18-21, 19-21',
        ),
        testMatch(
          'litoral-final',
          month: 11,
          day: 29,
          competition: 'Copa Litoral Norte',
          phase: 'Final',
          team: 'Rafael / Bruno',
          opponent: 'Prates / Lima',
          score: '21-17, 21-14',
        ),
        testMatch(
          'litoral-semi',
          month: 11,
          day: 28,
          competition: 'Copa Litoral Norte',
          phase: 'Semifinal',
          team: 'Rafael / Bruno',
          opponent: 'Souza / Antunes',
          score: '19-21, 21-18, 15-11',
        ),
        for (var i = 0; i < 29; i++)
          testMatch(
            'antiga-$i',
            month: 9 - i ~/ 5,
            day: 20 - i % 5,
            won: i < 19,
            competition: 'Circuito Gaúcho · Etapa ${5 - i ~/ 6}',
            phase: 'Fase de Grupos',
            team: 'Rafael / Bruno',
          ),
      ],
      tournaments: const [
        AthleteTournamentHistoryItem(
          id: 'open',
          tournamentId: 'open',
          name: 'Open de Verão Guaíba',
          venue: 'Arena Guaíba',
          periodLabel: '20 dez',
          categoryLabel: 'Avançado',
          genderLabel: 'Masculino',
          placement: 1,
          medal: TournamentPlacement.gold,
          wins: 5,
          losses: 0,
        ),
      ],
      seasonSummary: AthleteSeasonSummary(
        year: testYear,
        winRatePercent: 68,
        wins: 23,
        losses: 11,
      ),
    );

/// Pelada de [teams] times em que o atleta termina em [position]: perde de quem
/// ficou à frente e ganha do resto.
SavedBookingResult testPelada(
  String id, {
  required int month,
  required int day,
  required int position,
  int teams = 8,
  String arena = 'Arena Guaíba',
}) {
  final place = [
    for (var i = 0; i < teams; i++)
      if (i == 0) position else i < position ? i : i + 1,
  ];
  return savedResult(
    bookingId: id,
    arenaName: arena,
    status: BookingResultStatus.confirmed,
    dateKey: '$testYear-${'$month'.padLeft(2, '0')}-${'$day'.padLeft(2, '0')}',
    result: BookingResult(
      teams: [
        for (var i = 0; i < teams; i++)
          ResultTeam(
            id: i,
            players: [
              ResultPlayer(
                id: i == 0 ? testAthleteId : '$id-$i',
                name: 'Atleta $i',
              ),
            ],
          ),
      ],
      games: [
        for (var a = 0; a < teams; a++)
          for (var b = a + 1; b < teams; b++)
            ResultGame(
              teamA: a,
              teamB: b,
              scoreA: place[a] < place[b] ? 21 : 15,
              scoreB: place[a] < place[b] ? 15 : 21,
            ),
      ],
    ),
  );
}

/// 23 horários no ano, 7 em primeiro.
List<SavedBookingResult> testPeladas() => [
      testPelada('p1', month: 12, day: 22, position: 1),
      testPelada('p2', month: 12, day: 18, position: 3),
      testPelada(
        'p3',
        month: 12,
        day: 11,
        position: 2,
        teams: 6,
        arena: 'Praia de Belas Beach',
      ),
      for (var i = 0; i < 20; i++)
        testPelada(
          'antiga-$i',
          month: 10 - i ~/ 5,
          day: 20 - i % 5,
          position: i < 6 ? 1 : i % 4 == 0 ? 6 : 5,
        ),
    ];

final testPodiums = [
  for (final (place, name, year, category) in [
    (1, 'Open de Verão Guaíba', testYear, 'Masculino Avançado'),
    (1, 'Copa Litoral Norte', testYear, 'Masculino Avançado'),
    (2, 'Circuito Gaúcho · Etapa 4', testYear, 'Masculino Avançado'),
    (2, 'Circuito Gaúcho · Etapa 2', testYear, 'Masculino Avançado'),
    (2, 'Aberto da Orla', testYear - 1, 'Masculino Intermediário'),
    (3, 'Torneio de Inverno POA', testYear - 1, 'Masculino Intermediário'),
  ])
    AthletePodium(
      tournamentId: name,
      tournamentName: name,
      place: place,
      year: year,
      categoryName: category,
    ),
];

final testAwards = [
  VotingAward(
    id: 'premio',
    uid: testAthleteId,
    tournamentId: 'gaucho',
    tournamentName: 'Circuito Gaúcho $testYear',
    categoryId: 'avancado',
    categoryName: '',
    awardLabel: 'Melhor bloqueio',
  ),
];

/// Guarda o que o botão pediu, sem Firestore.
class FakeAthleteFollowService implements AthleteFollowService {
  FakeAthleteFollowService({required bool isFollowing}) : _state = isFollowing;

  bool _state;
  final _changes = StreamController<bool>.broadcast();
  final List<bool> calls = [];
  bool fails = false;

  /// Segura a resposta até o teste liberar.
  Completer<void>? gate;

  @override
  Future<void> setFollowing({
    required String followerId,
    required String athleteId,
    required bool follow,
  }) async {
    calls.add(follow);
    await gate?.future;
    if (fails) throw Exception('sem rede');
    _state = follow;
    _changes.add(follow);
  }

  @override
  Stream<bool> watchIsFollowing({
    required String followerId,
    required String athleteId,
  }) async* {
    yield _state;
    yield* _changes.stream;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

// Uma instância só: tema recriado a cada `pumpWidget` anima a troca de tema.
final _darkTheme = AppTheme.dark;
final _lightTheme = AppTheme.light;

/// A página inteira, com rotas de mentira para o que ela abre.
class PublicProfileHarness {
  PublicProfileHarness(this.tester);

  final WidgetTester tester;
  late FakeAthleteFollowService follow;

  /// "rota:parâmetro" de cada tela aberta a partir do perfil.
  final List<String> opened = [];

  /// Quantas vezes cada fonte de dados foi lida.
  final Map<String, int> loads = {};

  T _load<T>(String source, T value) {
    loads.update(source, (n) => n + 1, ifAbsent: () => 1);
    return value;
  }

  Future<void> open({
    AthleteProfile? profile,
    String? viewerId = 'visitante',
    AthletePublicRankingSnapshot? ranking,
    List<AthletePublicPartnerEntry> partners = testPartners,
    AthleteMatchHistoryBundle? history,
    Future<AthleteMatchHistoryBundle> Function()? loadHistory,
    List<SavedBookingResult>? peladas,
    Stream<List<SavedBookingResult>>? peladasStream,
    List<AthletePodium>? podiums,
    List<VotingAward>? awards,
    bool hasElo = true,
    bool isFollowing = false,
    bool professorView = false,
    bool reduceMotion = false,
    Brightness brightness = Brightness.dark,
  }) async {
    follow = FakeAthleteFollowService(isFollowing: isFollowing);
    final athlete = profile ?? testProfile();
    GoRoute stub(String path, String name, String Function(GoRouterState) id) =>
        GoRoute(
          path: path,
          name: name,
          builder: (_, state) {
            opened.add('$name:${id(state)}');
            return Scaffold(appBar: AppBar(), body: Text('tela $name'));
          },
        );
    final router = GoRouter(
      initialLocation: '/lista/perfil',
      routes: [
        GoRoute(
          path: '/lista',
          builder: (_, _) => const Scaffold(body: Text('lista')),
          routes: [
            GoRoute(
              path: 'perfil',
              builder: (_, _) => AthletePublicProfilePage(
                userId: testAthleteId,
                professorView: professorView,
                onProfessorEvaluate:
                    professorView ? () => opened.add('avaliar') : null,
              ),
            ),
          ],
        ),
        stub(
          '/atleta',
          AppRouteNames.athleteProfile,
          (s) => s.uri.queryParameters['userId']!,
        ),
        stub('/editar', AppRouteNames.athleteProfileEdit, (_) => ''),
        stub(
          '/partida/:matchId',
          AppRouteNames.athleteMatchDetail,
          (s) => s.pathParameters['matchId']!,
        ),
        stub(
          '/torneio/:tournamentId',
          AppRouteNames.tournamentDetail,
          (s) => s.pathParameters['tournamentId']!,
        ),
        stub(
          '/votacao/:tournamentId/:categoryId',
          AppRouteNames.tournamentVoting,
          (s) => s.pathParameters.values.join('/'),
        ),
        stub(
          AppRoutes.athletePeladas,
          'peladas',
          (s) => s.uri.queryParameters['userId']!,
        ),
        stub(
          AppRoutes.peladaDetail,
          'pelada',
          (s) => s.pathParameters['bookingId']!,
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authProvider.overrideWith(
            (ref) => Stream<User?>.value(
              viewerId == null ? null : MockUser(uid: viewerId),
            ),
          ),
          athleteFollowServiceProvider.overrideWithValue(follow),
          athleteProfileByIdProvider.overrideWith(
            (ref, id) => Stream.value(_load('perfil', athlete)),
          ),
          userConfirmedPeladasProvider.overrideWith(
            (ref, id) => peladasStream ?? Stream.value(peladas ?? testPeladas()),
          ),
          gamificationSummaryByUserIdProvider.overrideWith(
            (ref, id) => Stream.value(_load('gamificação', GamificationSummary.initial())),
          ),
          athletePublicRankingProvider.overrideWith(
            (ref, id) async => _load('ranking', ranking ?? testRanking),
          ),
          athletePublicPartnersProvider.overrideWith(
            (ref, id) async => _load('parceiros', partners),
          ),
          athletePublicMatchHistoryProvider.overrideWith(
            (ref, id) {
              _load('partidas', null);
              return loadHistory?.call() ??
                  Future.value(history ?? testHistory());
            },
          ),
          athleteSportRanksProvider.overrideWith(
            (ref, id) async => const {'VOLEI_PRAIA': 12, 'BEACH_TENNIS': 87},
          ),
          athletePodiumsProvider.overrideWith(
            (ref, id) async => podiums ?? testPodiums,
          ),
          athleteVotingAwardsProvider.overrideWith(
            (ref, id) async => awards ?? testAwards,
          ),
          athleteFollowersCountProvider.overrideWith(
            (ref, id) => Stream.value(1200),
          ),
          athleteFollowingCountProvider.overrideWith(
            (ref, id) => Stream.value(318),
          ),
          sandRankEnabledProvider.overrideWith((ref) => Stream.value(hasElo)),
          publicSandRankByUserIdProvider.overrideWith(
            (ref, id) => Stream.value((
              rank: const PublicSandRank(
                code: 'DESAFIANTE',
                division: 2,
                trackIndex: 7,
              ),
              cosmetics: const SandRankCosmetics(frameId: 'FRAME_DESAFIANTE'),
            )),
          ),
        ],
        child: MaterialApp.router(
          debugShowCheckedModeBanner: false,
          theme: brightness == Brightness.dark ? _darkTheme : _lightTheme,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(disableAnimations: reduceMotion),
            child: AppTextScale(child: child ?? const SizedBox.shrink()),
          ),
          routerConfig: router,
        ),
      ),
    );
    await settle();
  }

  /// Sem `pumpAndSettle`: o carregamento pulsa para sempre.
  Future<void> settle([int milliseconds = 900]) async {
    for (var elapsed = 0; elapsed < milliseconds; elapsed += 50) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  PublicProfileSheetController get sheet =>
      tester.widget<PublicProfileStage>(find.byType(PublicProfileStage)).sheet;

  Future<void> toggleSheet() async {
    sheet.toggle();
    await settle();
  }

  Future<void> tapTab(String name) async {
    await tester.tap(find.byKey(Key('public-profile-tab-$name')));
    await settle();
  }

  /// Rola a folha aberta até [finder] e toca nele.
  Future<void> tapInSheet(Finder finder) async {
    await Scrollable.ensureVisible(tester.element(finder), alignment: 0.4);
    await settle(100);
    await tester.tap(finder);
    await settle();
  }
}
