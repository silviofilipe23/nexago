import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_colors.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/tournaments/domain/discovery_spotlight_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_poster_models.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/discovery_spotlight/spotlight_list_cover.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/discovery_spotlight/spotlight_tone.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_cover_image.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_poster/poster_cover.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_poster/poster_top_bar.dart';

import 'before_poster_support.dart';

const _cancelled = PosterHeader(
  title: 'Open de Verão Areia Viva',
  sport: 'beachVolleyball',
  statusLabel: 'Cancelado',
  statusTone: SpotlightTone.live,
  dimmed: true,
);

const _running = PosterHeader(
  title: 'Open de Verão Areia Viva',
  sport: 'beachVolleyball',
  statusLabel: 'Em andamento',
  statusTone: SpotlightTone.live,
  statusPulses: true,
  barSubtitle: 'Em andamento · 2 jogos ao vivo',
);

final _barTitle = find.descendant(
  of: find.byType(PosterTopBarHost),
  matching: find.byWidgetPredicate(
    (w) => w is Text && w.data == sampleHeader.title && w.style?.fontSize == 14,
  ),
);

bool _buttonsOnPhoto(WidgetTester tester) => tester
    .widgetList<SpotlightGlassButton>(find.byType(SpotlightGlassButton))
    .every((b) => b.onPhoto);

ScrollPosition _scroll(WidgetTester tester) =>
    tester.state<ScrollableState>(find.byType(Scrollable).first).position;

Future<void> _scrollTo(WidgetTester tester, double offset) async {
  _scroll(tester).jumpTo(offset);
  await tester.pump();
}

