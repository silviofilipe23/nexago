import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/prize_draw/domain/prize_story.dart';
import 'package:nexago_app/features/prize_draw/presentation/widgets/prize_story_card.dart';

/// PNG 1×1 para o fundo da variação com foto.
final _photo = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGA'
  'hKmMIQAAAABJRU5ErkJggg==',
);

const _longData = PrizeStoryData(
  prizeName:
      'Kit completo de viseira, munhequeira, toalha personalizada e garrafa '
      'térmica oficial do circuito de verão',
  tournamentName:
      'Open de Verão Beach Tennis e Vôlei de Praia da Arena Praia Clube 2026',
  athleteName: 'Maria Eduarda dos Santos Albuquerque Figueiredo Nogueira',
  luckyNumberLabel: '1047',
  sponsorLabel: '@loja.esportiva.de.praia.oficial.do.circuito',
);

void main() {
  Future<GlobalKey> pumpCard(
    WidgetTester tester,
    PrizeStoryVariant variant,
  ) async {
    tester.view.physicalSize = PrizeStoryCard.size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: RepaintBoundary(
            key: key,
            child: PrizeStoryCard(
              data: _longData,
              variant: variant,
              photo: variant == PrizeStoryVariant.photo ? _photo : null,
              photoTransform: TransformationController(),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    return key;
  }

  for (final variant in PrizeStoryVariant.values) {
    testWidgets('${variant.name}: textos longos cabem sem estourar', (
      tester,
    ) async {
      await pumpCard(tester, variant);
      expect(tester.takeException(), isNull);
      expect(find.text('Ganhei!'), findsOneWidget);
    });

    testWidgets('${variant.name}: conteúdo respeita as zonas livres', (
      tester,
    ) async {
      await pumpCard(tester, variant);
      const top = PrizeStoryCard.topSafe;
      const bottom = 640 - PrizeStoryCard.bottomSafe;
      for (final text in tester.widgetList<RichText>(find.byType(RichText))) {
        final rect = tester.getRect(find.byWidget(text));
        expect(rect.top, greaterThanOrEqualTo(top - 0.5), reason: '$text');
        expect(rect.bottom, lessThanOrEqualTo(bottom + 0.5), reason: '$text');
      }
    });

    testWidgets('${variant.name}: captura 1080×1920 opaca', (tester) async {
      final key = await pumpCard(tester, variant);
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(key),
      );
      final result = await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 3);
        final bytes = await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        );
        final size = (image.width, image.height);
        final w = image.width;
        final h = image.height;
        image.dispose();
        int alpha(int x, int y) => bytes!.getUint8((y * w + x) * 4 + 3);
        return (
          size: size,
          alphas: [alpha(0, 0), alpha(w - 1, h - 1), alpha(w ~/ 2, h ~/ 2)],
        );
      });
      expect(result!.size, (1080, 1920));
      expect(result.alphas, everyElement(255));
    });
  }

  testWidgets('com foto não mostra avatar; padrão mostra as iniciais', (
    tester,
  ) async {
    await pumpCard(tester, PrizeStoryVariant.standard);
    expect(find.text('ME'), findsOneWidget);
    await pumpCard(tester, PrizeStoryVariant.photo);
    expect(find.text('ME'), findsNothing);
    expect(find.textContaining('NÚMERO DA SORTE 1047'), findsOneWidget);
  });

  testWidgets('variação com foto sem foto cai no padrão', (tester) async {
    tester.view.physicalSize = PrizeStoryCard.size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const MaterialApp(
        home: PrizeStoryCard(
          data: _longData,
          variant: PrizeStoryVariant.photo,
        ),
      ),
    );
    expect(find.byType(InteractiveViewer), findsNothing);
    expect(find.text('ME'), findsOneWidget);
  });
}
