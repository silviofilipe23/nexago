import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/predictions/ranking/prediction_ranking_view.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_ranking/ranking_avatar.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_ranking/ranking_metrics.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_ranking/ranking_stage.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_ranking/ranking_step_block.dart';

import 'ranking_test_support.dart';
import 'ranking_view_fixtures.dart';

const double _inset = 115;
const String _longName = 'Guilherme Albuquerque Neto';

/// Monta o palco como a página: preso no alto, com a altura do momento.
Future<void> _pump(
  WidgetTester tester,
  PredictionRankingView view, {
  double collapse = 0,
  Size size = kRankingPhone,
  bool disableAnimations = true,
  double textScale = 1,
  double? body,
  ValueChanged<String>? onOpenPerson,
  VoidCallback? onShowLineup,
}) {
  final lineup = view.phase == PredictionRankingPhase.lineup;
  final rest = body ?? RankingMetrics.stageBodyFor(size.height, lineup: lineup);
  final strip = RankingMetrics.stageStripFor(lineup: lineup);
  return pumpRanking(
    tester,
    Align(
      alignment: Alignment.topCenter,
      child: SizedBox(
        height:
            _inset +
            rest +
            (strip - rest) * collapse +
            RankingMetrics.sheetCorner,
        child: RankingStage(
          view: view,
          collapse: collapse,
          topInset: _inset,
          onOpenPerson: onOpenPerson ?? (_) {},
          onShowLineup: onShowLineup,
        ),
      ),
    ),
    size: size,
    disableAnimations: disableAnimations,
    textScale: textScale,
  );
}

PredictionRankingView _withPodium(List<PredictionPodiumStep> podium) {
  final base = fixtureStandingsView();
  return PredictionRankingView(
    tournamentName: base.tournamentName,
    progressLine: base.progressLine,
    phase: base.phase,
    podium: podium,
    rows: base.rows,
    viewer: base.viewer,
    action: base.action,
    totalPlayers: base.totalPlayers,
  );
}

/// O pior caso de encaixe: três alturas, nomes longos e quem olha em 1º.
PredictionRankingView _crowdedView() => _withPodium([
  fixtureStep(1, _longName, 112, isViewer: true),
  fixtureStep(2, 'Maximiliano Vasconcelos', 111),
  fixtureStep(3, _longName, 110),
]);

/// Todos no mesmo degrau: os nomes ficam na mesma faixa de altura.
PredictionRankingView _tiedView() => _withPodium([
  fixtureStep(1, _longName, 9, tier: 0, isViewer: true),
  fixtureStep(2, 'Maximiliano Vasconcelos', 9, tier: 0),
  fixtureStep(3, _longName, 9, tier: 0),
]);

/// Altura útil do palco: do piso ao protótipo.
const List<double> _bodies = [RankingMetrics.minStageBody, 300, 326, 412];

/// O que nenhum tamanho pode cortar: nome abaixo do título e acima do disco,
/// posição e número inteiros acima da folha.
void _expectEssentials(
  WidgetTester tester,
  PredictionRankingView view, {
  required double width,
  required double body,
}) {
  final title = find.text(view.tournamentName);
  final top = title.evaluate().isEmpty ? _inset : tester.getRect(title).bottom;
  for (final step in view.podium) {
    final column = find.byKey(ValueKey('ranking-place-${step.place}'));
    Rect rectOf(Finder matching) =>
        tester.getRect(find.descendant(of: column, matching: matching));
    final name = rectOf(find.text(step.person.name));
    final disc = rectOf(find.byType(RankingAvatar));
    final points = rectOf(find.text('${step.points}'));
    final nameTop = step.isViewer ? rectOf(find.text('você')).top : name.top;

    expect(nameTop, greaterThanOrEqualTo(top - 0.01));
    expect(name.bottom, lessThanOrEqualTo(disc.top));
    expect(name.left, greaterThanOrEqualTo(11.9));
    expect(name.right, lessThanOrEqualTo(width - 11.9));
    expect(rectOf(find.text('${step.place}º')).bottom, lessThan(points.bottom));
    expect(points.bottom, lessThanOrEqualTo(_inset + body));
    for (final line in [step.pointsUnit, step.picksLabel]) {
      final found = find.descendant(of: column, matching: find.text(line));
      if (found.evaluate().isEmpty) continue;
      // No palco cheio a entrelinha da última linha encosta na folha.
      expect(
        tester.getRect(found).bottom,
        lessThanOrEqualTo(_inset + body + (body < 412 ? 0.01 : 4)),
      );
    }
  }
}

