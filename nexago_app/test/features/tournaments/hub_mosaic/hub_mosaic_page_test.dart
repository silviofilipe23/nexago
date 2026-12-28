import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/layout/nexa_bottom_nav_bar.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/core/ui/toast/app_toast_dock.dart';
import 'package:nexago_app/features/athlete/domain/athlete_shell_providers.dart';
import 'package:nexago_app/features/athlete/domain/tournament_access_providers.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/athlete_home/athlete_home_tour.dart';
import 'package:nexago_app/features/tournaments/domain/hub_mosaic/hub_mosaic_extras.dart';
import 'package:nexago_app/features/tournaments/presentation/tournament_discovery_page.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_access_banner.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_athletes_tile.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_blog_tile.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_classes_tile.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_dock.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_extra_tile.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_metrics.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_ranking_tile.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_shortcut_menu.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_teams_tile.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_tournaments_tile.dart';

import '../category_scoreboard/sheet_test_support.dart'
    show loadScoreboardFonts;
import 'hub_mosaic_page_test_support.dart';
import 'hub_mosaic_tournaments_test_support.dart' show hubRanking;

final _search = find.byKey(const Key('hub-mosaic-search'));
final _jump = find.byKey(const Key('hub-mosaic-jump'));

Finder _extra(HubMosaicExtra extra) => find.byWidgetPredicate(
      (widget) => widget is HubMosaicExtraTile && widget.extra == extra,
    );

double _compactTitleOpacity(WidgetTester tester) => tester
    .widget<Opacity>(
      find
          .ancestor(
            of: find.byKey(const Key('hub-mosaic-compact-title')),
            matching: find.byType(Opacity),
          )
          .first,
    )
    .opacity;

ScrollController _controller(WidgetTester tester) => ProviderScope.containerOf(
      tester.element(find.byType(TournamentDiscoveryPage)),
    )
        .read(athleteShellScrollRegistryProvider)
        .controllerFor(athleteShellCompeteTabIndex);

/// A última das seis peças termina acima da doca, e a doca acima da barra.
void _expectFirstScreenFits(WidgetTester tester) {
  final dockTop = tester.getRect(_search).top;
  for (final tile in [HubMosaicClassesTile, HubMosaicBlogTile]) {
    expect(tester.getRect(find.byType(tile)).bottom, lessThan(dockTop));
  }
  final barTop = 844 - (AppToastDock.instance.barTopFromBottom ?? 0);
  expect(tester.getRect(_search).bottom, lessThan(barTop));
}

