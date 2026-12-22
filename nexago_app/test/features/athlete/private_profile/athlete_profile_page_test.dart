import 'dart:async';

import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/auth/auth_providers.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/core/ui/nexa_skeleton.dart';
import 'package:nexago_app/features/arenas/domain/booking_result_record_providers.dart';
import 'package:nexago_app/features/arenas/domain/my_bookings_providers.dart';
import 'package:nexago_app/features/athlete/data/gamification_service.dart';
import 'package:nexago_app/features/athlete/domain/achievements/achievement_providers.dart';
import 'package:nexago_app/features/athlete/domain/achievements/achievement_status.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile_providers.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile_stats_logic.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile_stats_providers.dart';
import 'package:nexago_app/features/athlete/domain/athlete_public_profile_models.dart';
import 'package:nexago_app/features/athlete/domain/gamification_models.dart';
import 'package:nexago_app/features/athlete/domain/gamification_providers.dart';
import 'package:nexago_app/features/athlete/domain/match_history/athlete_match_history_models.dart';
import 'package:nexago_app/features/athlete/domain/match_history/athlete_match_history_providers.dart';
import 'package:nexago_app/features/athlete/domain/profile_completion_providers.dart';
import 'package:nexago_app/features/athlete/domain/sand_rank/sand_rank_providers.dart';
import 'package:nexago_app/features/athlete/presentation/athlete_profile_page.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/athlete_profile_main_view.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/private_profile/athlete_profile_hero_cover.dart';
import 'package:nexago_app/features/ranking/domain/ranking_providers.dart';
import 'package:nexago_app/features/squad/application/squad_providers.dart';
import 'package:nexago_app/features/squad/domain/squad_models.dart';

const _profile = AthleteProfile(
  id: 'u1',
  name: 'Marina Duarte',
  sport: 'Vôlei de praia',
  level: 'Intermediário',
  city: 'Goiânia',
  state: 'GO',
  onboardingCompleted: true,
);

const _namedRoutes = [
  (AppRouteNames.athleteSportsLevels, AppRoutes.athleteSportsLevels),
  (AppRouteNames.athleteReferral, AppRoutes.athleteReferral),
  (AppRouteNames.athleteRanking, AppRoutes.athleteRanking),
];

const _shareChannel = MethodChannel('dev.fluttercommunity.plus/share');

/// Só o registro do compartilhamento; qualquer outra chamada falha o teste.
class _FakeGamificationService implements GamificationService {
  final sharedBy = <String>[];