void main() {
  setUpAll(loadRankingFonts);

  group('em disputa', () {
    testWidgets('mostra torneio, nomes, pontos e palpites dos três', (
      tester,
    ) async {
      await _pump(tester, fixtureStandingsView());

      for (final text in [
        'Copa Areia Dourada',
        '14 jogos decididos, 2 ao vivo',
        'Rafa Lima',
        'Malu Castro',
        _longName,
        '1º',
        '12',
        '17 palpites',
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
      expect(find.text('11'), findsNWidgets(2));
      expect(find.text('16 palpites'), findsNWidgets(2));
      expect(find.text('11 pontos'), findsNothing);
      expect(find.text('você'), findsNothing);
    });

    testWidgets('marca o degrau de quem olha com a etiqueta', (tester) async {
      await _pump(tester, fixtureStandingsView(viewerOnPodium: true));

      expect(find.text('você'), findsOneWidget);
    });

    testWidgets('lugar sem gente fica vago e não abre ninguém', (tester) async {
      final opened = <String>[];
      await _pump(
        tester,
        fixtureShortStandingsView(),
        onOpenPerson: opened.add,
      );

      expect(find.byKey(const ValueKey('ranking-vacant-3')), findsOneWidget);
      await tester.tapAt(const Offset(328, _inset + 380));
      expect(opened, isEmpty);
    });

    testWidgets('toque no degrau abre a pessoa', (tester) async {
      final opened = <String>[];
      await _pump(tester, fixtureStandingsView(), onOpenPerson: opened.add);

      await tester.tap(find.text('17 palpites'));
      await tester.tap(find.text('Rafa Lima'));

      expect(opened, ['malu-castro', 'rafa-lima']);
    });

    testWidgets('encolhido vira a faixa e esconde as palavras', (tester) async {
      final opened = <String>[];
      await _pump(
        tester,
        fixtureStandingsView(),
        collapse: 1,
        onOpenPerson: opened.add,
      );

      expect(find.text('11 pontos'), findsNWidgets(2));
      expect(find.text('12 pontos'), findsOneWidget);
      expect(find.text('Rafa Lima'), findsNothing);
      expect(find.text('17 palpites'), findsNothing);
      expect(find.text('Copa Areia Dourada'), findsNothing);
      await tester.tap(find.text('12 pontos'));
      expect(opened, ['rafa-lima']);
    });

    testWidgets('na faixa, cada rosto tem alvo de pelo menos 44', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _pump(
        tester,
        fixtureStandingsView(),
        collapse: 1,
        size: const Size(320, 568),
      );

      for (final step in fixtureStandingsView().podium) {
        final size = tester.getSize(find.bySemanticsLabel(step.semanticLabel));
        expect(size.width, greaterThanOrEqualTo(44));
        // O pedaço sob o canto da folha não conta como alvo.
        expect(
          size.height - RankingMetrics.sheetCorner,
          greaterThanOrEqualTo(44),
        );
      }
      handle.dispose();
    });

    testWidgets('cada degrau é um botão só e o torneio é título', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, fixtureStandingsView());

      for (final step in fixtureStandingsView().podium) {
        expect(
          tester.getSemantics(find.bySemanticsLabel(step.semanticLabel)),
          matchesSemantics(
            label: step.semanticLabel,
            isButton: true,
            hasTapAction: true,
          ),
        );
      }
      expect(
        tester.getSemantics(find.text('Copa Areia Dourada')),
        matchesSemantics(label: 'Copa Areia Dourada', isHeader: true),
      );
      expect(find.bySemanticsLabel('17 palpites'), findsNothing);
      handle.dispose();
    });

    for (final body in _bodies) {
      for (final width in [320.0, 390.0]) {
        for (final scale in [1.0, 1.3]) {
          testWidgets('cabe em $body por $width com texto $scale', (
            tester,
          ) async {
            for (final view in [
              fixtureStandingsView(),
              _crowdedView(),
              _tiedView(),
            ]) {
              for (final t in [0.6, 0.2, 0.9, 1.0, 0.0]) {
                await _pump(
                  tester,
                  view,
                  size: Size(width, 844),
                  body: body,
                  textScale: scale,
                  collapse: t,
                );
                expect(tester.takeException(), isNull, reason: 't=$t');
              }
              _expectEssentials(tester, view, width: width, body: body);
            }
          });
        }
      }
    }

    testWidgets('com uma linha só, o nome do 1º usa a largura da tela', (
      tester,
    ) async {
      await _pump(
        tester,
        _crowdedView(),
        body: RankingMetrics.minStageBody,
        textScale: 1.3,
      );

      final name = tester.renderObject<RenderParagraph>(
        find.descendant(
          of: find.descendant(
            of: find.byKey(const ValueKey('ranking-place-1')),
            matching: find.text(_longName),
          ),
          matching: find.byType(RichText),
        ),
      );
      expect(name.didExceedMaxLines, isFalse);
    });

    testWidgets('no tablet os degraus ficam centrados na largura máxima', (
      tester,
    ) async {
      await _pump(tester, fixtureStandingsView(), size: const Size(1024, 1366));

      expect(tester.takeException(), isNull);
      expect(tester.getCenter(find.text('Rafa Lima')).dx, closeTo(512, 1));
    });
  });

  group('movimento', () {
    testWidgets('os degraus sobem e os pontos contam até o valor', (
      tester,
    ) async {
      await _pump(tester, fixtureStandingsView(), disableAnimations: false);
      final start = tester.getTopLeft(find.text('Rafa Lima')).dy;
      expect(find.text('12'), findsNothing);

      await tester.pumpAndSettle();

      expect(find.text('12'), findsOneWidget);
      expect(
        start - tester.getTopLeft(find.text('Rafa Lima')).dy,
        closeTo(220, 0.5),
      );
    });

    testWidgets('pontos novos contam do valor antigo ao novo', (tester) async {
      await _pump(tester, fixtureStandingsView(), disableAnimations: false);
      await tester.pumpAndSettle();
      final updated = _withPodium([
        fixtureStep(1, 'Rafa Lima', 32),
        ...fixtureStandingsView().podium.skip(1),
      ]);

      await _pump(tester, updated, disableAnimations: false);
      expect(find.text('12'), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.text('32'), findsOneWidget);
    });

    testWidgets('voltar da faixa não refaz a contagem', (tester) async {
      await _pump(tester, fixtureStandingsView(), disableAnimations: false);
      await tester.pumpAndSettle();
      await _pump(
        tester,
        fixtureStandingsView(),
        disableAnimations: false,
        collapse: 1,
      );
      await tester.pump();
      await _pump(tester, fixtureStandingsView(), disableAnimations: false);

      expect(find.text('12'), findsOneWidget);
    });

    testWidgets('com movimento reduzido assenta direto', (tester) async {
      await _pump(tester, fixtureStandingsView());

      expect(find.text('12'), findsOneWidget);
      expect(tester.hasRunningAnimations, isFalse);
    });
  });

  group('largada', () {
    testWidgets('mostra título, vagas, rostos e leva à lista', (tester) async {
      final handle = tester.ensureSemantics();
      var shown = 0;
      await _pump(tester, fixtureLineupView(), onShowLineup: () => shown++);

      expect(find.text('O pódio está vago'), findsOneWidget);
      for (final place in [1, 2, 3]) {
        expect(find.byKey(ValueKey('ranking-vacant-$place')), findsOneWidget);
      }
      expect(find.text('+4'), findsOneWidget);
      expect(
        find.bySemanticsLabel('12 atletas já estão dentro. Ver a lista'),
        findsOneWidget,
      );
      await tester.tap(find.text('12 atletas já estão dentro'));
      expect(shown, 1);
      handle.dispose();
    });

    testWidgets('sem ninguém dentro, não há fileira nem botão', (tester) async {
      await _pump(tester, fixtureLineupView(inside: 0));

      expect(find.text('O pódio está vago'), findsOneWidget);
      expect(find.byIcon(Icons.chevron_right_rounded), findsNothing);
    });

    testWidgets('encolhida, some por inteiro', (tester) async {
      await _pump(tester, fixtureLineupView(), collapse: 1);

      expect(find.text('O pódio está vago'), findsNothing);
      expect(find.text('+4'), findsNothing);
    });

    for (final body in _bodies) {
      for (final width in [320.0, 390.0]) {
        for (final scale in [1.0, 1.3]) {
          testWidgets('cabe em $body por $width com texto $scale', (
            tester,
          ) async {
            await _pump(
              tester,
              fixtureLineupView(),
              size: Size(width, 844),
              body: body,
              textScale: scale,
            );

            expect(tester.takeException(), isNull);
            final phrase = tester.getRect(find.textContaining('O primeiro'));
            final disc = tester.getRect(
              find.byKey(const ValueKey('ranking-vacant-1')),
            );
            final label = tester.getRect(
              find.text('12 atletas já estão dentro'),
            );
            expect(phrase.bottom, lessThanOrEqualTo(disc.top));
            expect(
              tester.getRect(find.byType(RankingVacantNumeral).first).bottom,
              lessThanOrEqualTo(tester.getRect(find.text('+4')).top),
            );
            expect(label.bottom, lessThanOrEqualTo(_inset + body));
          });
        }
      }
    }
  });
}
