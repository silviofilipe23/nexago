import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_metrics.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_shortcut.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_shortcut_menu.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_tile.dart';

const _tileKey = Key('tile');
const _innerKey = Key('inner');

/// O que cada toque disparou, em ordem.
class _Log {
  final events = <String>[];
  void Function() call(String event) => () => events.add(event);
}

Future<ScrollController> _pump(
  WidgetTester tester,
  _Log log, {
  int shortcuts = 2,
  bool reduceMotion = false,
  Brightness brightness = Brightness.dark,
  double textScale = 1,
  Size screen = const Size(390, 844),
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = screen;
  addTearDown(tester.view.reset);
  final controller = ScrollController();
  addTearDown(controller.dispose);
  final labels = ['Inscrições abertas', 'Meus torneios', 'Buscar'];

  await tester.pumpWidget(
    MaterialApp(
      theme: brightness == Brightness.dark ? AppTheme.dark : AppTheme.light,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          disableAnimations: reduceMotion,
          textScaler: TextScaler.linear(textScale),
        ),
        child: child ?? const SizedBox.shrink(),
      ),
      home: Scaffold(
        body: ListView(
          controller: controller,
          children: [
            const SizedBox(height: 120),
            Center(
              child: SizedBox(
                width: 358,
                child: HubMosaicTile(
                  key: _tileKey,
                  name: 'Torneios e ligas',
                  semanticsLabel: 'Torneios e ligas. 4 abertas',
                  height: 212,
                  onTap: log('abre'),
                  shortcuts: [
                    for (var i = 0; i < shortcuts; i++)
                      HubMosaicShortcut(
                        label: labels[i],
                        icon: Icons.edit_outlined,
                        value: i == 0 ? '4' : null,
                        onTap: log('atalho $i'),
                      ),
                  ],
                  child: Align(
                    alignment: Alignment.bottomRight,
                    child: GestureDetector(
                      key: _innerKey,
                      behavior: HitTestBehavior.opaque,
                      onTap: log('dentro'),
                      child: const SizedBox.square(dimension: 60),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 1600),
          ],
        ),
      ),
    ),
  );
  return controller;
}

Finder get _menu => find.byType(HubMosaicShortcutMenu);

/// Um ponto da peça longe do "⋯" e da região tocável de dentro.
Offset _free(WidgetTester tester) =>
    tester.getTopLeft(find.byKey(_tileKey)) + const Offset(60, 60);

double _scale(WidgetTester tester) => tester
    .widget<Transform>(
      find
          .descendant(
            of: find.byKey(_tileKey),
            matching: find.byType(Transform),
          )
          .first,
    )
    .transform
    .entry(0, 0);

void main() {
  testWidgets('tocar abre o destino; a região de dentro ganha do toque', (
    tester,
  ) async {
    final log = _Log();
    await _pump(tester, log);

    await tester.tapAt(_free(tester));
    await tester.pumpAndSettle();
    expect(log.events, ['abre']);

    await tester.tap(find.byKey(_innerKey));
    await tester.pumpAndSettle();
    expect(log.events, ['abre', 'dentro']);
  });

  testWidgets('a peça encolhe sob o dedo e volta ao tamanho cheio', (
    tester,
  ) async {
    await _pump(tester, _Log());

    final gesture = await tester.startGesture(_free(tester));
    await tester.pump(const Duration(milliseconds: 110));
    await tester.pump(const Duration(milliseconds: 160));
    expect(_scale(tester), closeTo(HubMosaicMetrics.pressedScale, 0.001));

    await gesture.up();
    await tester.pumpAndSettle();
    expect(_scale(tester), closeTo(1, 0.001));
  });

  testWidgets('toque longo vibra e abre o menu, sem abrir o destino', (
    tester,
  ) async {
    final log = _Log();
    final haptics = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') {
          haptics.add(call.arguments);
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null),
    );
    await _pump(tester, log);

    final gesture = await tester.startGesture(_free(tester));
    await tester.pump(const Duration(milliseconds: 300));
    expect(_menu, findsNothing);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();
    expect(_menu, findsOneWidget);
    expect(haptics, ['HapticFeedbackType.lightImpact']);

    await gesture.up();
    await tester.pumpAndSettle();
    expect(_menu, findsOneWidget, reason: 'soltar o dedo não fecha');
    expect(log.events, isEmpty);

    final tile = tester.getRect(find.byKey(_tileKey));
    final menu = tester.getRect(_menu);
    expect(menu.top, closeTo(tile.bottom + 14, 0.5));
    expect(menu.left, tile.left);
    expect(menu.size, const Size(264, 104));
  });

  testWidgets('tocar numa linha fecha o menu e executa o atalho', (
    tester,
  ) async {
    final log = _Log();
    await _pump(tester, log);
    await tester.longPressAt(_free(tester));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Meus torneios'));
    await tester.pumpAndSettle();

    expect(_menu, findsNothing);
    expect(log.events, ['atalho 1']);
    expect(_scale(tester), closeTo(1, 0.001));
  });

  testWidgets('tocar fora só fecha; tocar na peça levantada abre o destino', (
    tester,
  ) async {
    final log = _Log();
    await _pump(tester, log);
    await tester.longPressAt(_free(tester));
    await tester.pumpAndSettle();

    await tester.tapAt(const Offset(200, 780));
    await tester.pumpAndSettle();
    expect(_menu, findsNothing);
    expect(log.events, isEmpty);

    await tester.longPressAt(_free(tester));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('hub-mosaic-lifted-tile')));
    await tester.pumpAndSettle();
    expect(_menu, findsNothing);
    expect(log.events, ['abre']);
  });

  testWidgets('o voltar do Android fecha o menu', (tester) async {
    await _pump(tester, _Log());
    await tester.longPressAt(_free(tester));
    await tester.pumpAndSettle();

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(_menu, findsNothing);
    expect(find.byKey(_tileKey), findsOneWidget);
  });

  testWidgets('"⋯" de 44 pt no canto abre o mesmo menu', (tester) async {
    final log = _Log();
    await _pump(tester, log);
    final tile = tester.getRect(find.byKey(_tileKey));

    // Na quina do quadrado de 44, não no ícone.
    await tester.tapAt(tile.topRight + const Offset(-42, 42));
    await tester.pumpAndSettle();

    expect(_menu, findsOneWidget);
    expect(log.events, isEmpty);
  });

  testWidgets('menos de dois atalhos: sem "⋯" e sem menu no toque longo', (
    tester,
  ) async {
    await _pump(tester, _Log(), shortcuts: 1);
    expect(find.byIcon(Icons.more_horiz_rounded), findsNothing);

    await tester.longPressAt(_free(tester));
    await tester.pumpAndSettle();
    expect(_menu, findsNothing);
  });

  testWidgets('rolar a lista com o dedo na peça não abre nem levanta nada', (
    tester,
  ) async {
    final log = _Log();
    final controller = await _pump(tester, log);

    final gesture = await tester.startGesture(_free(tester));
    await tester.pump(const Duration(milliseconds: 120));
    await gesture.moveBy(const Offset(0, -30));
    await gesture.moveBy(const Offset(0, -30));
    // Dedo parado bem além do tempo do toque longo, no meio da rolagem.
    await tester.pump(const Duration(milliseconds: 900));
    await gesture.up();
    await tester.pumpAndSettle();

    expect(controller.offset, greaterThan(20));
    expect(_menu, findsNothing);
    expect(log.events, isEmpty);
    expect(_scale(tester), closeTo(1, 0.001));
  });

  testWidgets('sem movimento: o menu abre e fecha de uma vez', (tester) async {
    await _pump(tester, _Log(), reduceMotion: true);
    await tester.longPressAt(_free(tester));
    // Um quadro para a foto da peça, um para a rota.
    await tester.pump();
    await tester.pump();
    expect(_menu, findsOneWidget);
    expect(tester.getSize(_menu), const Size(264, 104));

    await tester.tapAt(const Offset(200, 780));
    await tester.pump();
    await tester.pump();
    expect(_menu, findsNothing);
  });

  testWidgets('leitor de tela: a peça é um botão e o "⋯" se anuncia', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final log = _Log();
    await _pump(tester, log);

    expect(
      tester.getSemantics(find.bySemanticsLabel('Torneios e ligas. 4 abertas')),
      isSemantics(isButton: true, hasTapAction: true),
    );
    final more = find.bySemanticsLabel('Atalhos de Torneios e ligas');
    expect(
      tester.getSemantics(more),
      isSemantics(isButton: true, hasTapAction: true),
    );

    await tester.tap(more);
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Inscrições abertas, 4'), findsOneWidget);
    expect(find.bySemanticsLabel('Meus torneios'), findsOneWidget);
    handle.dispose();
  });

  for (final brightness in Brightness.values) {
    testWidgets('três atalhos a 1,3× cabem sem estouro (${brightness.name})', (
      tester,
    ) async {
      await _pump(
        tester,
        _Log(),
        shortcuts: 3,
        brightness: brightness,
        textScale: 1.3,
        screen: const Size(320, 568),
      );
      await tester.longPressAt(_free(tester));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      final menu = tester.getRect(_menu);
      expect(menu.left, greaterThanOrEqualTo(0));
      expect(menu.right, lessThanOrEqualTo(320));
      expect(menu.bottom, lessThanOrEqualTo(568));
    });
  }
}
