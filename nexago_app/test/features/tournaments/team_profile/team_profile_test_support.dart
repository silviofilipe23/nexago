import 'dart:async';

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
import 'package:nexago_app/features/athlete/domain/athlete_profile.dart';
import 'package:nexago_app/features/athlete/domain/athlete_public_profile_models.dart';
import 'package:nexago_app/features/athlete/domain/athlete_public_profile_providers.dart';
import 'package:nexago_app/features/tournaments/data/team_follow_service.dart';
import 'package:nexago_app/features/tournaments/domain/team_discover_models.dart';
import 'package:nexago_app/features/tournaments/domain/team_follow_providers.dart';
import 'package:nexago_app/features/tournaments/domain/team_profile/team_public_profile_models.dart';
import 'package:nexago_app/features/tournaments/domain/team_profile/team_public_profile_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_status.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_team.dart';
import 'package:nexago_app/features/tournaments/presentation/team_profile/team_public_profile_page.dart';
import 'package:nexago_app/features/tournaments/presentation/team_profile/widgets/team_profile_sheet_controller.dart';
import 'package:nexago_app/features/tournaments/presentation/team_profile/widgets/team_profile_stage.dart';

const testTeamId = 'team-1';

/// Datas em português (o `main` do app faz o mesmo) e as fontes reais: a fonte de teste é bem mais larga e
/// acusaria estouro que não existe no aparelho. Chamar no `setUpAll`.
Future<void> setUpTeamProfileTests() async {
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
void useTeamProfileScreen(
  WidgetTester tester, {
  Size size = const Size(390, 844),
  double top = 50,
  double bottom = 34,
  double textScale = 1,
}) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  final insets = FakeViewPadding(top: top, bottom: bottom);
  tester.view.padding = insets;
  tester.view.viewPadding = insets;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

AthleteProfile testAthlete(
  String id,
  String name, {
  int? age = 28,
  String? gender = 'masculino',
  String? category = 'Avançado',
  String? avatarUrl,
  String? sportCode = 'VOLEI_PRAIA',
}) => AthleteProfile(
  id: id,
  name: name,
  sport: 'Vôlei de praia',
  level: 'INICIANTE',
  city: 'Brasília',
  state: 'DF',
  gender: gender,
  category: category,
  avatarUrl: avatarUrl,
  primarySportFirestoreId: sportCode,
  birthDate: age == null ? null : '01/01/${DateTime.now().year - age}',
);

TeamPublicProfile testTeam({
  required List<AthleteProfile> athletes,
  String? name,
  int? rank,
  int points = 0,
  bool isMine = false,
  bool lookingForPartner = false,
  DateTime? createdAt,
  String? tournamentSport,
}) {
  final uids = [for (final athlete in athletes) athlete.id];
  return TeamPublicProfile(
    team: TournamentTeam(
      id: testTeamId,
      player1Id: uids.first,
      player2Id: lookingForPartner ? uids.first : uids[1],
      memberUids: uids,
      teamSize: uids.length > 2 ? uids.length : null,
      captainUid: uids.first,
      teamName: name,
      createdAt: createdAt,
    ),
    members: [
      for (final athlete in athletes)
        TeamMemberEntry(
          uid: athlete.id,
          profile: athlete,
          isCaptain: athlete.id == uids.first,
        ),
    ],
    ranking: TeamDiscoverRankingSnapshot(rank: rank, points: points),
    isCurrentUserTeam: isMine,
    tournamentSport: tournamentSport,
  );
}

/// A dupla do desenho, vista por um visitante.
TeamPublicProfile duoProfile({String name = 'Caio/Renan', int? rank = 2}) =>
    testTeam(
      name: name,
      rank: rank,
      points: rank == null ? 0 : 1840,
      createdAt: DateTime(2025, 3, 10),
      athletes: [
        testAthlete('caio', 'Caio Monteiro'),
        testAthlete('renan', 'Renan Diniz'),
      ],
    );

/// O quarteto do desenho, equipe de quem olha.
TeamPublicProfile squadProfile({bool isMine = true}) => testTeam(
  name: 'Areia Quente',
  rank: 7,
  points: 920,
  isMine: isMine,
  createdAt: DateTime(2026, 1, 10),
  athletes: [
    testAthlete('diego', 'Diego Farias', category: 'Intermediário'),
    testAthlete('bianca', 'Bianca Torres', gender: 'feminino'),
    testAthlete('lucas', 'Lucas Prado', age: 20),
    testAthlete('marina', 'Marina Costa', age: 40, gender: 'feminino'),
  ],
);

const _individualRanks = {
  'caio': 4,
  'renan': 9,
  'diego': 12,
  'bianca': 18,
  'lucas': 31,
};

var _nextMatch = 0;

/// Um jogo encerrado. [hour] ordena os do mesmo dia.
TournamentMatch testMatch({
  required bool won,
  required DateTime day,
  int hour = 12,
  String tournamentId = '',
  String opponentId = '',
  String type = 'Group',
}) => TournamentMatch(
  id: 'm${_nextMatch++}',
  tournamentId: tournamentId,
  categoryId: 'cat',
  round: 1,
  matchType: type,
  poolId: 'A',
  teamAId: testTeamId,
  teamBId: opponentId,
  status: TournamentMatchStatus.completed,
  resultA: '',
  resultB: '',
  isGroupMatch: type == 'Group',
  matchNumber: 1,
  winnerId: won ? testTeamId : (opponentId.isEmpty ? 'outros' : opponentId),
  matchEndedAt: nexagoEventDateTime(
    year: day.year,
    month: day.month,
    day: day.day,
    hour: hour,
  ),
  courtName: _courts[tournamentId],
);

final _courts = <String, String>{};

/// Uma campanha do desenho: vitórias contra [beaten] e derrotas para [lostTo]
/// (id vazio = adversário que não entra em Confrontos). A última partida é a
/// que decide a campanha.
List<TournamentMatch> _campaign(
  String id, {
  required DateTime day,
  required String court,
  required List<String> beaten,
  List<String> lostTo = const [],
  required String decidedIn,
  int lossHour = 9,
}) {
  _courts[id] = court;
  final champion = lostTo.isEmpty || decidedIn == 'title';
  return [
    for (final (i, opponent) in beaten.indexed)
      testMatch(
        won: true,
        day: day,
        hour: 20 - 2 * i,
        tournamentId: id,
        opponentId: opponent,
        type: champion && i == 0 ? 'Final' : 'Group',
      ),
    for (final (i, opponent) in lostTo.indexed)
      testMatch(
        won: false,
        day: day,
        hour: lossHour - i,
        tournamentId: id,
        opponentId: opponent,
        type: champion || i > 0 ? 'Group' : decidedIn,
      ),
  ];
}

/// Os números do desenho: 34 jogos, 25V · 9D, três títulos. Uma derrota sem
/// torneio entra no dia 13/12 para a sequência ser V V V D V.
TeamMatchHistoryBundle duoHistory() => TeamMatchHistoryBundle(
  matches: [
    testMatch(won: false, day: DateTime(2026, 12, 13), hour: 15),
    ..._campaign(
      't1',
      day: DateTime(2026, 12, 13),
      court: 'Quadra Sol',
      beaten: ['leo', 'leo', 'leo', '', ''],
      decidedIn: 'title',
    ),
    ..._campaign(
      't2',
      day: DateTime(2026, 11, 22),
      court: 'Quadra Beira Lago',
      beaten: ['bruno', '', '', ''],
      lostTo: ['leo'],
      decidedIn: 'Final',
    ),
    ..._campaign(
      't3',
      day: DateTime(2026, 10, 18),
      court: 'Quadra Cerrado',
      beaten: ['guto', 'guto', 'guto'],
      lostTo: ['bruno', 'bruno'],
      decidedIn: 'Semi-Final',
    ),
    ..._campaign(
      't4',
      day: DateTime(2026, 8, 16),
      court: 'Quadra Sol',
      beaten: ['dani', '', '', '', ''],
      decidedIn: 'title',
    ),
    ..._campaign(
      't5',
      day: DateTime(2026, 6, 14),
      court: 'Quadra Beira Lago',
      beaten: ['igor', 'igor'],
      lostTo: ['dani', ''],
      decidedIn: 'Quarter-Final',
    ),
    ..._campaign(
      't6',
      day: DateTime(2026, 4, 12),
      court: 'Quadra Sol',
      beaten: ['', '', '', ''],
      lostTo: ['alex'],
      decidedIn: 'title',
    ),
    ..._campaign(
      't7',
      day: DateTime(2025, 5, 18),
      court: 'Quadra Cerrado',
      beaten: ['', ''],
      lostTo: ['', ''],
      decidedIn: 'Round of 16',
    ),
  ],
  tournamentNames: const {
    't1': 'Circuito Cerrado · Etapa Final',
    't2': 'Open de Verão nexaGO',
    't3': 'Copa do Lago',
    't4': 'Circuito Cerrado · 3ª Etapa',
    't5': 'Desafio das Arenas',
    't6': 'Circuito Cerrado · 1ª Etapa',
    't7': 'Torneio de Abertura',
  },
  teamDisplayNames: const {
    'leo': 'Léo/Thiago',
    'bruno': 'Bruno/Vini',
    'guto': 'Guto/Samuel',
    'dani': 'Dani/Murilo',
    'igor': 'Igor/Pedro H.',
    'alex': 'Alex/Nando',
  },
);

/// 18 jogos, 11V · 7D, um título.
TeamMatchHistoryBundle squadHistory() => TeamMatchHistoryBundle(
  matches: [
    ..._campaign(
      's1',
      day: DateTime(2026, 12, 12),
      court: 'Quadra Sol',
      beaten: ['mare', 'mare', '', ''],
      lostTo: ['mare'],
      lossHour: 17,
      decidedIn: 'title',
    ),
    ..._campaign(
      's2',
      day: DateTime(2026, 11, 21),
      court: 'Quadra Beira Lago',
      beaten: ['pe', ''],
      lostTo: ['pe', 'pe'],
      decidedIn: 'Quarter-Final',
    ),
    ..._campaign(
      's3',
      day: DateTime(2026, 10, 17),
      court: 'Quadra Cerrado',
      beaten: ['saque', 'saque', ''],
      lostTo: ['', ''],
      decidedIn: 'Semi-Final',
    ),
    ..._campaign(
      's4',
      day: DateTime(2026, 7, 11),
      court: 'Quadra Sol',
      beaten: ['rede', ''],
      lostTo: ['bloqueio', 'bloqueio'],
      decidedIn: 'Quarter-Final',
    ),
  ],
  tournamentNames: const {
    's1': 'Liga Mista do Cerrado · Final',
    's2': 'Open de Verão nexaGO',
    's3': 'Copa do Lago',
    's4': 'Festival 4x4',
  },
  teamDisplayNames: const {
    'mare': 'Maré Alta',
    'pe': 'Pé na Areia',
    'saque': 'Saque Viagem',
    'bloqueio': 'Bloqueio Duplo',
    'rede': 'Rede Furada',
  },
);

/// Guarda o que o botão pediu, sem Firestore.
class FakeTeamFollowService implements TeamFollowService {
  final List<bool> calls = [];
  bool fails = false;

  @override
  Future<void> setTeamFollowing({
    required String followerId,
    required TournamentTeam team,
    required bool follow,
  }) async {
    calls.add(follow);
    if (fails) throw Exception('sem rede');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

// Uma instância só: tema recriado a cada `pumpWidget` anima a troca de tema.
final _darkTheme = AppTheme.dark;
final _lightTheme = AppTheme.light;

/// A página inteira, com rotas de mentira para o que ela abre.
class TeamProfileHarness {
  TeamProfileHarness(this.tester);

  final WidgetTester tester;
  final follow = FakeTeamFollowService();

  /// Atletas cujo perfil foi aberto.
  final List<String?> openedAthletes = [];
  int profileLoads = 0;

  Future<void> open({
    required TeamPublicProfile profile,
    TeamMatchHistoryBundle history = const TeamMatchHistoryBundle(),
    Future<TeamMatchHistoryBundle> Function()? loadHistory,
    bool isFollowing = false,
    bool reduceMotion = false,
    Brightness brightness = Brightness.dark,
  }) async {
    final router = GoRouter(
      initialLocation: '/lista/equipe',
      routes: [
        GoRoute(
          path: '/lista',
          builder: (_, _) => const Scaffold(body: Text('lista')),
          routes: [
            GoRoute(
              path: 'equipe',
              builder: (_, _) =>
                  const TeamPublicProfilePage(teamId: testTeamId),
            ),
          ],
        ),
        GoRoute(
          path: '/atleta',
          name: AppRouteNames.athleteProfile,
          builder: (_, state) {
            openedAthletes.add(state.uri.queryParameters['userId']);
            return const Scaffold(body: Text('perfil do atleta'));
          },
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authProvider.overrideWith(
            (ref) => Stream.value(MockUser(uid: 'visitante')),
          ),
          teamFollowServiceProvider.overrideWithValue(follow),
          teamPublicProfileProvider(testTeamId).overrideWith((ref) async {
            profileLoads++;
            return profile;
          }),
          teamMatchHistoryProvider(
            testTeamId,
          ).overrideWith((ref) => loadHistory?.call() ?? Future.value(history)),
          teamIsFollowedProvider(testTeamId).overrideWith((ref) {
            // Como no app: é este provider que mantém a sessão carregada.
            ref.watch(authProvider);
            return Stream.value(isFollowing);
          }),
          for (final member in profile.members)
            athletePublicRankingProvider(member.uid).overrideWith(
              (ref) async => AthletePublicRankingSnapshot(
                rank: _individualRanks[member.uid],
              ),
            ),
        ],
        child: MaterialApp.router(
          debugShowCheckedModeBanner: false,
          theme: brightness == Brightness.dark ? _darkTheme : _lightTheme,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(disableAnimations: reduceMotion),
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

  TeamProfileSheetController get sheet =>
      tester.widget<TeamProfileStage>(find.byType(TeamProfileStage)).sheet;

  Future<void> expand() async {
    sheet.toggle();
    await settle();
  }

  Future<void> tapTab(String label) async {
    await tester.tap(find.bySemanticsLabel(label).first);
    await settle();
  }
}
