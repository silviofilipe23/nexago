import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/core/ui/nexa_skeleton.dart';
import 'package:nexago_app/features/athlete/domain/achievements/achievement_catalog.dart';
import 'package:nexago_app/features/athlete/domain/achievements/achievement_status.dart';
import 'package:nexago_app/features/athlete/domain/gamification_models.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/private_profile/athlete_profile_highlight_tiles.dart';
import 'package:nexago_app/features/ranking/domain/ranking_providers.dart';
import 'package:nexago_app/features/tournaments/domain/compete_hub_models.dart';

import '../../squad/squad_test_support.dart';

const _ranked = CompeteHubUserRanking(
  rank: 12,
  seasonLabel: 'TEMPORADA 2026',
  subtitle: 'Ranking de atletas · soma do ano',
  points: 1240,
  tournamentsCount: 6,
  promotionPointsRemaining: 35,
);

const _rankingTile = Key('profile-ranking-tile');
const _achievementsTile = Key('profile-achievements-tile');

AchievementViewModel _item(int index, AchievementStatus status) =>
    AchievementViewModel(
      definition: AchievementCatalog.all[index],
      status: status,
    );

// Fora de ordem de propósito: a peça é que ordena.
final _achievements = AchievementsScreenState(
  items: [
    _item(0, const AchievementLocked()),
    _item(1, const AchievementLocked()),
    _item(5, const AchievementInProgress(current: 1, target: 2, progress: 0.5)),
    _item(4, const AchievementUnlocked()),
    _item(3, const AchievementUnlocked()),
  ],
  unlockedCount: 2,
  inProgressCount: 1,
  totalCount: 24,
);

UserBadgeProgress _badge(String title) => UserBadgeProgress(
  achievementId: title,
  title: title,
  unlockedAt: DateTime(2026, 5, 2),
);

