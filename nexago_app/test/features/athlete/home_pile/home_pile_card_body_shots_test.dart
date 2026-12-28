import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'home_pile_body_test_support.dart';

/// Capturas de cada miolo, para comparar a olho com o desenho aprovado:
/// `HOME_PILE_SHOTS=/caminho flutter test <este arquivo>`.
void main() {
  setUpAll(setUpHomePileBodyTests);

  final skip = homePileShotsDir == null;

  for (final (tag, size, textScale, cards) in [
    ('alto', const Size(358, 406), 1.0, pileCardGallery()),
    ('baixo', const Size(292, 250), 1.0, pileCardGallery()),
    // O pior caso: nomes compridos, tela pequena e letra grande.
    ('longo', const Size(288, 300), 1.3, pileLongNameGallery()),
  ]) {
    for (final brightness in Brightness.values) {
      for (final MapEntry(key: name, value: card) in cards.entries) {
        testWidgets('captura $name $tag ${brightness.name}', (tester) async {
          setPileSurface(
            tester,
            size: Size(size.width + 24, size.height + 24),
            textScale: textScale,
          );
          await pumpPileHost(
            tester,
            PileTestFrame(card: card, size: size),
            brightness: brightness,
          );
          await loadPileImages(tester);
          await savePileShot(tester, 'corpo_${name}_${tag}_${brightness.name}');
          expect(tester.takeException(), isNull);
        }, skip: skip);
      }
    }
  }
}
