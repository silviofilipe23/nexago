import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_colors.dart';
import 'package:nexago_app/features/tournaments/domain/discovery_spotlight_models.dart';
import 'package:nexago_app/features/tournaments/domain/league_season/league_season_view.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/discovery_spotlight/spotlight_steps_bar.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/league_season/season_button.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/league_season/season_page_frame.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/league_season/season_stage_cover.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/league_season/season_stage_finished_page.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/league_season/season_stage_offer.dart';

import 'season_stage_fixtures.dart';

void main() {
  setUpAll(loadSeasonFonts);

  Color? buttonFill(WidgetTester tester) {
    final container = tester.widget<Container>(
      find.descendant(
        of: find.byType(SeasonButton),
        matching: find.byType(Container),
      ),
    );
    return (container.decoration! as BoxDecoration).color;
  }

  Finder richText(String text) => find.textContaining(text, findRichText: true);

  group('etapa aberta', () {
    const openTournament =
        'Open de Verão Areia Viva. 16 e 17 jan 2027, sáb e dom. '
        'Arena Areia Viva, Goiânia. Abrir torneio';

    testWidgets('desenha a contagem, o torneio, a oferta e a frase', (
      tester,
    ) async {
      await pumpPage(tester, openPage());

      for (final text in [
        'Etapa 6',
        'Inscrições abertas',
        'Faltam',
        '24',
        'dias',
        'Open de Verão Areia Viva',
        '16 e 17 jan 2027, sáb e dom',
        'Arena Areia Viva, Goiânia',
        'Feminino Intermediário',
        'até qui 14 jan, 23:59',
        'Sobram 3 vagas',
        '9/12 duplas',
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
      expect(richText('por dupla'), findsOneWidget);
      expect(richText('atrás da zona da Grande Final.'), findsOneWidget);
    });

    testWidgets('o botão laranja leva a página e a ação', (tester) async {
      final taps = await pumpPage(tester, openPage());

      expect(buttonFill(tester), AppColors.brand);
      expectTapTargets(tester, ['Inscrever-se na Etapa 6', openTournament]);
      await tester.tap(find.bySemanticsLabel('Inscrever-se na Etapa 6'));
      expect(taps.log, ['action:t6:register']);
    });

    testWidgets('já inscrita: situação à vista e botão neutro', (tester) async {
      final taps = await pumpPage(
        tester,
        openPage(),
        offers: {
          't6': LeagueStageOfferView(
            category: categoryOffer(),
            myStatus: 'Inscrição confirmada',
            action: const LeagueStageAction(
              kind: LeagueStageActionKind.viewRegistration,
              label: 'Ver minha inscrição',
            ),
          ),
        },
      );

      expect(buttonFill(tester), isNot(AppColors.brand));
      expect(
        tester.getBottomLeft(find.text('Inscrição confirmada')).dy,
        lessThan(tester.getTopLeft(find.byType(SeasonButton)).dy),
      );
      await tester.tap(find.bySemanticsLabel('Ver minha inscrição'));
      expect(taps.log, ['action:t6:viewRegistration']);
    });

    testWidgets('oferta ainda carregando: esqueleto e nenhum botão', (
      tester,
    ) async {
      await pumpPage(tester, openPage(), offers: const {});

      expect(find.byType(SeasonStageOfferSkeleton), findsOneWidget);
      expect(find.byType(SeasonButton), findsNothing);
      expect(find.text('Open de Verão Areia Viva'), findsOneWidget);
    });

    testWidgets('sem a categoria de quem olha fica só a ação', (tester) async {
      await pumpPage(
        tester,
        openPage(),
        offers: const {
          't6': LeagueStageOfferView(
            action: LeagueStageAction(
              kind: LeagueStageActionKind.openTournament,
              label: 'Ver a etapa',
            ),
          ),
        },
      );

      expect(find.byType(SeasonStageOffer), findsNothing);
      expect(find.bySemanticsLabel('Ver a etapa'), findsOneWidget);
    });

    testWidgets('mostra por que quem olha não pode entrar', (tester) async {
      await pumpPage(
        tester,
        openPage(),
        offers: {
          't6': LeagueStageOfferView(
            category: categoryOffer(blockedMessage: 'Categoria feminina.'),
            action: registerAction,
          ),
        },
      );

      expect(find.text('Categoria feminina.'), findsOneWidget);
    });

    testWidgets('o nome e a capa abrem o torneio', (tester) async {
      final taps = await pumpPage(tester, openPage());

      await tester.tap(find.bySemanticsLabel(openTournament));
      await tester.tapAt(const Offset(320, 260));
      expect(taps.log, ['tournament:t6', 'tournament:t6']);
    });

    testWidgets('outro torneio da etapa abre pelo id dele', (tester) async {
      final taps = await pumpPage(
        tester,
        openPage(
          otherTournaments: const [
            LeagueStageTournamentLink(
              tournamentId: 't6b',
              name: 'Copa Cerrado Beach',
              detail: '16 e 17 jan · Arena Cerrado Beach',
            ),
          ],
        ),
      );
      const label =
          'Copa Cerrado Beach. 16 e 17 jan · Arena Cerrado Beach. '
          'Abrir torneio';

      expect(find.text('Outros torneios desta etapa'), findsOneWidget);
      await tester.ensureVisible(find.bySemanticsLabel(label));
      await tester.pumpAndSettle();
      expectTapTargets(tester, [label]);
      await tester.tap(find.bySemanticsLabel(label));
      expect(taps.log, ['tournament:t6b']);
    });

    testWidgets('palavra no lugar do número cabe na largura', (tester) async {
      await pumpPage(
        tester,
        openPage(
          headline: const LeagueStageHeadline(
            value: 'Ao vivo',
            unit: '3 jogos agora',
          ),
          statusLabel: 'Ao vivo',
          statusTone: SpotlightTone.live,
          statusPulses: true,
          standing: null,
        ),
        size: const Size(360, 640),
      );

      expect(find.text('Ao vivo'), findsNWidgets(2));
      expect(find.text('3 jogos agora'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('marcas de vaga', () {
    Future<int> marksFor(WidgetTester tester, int total) async {
      await pumpSeason(
        tester,
        SeasonSpotsMeter(category: categoryOffer(total: total)),
      );
      return find
          .descendant(
            of: find.byType(SeasonSpotsMeter),
            matching: find.byType(Expanded),
          )
          .evaluate()
          .length;
    }

    testWidgets('uma por vaga até 24, barra contínua acima', (tester) async {
      expect(await marksFor(tester, 12), 12);
      expect(await marksFor(tester, 24), 24);
      expect(await marksFor(tester, 25), 0);
      expect(find.byType(SpotlightFillBar), findsOneWidget);
    });

    testWidgets('sem capacidade definida não há marcas', (tester) async {
      await pumpSeason(
        tester,
        SeasonStageOffer(
          category: categoryOffer(
            total: 0,
            spotsLabel: 'Vagas a confirmar',
            spotsCounter: null,
          ),
        ),
      );

      expect(find.byType(SeasonSpotsMeter), findsNothing);
      expect(find.text('Vagas a confirmar'), findsOneWidget);
    });
  });

  group('etapa encerrada', () {
    testWidgets('mostra a colocação, os pontos e que o resultado conta', (
      tester,
    ) async {
      await pumpPage(tester, finishedPage());

      for (final text in [
        'Encerrada',
        '5º',
        '200\u00A0pts',
        'Conta para o ranking',
        'Pódio Feminino Intermediário',
        '13 duplas pontuaram',
        'Marina Prado',
        'Jú Sampaio',
        'MP',
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
    });

    testWidgets('resultado descartado leva o traço', (tester) async {
      await pumpPage(
        tester,
        finishedPage(
          result: const LeagueStageViewerResult(
            placeLabel: 'Quartas',
            pointsLabel: '120\u00A0pts',
            counts: false,
            note: 'Descartado: os 4 melhores valem mais',
          ),
        ),
      );

      expect(find.text('Quartas'), findsOneWidget);
      expect(find.byIcon(Icons.remove_rounded), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('sem nota: só a colocação e os pontos', (tester) async {
      const result = LeagueStageViewerResult(
        placeLabel: '1º',
        pointsLabel: '500\u00A0pts',
        counts: true,
        note: '',
      );
      await pumpPage(tester, finishedPage(result: result));

      expect(find.text('500\u00A0pts'), findsOneWidget);
      expect(find.byType(SeasonNoticeLine), findsNothing);
      expect(find.text('Conta para o ranking'), findsNothing);
    });

    testWidgets('quem não pontuou lê a nota em dois corpos', (tester) async {
      await pumpPage(tester, finishedPage(result: null, missed: missedNote));

      expect(find.text('Sem pontos nesta etapa'), findsOneWidget);
      expect(find.text('Seus outros 4 resultados contam.'), findsOneWidget);
    });

    testWidgets('quem visita vê a data e as inscritas', (tester) async {
      await pumpPage(
        tester,
        finishedPage(result: null, enrolled: '38 duplas inscritas na etapa'),
      );

      expect(find.text('10 e 11 out'), findsOneWidget);
      expect(find.text('38 duplas inscritas na etapa'), findsOneWidget);
      expect(find.text('10 e 11 out 2026, sáb e dom'), findsOneWidget);
    });

    testWidgets('sem torneio ligado não há botão nem toque na capa', (
      tester,
    ) async {
      final taps = await pumpPage(tester, finishedPage(tournamentId: ''));

      expect(find.byType(SeasonButton), findsNothing);
      expect(find.bySemanticsLabel(RegExp('Abrir torneio')), findsNothing);
      await tester.tap(find.text('Open Pé na Areia'));
      await tester.tapAt(const Offset(320, 220));
      expect(taps.log, isEmpty);

      await tester.tap(find.text('Marina Prado'));
      expect(taps.log, ['team:team1']);
    });

    testWidgets('cada toque leva o id certo', (tester) async {
      final taps = await pumpPage(tester, finishedPage());
      const champion = '1º lugar: Marina Prado e Jú Sampaio. Perfil da dupla';

      expectTapTargets(tester, ['Ver pódio', 'Abrir torneio', champion]);
      await tester.tap(find.bySemanticsLabel('Ver pódio'));
      await tester.tap(find.bySemanticsLabel('Abrir torneio'));
      await tester.tap(find.bySemanticsLabel(champion));
      expect(taps.log, ['podium:t3', 'tournament:t3', 'team:team1']);
    });

    testWidgets('sem pódio a seção some', (tester) async {
      await pumpPage(tester, finishedPage(podium: const []));

      expect(find.textContaining('Pódio Feminino'), findsNothing);
      expect(find.text('13 duplas pontuaram'), findsNothing);
    });

    testWidgets('nomes longos e quarteto cabem no degrau', (tester) async {
      await pumpPage(
        tester,
        finishedPage(
          podium: [
            stepOf(2, ['Maria Carolina Albuquerque', 'Ana Beatriz Cavalcanti']),
            stepOf(
              1,
              ['Sacadas do Cerrado'],
              initials: ['RL', 'JP', 'DR', 'CN'],
            ),
            stepOf(3, ['Tatiana Vasconcelos', 'Nina Figueiredo']),
          ],
        ),
        size: const Size(360, 640),
        textScale: 1.3,
      );

      expect(tester.takeException(), isNull);
      expect(find.text('CN'), findsOneWidget);
    });

    test('separa a primeira frase do resto', () {
      expect(splitFirstSentence('Uma. Duas.'), ('Uma', 'Duas.'));
      expect(splitFirstSentence('Só uma.'), ('Só uma', ''));
      expect(splitFirstSentence('Sem ponto'), ('Sem ponto', ''));
    });
  });

  testWidgets('etapa prevista: textos e nenhum botão', (tester) async {
    await pumpPage(tester, plannedPage);

    for (final text in [
      'Etapa 6',
      'Em breve',
      'Etapa de Verão',
      'Janeiro de 2027',
      plannedPage.message,
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(find.byType(SeasonButton), findsNothing);
  });

  testWidgets('em 360×640 com letra grande o corpo rola até o fim', (
    tester,
  ) async {
    await pumpPage(
      tester,
      openPage(),
      size: const Size(360, 640),
      textScale: 1.3,
    );
    final body = find.descendant(
      of: find.byType(SeasonPageFrame),
      matching: find.byType(SingleChildScrollView),
    );
    final area = tester.getRect(body);
    // O pé do corpo some no degradê: o texto tem de parar acima dele.
    void expectInView(Finder finder) {
      final rect = tester.getRect(finder);
      expect(rect.top, greaterThanOrEqualTo(area.top));
      expect(rect.bottom, lessThanOrEqualTo(area.bottom - 15));
    }

    for (final target in [
      richText('por dupla'),
      find.text('Sobram 3 vagas'),
      richText('Um melhor aqui entra'),
    ]) {
      await tester.dragUntilVisible(target, body, const Offset(0, -40));
      for (var i = 0; i < 20; i++) {
        if (tester.getRect(target).bottom <= area.bottom - 16) break;
        await tester.drag(body, const Offset(0, -40));
        await tester.pump();
      }
      expectInView(target);
    }
    expect(find.bySemanticsLabel('Inscrever-se na Etapa 6'), findsOneWidget);
  });

  testWidgets('no claro a capa termina antes do bloco da oferta', (
    tester,
  ) async {
    await pumpPage(tester, openPage(), brightness: Brightness.light);

    final cover = tester.getRect(find.byType(SeasonStageCover));
    final place = tester.getRect(find.text('Arena Areia Viva, Goiânia'));
    final offer = tester.getRect(find.byType(SeasonStageOffer));
    expect(cover.bottom - place.bottom, closeTo(14, 0.5));
    expect(offer.top - cover.bottom, closeTo(14, 0.5));
  });

  final scenes = {
    'aberta': openPage(),
    'encerrada': finishedPage(),
    'sem pontos': finishedPage(result: null, missed: missedNote),
    'visita': finishedPage(result: null, enrolled: '38 duplas inscritas'),
    'sem torneio': finishedPage(tournamentId: ''),
    'prevista': plannedPage,
  };
  for (final MapEntry(key: name, value: page) in scenes.entries) {
    for (final brightness in Brightness.values) {
      testWidgets('$name com letra grande em 360×640, ${brightness.name}', (
        tester,
      ) async {
        await pumpPage(
          tester,
          page,
          size: const Size(360, 640),
          textScale: 1.3,
          brightness: brightness,
        );
        expect(tester.takeException(), isNull);

        await tester.drag(find.byType(PageView), const Offset(0, -300));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }
  }
}
