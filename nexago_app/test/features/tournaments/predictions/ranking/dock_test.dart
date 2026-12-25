import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/predictions/ranking/prediction_ranking_view.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_ranking/ranking_dock.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_ranking/ranking_palette.dart';

import 'ranking_test_support.dart';
import 'ranking_view_fixtures.dart';

const double _inset = 34;
const _waiting = PredictionViewerCapsule(
  standing: PredictionViewerStanding.waiting,
  title: 'Você está dentro',
  detail: '12 palpites enviados',
  semanticLabel: 'Você está dentro. 12 palpites enviados',
);

void main() {
  setUpAll(loadRankingFonts);

  final standings = fixtureStandingsView();
  final ranked = standings.viewer;
  final outside = fixtureLineupView().viewer;

  Future<void> pumpDock(
    WidgetTester tester, {
    PredictionViewerCapsule? viewer,
    bool capsuleVisible = true,
    bool busy = false,
    VoidCallback? onAction,
    VoidCallback? onCapsuleTap,
    VoidCallback? onBehind,
    Size size = kRankingPhone,
    double textScale = 1,
    bool disableAnimations = false,
  }) => pumpRanking(
    tester,
    Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onBehind,
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: RankingDock(
            viewer: viewer ?? ranked,
            action: standings.action,
            capsuleVisible: capsuleVisible,
            bottomInset: _inset,
            onAction: onAction ?? () {},
            onCapsuleTap: onCapsuleTap,
            busy: busy,
          ),
        ),
      ],
    ),
    size: size,
    textScale: textScale,
    disableAnimations: disableAnimations,
  );

  Rect boxAround(WidgetTester tester, String text, Color color) =>
      tester.getRect(
        find
            .ancestor(
              of: find.text(text),
              matching: find.byWidgetPredicate(
                (widget) =>
                    widget is DecoratedBox &&
                    widget.decoration is BoxDecoration &&
                    (widget.decoration as BoxDecoration).color == color,
              ),
            )
            .first,
      );

  testWidgets('a ação mostra o rótulo e responde ao toque', (tester) async {
    var taps = 0;
    await pumpDock(tester, onAction: () => taps++);

    await tester.tap(find.text('Dar 2 palpites'));

    expect(taps, 1);
  });

  testWidgets('ocupada, a ação troca o rótulo pelo indicador e não responde', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    var taps = 0;
    await pumpDock(tester, busy: true, onAction: () => taps++);

    expect(find.text('Dar 2 palpites'), findsNothing);
    await tester.tap(
      find.byType(CircularProgressIndicator),
      warnIfMissed: false,
    );

    expect(taps, 0);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Dar 2 palpites')),
      isSemantics(isButton: true, hasEnabledState: true, isEnabled: false),
    );
    handle.dispose();
  });

  testWidgets('com posição, a cápsula traz lugar, movimento e pontos', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    var taps = 0;
    await pumpDock(tester, onCapsuleTap: () => taps++);

    expect(find.text('1 ponto atrás de Pietro'), findsOneWidget);
    expect(find.text('9'), findsOneWidget);
    expect(find.text('pontos'), findsOneWidget);
    expect(
      tester.widget<Text>(find.text('subiu 3')).style?.color,
      RankingPalette.up,
    );
    // Na mesma linha do título, não quebrado para baixo.
    expect(
      tester.getCenter(find.text('subiu 3')).dy,
      closeTo(tester.getCenter(find.text(ranked.title)).dy, 2),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel(ranked.semanticLabel)),
      isSemantics(isButton: true, hasTapAction: true),
    );

    await tester.tap(find.text(ranked.title));
    expect(taps, 1);
    handle.dispose();
  });

  for (final (name, viewer) in [('fora', outside), ('à espera', _waiting)]) {
    testWidgets('$name da disputa, a cápsula é só texto, sem pontos', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpDock(tester, viewer: viewer);

      expect(find.text(viewer.title), findsOneWidget);
      expect(find.text(viewer.detail), findsOneWidget);
      expect(find.textContaining('ponto'), findsNothing);
      expect(
        tester.getSemantics(find.bySemanticsLabel(viewer.semanticLabel)),
        isSemantics(isButton: false, hasTapAction: false),
      );
      handle.dispose();
    });
  }

  testWidgets('escondida, a cápsula sai do toque e da leitura', (tester) async {
    final handle = tester.ensureSemantics();
    var capsule = 0;
    var behind = 0;
    await pumpDock(tester);
    final center = boxAround(
      tester,
      ranked.title,
      RankingPalette.viewerRow,
    ).center;

    await pumpDock(
      tester,
      capsuleVisible: false,
      onCapsuleTap: () => capsule++,
      onBehind: () => behind++,
    );
    await tester.pumpAndSettle();
    await tester.tapAt(center);

    expect(capsule, 0);
    expect(behind, 1);
    expect(find.semantics.byLabel(ranked.semanticLabel), findsNothing);
    handle.dispose();
  });

  testWidgets('com movimento reduzido a cápsula some direto', (tester) async {
    double opacity() => tester
        .widget<Opacity>(
          find
              .ancestor(
                of: find.text(ranked.title),
                matching: find.byType(Opacity),
              )
              .last,
        )
        .opacity;
    await pumpDock(tester, disableAnimations: true);
    expect(opacity(), 1);

    await pumpDock(tester, capsuleVisible: false, disableAnimations: true);

    expect(opacity(), 0);
  });

  testWidgets('o véu deixa passar o toque ao lado do botão e acima dele', (
    tester,
  ) async {
    var behind = 0;
    await pumpDock(tester, onBehind: () => behind++);
    final dock = tester.getRect(find.byType(RankingDock));

    await tester.tapAt(dock.topCenter + const Offset(0, 6));
    await tester.tapAt(dock.bottomLeft + const Offset(6, -80));

    expect(behind, 2);
  });

  testWidgets('as medidas públicas batem com o desenho', (tester) async {
    await pumpDock(tester);
    final base = kRankingPhone.height;
    final button = boxAround(tester, 'Dar 2 palpites', RankingPalette.action);
    final capsule = boxAround(tester, ranked.title, RankingPalette.viewerRow);

    expect(button.height, 56);
    expect(button.left, 20);
    expect(base - button.bottom, _inset + 20);
    expect(capsule.height, 64);
    expect(capsule.left, 12);
    expect(base - capsule.bottom, RankingDock.actionHeight(_inset));
    expect(
      RankingDock.clearance(_inset),
      greaterThan(tester.getSize(find.byType(RankingDock)).height),
    );
  });

  for (final viewer in [ranked, outside]) {
    for (final width in [320.0, 390.0, 820.0]) {
      testWidgets('"${viewer.title}" cabe em $width com escala 1.3', (
        tester,
      ) async {
        await pumpDock(
          tester,
          viewer: viewer,
          size: Size(width, 844),
          textScale: 1.3,
        );

        expect(tester.takeException(), isNull);
      });
    }
  }
}
