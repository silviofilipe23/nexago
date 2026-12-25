import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/category_scoreboard/category_scoreboard_view.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_palette.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_sheet_head.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_sheet_mine.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_sheet_row.dart';

import 'sheet_test_support.dart';
import 'sheet_view_fixtures.dart';

void main() {
  setUpAll(loadScoreboardFonts);

  late List<String> calls;
  setUp(() => calls = []);

  Future<void> pump(
    WidgetTester tester,
    Widget child, {
    double width = 390,
    double textScale = 1,
    Brightness brightness = Brightness.dark,
  }) async {
    useScreen(tester, width: width, textScale: textScale);
    await tester.pumpWidget(
      scoreboardApp(
        Align(alignment: Alignment.topLeft, child: child),
        brightness: brightness,
        reduceMotion: true,
      ),
    );
  }

  ScoreboardSheetRow rowOf(ScoreboardRow row) => ScoreboardSheetRow(
    row: row,
    isFirst: true,
    onTap: () => calls.add('linha'),
    onToggleFollow: () => calls.add('seguir'),
  );

  ScoreboardPalette palette(WidgetTester tester) =>
      ScoreboardPalette.of(tester.element(find.byType(ScoreboardSheetRow)));
  Color? colorOf(WidgetTester tester, String text) =>
      tester.widget<Text>(find.text(text).first).style?.color;

  final scheduled = scheduledRow(
    12,
    '15:40',
    'Quadra 1',
    'Grupo B',
    'Rê e Gabi',
    'Malu e Isa',
  );

  group('linha', () {
    testWidgets('a linha e o sino são dois toques diferentes', (tester) async {
      await pump(tester, rowOf(scheduled));

      await tester.tap(find.text('Rê e Gabi'));
      await tester.tap(
        find.bySemanticsLabel(
          'Seguir o jogo 12, o placar vai para a tela bloqueada',
        ),
      );

      expect(calls, ['linha', 'seguir']);
    });

    testWidgets('encerrada: a dupla do atleta em laranja mesmo perdendo', (
      tester,
    ) async {
      await pump(
        tester,
        rowOf(doneRow(5, 'Grupo A', 'Bia e Lu', 'Sol e Vivi', [(19, 21)])),
      );

      final colors = palette(tester);
      expect(colorOf(tester, 'Bia e Lu'), colors.mineInk);
      expect(colorOf(tester, 'Sol e Vivi'), colors.ink);
      expect(colorOf(tester, '19'), colors.mutedInk);
      expect(colorOf(tester, '21'), colors.ink);
      expect(colorOf(tester, '#5'), colors.mutedInk);
    });

    testWidgets('ao vivo: lugar e set em curso em vermelho', (tester) async {
      await pump(
        tester,
        rowOf(
          const ScoreboardRow(
            matchId: 'j16',
            state: ScoreboardMatchState.live,
            numberLabel: '#16',
            placeLabel: 'Ao vivo',
            placeTone: ScoreboardRowTone.live,
            sideA: ScoreboardRowSide(
              name: 'Sol e Vivi',
              cells: [
                ScoreboardRowCell(text: '21', tone: ScoreboardCellTone.won),
                ScoreboardRowCell(text: '12', tone: ScoreboardCellTone.live),
              ],
            ),
            sideB: ScoreboardRowSide(name: 'Bia e Lu'),
            opensDetail: false,
            semanticsLabel: 'Pôr no palco o jogo 16',
          ),
        ),
      );

      final colors = palette(tester);
      expect(colorOf(tester, 'Ao vivo'), colors.liveInk);
      expect(colorOf(tester, '12'), colors.liveInk);
      expect(colorOf(tester, '#16'), colors.ink);
    });

    testWidgets('a definir é mais baixa que as outras', (tester) async {
      final pending = pendingRow(
        16,
        '11:00',
        'Central',
        'Final',
        'Vencedor do jogo 13',
        'Vencedor do jogo 14',
        tone: ScoreboardRowTone.gold,
      );
      await pump(tester, rowOf(pending));
      final colors = palette(tester);

      expect(tester.getSize(find.byType(ScoreboardSheetRow)).height, 50);
      expect(colorOf(tester, 'Vencedor do jogo 13'), colors.mutedInk);
      expect(colorOf(tester, 'Final'), colors.goldInk);

      await pump(tester, rowOf(scheduled));
      expect(tester.getSize(find.byType(ScoreboardSheetRow)).height, 58);
    });

    testWidgets('cancelada não mostra placar', (tester) async {
      const cells = [
        ScoreboardRowCell(text: '7', tone: ScoreboardCellTone.lost),
      ];
      await pump(
        tester,
        rowOf(
          const ScoreboardRow(
            matchId: 'j3',
            state: ScoreboardMatchState.canceled,
            numberLabel: '#3',
            placeLabel: 'Cancelada',
            placeTone: ScoreboardRowTone.muted,
            sideA: ScoreboardRowSide(name: 'Tati e Mel', cells: cells),
            sideB: ScoreboardRowSide(name: 'Rê e Gabi', cells: cells),
            opensDetail: true,
            semanticsLabel: 'Abrir a partida 3',
          ),
        ),
      );

      expect(find.text('7'), findsNothing);
      expect(find.text('Cancelada'), findsOneWidget);
    });

    testWidgets('com letra grande a linha cresce em vez de cortar', (
      tester,
    ) async {
      await pump(tester, rowOf(scheduled), width: 320, textScale: 2);

      expect(tester.takeException(), isNull);
      expect(
        tester.getSize(find.byType(ScoreboardSheetRow)).height,
        greaterThan(58),
      );
    });
  });

  group('bloco do próximo jogo', () {
    final next = saturday.myNext!;

    ScoreboardMyNextBlock block() => ScoreboardMyNextBlock(
      next: next,
      onTap: () => calls.add('bloco'),
      onToggleFollow: () => calls.add('seguir'),
    );

    testWidgets('o sino, por cima, não dispara o bloco', (tester) async {
      await pump(tester, block());

      await tester.tap(
        find.bySemanticsLabel(
          'Seguir o jogo 11, o placar vai para a tela bloqueada',
        ),
      );
      await tester.tap(find.text('contra Duda e Jô'));

      expect(calls, ['seguir', 'bloco']);
    });

    for (final width in [320.0, 390.0, 720.0]) {
      testWidgets('tem a altura com que o encaixe de baixo conta em $width', (
        tester,
      ) async {
        await pump(tester, block(), width: width, textScale: 2);

        expect(tester.takeException(), isNull);
        expect(tester.getSize(find.byType(ScoreboardMyNextBlock)).height, 120);
      });
    }
  });

  group('cartões do dia', () {
    testWidgets('dois enchem a largura, e o toque diz qual', (tester) async {
      await pump(
        tester,
        ScoreboardMyDayCards(cards: kickoff.myDay, onTap: calls.add),
      );

      final second = find.bySemanticsLabel(RegExp('^Jogo 11'));
      expect(tester.getRect(second).right, 390 - 12);
      await tester.tap(second);

      expect(calls, ['j11']);
      expect(tester.getSize(find.byType(ScoreboardMyDayCards)).height, 112);
    });

    testWidgets('em tela estreita rolam para o lado', (tester) async {
      await pump(
        tester,
        ScoreboardMyDayCards(cards: kickoff.myDay, onTap: calls.add),
        width: 320,
      );
      final second = find.bySemanticsLabel(RegExp('^Jogo 11'));
      expect(tester.getRect(second).right, greaterThan(320));

      await tester.drag(
        find.byType(ScoreboardMyDayCards),
        const Offset(-200, 0),
      );
      await tester.pumpAndSettle();

      expect(tester.getRect(second).right, 320 - 12);
    });
  });

  group('cabeça', () {
    Widget head({bool isHigh = false, ScoreboardHead? value}) => SizedBox(
      width: double.infinity,
      child: ScoreboardSheetHead(
        head: value ?? saturday.head,
        isHigh: isHigh,
        onTap: () => calls.add('cabeça'),
      ),
    );

    testWidgets('diz o que o toque faz em cada encaixe', (tester) async {
      await pump(tester, head());
      expect(
        find.bySemanticsLabel(
          '8 de 16 jogos encerrados, 2 ao vivo. Subir a folha',
        ),
        findsOneWidget,
      );

      await pump(tester, head(isHigh: true));
      expect(
        find.bySemanticsLabel(
          '8 de 16 jogos encerrados, 2 ao vivo. Baixar a folha',
        ),
        findsOneWidget,
      );
    });

    testWidgets('cabe com texto longo, letra grande e 200 jogos', (
      tester,
    ) async {
      await pump(
        tester,
        head(
          value: ScoreboardHead(
            title: '148 de 200 jogos encerrados',
            subtitle: '12 vitórias, 11 derrotas',
            ticks: List.filled(200, ScoreboardTick.done),
          ),
        ),
        width: 320,
        textScale: 2,
        brightness: Brightness.light,
      );

      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byType(ScoreboardSheetHead)).height, 60);
    });
  });
}
