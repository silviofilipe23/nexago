import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/tournaments/domain/discovery_spotlight_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_poster_models.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/discovery_spotlight/spotlight_steps_bar.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_poster/poster_action_bar.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_poster/poster_atoms.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_poster/poster_facts_block.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_poster/poster_prizes_section.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_poster/poster_skeleton.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_poster/poster_teams_strip.dart';

import '../../../core/theme/state_tone_contrast.dart';
import 'before_poster_support.dart';

Widget _bar(PosterAction action, {VoidCallback? onPressed}) => Align(
  alignment: Alignment.bottomCenter,
  child: PosterActionBar(action: action, onPressed: onPressed ?? () {}),
);

Future<void> _scrollThrough(WidgetTester tester) async {
  final position = tester
      .state<ScrollableState>(find.byType(Scrollable).first)
      .position;
  for (var y = 0.0; y < position.maxScrollExtent; y += 200) {
    position.jumpTo(y);
    await tester.pump();
  }
  position.jumpTo(position.maxScrollExtent);
  await tester.pump();
}

void main() {
  setUpAll(loadPosterFonts);

  group('quando, onde e vagas', () {
    testWidgets('lado a lado em 390, empilhado em 320', (tester) async {
      const block = PosterFactsBlock(facts: sampleFacts);
      await pumpPoster(tester, scrolled(block));
      expect(
        tester.getTopLeft(find.text('Arena Areia Viva')).dy,
        tester.getTopLeft(find.text('16 e 17 jan')).dy,
      );
      await pumpPoster(
        tester,
        scrolled(block),
        env: (theme: AppTheme.dark, size: smallPhone, textScale: 1),
      );
      expect(
        tester.getTopLeft(find.text('Arena Areia Viva')).dy,
        greaterThan(tester.getBottomLeft(find.text('16 e 17 jan')).dy),
      );
    });

    testWidgets('sem capacidade definida não há barra', (tester) async {
      await pumpPoster(
        tester,
        scrolled(const PosterCapacityBlock(capacity: sampleCapacity)),
      );
      expect(find.byType(SpotlightFillBar), findsOneWidget);
      expect(find.text('38/48 duplas'), findsOneWidget);

      await pumpPoster(
        tester,
        scrolled(
          const PosterCapacityBlock(
            capacity: PosterCapacity(label: 'Vagas a confirmar'),
          ),
        ),
      );
      expect(find.byType(SpotlightFillBar), findsNothing);
      expect(find.text('Vagas a confirmar'), findsOneWidget);
    });

    testWidgets('minha inscrição: toque, seta e tom legível', (tester) async {
      var taps = 0;
      for (final theme in [AppTheme.dark, AppTheme.light]) {
        for (final tone in [
          SpotlightTone.win,
          SpotlightTone.pending,
          SpotlightTone.live,
        ]) {
          final block = PosterMyStatusBlock(
            status: PosterMyStatus(
              title: 'Falta sua dupla aceitar o convite',
              tone: tone,
              detail: 'Feminino Iniciante',
            ),
            onTap: () => taps++,
          );
          await pumpPoster(
            tester,
            scrolled(block),
            env: (theme: theme, size: smallPhone, textScale: 1.3),
          );
          expect(
            expectStateTonesLegible(tester, find.byType(PosterMyStatusBlock)),
            hasLength(1),
          );
        }
      }
      expect(find.byIcon(Icons.chevron_right_rounded), findsOneWidget);
      await tester.tap(find.text('Feminino Iniciante'));
      expect(taps, 1);
    });
  });

  group('quem já está dentro', () {
    testWidgets('abre a equipe, ou a lista inteira', (tester) async {
      final teams = <String>[];
      var all = 0;
      await pumpPoster(
        tester,
        scrolled(
          PosterTeamsStrip(
            preview: sampleTeams,
            onOpenAll: () => all++,
            onOpenTeam: (t) => teams.add(t.teamId),
          ),
        ),
      );
      await tester.tap(find.bySemanticsLabel('Bia Rocha e Lu Prado'));
      await tester.tap(find.text('+32'));
      await tester.tap(find.text('Quem já está dentro'));
      expect(teams, ['t1']);
      expect(all, 2);
    });

    testWidgets('sem ninguém de fora não há "Ver todas"', (tester) async {
      await pumpPoster(
        tester,
        scrolled(
          PosterTeamsStrip(
            preview: PosterTeamsPreview(teams: sampleTeams.teams),
            onOpenAll: () {},
          ),
        ),
      );
      expect(find.text('Ver todas'), findsNothing);
    });
  });

  group('premiação', () {
    testWidgets('linha abre a categoria; sem linhas, só o total', (
      tester,
    ) async {
      final opened = <String>[];
      await pumpPoster(
        tester,
        scrolled(
          PosterPrizesSection(prizes: samplePrizes, onOpenCategory: opened.add),
        ),
      );
      await tester.tap(find.text('Misto Livre'));
      expect(opened, ['mix']);

      await pumpPoster(
        tester,
        scrolled(
          const PosterPrizesSection(
            prizes: PosterPrizes(
              totalLabel: r'R$ 6.000',
              caption: 'em prêmios',
            ),
          ),
        ),
      );
      expect(find.text(r'R$ 6.000'), findsOneWidget);
      expect(find.text('1º'), findsNothing);
      // A imagem acaba dentro da própria seção.
      final section = tester.getRect(find.byType(PosterPrizesSection));
      final image = tester.getRect(find.byType(Image));
      expect(image.bottom, lessThanOrEqualTo(section.bottom));
      expect(image.top, greaterThanOrEqualTo(section.top));
    });

    testWidgets('coluna sem prêmio some; valor grande desce de linha', (
      tester,
    ) async {
      await pumpPoster(
        tester,
        scrolled(const PosterPrizesSection(prizes: worstPrizes)),
      );
      expect(find.text('2º'), findsOneWidget);
      expect(find.text('3º'), findsNothing);
      expect(
        tester.getTopLeft(find.text(r'R$ 125.000,50')).dy,
        greaterThan(
          tester.getBottomLeft(find.text(worstPrizes.rows.first.title)).dy,
        ),
      );
    });
  });

  group('barra de ação', () {
    testWidgets('sem ação não ocupa nada', (tester) async {
      await pumpPoster(tester, _bar(const PosterAction.none()));
      expect(tester.getSize(find.byType(PosterActionBar)), Size.zero);
    });

    testWidgets('pílula de 64 com botão de 56, e o toque chega', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      var taps = 0;
      await pumpPoster(tester, _bar(startingAction, onPressed: () => taps++));
      expect(tester.getSize(find.byType(PosterPillButton)).height, 56);
      expect(find.text('a partir de'), findsOneWidget);
      expect(
        tester.getSemantics(find.bySemanticsLabel(r'a partir de R$ 120')),
        isSemantics(isLiveRegion: true),
      );
      await tester.tap(find.text('Inscrever minha dupla'));
      expect(taps, 1);
      semantics.dispose();
    });

    testWidgets('sem legenda nem valor o botão ocupa a largura', (
      tester,
    ) async {
      await pumpPoster(
        tester,
        _bar(
          const PosterAction(
            kind: PosterActionKind.focus,
            label: 'Entrar no Modo Focus',
          ),
        ),
      );
      expect(tester.getSize(find.byType(PosterPillButton)).width, 350);
    });

    testWidgets('no tablet para em 560', (tester) async {
      await pumpPoster(
        tester,
        _bar(
          const PosterAction(kind: PosterActionKind.review, label: 'Avaliar'),
        ),
        env: (theme: AppTheme.dark, size: const Size(1024, 1366), textScale: 1),
      );
      expect(tester.getSize(find.byType(PosterPillButton)).width, 560);
    });

    for (final env in posterEnvs) {
      testWidgets('preço inteiro e reserva suficiente: ${envName(env)}', (
        tester,
      ) async {
        for (final action in [startingAction, longAction]) {
          await pumpPoster(tester, _bar(action), env: env);
          final value = tester.renderObject<RenderBox>(
            find.text(action.value!),
          );
          expect(
            value.size.width,
            greaterThanOrEqualTo(
              value.getMaxIntrinsicWidth(double.infinity) - 0.5,
            ),
          );
          final context = tester.element(find.byType(PosterActionBar));
          const fade = 40;
          expect(
            PosterActionBar.reservedHeight(context),
            greaterThanOrEqualTo(
              tester.getSize(find.byType(PosterActionBar)).height - fade,
            ),
          );
          expect(tester.takeException(), isNull);
        }
      });
    }

    testWidgets('fora da pílula o toque passa para o conteúdo', (tester) async {
      var behind = 0;
      await pumpPoster(
        tester,
        Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => behind++,
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: PosterActionBar(action: startingAction, onPressed: () {}),
            ),
          ],
        ),
      );
      final top = tester.getTopLeft(find.byType(PosterActionBar));
      await tester.tapAt(top + const Offset(195, 10));
      expect(behind, 1);
    });
  });

  testWidgets('esqueleto anuncia e para com movimento reduzido', (
    tester,
  ) async {
    for (final env in posterEnvs) {
      await pumpPoster(tester, const PosterSkeleton(), env: env);
      expect(tester.takeException(), isNull);
    }
    expect(find.bySemanticsLabel('Carregando'), findsOneWidget);
    await tester.pumpAndSettle();
  });

  for (final env in posterEnvs) {
    testWidgets('tela inteira sem estouro: ${envName(env)}', (tester) async {
      await pumpPoster(tester, const BeforeScreen(), env: env);
      await _scrollThrough(tester);
      expect(tester.takeException(), isNull);
      expect(
        expectBrandTextLegible(tester, find.byType(PosterPrizesSection)),
        contains('1º'),
      );

      for (final categories in [
        worstCategories,
        const [bigCategory],
      ]) {
        await pumpPoster(tester, const SizedBox.shrink(), env: env);
        await pumpPoster(
          tester,
          BeforeScreen(
            header: longHeader,
            facts: longFacts,
            categories: categories,
            prizes: worstPrizes,
            action: longAction,
          ),
          env: env,
        );
        await _scrollThrough(tester);
        expect(tester.takeException(), isNull);
      }
    });
  }
}
