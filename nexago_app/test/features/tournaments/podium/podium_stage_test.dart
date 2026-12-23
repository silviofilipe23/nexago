import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/tournaments/domain/podium/tournament_podium_view.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_podium/podium_avatars.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_podium/podium_palette.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_podium/podium_stage.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_podium/podium_step_column.dart';

import 'podium_stage_test_support.dart';

Finder _column(int place) => find.byWidgetPredicate(
  (widget) => widget is PodiumStepColumn && widget.step.place == place,
);

Finder _inColumn(int place, Finder matching) =>
    find.descendant(of: _column(place), matching: matching);

void main() {
  setUpAll(loadPodiumFonts);

  group('degraus', () {
    testWidgets('tocar no bloco ou no nome do 2º seleciona o 2º', (
      tester,
    ) async {
      final taps = <int>[];
      await pumpStage(tester, feminino, onSelectPlace: taps.add);

      await tester.tap(_inColumn(2, find.text('2')));
      await tester.tap(find.text('Bia Rocha'));
      await tester.tap(find.text('NC'));

      expect(taps, [2, 2, 3]);
    });

    testWidgets('cada degrau é um botão e só o aceso anuncia seleção', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpStage(tester, feminino, selected: 2);

      for (final step in feminino.steps) {
        expect(
          tester.getSemantics(find.bySemanticsLabel(step.semanticLabel)),
          matchesSemantics(
            label: step.semanticLabel,
            isButton: true,
            hasSelectedState: true,
            isSelected: step.place == 2,
            hasTapAction: true,
          ),
        );
      }
      handle.dispose();
    });

    testWidgets('faixa do atleta de fora aberta: nenhum degrau aceso', (
      tester,
    ) async {
      await pumpStage(tester, quarteto, selected: 4);

      final columns = tester.widgetList<PodiumStepColumn>(
        find.byType(PodiumStepColumn),
      );
      expect(columns.where((column) => column.selected), isEmpty);
      expect(tester.takeException(), isNull);
    });

    testWidgets('sem 3º lugar os dois blocos ocupam a largura toda', (
      tester,
    ) async {
      await pumpStage(tester, masculino);

      expect(find.byType(PodiumStepColumn), findsNWidgets(2));
      expect(tester.getRect(_column(2)).left, 0);
      expect(tester.getRect(_column(1)).right, 390);
    });

    testWidgets('equipe de quatro: quatro rostos e o nome da equipe', (
      tester,
    ) async {
      await pumpStage(tester, quarteto);

      expect(_inColumn(1, find.byType(PodiumAvatarDisc)), findsNWidgets(4));
      expect(_inColumn(1, find.text('Sacadas do Cerrado')), findsOneWidget);
    });

    testWidgets('equipe de seis mostra só quatro rostos no palco', (
      tester,
    ) async {
      final sextet = categoryOf('sexteto', [
        stepOf(1, ['A B', 'C D', 'E F', 'G H', 'I J', 'K L'], team: 'Seis'),
      ]);
      await pumpStage(tester, sextet);

      expect(find.byType(PodiumAvatarDisc), findsNWidgets(4));
    });

    testWidgets('individual: um rosto por degrau', (tester) async {
      await pumpStage(tester, rainha);

      for (final place in [1, 2, 3]) {
        expect(_inColumn(place, find.byType(PodiumAvatarDisc)), findsOneWidget);
      }
    });

    testWidgets('selo "Você" só no degrau da logada', (tester) async {
      await pumpStage(tester, feminino);

      expect(find.text('Você'), findsOneWidget);
      expect(_inColumn(2, find.text('Você')), findsOneWidget);
    });

    testWidgets('os rostos ficam apoiados dentro do tampo do bloco', (
      tester,
    ) async {
      for (final collapse in [0.0, 0.5, 1.0]) {
        await pumpStage(tester, feminino, collapse: collapse);
        final stage = tester.getRect(find.byType(PodiumStage));
        final sizes = tester.widget<PodiumStepColumn>(_column(1)).sizes;
        final blockTop = stage.bottom - sizes.heightAt(collapse);
        final feet = tester
            .getRect(_inColumn(1, find.byType(PodiumAvatarGroup)))
            .bottom;

        expect(feet - blockTop, closeTo(10, 0.01));
      }
    });
  });

  group('encolhimento', () {
    testWidgets('recolhido esconde os nomes e continua tocável', (
      tester,
    ) async {
      final taps = <int>[];
      await pumpStage(tester, feminino, collapse: 1, onSelectPlace: taps.add);

      expect(find.text('Carol Nunes'), findsNothing);
      expect(find.text('Você'), findsNothing);
      for (final place in [1, 2, 3]) {
        await tester.tap(_inColumn(place, find.text('$place')));
        expect(tester.getSize(_column(place)).height, greaterThanOrEqualTo(44));
      }
      expect(taps, [1, 2, 3]);
    });

    testWidgets('nada sobe até o topo da tela', (tester) async {
      for (final category in [feminino, quarteto, rainha, nomesLongos]) {
        await pumpStage(tester, category);
        for (final step in category.steps) {
          expect(
            tester.getRect(_column(step.place)).top,
            greaterThanOrEqualTo(PodiumStage.topBarReserve - 0.01),
            reason: '${category.categoryId} ${step.place}º',
          );
        }
      }
    });
  });

  group('entrada', () {
    testWidgets('os blocos sobem e assentam, também ao trocar de categoria', (
      tester,
    ) async {
      await pumpStage(tester, feminino, disableAnimations: false);
      expect(tester.getRect(_column(1)).top, greaterThan(400));
      await tester.pumpAndSettle();
      final rested = tester.getRect(_column(1));
      expect(rested.bottom, 412);

      await pumpStage(tester, masculino, disableAnimations: false);
      expect(tester.getRect(_column(1)).top, greaterThan(400));
      await tester.pumpAndSettle();
      expect(tester.getRect(_column(1)).bottom, 412);
    });

    testWidgets('com "reduzir movimento" já nasce no lugar', (tester) async {
      await pumpStage(tester, feminino);

      expect(tester.getRect(_column(1)).bottom, 412);
      expect(tester.hasRunningAnimations, isFalse);
    });
  });

  group('final por jogar', () {
    testWidgets('mostra as duas finalistas, o selo e a frase', (tester) async {
      await pumpStage(tester, misto);

      expect(find.text('Rafa Lima'), findsOneWidget);
      expect(find.text('Enzo Vidal'), findsOneWidget);
      expect(find.text('×'), findsOneWidget);
      expect(find.text('Você'), findsOneWidget);
      expect(find.text('Falta jogar a final'), findsOneWidget);
      expect(
        find.text('O pódio sobe aqui quando o resultado sair.'),
        findsOneWidget,
      );
    });

    testWidgets('só a finalista com perfil abre', (tester) async {
      final opened = <PodiumFinalistView>[];
      await pumpStage(tester, misto, onOpenFinalist: opened.add);

      await tester.tap(find.text('Rafa Lima'));
      await tester.tap(find.text('Enzo Vidal'), warnIfMissed: false);

      expect(opened.map((finalist) => finalist.profileTeamId), ['p1']);
    });

    testWidgets('sem finalistas fica só a frase', (tester) async {
      await pumpStage(tester, aberta);

      expect(find.byType(PodiumAvatarDisc), findsNothing);
      expect(find.text('×'), findsNothing);
      expect(find.text('Pódio em aberto'), findsOneWidget);
    });
  });

  group('nada estoura', () {
    final categories = [
      feminino,
      masculino,
      quarteto,
      trio,
      rainha,
      nomesLongos,
      misto,
      aberta,
    ];
    for (final (themeName, theme) in [
      ('escuro', AppTheme.dark),
      ('claro', AppTheme.light),
    ]) {
      for (final width in [320.0, 360.0, 430.0, 700.0]) {
        for (final textScale in [1.0, 1.6]) {
          testWidgets('$themeName, ${width.toInt()}, texto $textScale', (
            tester,
          ) async {
            for (final category in categories) {
              for (final collapse in [0.0, 0.2, 0.5, 1.0]) {
                await pumpStage(
                  tester,
                  category,
                  width: width,
                  theme: theme,
                  textScale: textScale,
                  collapse: collapse,
                );
                expect(
                  tester.takeException(),
                  isNull,
                  reason: '${category.categoryId} em $collapse',
                );
              }
            }
          });
        }
      }
    }
  });

  testWidgets('texto na cor da medalha é legível nos dois temas', (
    tester,
  ) async {
    for (final theme in [AppTheme.dark, AppTheme.light]) {
      late PodiumPalette palette;
      await pumpPodium(
        tester,
        Builder(
          builder: (context) {
            palette = PodiumPalette.of(context);
            return const SizedBox.shrink();
          },
        ),
        theme: theme,
      );
      for (final place in [1, 2, 3]) {
        final medal = palette.medal(place);
        for (final ground in [palette.ground, palette.strip]) {
          expect(_contrast(medal, ground), greaterThanOrEqualTo(4.5));
        }
        expect(
          _contrast(palette.onMedal(place), medal),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          _contrast(palette.onLitFill(place), palette.litFill(place)),
          greaterThanOrEqualTo(4.5),
        );
        // Numeral gigante: 3:1 na parte de cima da face, onde ele fica.
        final tones = palette.step(place);
        expect(
          _contrast(tones.numeral, tones.face.$1),
          greaterThanOrEqualTo(3),
        );
        expect(
          _contrast(tones.numeralLit, tones.faceLit.$1),
          greaterThanOrEqualTo(3),
        );
      }
    }
  });
}

double _contrast(Color a, Color b) {
  final (la, lb) = (a.computeLuminance(), b.computeLuminance());
  final (light, dark) = la > lb ? (la, lb) : (lb, la);
  return (light + 0.05) / (dark + 0.05);
}
