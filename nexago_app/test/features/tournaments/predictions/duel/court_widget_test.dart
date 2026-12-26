import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/predictions/duel/prediction_duel_view.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_duel/duel_athlete_disc.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_duel/duel_ball.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_duel/duel_court.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_duel/duel_court_labels.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_duel/duel_court_painter.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_duel/duel_court_touch.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_duel/duel_palette.dart';

import '../ranking/ranking_test_support.dart';
import 'court_test_support.dart';

const _a = PredictionDuelSide.a;
const _b = PredictionDuelSide.b;
const _names = ['Rafa', 'Duda', 'Bernardo', 'Jô', 'Cris'];

DuelGroundPainter _ground(WidgetTester tester) => tester
    .widgetList<CustomPaint>(find.byType(CustomPaint))
    .map((paint) => paint.painter)
    .whereType<DuelGroundPainter>()
    .single;

Offset _ball(WidgetTester tester) => tester.getCenter(find.byType(DuelBall));

void main() {
  setUpAll(loadRankingFonts);

  group('palpite', () {
    testWidgets('tocar num lado palpita nele', (tester) async {
      final picks = <PredictionDuelSide>[];
      await pumpCourt(
        tester,
        CourtHarness(game: courtGame(), onPick: picks.add),
      );

      await tester.tapAt(const Offset(195, 60));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(195, 400));
      await tester.pumpAndSettle();

      expect(picks, [_a, _b]);
      expect(_ground(tester).groundB, DuelPalette.pick);
      expect(_ground(tester).groundA, DuelPalette.sand.dimmed);
    });

    testWidgets('tocar no lado já escolhido não palpita de novo', (
      tester,
    ) async {
      final picks = <PredictionDuelSide>[];
      await pumpCourt(
        tester,
        CourtHarness(
          game: courtGame(pick: _a),
          onPick: picks.add,
        ),
      );

      await tester.tapAt(const Offset(195, 40));
      await tester.pumpAndSettle();

      expect(picks, isEmpty);
    });

    testWidgets('palpitar dá um toque tátil', (tester) async {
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
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      await pumpCourt(tester, CourtHarness(game: courtGame()));

      await tester.tapAt(const Offset(195, 60));
      await tester.pumpAndSettle();

      expect(haptics, ['HapticFeedbackType.selectionClick']);
    });

    testWidgets('a rede cede para o lado escolhido e a bola pousa nele', (
      tester,
    ) async {
      await pumpCourt(tester, CourtHarness(game: courtGame()));
      final netBefore = _ground(tester).geometry.netY;

      await tester.tapAt(const Offset(195, 60));
      await tester.pumpAndSettle();

      final netAfter = _ground(tester).geometry.netY;
      expect(netAfter, greaterThan(netBefore));
      expect(_ball(tester).dy, lessThan(netAfter));
      expect(find.text('Seu\npalpite'), findsOneWidget);
    });
  });

  group('puxar a bola', () {
    testWidgets('mostra a prévia do lado e palpita ao soltar nele', (
      tester,
    ) async {
      final picks = <PredictionDuelSide>[];
      await pumpCourt(
        tester,
        CourtHarness(game: courtGame(), onPick: picks.add),
      );

      final finger = await tester.startGesture(_ball(tester));
      await finger.moveBy(const Offset(0, 90));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(_ground(tester).groundB, DuelPalette.sand.preview);
      expect(picks, isEmpty);

      await finger.up();
      await tester.pumpAndSettle();
      expect(picks, [_b]);
      expect(_ground(tester).groundB, DuelPalette.pick);
    });

    testWidgets('soltar perto da rede cancela e a bola volta', (tester) async {
      final picks = <PredictionDuelSide>[];
      await pumpCourt(
        tester,
        CourtHarness(game: courtGame(), onPick: picks.add),
      );
      final rest = _ball(tester);

      final finger = await tester.startGesture(rest);
      await finger.moveBy(const Offset(0, -110));
      await tester.pump();
      await finger.moveBy(const Offset(15, 80));
      await tester.pump();
      await finger.up();
      await tester.pumpAndSettle();

      expect(picks, isEmpty);
      expect(_ball(tester), offsetMoreOrLessEquals(rest));
      expect(_ground(tester).groundA, DuelPalette.sand.far);
    });

    testWidgets('gesto cancelado pelo sistema não palpita', (tester) async {
      final picks = <PredictionDuelSide>[];
      await pumpCourt(
        tester,
        CourtHarness(game: courtGame(), onPick: picks.add),
      );
      final rest = _ball(tester);

      final finger = await tester.startGesture(rest);
      await finger.moveBy(const Offset(0, -110));
      await tester.pump();
      await finger.cancel();
      await tester.pumpAndSettle();

      expect(picks, isEmpty);
      expect(_ball(tester), offsetMoreOrLessEquals(rest));
    });

    testWidgets('a bola não sai da quadra', (tester) async {
      await pumpCourt(tester, CourtHarness(game: courtGame()));

      final finger = await tester.startGesture(_ball(tester));
      await finger.moveBy(const Offset(400, -900));
      await tester.pump();

      expect(
        const Rect.fromLTWH(0, 0, 390, 440).contains(_ball(tester)),
        isTrue,
      );
      await finger.up();
      await tester.pumpAndSettle();
    });

    testWidgets('jogo que começa com a bola na mão não aceita o palpite', (
      tester,
    ) async {
      final picks = <PredictionDuelSide>[];
      await pumpCourt(
        tester,
        DuelCourt(game: courtGame(), sport: '', onPick: picks.add),
      );
      final finger = await tester.startGesture(_ball(tester));
      await finger.moveBy(const Offset(0, -110));
      await tester.pump();

      await pumpCourt(
        tester,
        DuelCourt(game: courtGame(isLive: true), sport: ''),
      );
      await finger.up();
      await tester.pumpAndSettle();

      expect(picks, isEmpty);
      expect(tester.takeException(), isNull);
      expect(find.byType(DuelBall), findsNothing);
    });
  });

  group('dentro de um PageView', () {
    Future<PageController> pumpPager(
      WidgetTester tester,
      List<PredictionDuelSide> picks,
    ) async {
      final pager = PageController();
      addTearDown(pager.dispose);
      await pumpCourt(
        tester,
        PageView(
          controller: pager,
          children: [
            for (final id in ['m1', 'm2'])
              CourtHarness(
                game: courtGame(matchId: id),
                onPick: picks.add,
              ),
          ],
        ),
      );
      return pager;
    }

    testWidgets('arrastar de lado fora da bola troca de página sem palpitar', (
      tester,
    ) async {
      for (final start in const [Offset(300, 90), Offset(300, 380)]) {
        final picks = <PredictionDuelSide>[];
        final pager = await pumpPager(tester, picks);

        await tester.dragFrom(start, const Offset(-260, 6));
        await tester.pumpAndSettle();

        expect(pager.page, 1, reason: 'partindo de $start');
        expect(picks, isEmpty);
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('arrastar de lado a partir da bola não troca de página', (
      tester,
    ) async {
      final picks = <PredictionDuelSide>[];
      final pager = await pumpPager(tester, picks);

      await tester.dragFrom(
        tester.getCenter(find.byType(DuelBall).first),
        const Offset(-260, 0),
      );
      await tester.pumpAndSettle();

      expect(pager.page, 0);
      expect(picks, isEmpty);
    });
  });

  group('ao vivo', () {
    testWidgets('mostra placar e etiqueta, sem bola', (tester) async {
      await pumpCourt(
        tester,
        DuelCourt(
          game: liveCourtGame(pick: _a),
          sport: '',
        ),
      );

      expect(find.text('14'), findsOneWidget);
      expect(find.text('0 sets'), findsOneWidget);
      expect(find.byType(DuelLiveTag), findsOneWidget);
      expect(find.byType(DuelBall), findsNothing);
    });

    testWidgets('tocar não palpita e avisa que travou', (tester) async {
      final picks = <PredictionDuelSide>[];
      var locked = 0;
      await pumpCourt(
        tester,
        DuelCourt(
          game: liveCourtGame(),
          sport: '',
          onPick: picks.add,
          onLockedTap: () => locked++,
        ),
      );

      await tester.tapAt(const Offset(195, 60));
      await tester.tapAt(const Offset(195, 400));
      await tester.pumpAndSettle();

      expect(picks, isEmpty);
      expect(locked, 2);
    });
  });

  testWidgets('a final tem areia dourada e diz quanto vale', (tester) async {
    await pumpCourt(
      tester,
      DuelCourt(game: courtGame(isFinal: true), sport: ''),
    );

    expect(_ground(tester).groundA, DuelPalette.gold.far);
    expect(find.text('4'), findsOneWidget);
    expect(find.text('1 do jogo e 3 de campeão'), findsOneWidget);
  });

  group('movimento', () {
    testWidgets('sem animações o palpite aparece pronto no primeiro quadro', (
      tester,
    ) async {
      await pumpCourt(
        tester,
        CourtHarness(game: courtGame(), showHint: true),
        disableAnimations: true,
      );
      await tester.tapAt(const Offset(195, 60));
      await tester.pump();
      final ball = _ball(tester);
      final net = _ground(tester).geometry.netY;

      expect(_ground(tester).groundA, DuelPalette.pick);
      expect(tester.hasRunningAnimations, isFalse);
      await tester.pump(const Duration(seconds: 1));
      expect(_ball(tester), ball);
      expect(_ground(tester).geometry.netY, net);
    });

    testWidgets('com a dica a bola se mexe e depois para na rede', (
      tester,
    ) async {
      await pumpCourt(tester, CourtHarness(game: courtGame(), showHint: true));
      final rest = _ball(tester);

      await tester.pump(const Duration(milliseconds: 1275));
      expect(_ball(tester).dy, lessThan(rest.dy - 20));

      await tester.pumpAndSettle();
      expect(_ball(tester), offsetMoreOrLessEquals(rest));
    });

    testWidgets('sem a dica a bola fica parada', (tester) async {
      await pumpCourt(tester, CourtHarness(game: courtGame()));
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('trocar de jogo mostra o novo já no lugar', (tester) async {
      await pumpCourt(tester, DuelCourt(game: courtGame(), sport: ''));
      await pumpCourt(
        tester,
        DuelCourt(
          game: courtGame(matchId: 'm2', pick: _b),
          sport: '',
        ),
      );

      expect(_ground(tester).groundB, DuelPalette.pick);
      expect(_ground(tester).geometry.shift, -1);
    });
  });

  group('atletas', () {
    testWidgets('sem nome de atleta o disco leva o nome da equipe', (
      tester,
    ) async {
      await pumpCourt(
        tester,
        DuelCourt(
          game: courtGame(a: courtTeam([], teamName: 'Areia Viva')),
          sport: '',
        ),
      );

      expect(find.text('Areia Viva'), findsOneWidget);
      expect(find.byType(DuelAthleteDisc), findsNWidgets(3));
    });

    testWidgets('os discos têm o mesmo tamanho com e sem palpite', (
      tester,
    ) async {
      final sizes = <Size>{};
      for (final pick in [null, _a, _b]) {
        await pumpCourt(
          tester,
          DuelCourt(
            game: courtGame(pick: pick),
            sport: '',
          ),
          size: const Size(320, 260),
        );
        await tester.pumpAndSettle();
        sizes.add(tester.getSize(find.byType(DuelAthleteDisc).first));
      }
      expect(sizes, hasLength(1));
    });
  });

  testWidgets('a leitura de tela traz o jogo e os dois lados como botões', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final picks = <PredictionDuelSide>[];
    await pumpCourt(
      tester,
      CourtHarness(
        game: courtGame(pick: _a),
        onPick: picks.add,
      ),
    );

    expect(
      find.bySemanticsLabel('Semifinal, Lu e Pri contra Nina e Carol'),
      findsOneWidget,
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Palpitar em Lu e Pri')),
      isSemantics(isButton: true, isSelected: true, hasTapAction: true),
    );
    final other = find.bySemanticsLabel('Palpitar em Nina e Carol');
    tester.semantics.tap(find.semantics.byLabel('Palpitar em Nina e Carol'));
    await tester.pumpAndSettle();
    expect(other, findsOneWidget);
    expect(picks, [_b]);
    handle.dispose();
  });

  group('quadra baixa', () {
    for (final size in const [
      Size(320, 126),
      Size(320, 160),
      Size(320, 200),
      Size(360, 240),
    ]) {
      testWidgets('em $size nenhum nome fica com menos de 11 px', (
        tester,
      ) async {
        for (final game in [
          courtGame(),
          courtGame(pick: _a),
          courtGame(pick: _b, isFinal: true),
          courtGame(a: courtTeam(['Maximiliano', 'Wellington']), pick: _a),
          liveCourtGame(pick: _b),
        ]) {
          await pumpCourt(
            tester,
            DuelCourt(key: UniqueKey(), game: game, sport: ''),
            size: size,
          );
          await tester.pumpAndSettle();
          final names = [
            for (final team in [game.sideA, game.sideB]) ...[
              team.name,
              for (final athlete in team.athletes) athlete.label,
            ],
          ];
          final shown = tester
              .widgetList<Text>(find.byType(Text))
              .where((text) => names.contains(text.data));
          expect(shown, isNotEmpty);
          for (final text in shown) {
            expect(
              text.style!.fontSize,
              greaterThanOrEqualTo(11),
              reason: text.data,
            );
          }
          _expectDiscsInside(tester, '$size');
        }
      });
    }

    testWidgets('sem altura para nome sob o disco, o da equipe vai ao lado', (
      tester,
    ) async {
      await pumpCourt(
        tester,
        DuelCourt(game: courtGame(), sport: ''),
        size: const Size(320, 160),
      );
      expect(find.text('Lu e Pri'), findsOneWidget);
      expect(find.text('Lu'), findsNothing);
    });

    testWidgets('abaixo de 220 de altura todo jogo usa o mesmo modo', (
      tester,
    ) async {
      final short = courtGame();
      final long = courtGame(a: courtTeam(['Maximiliano', 'Wellington']));
      for (final (height, areCompact) in [(219.0, true), (300.0, false)]) {
        for (final game in [short, long]) {
          await pumpCourt(
            tester,
            DuelCourt(game: game, sport: ''),
            size: Size(390, height),
          );
          expect(_ground(tester).geometry.isCompact, areCompact);
        }
      }
    });

    testWidgets('em 320 × 126 cada metade ainda é um alvo de toque', (
      tester,
    ) async {
      for (final isFinal in [false, true]) {
        for (final pick in [null, _a, _b]) {
          await pumpCourt(
            tester,
            DuelCourt(
              key: UniqueKey(),
              game: courtGame(pick: pick, isFinal: isFinal),
              sport: '',
            ),
            size: const Size(320, 126),
          );
          for (final element in find.byType(DuelSideTouch).evaluate()) {
            expect(element.size!.height, greaterThanOrEqualTo(43));
          }
        }
      }
    });

    testWidgets('a etiqueta Ao vivo não cobre o nome do lado apertado', (
      tester,
    ) async {
      const names = ['Maximiliano', 'Wellington'];
      for (final textScale in [1.0, 1.3]) {
        for (final isFinal in [false, true]) {
          for (final pick in [null, _a, _b]) {
            await pumpCourt(
              tester,
              DuelCourt(
                key: UniqueKey(),
                game: liveCourtGame(
                  pick: pick,
                  a: names,
                  b: names,
                  isFinal: isFinal,
                ),
                sport: '',
              ),
              size: const Size(320, 126),
              textScale: textScale,
            );
            final tag = tester.getRect(find.byType(DuelLiveTag));
            final labels = find.textContaining('Maximiliano');
            expect(labels, findsNWidgets(2));
            for (final label in labels.evaluate()) {
              final name = tester.getRect(find.byWidget(label.widget));
              expect(
                tag.intersect(name).height,
                lessThanOrEqualTo(1),
                reason: 'fonte $textScale, final $isFinal, palpite $pick',
              );
            }
          }
        }
      }
    });

    testWidgets('a bola pousada não cobre o nome e ainda se puxa', (
      tester,
    ) async {
      final picks = <PredictionDuelSide>[];
      await pumpCourt(
        tester,
        CourtHarness(
          game: courtGame(pick: _a),
          onPick: picks.add,
        ),
        size: const Size(320, 160),
      );
      expect(
        tester
            .getRect(find.text('Lu e Pri'))
            .overlaps(tester.getRect(find.byType(DuelBall))),
        isFalse,
      );

      await tester.dragFrom(_ball(tester), const Offset(0, 95));
      await tester.pumpAndSettle();
      expect(picks, [_b]);
    });

    testWidgets('o rodapé da final vira uma linha', (tester) async {
      await pumpCourt(
        tester,
        DuelCourt(game: courtGame(isFinal: true), sport: ''),
        size: const Size(320, 240),
      );
      expect(find.text('pontos para quem acertar'), findsOneWidget);
      expect(find.text('1 do jogo e 3 de campeão'), findsNothing);
      expect(_ground(tester).geometry.faceHeight, 24);
    });
  });

  group('tamanhos', () {
    const sizes = [
      Size(320, 126),
      Size(320, 160),
      Size(320, 200),
      Size(360, 240),
      Size(320, 260),
      Size(320, 452),
      Size(390, 260),
      Size(390, 452),
      Size(430, 540),
      Size(600, 560),
    ];
    for (final size in sizes) {
      testWidgets('nada estoura nem sai da quadra em $size com fonte 1,3', (
        tester,
      ) async {
        for (var count = 1; count <= 5; count++) {
          final team = _names.take(count).toList();
          for (final isFinal in [false, true]) {
            for (final pick in [null, _a, _b]) {
              for (final isLive in [false, true]) {
                await pumpCourt(
                  tester,
                  DuelCourt(
                    key: UniqueKey(),
                    sport: '',
                    game: isLive
                        ? liveCourtGame(
                            a: team,
                            b: team,
                            pick: pick,
                            isFinal: isFinal,
                          )
                        : courtGame(
                            a: courtTeam(team),
                            b: courtTeam(team),
                            pick: pick,
                            isFinal: isFinal,
                          ),
                  ),
                  size: size,
                  textScale: 1.3,
                  disableAnimations: true,
                );
                expect(tester.takeException(), isNull);
                _expectDiscsInside(tester, '$count $isFinal $pick $isLive');
              }
            }
          }
        }
      });
    }
  });
}

/// Cada disco inteiro no próprio lado: nem na linha de fundo, nem na rede.
void _expectDiscsInside(WidgetTester tester, String reason) {
  final geometry = _ground(tester).geometry;
  final origin = tester.getTopLeft(find.byType(DuelCourt));
  for (final element in find.byType(DuelAthleteDisc).evaluate()) {
    final box = element.renderObject! as RenderBox;
    final disc = (box.localToGlobal(Offset.zero) - origin) & box.size;
    final isFar = disc.center.dy < geometry.netY;
    expect(
      disc.top,
      greaterThanOrEqualTo(isFar ? 0 : geometry.netY),
      reason: reason,
    );
    expect(
      disc.bottom,
      lessThanOrEqualTo(
        isFar ? geometry.netY - geometry.netHeight : geometry.courtHeight,
      ),
      reason: reason,
    );
    expect(
      disc.left,
      greaterThanOrEqualTo(geometry.edgeAt(disc.top)),
      reason: reason,
    );
  }
}