  @override
  Future<GamificationFeedback?> onProfileShared({
    required String userId,
  }) async {
    sharedBy.add(userId);
    return null;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Folha de compartilhar falsa: responde [result] ('' = fechou sem escolher)
/// e devolve os textos recebidos.
List<String> _mockShareSheet(
  WidgetTester tester,
  FutureOr<String> Function() result,
) {
  final texts = <String>[];
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(_shareChannel, (call) async {
    texts.add((call.arguments as Map)['text'] as String);
    return result();
  });
  addTearDown(() => messenger.setMockMethodCallHandler(_shareChannel, null));
  return texts;
}

/// A página como no app: rota empilhada, com barra de status.
Future<void> _pumpPage(
  WidgetTester tester, {
  bool loading = false,
  ThemeData? theme,
  Size size = const Size(390, 2400),
  GamificationService? gamification,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final router = GoRouter(
    routes: [
      GoRoute(path: '/', builder: (_, __) => const AthleteProfilePage()),
      for (final (name, path) in _namedRoutes)
        GoRoute(
          name: name,
          path: path,
          builder: (_, state) => Scaffold(body: Text('${state.uri}')),
        ),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authProvider.overrideWith((ref) => Stream.value(MockUser(uid: 'u1'))),
        athleteProfileProvider.overrideWith(
          (ref) => loading ? const Stream.empty() : Stream.value(_profile),
        ),
        if (gamification != null)
          gamificationServiceProvider.overrideWithValue(gamification),
        myBookingsStreamProvider.overrideWith((ref) => Stream.value(const [])),
        gamificationSummaryProvider.overrideWith(
          (ref) => Stream.value(GamificationSummary.initial()),
        ),
        gamificationBadgesProvider.overrideWith(
          (ref) => Stream.value(const []),
        ),
        profileCompletionStateProvider.overrideWithValue(null),
        achievementsScreenStateProvider.overrideWithValue(
          AchievementsScreenState.empty,
        ),
        sandRankEnabledProvider.overrideWith((ref) => Stream.value(false)),
        athleteProfileStatsProvider.overrideWith(
          (ref) async => AthleteProfileStats.empty,
        ),
        athleteProfilePartnerMatchCountsProvider.overrideWith(
          (ref) async => const {},
        ),
        currentAthletePlayPartnersProvider.overrideWith(
          (ref) async => const [],
        ),
        competeHubUserRankingProvider.overrideWith((ref) async => null),
        squadEntryProvider.overrideWithValue(MySquad.none),
        bookingResultUidProvider.overrideWithValue('u1'),
        myBookingResultsProvider.overrideWith((ref) => Stream.value(const [])),
        currentAthleteMatchHistoryBundleProvider.overrideWith(
          (ref) async => const AthleteMatchHistoryBundle(
            matches: [],
            tournaments: [],
            seasonSummary: AthleteSeasonSummary(
              year: 2026,
              winRatePercent: 0,
              wins: 0,
              losses: 0,
            ),
          ),
        ),
      ],
      child: MaterialApp.router(
        theme: theme ?? AppTheme.dark,
        routerConfig: router,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(padding: const EdgeInsets.only(top: 59, bottom: 34)),
          child: child ?? const SizedBox.shrink(),
        ),
      ),
    ),
  );
  for (var i = 0; i < 4; i++) {
    await tester.pump();
  }
}

void main() {
  for (final (label, theme) in [
    ('escuro', AppTheme.dark),
    ('claro', AppTheme.light),
  ]) {
    testWidgets('esqueleto $label: capa no topo e avatar em cima dela', (
      tester,
    ) async {
      await _pumpPage(
        tester,
        loading: true,
        theme: theme,
        size: const Size(320, 568),
      );

      expect(tester.takeException(), isNull);
      expect(find.byType(AthleteProfileMainView), findsNothing);
      final cover = tester.getRect(find.byType(NexaSkeleton).first);
      expect(cover.topLeft, Offset.zero);
      expect(cover.width, 320);
      expect(cover.height, AthleteProfileHeroCover.heightFor(320));
      final avatar = tester.getRect(find.byType(NexaSkeleton).at(1));
      expect(avatar.center.dx, 160);
      expect(cover.bottom - avatar.center.dy, closeTo(30, 0.01));
    });
  }

  testWidgets('rota empilhada: capa no topo e "Voltar" à vista', (
    tester,
  ) async {
    await _pumpPage(tester);

    expect(
      tester.getTopLeft(find.byType(AthleteProfileHeroCover)),
      Offset.zero,
    );
    expect(find.byTooltip('Voltar').hitTestable(), findsOneWidget);
  });

  group('compartilhar perfil', () {
    late _FakeGamificationService service;
    setUp(() => service = _FakeGamificationService());

    testWidgets('leva o link público e registra', (tester) async {
      final texts = _mockShareSheet(tester, () => 'app.escolhido');
      await _pumpPage(tester, gamification: service);

      await tester.tap(find.byTooltip('Compartilhar perfil'));
      await tester.pumpAndSettle();

      expect(
        texts.single,
        startsWith(
          'Confira o perfil de Marina Duarte no NexaGO. '
          '${athletePublicProfileUrl(_profile)}',
        ),
      );
      expect(service.sharedBy, ['u1']);
      expect(tester.takeException(), isNull);
    });

    testWidgets('fechar a folha não registra', (tester) async {
      final texts = _mockShareSheet(tester, () => '');
      await _pumpPage(tester, gamification: service);

      await tester.tap(find.byTooltip('Compartilhar perfil'));
      await tester.pumpAndSettle();

      expect(texts, hasLength(1));
      expect(service.sharedBy, isEmpty);
    });

    testWidgets('sair da tela com a folha aberta ainda registra', (
      tester,
    ) async {
      final sheet = Completer<String>();
      _mockShareSheet(tester, () => sheet.future);
      await _pumpPage(tester, gamification: service);
      await tester.tap(find.byTooltip('Compartilhar perfil'));
      await tester.pump();

      await tester.pumpWidget(const SizedBox());
      sheet.complete('app.escolhido');
      await tester.pumpAndSettle();

      expect(service.sharedBy, ['u1']);
      expect(tester.takeException(), isNull);
    });
  });

  for (final (label, path) in [
    ('Níveis', AppRoutes.athleteSportsLevels),
    ('Convidar', AppRoutes.athleteReferral),
    ('RANKING', AppRoutes.athleteRanking),
  ]) {
    testWidgets('"$label" abre $path', (tester) async {
      await _pumpPage(tester);

      // "RANKING" está na faixa de números e no bloco; só o bloco abre.
      await tester.tap(find.text(label).last);
      await tester.pumpAndSettle();

      expect(find.text(path), findsOneWidget);
    });
  }
}