void main() {
  setUpAll(loadScoreboardFonts);

  testWidgets('a grade: Torneios largo, Ranking ao lado de Atletas e Equipes', (
    tester,
  ) async {
    useHubScreen(tester);
    await pumpHubPage(tester, ranking: hubRanking);
    await settleHub(tester);

    final tournaments = tester.getRect(find.byType(HubMosaicTournamentsTile));
    final ranking = tester.getRect(find.byType(HubMosaicRankingTile));
    final athletes = tester.getRect(find.byType(HubMosaicAthletesTile));
    final teams = tester.getRect(find.byType(HubMosaicTeamsTile));
    final classes = tester.getRect(find.byType(HubMosaicClassesTile));
    final blog = tester.getRect(find.byType(HubMosaicBlogTile));

    expect(tournaments.size, const Size(358, 212));
    expect(ranking.size, const Size(173, 228));
    expect(ranking.top, tournaments.bottom + HubMosaicMetrics.gap);
    expect(athletes.top, ranking.top);
    expect(teams.bottom, ranking.bottom);
    expect(teams.top, athletes.bottom + HubMosaicMetrics.gap);
    expect(classes.top, blog.top);
    expect(classes.size, blog.size);
    _expectFirstScreenFits(tester);
  });

  testWidgets('conta nova: aviso no topo e as seis peças ainda na 1ª tela', (
    tester,
  ) async {
    useHubScreen(tester);
    await pumpHubPage(tester, access: TournamentAccessState.locked);
    await settleHub(tester);

    expect(
      tester.getSize(find.byType(HubMosaicTournamentsTile)).height,
      HubMosaicMetrics.tournamentsCompactHeight,
    );
    expect(find.text('PASSOS PENDENTES'), findsOneWidget);
    expect(find.text('Cadastro inicial\nWhatsApp · Cidade'), findsOneWidget);
    _expectFirstScreenFits(tester);

    await tester.tap(find.text('Continuar cadastro'));
    await settleHub(tester);
    expect(find.text('rota /athlete/onboarding/welcome'), findsOneWidget);
  });

  testWidgets('cadastro feito, perfil incompleto: leva a completar o perfil', (
    tester,
  ) async {
    useHubScreen(tester);
    await pumpHubPage(
      tester,
      access: const TournamentAccessState(
        canAccess: false,
        onboardingCompleted: true,
        isProfileComplete: false,
        blockMessage: 'Falta completar no perfil: cidade.',
        missingStepTitles: ['Cidade'],
      ),
    );
    await settleHub(tester);

    expect(find.text('Falta completar no perfil: cidade.'), findsOneWidget);
    await tester.tap(find.text('Completar perfil'));
    await settleHub(tester);
    expect(find.text('rota /athlete/profile/complete'), findsOneWidget);
  });

  testWidgets('acesso liberado: sem aviso', (tester) async {
    useHubScreen(tester);
    await pumpHubPage(tester);
    expect(find.byType(HubMosaicAccessBanner), findsNothing);
  });

  testWidgets('extras: Escada e Clube dividem a linha, os outros são largos', (
    tester,
  ) async {
    useHubScreen(tester);
    await pumpHubPage(tester);
    await settleHub(tester);

    final ladder = tester.getRect(_extra(HubMosaicExtra.ladder));
    final club = tester.getRect(_extra(HubMosaicExtra.benefitsClub));
    final raffle = tester.getRect(_extra(HubMosaicExtra.raffle));
    final organizers = tester.getRect(_extra(HubMosaicExtra.organizers));
    expect(ladder.top, club.top);
    expect(ladder.width, club.width);
    expect(raffle.width, 358);
    expect(raffle.top, ladder.bottom + HubMosaicMetrics.gap);
    expect(organizers.top, raffle.bottom + HubMosaicMetrics.gap);
  });

  testWidgets('sem o Clube, a Escada fica larga', (tester) async {
    useHubScreen(tester);
    await pumpHubPage(
      tester,
      extras: const [HubMosaicExtra.ladder, HubMosaicExtra.organizers],
    );
    await settleHub(tester);
    expect(tester.getSize(_extra(HubMosaicExtra.ladder)).width, 358);
    expect(find.text('Mais 2'), findsOneWidget);
  });

  testWidgets('"Mais N" rola até os extras, vira "Topo" e volta', (
    tester,
  ) async {
    useHubScreen(tester);
    await pumpHubPage(tester);
    await settleHub(tester);
    expect(find.text('Mais 4'), findsOneWidget);
    expect(_compactTitleOpacity(tester), 0);

    await tester.tap(_jump);
    await settleHub(tester);
    expect(find.text('Topo'), findsOneWidget);
    expect(_compactTitleOpacity(tester), 1);
    // Todos os extras inteiros entre o título e a doca.
    final dockTop = tester.getRect(_search).top;
    final headerBottom = tester
        .getRect(find.byKey(const Key('hub-mosaic-compact-title')))
        .bottom;
    for (final extra in hubAllExtras) {
      final rect = tester.getRect(_extra(extra));
      expect(rect.top, greaterThanOrEqualTo(headerBottom));
      expect(rect.bottom, lessThan(dockTop - HubMosaicDock.fadeHeight / 2));
    }

    await tester.tap(_jump);
    await settleHub(tester);
    expect(_controller(tester).offset, 0);
    expect(find.text('Mais 4'), findsOneWidget);
    expect(_compactTitleOpacity(tester), 0);
  });

  testWidgets('sem movimento, o "Mais N" pula direto', (tester) async {
    useHubScreen(tester);
    await pumpHubPage(tester, disableAnimations: true);
    await tester.tap(_jump);
    await tester.pump();
    expect(_controller(tester).offset, greaterThan(60));
  });

  for (final (tile, route) in const [
    (HubMosaicTournamentsTile, '/competir/torneios'),
    (HubMosaicRankingTile, '/competir/ranking'),
    (HubMosaicAthletesTile, '/competir/descobrir'),
    (HubMosaicTeamsTile, '/competir/duplas'),
    (HubMosaicClassesTile, '/competir/aulas'),
    (HubMosaicBlogTile, '/athlete/blog'),
  ]) {
    testWidgets('$tile abre $route', (tester) async {
      useHubScreen(tester);
      await pumpHubPage(tester);
      await settleHub(tester);
      await tester.tap(find.byType(tile));
      await settleHub(tester);
      expect(find.text('rota $route'), findsOneWidget);
    });
  }

  for (final (label, route) in const [
    ('Torneios e ligas', '/competir/torneios?search=1'),
    ('Atletas', '/competir/descobrir'),
    ('Equipes', '/competir/duplas'),
    ('Organizadores', '/competir/organizadores'),
  ]) {
    testWidgets('a doca pergunta o que buscar: $label abre $route', (
      tester,
    ) async {
      useHubScreen(tester);
      await pumpHubPage(tester);
      await settleHub(tester);

      await tester.tap(_search);
      await settleHub(tester);
      await tester.tap(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.text(label),
        ),
      );
      await settleHub(tester);
      expect(find.text('rota $route'), findsOneWidget);
    });
  }

  group('texto da busca na doca', () {
    testWidgets('cabe: pergunta inteira', (tester) async {
      useHubScreen(tester);
      await pumpHubPage(tester);
      await settleHub(tester);
      expect(find.text('O que você procura?'), findsOneWidget);
      expect(find.text('Buscar'), findsNothing);
    });

    testWidgets('1,3×: vira "Buscar", sem reticências', (tester) async {
      final semantics = tester.ensureSemantics();
      useHubScreen(tester, textScale: 1.3);
      await pumpHubPage(tester);
      await settleHub(tester);
      expect(find.text('O que você procura?'), findsNothing);
      final text = tester.renderObject<RenderParagraph>(
        find.descendant(of: _search, matching: find.text('Buscar')),
      );
      expect(text.didExceedMaxLines, isFalse);
      expect(text.size.width, greaterThanOrEqualTo(_naturalWidth(text)));
      expect(find.bySemanticsLabel('Buscar no Hub'), findsOneWidget);
      semantics.dispose();
    });
  });

  testWidgets('peça escondida pela doca não recebe toque', (tester) async {
    useHubScreen(tester);
    await pumpHubPage(tester);
    await settleHub(tester);
    // Entre a doca e a barra de abas passa a linha da Escada.
    final below = tester.getRect(_search).bottom + 5;
    await tester.tapAt(Offset(60, below));
    await settleHub(tester);
    expect(find.textContaining('rota '), findsNothing);
    expect(find.byType(TournamentDiscoveryPage), findsOneWidget);
  });

  testWidgets('toque longo numa peça abre os atalhos por cima da doca', (
    tester,
  ) async {
    useHubScreen(tester);
    await pumpHubPage(tester, ranking: hubRanking);
    await settleHub(tester);
    final dockBefore = tester.getRect(_search);

    await tester.longPress(find.byType(HubMosaicRankingTile));
    await settleHub(tester);
    final menu = tester.getRect(find.byType(HubMosaicShortcutMenu));
    expect(menu.bottom, lessThanOrEqualTo(844 - 34));
    // Com o menu aberto a barra deixa de ser medida: a doca não pode pular.
    expect(tester.getRect(_search), dockBefore);
  });

  testWidgets('âncoras do tour na peça certa, mesmo fora da tela', (
    tester,
  ) async {
    useHubScreen(tester, size: const Size(360, 560), top: 24, bottom: 0);
    await pumpHubPage(tester);
    await settleHub(tester);
    expect(
      AthleteHomeTourAnchor.rectOf(AthleteHomeTourTarget.tournaments),
      tester.getRect(find.byType(HubMosaicTournamentsTile)),
    );
    expect(
      AthleteHomeTourAnchor.rectOf(AthleteHomeTourTarget.ranking),
      tester.getRect(find.byType(HubMosaicRankingTile)),
    );
    expect(
      AthleteHomeTourAnchor.rectOf(AthleteHomeTourTarget.blog),
      tester.getRect(find.byType(HubMosaicBlogTile)),
    );
  });

  group('tour: a peça destacada fica entre o cabeçalho e a doca', () {
    for (final (name, size, top, bottom) in const [
      ('390×844', Size(390, 844), 47.0, 34.0),
      ('tela baixa', Size(375, 667), 20.0, 0.0),
    ]) {
      for (final (target, tile) in const [
        (AthleteHomeTourTarget.tournaments, HubMosaicTournamentsTile),
        (AthleteHomeTourTarget.ranking, HubMosaicRankingTile),
        (AthleteHomeTourTarget.blog, HubMosaicBlogTile),
      ]) {
        // Fração do quanto a lista rola: do começo ao fim.
        for (final scrolled in const [0.0, 0.5, 1.0]) {
          testWidgets('${target.name}, $name, rolado $scrolled', (
            tester,
          ) async {
            useHubScreen(tester, size: size, top: top, bottom: bottom);
            await pumpHubPage(tester, ranking: hubRanking);
            await settleHub(tester);
            final controller = _controller(tester);
            controller.jumpTo(controller.position.maxScrollExtent * scrolled);
            await settleHub(tester);

            final step =
                athleteHomeTourSteps.firstWhere((s) => s.target == target);
            showAthleteHomeTour(
              tester.element(find.byType(TournamentDiscoveryPage)),
              steps: [step],
              onShowTab: (_) {},
            );
            await settleHub(tester);

            final rect = tester.getRect(find.byType(tile));
            final header = tester.getRect(
              find.byKey(const Key('hub-mosaic-compact-title')),
            );
            expect(rect.top, greaterThanOrEqualTo(header.bottom));
            expect(rect.bottom, lessThanOrEqualTo(tester.getRect(_search).top));
            // O cartão do passo se posiciona pela peça já no lugar novo.
            final card = tester.getRect(
              find.descendant(
                of: find.byType(AthleteHomeTourOverlay),
                matching: find.text(step.title),
              ),
            );
            expect(card.overlaps(rect), isFalse);
          });
        }
      }
    }
  });

  testWidgets('"Painel da arena" só para quem tem o papel', (tester) async {
    useHubScreen(tester);
    await pumpHubPage(tester);
    expect(find.byTooltip('Painel da arena'), findsNothing);
  });

  testWidgets('"Painel da arena" responde com a lista rolada', (tester) async {
    useHubScreen(tester);
    await pumpHubPage(tester, arenaPanel: true);
    await tester.tap(_jump);
    await settleHub(tester);
    await tester.tap(find.byTooltip('Painel da arena'));
    await settleHub(tester);
    expect(find.text('rota /arena/dashboard'), findsOneWidget);
  });

  testWidgets('iPad: coluna de leitura no meio, sem "Mais" se tudo cabe', (
    tester,
  ) async {
    useHubScreen(tester, size: const Size(1024, 1366), top: 24, bottom: 20);
    await pumpHubPage(tester);
    await settleHub(tester);
    final tile = tester.getRect(find.byType(HubMosaicTournamentsTile));
    expect(tile.width, 720 - 2 * HubMosaicMetrics.screenH);
    expect(tester.getRect(_search).left, tile.left);
    expect(tester.getRect(_search).right, tile.right);
    expect(_jump, findsNothing);
    expect(find.byType(NexaBottomNavBar), findsOneWidget);
  });

  for (final brightness in Brightness.values) {
    for (final access in [hubAccessGranted, TournamentAccessState.locked]) {
      final account = access.canAccess ? 'liberada' : 'nova';
      testWidgets('1,3× sem estouro, conta $account (${brightness.name})', (
        tester,
      ) async {
        useHubScreen(tester, textScale: 1.3);
        await pumpHubPage(
          tester,
          access: access,
          brightness: brightness,
          ranking: access.canAccess ? hubRanking : null,
        );
        await settleHub(tester);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('título e aviso legíveis (${brightness.name})', (tester) async {
      useHubScreen(tester);
      await pumpHubPage(
        tester,
        access: TournamentAccessState.locked,
        brightness: brightness,
      );
      final title = tester.widget<Text>(find.text('Hub').first);
      final canvas = tester
          .element(find.byType(TournamentDiscoveryPage))
          .themeColors
          .canvas;
      expect(_contrast(title.style?.color, canvas), greaterThan(7));

      const orange = Color(0xFFFF6A1A);
      for (final text in [
        'Conclua o cadastro inicial para competir em torneios oficiais.',
        'PASSOS PENDENTES',
      ]) {
        final style = tester.widget<Text>(find.text(text)).style;
        expect(_contrast(style?.color, orange), greaterThan(4.5), reason: text);
      }
    });
  }
}

double _naturalWidth(RenderParagraph paragraph) =>
    paragraph.getMaxIntrinsicWidth(double.infinity);

double _contrast(Color? ink, Color background) {
  if (ink == null) fail('texto sem cor própria');
  final a = ink.computeLuminance() + 0.05;
  final b = background.computeLuminance() + 0.05;
  return a > b ? a / b : b / a;
}