void main() {
  setUpAll(loadPosterFonts);

  group('PosterCover', () {
    testWidgets('mostra selo, esporte e o nome como título', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpPoster(
        tester,
        scrolled(const PosterCover(header: sampleHeader)),
      );

      expect(find.text('Inscrições abertas'), findsOneWidget);
      expect(find.text('VÔLEI DE PRAIA'), findsOneWidget);
      final name = tester.widget<Text>(find.text(sampleHeader.title));
      expect(name.style?.fontSize, 40);
      expect(name.style?.color, AppColors.white);
      expect(
        tester.getSemantics(find.text(sampleHeader.title)),
        matchesSemantics(label: sampleHeader.title, isHeader: true),
      );
      semantics.dispose();
    });

    testWidgets('a foto sangra no topo e tem a altura prometida', (
      tester,
    ) async {
      await pumpPoster(
        tester,
        scrolled(const PosterCover(header: sampleHeader)),
      );
      final rect = tester.getRect(find.byType(PosterCover));
      expect(rect.top, 0);
      expect(rect.width, 390);
      expect(
        rect.height,
        PosterCover.heightFor(tester.element(find.byType(PosterCover))),
      );
      expect(rect.height, 464);
    });

    testWidgets('no claro o nome branco acaba antes da faixa clara', (
      tester,
    ) async {
      await pumpPoster(
        tester,
        scrolled(const PosterCover(header: longHeader)),
        env: (theme: AppTheme.light, size: smallPhone, textScale: 1.3),
      );
      final cover = tester.getRect(find.byType(PosterCover));
      final name = tester.getRect(find.text(longHeader.title));
      expect(cover.bottom - name.bottom, greaterThanOrEqualTo(32));
    });

    testWidgets('no tablet a capa para na coluna de leitura', (tester) async {
      await pumpPoster(
        tester,
        scrolled(const PosterCover(header: sampleHeader)),
        env: (
          theme: AppTheme.light,
          size: const Size(1024, 1366),
          textScale: 1,
        ),
      );
      expect(tester.getSize(find.byType(SpotlightListCover)).width, 720);
    });

    testWidgets('cancelado fica sem cor e com o ponto parado', (tester) async {
      await pumpPoster(
        tester,
        scrolled(const PosterCover(header: _cancelled)),
        disableAnimations: false,
      );
      expect(
        find.ancestor(
          of: find.byType(TournamentCoverImage),
          matching: find.byType(ColorFiltered),
        ),
        findsOneWidget,
      );
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets(
      'com jogo ao vivo o ponto pulsa, menos com movimento reduzido',
      (tester) async {
        await pumpPoster(
          tester,
          scrolled(const PosterCover(header: _running)),
          disableAnimations: false,
        );
        expect(tester.hasRunningAnimations, isTrue);
        await tester.pump(const Duration(milliseconds: 100));

        await pumpPoster(tester, scrolled(const PosterCover(header: _running)));
        // Um `repeat()` esquecido faria o settle estourar o tempo.
        await tester.pumpAndSettle();
        expect(tester.hasRunningAnimations, isFalse);
      },
    );

    testWidgets('a estrela da nota é ícone, não texto', (tester) async {
      await pumpPoster(tester, scrolled(const PosterCover(header: longHeader)));
      expect(find.text('4,6 · 23 avaliações'), findsOneWidget);
      expect(find.byIcon(Icons.star_rounded), findsOneWidget);
    });
  });

  group('PosterTopBarHost', () {
    testWidgets('no topo só os botões, sobre a foto', (tester) async {
      await pumpPoster(tester, const BeforeScreen());
      expect(_barTitle, findsNothing);
      expect(_buttonsOnPhoto(tester), isTrue);
    });

    for (final theme in [AppTheme.dark, AppTheme.light]) {
      testWidgets(
        'ao rolar fica sólida e com o nome (${theme.brightness.name})',
        (tester) async {
          await pumpPoster(
            tester,
            const BeforeScreen(),
            env: (theme: theme, size: phone, textScale: 1),
          );
          await _scrollTo(tester, 464);

          expect(_barTitle, findsOneWidget);
          expect(_buttonsOnPhoto(tester), isFalse);
          final canvas = theme.colorScheme.surfaceContainerLowest;
          expect(
            find.byWidgetPredicate(
              (w) =>
                  w is DecoratedBox &&
                  w.decoration is BoxDecoration &&
                  (w.decoration as BoxDecoration).color == canvas &&
                  (w.decoration as BoxDecoration).border != null,
            ),
            findsOneWidget,
          );
          expect(
            tester.widget<Text>(_barTitle).style?.color,
            theme.colorScheme.onSurface,
          );

          await _scrollTo(tester, 0);
          expect(_barTitle, findsNothing);
          expect(_buttonsOnPhoto(tester), isTrue);
        },
      );
    }

    testWidgets('o fundo já é sólido quando o texto da capa chega à barra', (
      tester,
    ) async {
      await pumpPoster(tester, const BeforeScreen());
      final barBottom = 47.0 + 60;
      final pill = tester.getRect(find.text('Inscrições abertas'));
      await _scrollTo(tester, pill.top - barBottom);
      expect(_buttonsOnPhoto(tester), isFalse);
    });

    testWidgets('ícones do sistema: claros sobre a foto, do tema na barra', (
      tester,
    ) async {
      Brightness? icons() => tester
          .widgetList<AnnotatedRegion<SystemUiOverlayStyle>>(
            find.descendant(
              of: find.byType(PosterTopBarHost),
              matching: find.byType(AnnotatedRegion<SystemUiOverlayStyle>),
            ),
          )
          .last
          .value
          .statusBarIconBrightness;
      await pumpPoster(
        tester,
        const BeforeScreen(),
        env: (theme: AppTheme.light, size: phone, textScale: 1),
      );
      expect(icons(), Brightness.light);
      await _scrollTo(tester, 464);
      expect(icons(), Brightness.dark);
    });

    testWidgets('botões tocam no topo e durante a inércia', (tester) async {
      var backs = 0;
      var shares = 0;
      await pumpPoster(
        tester,
        BeforeScreen(onBack: () => backs++, onShare: () => shares++),
      );
      await tester.tap(find.bySemanticsLabel('Voltar'));
      await tester.tap(find.bySemanticsLabel('Compartilhar'));

      await tester.flingFrom(
        const Offset(195, 640),
        const Offset(0, -300),
        3000,
      );
      await tester.pump(const Duration(milliseconds: 50));
      expect(_scroll(tester).isScrollingNotifier.value, isTrue);
      await tester.tap(find.bySemanticsLabel('Voltar'));
      await tester.tap(find.bySemanticsLabel('Compartilhar'));

      expect((backs, shares), (2, 2));
      expect(
        tester.getSize(find.byType(SpotlightGlassButton).first),
        const Size(44, 44),
      );
      await tester.pumpAndSettle();
    });

    testWidgets('dia do jogo: nome e situação já no topo, em branco', (
      tester,
    ) async {
      await pumpPoster(
        tester,
        const BeforeScreen(header: _running, titleAlwaysVisible: true),
        env: (theme: AppTheme.light, size: phone, textScale: 1),
      );
      expect(tester.widget<Text>(_barTitle).style?.color, AppColors.white);
      expect(find.text('Em andamento · 2 jogos ao vivo'), findsOneWidget);
      expect(_buttonsOnPhoto(tester), isTrue);

      await _scrollTo(tester, 64);
      expect(_buttonsOnPhoto(tester), isFalse);
      expect(
        tester.widget<Text>(_barTitle).style?.color,
        AppColors.onSurfaceLight,
      );
    });

    testWidgets('carrossel rolando não mexe na barra', (tester) async {
      await pumpPoster(tester, const BeforeScreen());
      await _scrollTo(tester, 200);
      await tester.drag(
        find.text('Feminino Iniciante').first,
        const Offset(-600, 0),
      );
      await tester.pumpAndSettle();
      expect(_barTitle, findsNothing);
    });
  });
}
