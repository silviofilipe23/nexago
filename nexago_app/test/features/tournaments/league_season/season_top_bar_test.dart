import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/league_season/season_skeleton.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/league_season/season_top_bar.dart';

import 'season_stage_fixtures.dart';

void main() {
  setUpAll(loadSeasonFonts);

  const labels = ['Voltar', 'Como pontua e regulamento', 'Compartilhar a liga'];

  Widget bar({
    String title = 'Circuito Areia Viva',
    String subtitle = 'Temporada 2026/27 · Goiânia, GO',
    void Function(String)? onTap,
  }) => Align(
    alignment: Alignment.topCenter,
    child: SeasonTopBar(
      title: title,
      subtitle: subtitle,
      onBack: () => onTap?.call('back'),
      onRules: () => onTap?.call('rules'),
      onShare: () => onTap?.call('share'),
    ),
  );

  testWidgets('mostra a liga e a temporada, e cada botão chama o seu', (
    tester,
  ) async {
    final taps = <String>[];
    await pumpSeason(tester, bar(onTap: taps.add));

    expect(find.text('Circuito Areia Viva'), findsOneWidget);
    expect(find.text('Temporada 2026/27 · Goiânia, GO'), findsOneWidget);
    expectTapTargets(tester, labels);
    for (final label in labels) {
      await tester.tap(find.bySemanticsLabel(label));
    }
    expect(taps, ['back', 'rules', 'share']);
  });

  testWidgets('fica abaixo da área segura', (tester) async {
    await pumpSeason(
      tester,
      bar(),
      viewPadding: const EdgeInsets.only(top: 59),
    );

    expect(tester.getTopLeft(find.bySemanticsLabel('Voltar')).dy, 59);
  });

  testWidgets('sem temporada nem cidade fica só o nome', (tester) async {
    await pumpSeason(tester, bar(subtitle: ''));

    expect(find.byType(Text), findsOneWidget);
  });

  testWidgets('nome que não cabe numa linha usa duas antes de cortar', (
    tester,
  ) async {
    await pumpSeason(tester, bar(), size: const Size(360, 640), textScale: 1.3);

    final title = tester.renderObject<RenderParagraph>(
      find.text('Circuito Areia Viva'),
    );
    expect(title.didExceedMaxLines, isFalse);
    expect(title.size.height, greaterThan(40));
  });

  for (final brightness in Brightness.values) {
    testWidgets('nome longo com letra grande cabe, ${brightness.name}', (
      tester,
    ) async {
      await pumpSeason(
        tester,
        bar(title: 'Circuito Interestadual de Vôlei de Praia do Cerrado'),
        size: const Size(360, 640),
        textScale: 1.3,
        brightness: brightness,
      );

      expect(tester.takeException(), isNull);
    });

    testWidgets('o esqueleto cabe em tela baixa, ${brightness.name}', (
      tester,
    ) async {
      await pumpSeason(
        tester,
        const SeasonSkeleton(),
        size: const Size(360, 640),
        brightness: brightness,
      );

      expect(tester.takeException(), isNull);
      expect(find.bySemanticsLabel('Carregando a liga'), findsOneWidget);
    });
  }
}