Future<void> _pump(
  WidgetTester tester, {
  Future<CompeteHubUserRanking?> Function()? ranking,
  AchievementsScreenState? achievements,
  List<UserBadgeProgress> badges = const [],
  bool readOnly = false,
  VoidCallback? onOpenRanking,
  VoidCallback? onOpenAchievements,
  ThemeData? theme,
  double width = 390,
  double textScale = 1,
}) async {
  tester.view.physicalSize = Size(width, 700);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        competeHubUserRankingProvider.overrideWith(
          (ref) => ranking == null ? Future.value(_ranked) : ranking(),
        ),
      ],
      child: MaterialApp(
        theme: theme ?? AppTheme.dark,
        home: Scaffold(
          body: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: AthleteProfileHighlightTiles(
                achievementsState: achievements,
                badges: badges,
                readOnly: readOnly,
                onOpenAchievements: onOpenAchievements ?? () {},
                onOpenRanking: onOpenRanking,
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
}

List<IconData?> _medalIcons(WidgetTester tester) =>
    tester.widgetList<Icon>(find.byType(Icon)).map((i) => i.icon).toList();

void main() {
  setUpAll(loadSquadFonts);

  for (final (name, theme) in [
    ('escuro', AppTheme.dark),
    ('claro', AppTheme.light),
  ]) {
    testWidgets('tema $name: os dois blocos têm a mesma altura', (
      tester,
    ) async {
      await _pump(tester, achievements: _achievements, theme: theme);

      expect(tester.takeException(), isNull);
      final ranking = tester.getSize(find.byKey(_rankingTile));
      expect(ranking, tester.getSize(find.byKey(_achievementsTile)));
      expect(ranking.height, greaterThanOrEqualTo(148));
    });
  }

  group('ranking', () {
    testWidgets('mostra temporada, posição, pontos e o que falta', (
      tester,
    ) async {
      await _pump(tester);

      expect(find.text('RANKING 2026'), findsOneWidget);
      expect(find.text('#12'), findsOneWidget);
      expect(find.text('1.240 pts · 6 torneios'), findsOneWidget);
      expect(find.text('Faltam 35 pts pra subir'), findsOneWidget);
    });

    testWidgets('geral, singular e sem promoção', (tester) async {
      await _pump(
        tester,
        ranking: () async => const CompeteHubUserRanking(
          rank: 1,
          seasonLabel: 'RANKING GERAL',
          subtitle: 'Ranking de atletas · soma total de pontos',
          points: 80,
          tournamentsCount: 1,
        ),
      );

      expect(find.text('RANKING GERAL'), findsOneWidget);
      expect(find.text('80 pts · 1 torneio'), findsOneWidget);
      expect(find.textContaining('pra subir'), findsNothing);
    });

    testWidgets('nulo: travessão e convite pra jogar', (tester) async {
      await _pump(tester, ranking: () async => null);

      expect(find.text('—'), findsOneWidget);
      expect(
        find.text('Jogue um torneio pra entrar no ranking'),
        findsOneWidget,
      );
    });

    testWidgets('sem posição: travessão e o subtítulo do modelo', (
      tester,
    ) async {
      await _pump(
        tester,
        ranking: () async => CompeteHubUserRanking.unranked(
          seasonYear: 2026,
          isSeasonMode: true,
        ),
      );

      expect(find.text('RANKING 2026'), findsOneWidget);
      expect(find.text('—'), findsOneWidget);
      expect(
        find.text('Sem pontos oficiais nesta temporada ainda.'),
        findsOneWidget,
      );
      expect(find.textContaining('pts'), findsNothing);
    });

    testWidgets('carregando: esqueleto do mesmo tamanho', (tester) async {
      final pending = Completer<CompeteHubUserRanking?>();
      await _pump(tester, ranking: () => pending.future);

      expect(find.byType(NexaSkeleton), findsWidgets);
      expect(find.text('—'), findsNothing);
      final loadingSize = tester.getSize(find.byKey(_rankingTile));

      pending.complete(_ranked);
      await tester.pump();
      await tester.pump();
      expect(tester.getSize(find.byKey(_rankingTile)), loadingSize);
    });

    testWidgets('erro: travessão e mensagem', (tester) async {
      await _pump(tester, ranking: () => Future.error(StateError('offline')));

      expect(find.text('—'), findsOneWidget);
      expect(
        find.text('Não foi possível carregar seu ranking.'),
        findsOneWidget,
      );
    });

    testWidgets('toque abre o ranking; sem callback não é tocável', (
      tester,
    ) async {
      var taps = 0;
      await _pump(tester, onOpenRanking: () => taps++);
      await tester.tap(find.byKey(_rankingTile));
      expect(taps, 1);

      await _pump(tester);
      expect(
        find.descendant(
          of: find.byKey(_rankingTile),
          matching: find.byType(InkWell),
        ),
        findsNothing,
      );
    });

    testWidgets('readOnly: some, e conquistas ocupa a largura toda', (
      tester,
    ) async {
      var reads = 0;
      await _pump(
        tester,
        readOnly: true,
        achievements: _achievements,
        ranking: () async {
          reads++;
          return _ranked;
        },
      );

      expect(find.byKey(_rankingTile), findsNothing);
      expect(reads, 0);
      expect(tester.getSize(find.byKey(_achievementsTile)).width, 350);
    });
  });

  group('conquistas', () {
    testWidgets('conta e ordena: desbloqueadas, em progresso, sortOrder', (
      tester,
    ) async {
      await _pump(tester, achievements: _achievements);

      expect(find.text('2 de 24', findRichText: true), findsOneWidget);
      expect(_medalIcons(tester), [
        for (final i in [3, 4, 5, 0]) AchievementCatalog.all[i].icon,
      ]);
    });

    testWidgets('só com badges: usa a contagem e a medalha padrão', (
      tester,
    ) async {
      await _pump(
        tester,
        badges: [_badge('Primeiro jogo'), _badge('Bem-vinda')],
      );

      expect(find.text('2 de 24', findRichText: true), findsOneWidget);
      expect(_medalIcons(tester), [
        Icons.military_tech_outlined,
        Icons.military_tech_outlined,
      ]);
    });

    testWidgets('nenhuma: frase no lugar das medalhas', (tester) async {
      await _pump(
        tester,
        achievements: AchievementsScreenState(
          items: [_item(0, const AchievementLocked())],
          unlockedCount: 0,
          inProgressCount: 0,
          totalCount: 24,
        ),
      );

      expect(find.text('0 de 24', findRichText: true), findsOneWidget);
      expect(find.text('Jogue pra desbloquear a primeira'), findsOneWidget);
      expect(find.byType(Icon), findsNothing);
    });

    testWidgets('toque abre as conquistas', (tester) async {
      var taps = 0;
      await _pump(
        tester,
        achievements: _achievements,
        onOpenAchievements: () => taps++,
      );
      await tester.tap(find.byKey(_achievementsTile));
      expect(taps, 1);
    });
  });

  testWidgets('320 pt com texto a 1,3x não estoura em nenhum estado', (
    tester,
  ) async {
    for (final ranking in <Future<CompeteHubUserRanking?> Function()>[
      () async => _ranked,
      () async => null,
      () => Completer<CompeteHubUserRanking?>().future,
      () => Future.error(StateError('offline')),
    ]) {
      // Desmonta entre estados: o override do ProviderScope não troca em pé.
      await tester.pumpWidget(const SizedBox());
      await _pump(
        tester,
        ranking: ranking,
        achievements: _achievements,
        width: 320,
        textScale: 1.3,
      );
      expect(tester.takeException(), isNull);
    }
  });
}
