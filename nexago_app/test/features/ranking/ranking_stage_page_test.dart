import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_colors.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/ranking/domain/ranking_list_models.dart';
import 'package:nexago_app/features/ranking/domain/ranking_providers.dart';
import 'package:nexago_app/features/ranking/presentation/athlete_ranking_page.dart';
import 'package:nexago_app/features/ranking/presentation/widgets/ranking_dock.dart';
import 'package:nexago_app/features/ranking/presentation/widgets/ranking_movement_indicator.dart';
import 'package:nexago_app/features/ranking/presentation/widgets/ranking_row.dart';
import 'package:nexago_app/features/ranking/presentation/widgets/ranking_sheet_header.dart';
import 'package:nexago_app/features/ranking/presentation/widgets/ranking_stage.dart';

/// O ranking em palco: pódio fixo, folha que sobe e encaixa, doca da posição.
void main() {
  const safeTop = 59.0;
  const safeBottom = 34.0;

  /// Topo da folha encaixada: área segura + barra de 44 + vão de 9.
  const dockedTop = safeTop + 44 + 9;

  RankingListEntry athlete(
    int rank, {
    bool me = false,
    int? before,
    String? name,
  }) =>
      RankingListEntry(
        rank: rank,
        points: 10000 - rank * 10,
        pointsBeforeLastStage: before,
        tournamentsCount: 3,
        displayName: name ?? 'Atleta $rank',
        subtitle: 'AVANÇADO • 3 torneios',
        isCurrentUser: me,
        entityId: 'a$rank',
        initials: 'AA',
      );

  List<RankingListEntry> field(int total, {int? me}) =>
      [for (var r = 1; r <= total; r++) athlete(r, me: r == me)];

  late ProviderContainer container;

  Future<void> pumpPage(
    WidgetTester tester, {
    required FutureOr<List<RankingListEntry>> Function() load,
    ThemeData? theme,
    Size size = const Size(390, 844),
    double textScale = 1,
    bool reduceMotion = false,
    bool settle = true,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    tester.view.padding =
        const FakeViewPadding(top: safeTop, bottom: safeBottom);
    tester.view.viewPadding =
        const FakeViewPadding(top: safeTop, bottom: safeBottom);
    addTearDown(tester.view.reset);

    container = ProviderContainer(overrides: [
      rankingListEntriesProvider.overrideWith((ref) {
        ref.watch(rankingPageFilterProvider);
        return load();
      }),
      rankingSportProvider.overrideWith((ref) async => 'VOLEI_PRAIA'),
    ]);
    addTearDown(container.dispose);

    final router = GoRouter(
      initialLocation: '/ranking',
      routes: [
        GoRoute(
          path: '/ranking',
          builder: (_, __) => const AthleteRankingPage(),
        ),
        GoRoute(
          path: '/ajuda',
          name: AppRouteNames.athleteHowItWorks,
          builder: (_, state) => Scaffold(
            body: Text('ajuda ${state.uri.queryParameters['aba']}'),
          ),
        ),
        GoRoute(
          path: AppRoutes.athleteProfile,
          name: AppRouteNames.athleteProfile,
          builder: (_, state) => Scaffold(
            body: Text('atleta ${state.uri.queryParameters['userId']}'),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          theme: theme ?? AppTheme.dark,
          routerConfig: router,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(textScale),
              disableAnimations: reduceMotion,
            ),
            child: child!,
          ),
        ),
      ),
    );
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
      await tester.pump();
    }
  }

  final list = find.byType(CustomScrollView);
  final dock = find.byType(RankingDock);
  final share = find.byKey(const Key('ranking-share-position'));
  final locate = find.byKey(const Key('ranking-dock-position'));

  double sheetTop(WidgetTester tester) =>
      tester.getTopLeft(find.byType(RankingSheetHeader)).dy;

  Finder row(int rank) => find.byKey(ValueKey('ranking-row-$rank'));

  group('palco e folha', () {
    testWidgets('a folha sobe por cima do palco e encaixa sob a barra', (
      tester,
    ) async {
      await pumpPage(tester, load: () => field(40));
      expect(sheetTop(tester), dockedTop + RankingStage.travel);
      final stageTop = tester.getTopLeft(find.byType(RankingStage)).dy;

      await tester.drag(list, const Offset(0, -120));
      await tester.pumpAndSettle();
      expect(sheetTop(tester), lessThan(dockedTop + RankingStage.travel));
      expect(sheetTop(tester), greaterThan(dockedTop));
      // O palco encolhe um pouco, mas não rola com a folha.
      expect(
        tester.getTopLeft(find.byType(RankingStage)).dy,
        closeTo(stageTop, 12),
      );

      await tester.drag(list, const Offset(0, -900));
      await tester.pumpAndSettle();
      expect(sheetTop(tester), dockedTop);
      // Título e botões seguem na tela, tocáveis.
      expect(find.text('Ranking').hitTestable(), findsNothing);
      expect(find.text('Ranking'), findsOneWidget);
      expect(find.byIcon(Icons.search_rounded).hitTestable(), findsOneWidget);
      expect(find.text('Equipes').hitTestable(), findsOneWidget);
    });

    testWidgets('no repique do iOS o palco fica e a folha desce', (
      tester,
    ) async {
      await pumpPage(
        tester,
        load: () => field(40),
        theme: AppTheme.dark.copyWith(platform: TargetPlatform.iOS),
      );
      final stageTop = tester.getTopLeft(find.byType(RankingStage)).dy;
      final gesture = await tester.startGesture(tester.getCenter(row(5)));
      await gesture.moveBy(const Offset(0, 30));
      await gesture.moveBy(const Offset(0, 80));
      await tester.pump();

      expect(
        sheetTop(tester),
        greaterThan(dockedTop + RankingStage.travel + 20),
      );
      expect(
        tester.getTopLeft(find.byType(RankingStage)).dy,
        moreOrLessEquals(stageTop),
      );
      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('coberto, o pódio não recebe o toque da folha', (tester) async {
      await pumpPage(tester, load: () => field(40));
      expect(find.text('Atleta 1').hitTestable(), findsOneWidget);
      await tester.drag(list, const Offset(0, -900));
      await tester.pumpAndSettle();
      expect(find.text('Atleta 1').hitTestable(), findsNothing);
    });

    testWidgets('puxar para baixo recarrega', (tester) async {
      var loads = 0;
      await pumpPage(
        tester,
        load: () {
          loads++;
          return field(40);
        },
      );
      expect(loads, 1);
      await tester.fling(list, const Offset(0, 400), 1000);
      await tester.pumpAndSettle();
      expect(loads, 2);
    });

    testWidgets('trocar de modo encaixado não desencaixa a folha', (
      tester,
    ) async {
      await pumpPage(tester, load: () => field(60));
      await tester.drag(list, const Offset(0, -1500));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Equipes'));
      await tester.pumpAndSettle();
      expect(sheetTop(tester), dockedTop);
      expect(row(4).hitTestable(), findsOneWidget);
    });
  });

  group('estados', () {
    testWidgets('três no ranking: pódio cheio e recado no lugar da lista', (
      tester,
    ) async {
      await pumpPage(tester, load: () => field(3));
      expect(find.byType(RankingRow), findsNothing);
      expect(find.textContaining('só o pódio pontuou'), findsOneWidget);
      expect(find.text('3 ATLETAS'), findsOneWidget);
    });

    testWidgets('um só no ranking: os degraus vazios continuam lá', (
      tester,
    ) async {
      await pumpPage(tester, load: () => field(1, me: 1));
      expect(find.text('Atleta 1'), findsOneWidget);
      for (final step in ['1', '2', '3']) {
        expect(find.text(step), findsOneWidget);
      }
      expect(find.text('1 ATLETA'), findsOneWidget);
    });

    testWidgets('vazio: recado na folha, sem doca', (tester) async {
      await pumpPage(tester, load: () => const []);
      expect(find.text('Nenhum resultado encontrado'), findsOneWidget);
      expect(dock, findsNothing);
    });

    testWidgets('carregando: esqueleto, sem total e sem doca', (tester) async {
      final pending = Completer<List<RankingListEntry>>();
      await pumpPage(tester, load: () => pending.future, settle: false);
      expect(find.byType(RankingRowSkeleton), findsWidgets);
      expect(find.textContaining('ATLETAS'), findsNothing);
      expect(dock, findsNothing);

      pending.complete(field(10, me: 5));
      await tester.pumpAndSettle();
      expect(find.byType(RankingRowSkeleton), findsNothing);
      expect(dock, findsOneWidget);
    });

    testWidgets('erro: "Tentar novamente" recarrega', (tester) async {
      var fail = true;
      await pumpPage(
        tester,
        load: () => fail
            ? Future<List<RankingListEntry>>.error('sem rede')
            : field(10),
      );
      expect(find.text('Não foi possível carregar'), findsOneWidget);
      expect(find.text('Equipes').hitTestable(), findsOneWidget);

      fail = false;
      await tester.tap(find.text('Tentar novamente'));
      await tester.pumpAndSettle();
      expect(row(4), findsOneWidget);
    });

    for (final width in [320.0, 390.0]) {
      testWidgets('nome longo e fonte ampliada cabem em $width', (
        tester,
      ) async {
        const name = 'Maria Eduarda Albuquerque de Vasconcelos Cavalcanti';
        await pumpPage(
          tester,
          size: Size(width, 700),
          textScale: 2,
          load: () => [
            for (var r = 1; r <= 1200; r++)
              athlete(r, me: r == 1100, before: 9000, name: name),
          ],
        );
        expect(tester.takeException(), isNull);
        await tester.tap(locate);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(row(1100).hitTestable(), findsOneWidget);
      });
    }
  });

  group('doca', () {
    testWidgets('posição, variação, pontos e faixa', (tester) async {
      await pumpPage(
        tester,
        load: () => [
          for (var r = 1; r <= 248; r++)
            // Antes da etapa, do 15º ao 17º estavam à frente do 14º.
            athlete(
              r,
              me: r == 14,
              before: r == 14 ? 9825 : 10000 - r * 10,
            ),
        ],
      );
      Finder inDock(Finder f) => find.descendant(of: dock, matching: f);
      expect(inDock(find.text('Você · 14º')), findsOneWidget);
      expect(inDock(find.text('9.860 PTS · TOP 6%')), findsOneWidget);
      expect(
        inDock(find.byKey(const Key('ranking-movement-up'))),
        findsOneWidget,
      );
      expect(inDock(find.text('3')), findsOneWidget);
      expect(
        tester.getSemantics(locate).label,
        'Ir para a minha posição: 14º, 9.860 pontos, top 6%, '
        'subiu 3 posições',
      );
      expect(tester.getSemantics(share).label, 'Compartilhar minha posição');
      expect(tester.getSize(share).height, greaterThanOrEqualTo(44));
    });

    testWidgets('ranking pequeno: sem percentual', (tester) async {
      await pumpPage(tester, load: () => field(12, me: 5));
      expect(find.text('9.950 PTS'), findsOneWidget);
      expect(find.textContaining('TOP'), findsNothing);
    });

    testWidgets('em Equipes: total na unidade do recorte e a melhor dupla', (
      tester,
    ) async {
      await pumpPage(
        tester,
        load: () => [
          for (var r = 1; r <= 30; r++)
            RankingListEntry(
              rank: r,
              points: 1000 - r,
              tournamentsCount: 2,
              displayName: 'Dupla $r',
              subtitle: '2 torneios',
              isCurrentUser: r == 6 || r == 9,
              entityId: 't$r',
              teamFormat: RankingFormatFilter.dupla,
              player1Initials: 'AN',
              player2Initials: 'BI',
            ),
        ],
      );
      await tester.tap(find.text('Equipes'));
      await tester.pumpAndSettle();
      expect(find.text('30 DUPLAS'), findsOneWidget);
      expect(find.text('Você · 6º'), findsOneWidget);
      // As duas duplas do atleta ficam realçadas.
      await tester.tap(locate);
      await tester.pumpAndSettle();
      expect(find.text('VOCÊ'), findsNWidgets(2));
    });

    testWidgets('fora do ranking não há doca', (tester) async {
      await pumpPage(tester, load: () => field(40));
      expect(dock, findsNothing);
    });

    testWidgets('o toque leva até a linha, entre a folha e a doca', (
      tester,
    ) async {
      await pumpPage(tester, load: () => field(200, me: 120));
      expect(row(120), findsNothing);

      await tester.tap(locate);
      await tester.pumpAndSettle();

      final rect = tester.getRect(row(120));
      expect(
        rect.top,
        greaterThan(tester.getRect(find.byType(RankingSheetHeader)).bottom),
      );
      expect(rect.bottom, lessThan(tester.getRect(locate).top));
      expect(
        find.descendant(of: row(120), matching: find.text('VOCÊ')),
        findsOneWidget,
      );
    });

    testWidgets('com "reduzir movimento" vai direto', (tester) async {
      await pumpPage(
        tester,
        load: () => field(200, me: 120),
        reduceMotion: true,
      );
      await tester.tap(locate);
      await tester.pump();
      expect(row(120).hitTestable(), findsOneWidget);
    });

    testWidgets('quem está no pódio volta para o palco', (tester) async {
      await pumpPage(tester, load: () => field(40, me: 2));
      await tester.drag(list, const Offset(0, -900));
      await tester.pumpAndSettle();
      await tester.tap(locate);
      await tester.pumpAndSettle();
      expect(sheetTop(tester), dockedTop + RankingStage.travel);
    });

    testWidgets('a última linha para acima da doca', (tester) async {
      await pumpPage(tester, load: () => field(40, me: 20));
      await tester.fling(list, const Offset(0, -4000), 8000);
      await tester.pumpAndSettle();
      expect(
        tester.getRect(row(40)).bottom,
        lessThan(tester.getRect(locate).top),
      );
      // A doca respeita a área do gesto de início.
      expect(tester.getRect(locate).bottom, 844 - safeBottom);
    });

    for (final (label, theme) in [
      ('escuro', AppTheme.dark),
      ('claro', AppTheme.light),
    ]) {
      testWidgets('abaixo da doca as linhas somem no tema $label', (
        tester,
      ) async {
        await pumpPage(tester, load: () => field(40, me: 20), theme: theme);
        final veil = tester.widget<DecoratedBox>(
          find.descendant(of: dock, matching: find.byType(DecoratedBox)).first,
        );
        final gradient =
            (veil.decoration as BoxDecoration).gradient! as LinearGradient;
        // Opaco da metade para baixo, na cor da folha.
        expect(gradient.colors.last, theme.colorScheme.surface);
        expect(gradient.colors.last.a, 1);
        expect(tester.getSize(dock).height * gradient.stops!.last,
            greaterThan(safeBottom));
      });
    }
  });

  group('linhas', () {
    testWidgets('a de quem vê fica realçada', (tester) async {
      await pumpPage(tester, load: () => field(10, me: 5));
      Material ink(int rank) => tester.widget<Material>(
            find.descendant(of: row(rank), matching: find.byType(Material)),
          );
      expect(ink(5).color, AppColors.brand.withValues(alpha: 0.12));
      expect(ink(4).color, Colors.transparent);
    });

    testWidgets('variação: subiu, desceu, traço e nada', (tester) async {
      final entries = [
        athlete(1, before: 9000),
        athlete(2, before: 8000),
        athlete(3, before: 7000),
        // Troca entre 4º e 5º; o 6º ficou; o 7º estreou.
        athlete(4, before: 5000),
        athlete(5, before: 6000),
        athlete(6, before: 4000),
        athlete(7, before: 0),
      ];
      await pumpPage(tester, load: () => entries, size: const Size(390, 1200));
      Finder inRow(int rank, String key) =>
          find.descendant(of: row(rank), matching: find.byKey(Key(key)));
      expect(inRow(4, 'ranking-movement-up'), findsOneWidget);
      expect(inRow(5, 'ranking-movement-down'), findsOneWidget);
      expect(inRow(6, 'ranking-movement-steady'), findsOneWidget);
      expect(inRow(7, 'ranking-movement-steady'), findsOneWidget);
      expect(
        tester.getSemantics(row(4)).label,
        contains('subiu 1 posição'),
      );
    });

    testWidgets('etapa desconhecida não mostra variação', (tester) async {
      await pumpPage(tester, load: () => field(10));
      expect(find.byType(RankingMovementIndicator), findsNothing);
    });

    testWidgets('o toque abre o perfil', (tester) async {
      await pumpPage(tester, load: () => field(10));
      await tester.tap(row(4));
      await tester.pumpAndSettle();
      expect(find.text('atleta a4'), findsOneWidget);
    });
  });

  group('busca e menu', () {
    testWidgets('a busca lista do 1º em diante, sem palco e sem doca', (
      tester,
    ) async {
      await pumpPage(tester, load: () => field(40, me: 20));
      await tester.tap(find.byIcon(Icons.search_rounded));
      await tester.pumpAndSettle();
      expect(sheetTop(tester), dockedTop);
      expect(row(1).hitTestable(), findsOneWidget);
      expect(dock, findsNothing);

      await tester.enterText(find.byType(TextField), 'Atleta 2');
      await tester.pumpAndSettle();
      // 2 e 20 a 29, com a posição de verdade.
      expect(row(2), findsOneWidget);
      expect(row(20), findsOneWidget);
      expect(row(3), findsNothing);
      expect(row(30), findsNothing);

      await tester.enterText(find.byType(TextField), 'ninguém');
      await tester.pumpAndSettle();
      expect(find.text('Nenhum resultado para "ninguém".'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pumpAndSettle();
      expect(sheetTop(tester), dockedTop + RankingStage.travel);
      expect(dock, findsOneWidget);
    });

    testWidgets('"Como funciona" abre a aba do ranking', (tester) async {
      await pumpPage(tester, load: () => field(10));
      expect(find.text('Como funciona'), findsNothing);
      await tester.tap(find.byIcon(Icons.more_horiz_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Como funciona'));
      await tester.pumpAndSettle();
      expect(find.text('ajuda ranking'), findsOneWidget);
    });

    testWidgets('botões só com ícone têm nome e alvo de 44', (tester) async {
      await pumpPage(tester, load: () => field(10));
      for (final label in ['Buscar no ranking', 'Mais opções']) {
        final button = find.bySemanticsLabel(label);
        expect(button, findsOneWidget);
        expect(tester.getSize(button).shortestSide, greaterThanOrEqualTo(44));
      }
    });
  });
}
