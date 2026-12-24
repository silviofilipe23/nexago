import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/tournaments/domain/predictions/ranking/prediction_ranking_view.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_ranking/ranking_compare_game.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_ranking/ranking_compare_tabs.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_ranking/ranking_metrics.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_ranking/ranking_palette.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_ranking/ranking_person_sheet.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_ranking/ranking_sheet_frame.dart';

import 'person_sheet_test_support.dart';
import 'ranking_test_support.dart';
import 'ranking_view_fixtures.dart';

void main() {
  setUpAll(loadRankingFonts);

  Future<void> open(
    WidgetTester tester,
    PredictionPersonSheet sheet, {
    VoidCallback? onAction,
    ValueChanged<String>? onOpenPerson,
    Size size = kRankingPhone,
    double textScale = 1,
  }) async {
    await openRankingSheet(
      tester,
      (context) => showPredictionPersonSheet(
        context,
        sheet: sheet,
        onAction: onAction ?? () {},
        onOpenPerson: onOpenPerson,
      ),
      size: size,
      textScale: textScale,
    );
    await tester.pumpAndSettle();
  }

  Color? colorOf(WidgetTester tester, Finder finder) =>
      tester.widget<Text>(finder).style?.color;

  Color? tagColor(WidgetTester tester, Finder text) {
    final box = tester.widget<Container>(
      find.ancestor(of: text, matching: find.byType(Container)).first,
    );
    return switch (box.decoration) {
      final BoxDecoration decoration => decoration.color,
      _ => null,
    };
  }

  Finder inGame(int index, String text) => find.descendant(
    of: find.byType(RankingCompareGame).at(index),
    matching: find.text(text),
  );

  group('folha de outra pessoa', () {
    testWidgets('mostra a pessoa, os três números e o recorte inicial', (
      tester,
    ) async {
      await open(tester, fixtureOtherSheet());

      expect(find.text('Théo Barros'), findsOneWidget);
      expect(find.text('Intermediário, Goiânia'), findsOneWidget);
      for (final label in ['lugar', 'pontos', 'acertos']) {
        expect(find.text(label), findsOneWidget);
      }
      expect(find.text('Seus palpites e os de Théo'), findsOneWidget);
      expect(
        find.text('12 jogos em comum, dos 16 que já começaram'),
        findsOneWidget,
      );
      expect(
        find.text('Você acertou 1, Théo acertou 1. 1 está ao vivo.'),
        findsOneWidget,
      );
      expect(find.byType(RankingCompareGame), findsNWidgets(3));
      expect(
        find.text('Jogo aberto só entra aqui quando começar.'),
        findsOneWidget,
      );
    });

    testWidgets('começa no recorte indicado', (tester) async {
      final base = fixtureOtherSheet();
      await open(tester, _copy(base, tabs: base.tabs, initialTab: 2));

      expect(find.text('Théo acertou 1.'), findsOneWidget);
      expect(find.byType(RankingCompareGame), findsOneWidget);
    });

    testWidgets('trocar de aba troca o resumo e os jogos', (tester) async {
      await open(tester, fixtureOtherSheet());

      await tester.tap(find.text('iguais'));
      await tester.pumpAndSettle();

      expect(find.text('Vocês acertaram 7 e erraram 2.'), findsOneWidget);
      expect(find.textContaining('Você acertou 1'), findsNothing);
      expect(find.byType(RankingCompareGame), findsNWidgets(9));
    });

    testWidgets('com um só recorte não desenha o seletor', (tester) async {
      final base = fixtureOtherSheet();
      await open(tester, _copy(base, tabs: [base.tabs.last]));

      expect(find.byType(RankingCompareTabs), findsNothing);
      expect(find.text('Théo acertou 1.'), findsOneWidget);
      expect(find.byType(RankingCompareGame), findsOneWidget);
    });

    testWidgets('sem comparação mostra a nota e nenhum seletor', (
      tester,
    ) async {
      await open(tester, fixtureOtherSheet(withCompare: false));

      expect(find.byType(RankingCompareTabs), findsNothing);
      expect(find.byType(RankingCompareGame), findsNothing);
      expect(find.text('Ainda sem jogo para comparar'), findsOneWidget);
      expect(
        find.textContaining('só tem palpites em jogos que não começaram'),
        findsOneWidget,
      );
    });

    testWidgets('sem números nem linha de perfil, os blocos somem', (
      tester,
    ) async {
      await open(
        tester,
        _copy(fixtureOtherSheet(), stats: const [], subtitle: ''),
      );

      expect(find.text('lugar'), findsNothing);
      expect(find.text(''), findsNothing);
    });

    testWidgets('cada etiqueta fica no lado palpitado', (tester) async {
      await open(tester, fixtureOtherSheet());

      double middle(String text) => tester.getCenter(inGame(0, text)).dy;
      expect(middle('Théo'), closeTo(middle('Davi e Ravi'), 1));
      expect(middle('Você'), closeTo(middle('Luan e Breno'), 1));
      expect(tagColor(tester, inGame(0, 'Você')), RankingPalette.contrast);
      expect(tagColor(tester, inGame(0, 'Théo')), RankingPalette.tag);
      expect(
        colorOf(tester, inGame(0, 'Luan e Breno')),
        RankingPalette.softInk,
      );
      expect(colorOf(tester, inGame(0, 'Davi e Ravi')), RankingPalette.ink);
    });

    testWidgets('o peso do nome segue o resultado', (tester) async {
      await open(tester, fixtureOtherSheet());

      FontWeight? weight(int game, String text) =>
          tester.widget<Text>(inGame(game, text)).style?.fontWeight;
      expect(weight(0, 'Davi e Ravi'), FontWeight.w700);
      expect(weight(0, 'Luan e Breno'), FontWeight.w500);
      expect(weight(2, 'Equipe Maré Alta do Cerrado'), FontWeight.w600);
      expect(weight(2, 'Dupla Pé na Areia'), FontWeight.w600);
      expect(
        colorOf(tester, inGame(2, 'Dupla Pé na Areia')),
        RankingPalette.ink,
      );
    });

    testWidgets('ao vivo tem a cor de ao vivo e nenhum vencedor', (
      tester,
    ) async {
      await open(tester, fixtureOtherSheet());

      expect(colorOf(tester, inGame(2, 'Ao vivo')), RankingPalette.live);
      expect(colorOf(tester, inGame(0, 'Théo acertou')), RankingPalette.ink);
      expect(
        find.descendant(
          of: find.byType(RankingCompareGame).at(2),
          matching: find.byIcon(Icons.check_rounded),
        ),
        findsNothing,
      );
    });

    testWidgets('a nota do número segue o tom', (tester) async {
      await open(tester, fixtureOtherSheet());

      expect(colorOf(tester, find.text('subiu 1')), RankingPalette.up);
      expect(colorOf(tester, find.text('2 em jogo')), RankingPalette.softInk);
    });
  });

  testWidgets('folha de quem olha mostra vizinhos, jogos em jogo e a nota', (
    tester,
  ) async {
    await open(tester, fixtureViewerSheet());

    expect(find.text('Pietro Nogueira, 6º'), findsOneWidget);
    expect(find.text('1 ponto atrás de você'), findsOneWidget);
    expect(find.text('Ainda em jogo para você'), findsOneWidget);
    expect(find.byType(RankingCompareGame), findsNWidgets(2));
    expect(find.text('Você'), findsNWidgets(2));
    expect(find.byType(RankingCompareTabs), findsNothing);
    expect(
      find.text('Mais 2 partidas abertas esperam o seu palpite.'),
      findsOneWidget,
    );
  });

  testWidgets('folha de quem olha sem jogo em jogo não mostra o título', (
    tester,
  ) async {
    await open(tester, _copy(fixtureViewerSheet(), pendingGames: const []));

    expect(find.text('Ainda em jogo para você'), findsNothing);
    expect(find.text('Pietro Nogueira, 6º'), findsOneWidget);
  });

  testWidgets('folha de quem olha sem palpite em jogo diz isso na tela', (
    tester,
  ) async {
    await open(
      tester,
      _copy(
        fixtureViewerSheet(),
        pendingGames: const [],
        sectionLine: 'Nenhum palpite em jogo agora',
      ),
    );

    expect(find.text('Ainda em jogo para você'), findsOneWidget);
    expect(find.text('Nenhum palpite em jogo agora'), findsOneWidget);
    expect(find.byType(RankingCompareGame), findsNothing);
  });

  testWidgets(
    'número sem nota não deixa linha vazia nem desalinha os vizinhos',
    (tester) async {
      final handle = tester.ensureSemantics();
      final stats = [
        const PredictionPersonStat(
          value: '6',
          suffix: 'º',
          label: 'lugar',
          note: '',
        ),
        ...fixtureOtherSheet().stats.skip(1),
      ];
      // Em 320 com texto grande "10 de 12" encolhe: é onde a linha escapava.
      for (final (width, scale) in [(390.0, 1.0), (320.0, 1.3)]) {
        await open(
          tester,
          _copy(fixtureOtherSheet(), stats: stats),
          size: Size(width, 844),
          textScale: scale,
        );

        final labels = [
          for (final label in ['lugar', 'pontos', 'acertos'])
            tester.getTopLeft(find.text(label)).dy,
        ];
        final numbers = [
          tester.getBottomLeft(find.text('6')).dy,
          tester.getBottomLeft(find.text('10').first).dy,
        ];
        final cards = [
          for (final label in [
            '6º lugar',
            '10 pontos, 1 a mais que você',
            '10 de 12 acertos, 2 em jogo',
          ])
            tester.getSize(find.bySemanticsLabel(label)).height,
        ];
        expect(find.text(''), findsNothing);
        expect(labels.toSet(), hasLength(1), reason: '$width: $labels');
        expect(numbers.toSet(), hasLength(1), reason: '$width: $numbers');
        expect(cards.toSet(), hasLength(1), reason: '$width: $cards');

        await tester.tap(find.byIcon(Icons.close_rounded));
        await tester.pumpAndSettle();
      }
      handle.dispose();
    },
  );

  group('vizinhos', () {
    const label = 'Pietro Nogueira, 6º. 1 ponto na sua frente';

    testWidgets('o toque fecha a folha e só então abre a pessoa', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final opened = <String>[];
      var actions = 0;
      bool? sheetClosed;
      late BuildContext opener;
      await openRankingSheet(tester, (context) {
        opener = context;
        showPredictionPersonSheet(
          context,
          sheet: fixtureViewerSheet(),
          onAction: () => actions++,
          onOpenPerson: (userId) {
            opened.add(userId);
            sheetClosed = ModalRoute.of(opener)?.isCurrent;
          },
        );
      });
      await tester.pumpAndSettle();
      final node = find.bySemanticsLabel(label);
      expect(
        tester.getSemantics(node),
        isSemantics(isButton: true, hasTapAction: true),
      );
      expect(tester.getSize(node).height, greaterThanOrEqualTo(44));
      expect(find.byIcon(Icons.chevron_right_rounded), findsNWidgets(2));

      final target = tester.getCenter(find.text('Pietro Nogueira, 6º'));
      await tester.tapAt(target);
      await tester.tapAt(target);
      await tester.pumpAndSettle();

      expect(opened, ['pietro-nogueira']);
      expect(sheetClosed, isTrue);
      expect(actions, 0);
      expect(find.text('Bia Monteiro'), findsNothing);
      handle.dispose();
    });

    testWidgets('sem destino são só leitura, sem seta', (tester) async {
      final handle = tester.ensureSemantics();
      await open(tester, fixtureViewerSheet());

      expect(
        tester.getSemantics(find.bySemanticsLabel(label)),
        isSemantics(isButton: false, hasTapAction: false),
      );
      expect(find.byIcon(Icons.chevron_right_rounded), findsNothing);
      await tester.tap(find.text('Pietro Nogueira, 6º'));
      await tester.pumpAndSettle();
      expect(find.text('Bia Monteiro'), findsOneWidget);
      handle.dispose();
    });
  });

  group('fechar', () {
    testWidgets('o botão do pé fecha a folha e age uma vez', (tester) async {
      var calls = 0;
      bool? sheetWasCurrent;
      late BuildContext opener;
      await openRankingSheet(tester, (context) {
        opener = context;
        showPredictionPersonSheet(
          context,
          sheet: fixtureOtherSheet(),
          onAction: () {
            calls++;
            sheetWasCurrent = !(ModalRoute.of(opener)?.isCurrent ?? false);
          },
        );
      });
      await tester.pumpAndSettle();

      final button = tester.getCenter(find.text('Ver perfil de Théo'));
      await tester.tapAt(button);
      await tester.tapAt(button);
      await tester.pumpAndSettle();

      expect(find.text('Théo Barros'), findsNothing);
      expect(find.text('abrir'), findsOneWidget);
      expect(calls, 1);
      expect(sheetWasCurrent, isFalse);
    });

    testWidgets('"Fechar" fecha sem agir', (tester) async {
      var calls = 0;
      await open(tester, fixtureOtherSheet(), onAction: () => calls++);

      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pumpAndSettle();

      expect(find.text('Théo Barros'), findsNothing);
      expect(calls, 0);
    });

    testWidgets('arrastar a alça ou o cabeçalho para baixo fecha', (
      tester,
    ) async {
      for (final grip in [
        find.byType(RankingSheetHandle),
        find.text('Théo Barros'),
      ]) {
        await open(tester, fixtureOtherSheet());

        await tester.fling(grip, const Offset(0, 400), 1500);
        await tester.pumpAndSettle();

        expect(find.text('Théo Barros'), findsNothing);
      }
    });
  });

  testWidgets('leitura de tela: números, abas, jogos e botões em nós únicos', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await open(tester, fixtureOtherSheet());

    expect(find.bySemanticsLabel('6º lugar, subiu 1'), findsOneWidget);
    expect(
      find.bySemanticsLabel('10 de 12 acertos, 2 em jogo'),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(
        'Masculino Intermediário, Grupo B. '
        'Davi e Ravi, venceu, palpite de Théo. '
        'Luan e Breno, seu palpite. Théo acertou',
      ),
      findsOneWidget,
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('3 diferentes')),
      isSemantics(isButton: true, isSelected: true, hasTapAction: true),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('9 iguais')),
      isSemantics(isButton: true, isSelected: false, hasTapAction: true),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Fechar')),
      isSemantics(isButton: true, hasTapAction: true),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Ver perfil de Théo')),
      isSemantics(isButton: true, hasTapAction: true),
    );
    for (final title in ['Théo Barros', 'Seus palpites e os de Théo']) {
      expect(
        tester.getSemantics(find.bySemanticsLabel(title)),
        isSemantics(isHeader: true),
      );
    }
    handle.dispose();
  });

  testWidgets('alvos de toque têm ao menos 44 de lado', (tester) async {
    final handle = tester.ensureSemantics();
    await open(tester, fixtureOtherSheet());

    for (final label in ['Fechar', '9 iguais', 'Ver perfil de Théo']) {
      final size = tester.getSize(find.bySemanticsLabel(label));
      expect(size.width, greaterThanOrEqualTo(44), reason: label);
      expect(size.height, greaterThanOrEqualTo(44), reason: label);
    }
    handle.dispose();
  });

  testWidgets('rola quando passa da altura, com o botão do pé parado', (
    tester,
  ) async {
    await open(tester, fixtureOtherSheet());
    await tester.tap(find.text('iguais'));
    await tester.pumpAndSettle();
    final button = tester.getRect(find.text('Ver perfil de Théo'));
    final note = find.text('Jogo aberto só entra aqui quando começar.');
    expect(tester.getTopLeft(note).dy, greaterThan(kRankingPhone.height));
    expect(
      tester.getSize(find.byType(RankingSheetFrame)).height,
      lessThanOrEqualTo(kRankingPhone.height * 0.94),
    );

    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(0, -2000),
    );
    await tester.pumpAndSettle();

    expect(tester.getBottomLeft(note).dy, lessThan(button.top));
    expect(tester.getRect(find.text('Ver perfil de Théo')), button);
  });

  testWidgets('não estoura em aparelho estreito nem com texto grande', (
    tester,
  ) async {
    final other = fixtureOtherSheet();
    final longName = _copy(
      other,
      person: rankingPerson('Maximilianowellington Albuquerque Vasconcelos'),
      tabs: [
        PredictionCompareTab(
          kind: PredictionCompareTabKind.same,
          count: 1,
          label: 'igual',
          summary: 'Vocês acertaram 1.',
          games: [
            fixtureGame(
              'x',
              outcome: 'Maximilianowellington acertou',
              sideA: 'Equipe Maré Alta do Cerrado',
              viewerPick: 0,
            ),
          ],
        ),
      ],
    );
    for (final width in [320.0, 390.0]) {
      for (final scale in [1.0, 1.3, 2.0]) {
        for (final sheet in [other, longName, fixtureViewerSheet()]) {
          await open(
            tester,
            sheet,
            onOpenPerson: (_) {},
            size: Size(width, 640),
            textScale: scale,
          );
          expect(tester.takeException(), isNull, reason: '$width × $scale');
          await tester.tap(find.byIcon(Icons.close_rounded));
          await tester.pumpAndSettle();
        }
      }
    }
  });

  testWidgets('no tablet a folha fica centrada na largura máxima', (
    tester,
  ) async {
    await open(tester, fixtureOtherSheet(), size: const Size(1024, 1366));

    final rect = tester.getRect(find.byType(RankingSheetFrame));
    expect(rect.width, RankingMetrics.maxContentWidth);
    expect(rect.center.dx, 512);
  });

  testWidgets('continua escura com o app no tema claro', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showPredictionPersonSheet(
              context,
              sheet: fixtureOtherSheet(),
              onAction: () {},
            ),
            child: const Text('abrir'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    final brightness = Theme.of(
      tester.element(find.text('Théo Barros')),
    ).brightness;

    final surface = tester.widget<Material>(
      find
          .descendant(
            of: find.byType(RankingSheetFrame),
            matching: find.byType(Material),
          )
          .first,
    );
    expect(brightness, Brightness.dark);
    expect(surface.color, RankingPalette.raised);
    expect(colorOf(tester, find.text('Théo Barros')), RankingPalette.ink);
  });

  testWidgets('com movimento reduzido a folha aparece direto', (tester) async {
    await openRankingSheet(
      tester,
      (context) => showPredictionPersonSheet(
        context,
        sheet: fixtureOtherSheet(),
        onAction: () {},
      ),
      disableAnimations: true,
    );
    await tester.pump();
    await tester.pump();
    final top = tester.getTopLeft(find.byType(RankingSheetFrame)).dy;
    await tester.pumpAndSettle();

    expect(tester.getTopLeft(find.byType(RankingSheetFrame)).dy, top);
  });
}

PredictionPersonSheet _copy(
  PredictionPersonSheet base, {
  PredictionRankingPerson? person,
  String? subtitle,
  List<PredictionPersonStat>? stats,
  List<PredictionCompareTab>? tabs,
  int? initialTab,
  List<PredictionCompareGame>? pendingGames,
  String? sectionLine,
}) => PredictionPersonSheet(
  person: person ?? base.person,
  isViewer: base.isViewer,
  subtitle: subtitle ?? base.subtitle,
  stats: stats ?? base.stats,
  sectionTitle: base.sectionTitle,
  sectionLine: sectionLine ?? base.sectionLine,
  tabs: tabs ?? base.tabs,
  initialTab: initialTab ?? base.initialTab,
  neighbors: base.neighbors,
  pendingGames: pendingGames ?? base.pendingGames,
  note: base.note,
  actionKind: base.actionKind,
  actionLabel: base.actionLabel,
);
