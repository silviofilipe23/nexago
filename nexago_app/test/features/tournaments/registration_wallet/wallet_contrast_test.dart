import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/tournaments/domain/registration_wallet/wallet_deadline.dart';
import 'package:nexago_app/features/tournaments/domain/registration_wallet/wallet_scene.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/registration_wallet/wallet_look.dart';

import '../../../core/theme/state_tone_contrast.dart';

const _text = 4.5;

void main() {
  Color over(Color top, Color bottom) => Color.alphaBlend(top, bottom);

  for (final brightness in Brightness.values) {
    testWidgets('a carteira é legível no tema ${brightness.name}', (
      tester,
    ) async {
      late WalletPalette p;
      await tester.pumpWidget(
        MaterialApp(
          theme: brightness == Brightness.dark ? AppTheme.dark : AppTheme.light,
          home: Builder(
            builder: (context) {
              p = WalletPalette.of(context);
              return const SizedBox();
            },
          ),
        ),
      );
      // A luz nasce na fenda; na linha do prazo já chega à metade.
      Color dimmed(Color light) => light.withValues(alpha: light.a / 2);
      List<Color> machine(WalletLight light) => [
        for (final fill in p.machine) ...[
          fill,
          over(dimmed(p.glow(light)), fill),
        ],
      ];
      final cases = <String, (Color, List<Color>)>{
        'relógio': (p.clock, machine(WalletLight.counting)),
        'prazo': (p.text, machine(WalletLight.counting)),
        'apoio do prazo': (p.support, machine(WalletLight.low)),
        'vaga guardada': (p.secured, machine(WalletLight.secured)),
        'relógio no fim': (WalletLook.onAmber, [WalletLook.amber]),
        'título no bolso': (p.text, p.pocket),
        'apoio no bolso': (p.support, p.pocket),
        'links': (p.link, p.pocket),
        'opção': (p.text, [p.tile]),
        'rótulo da opção': (p.support, [p.tile]),
        'falta informar': (p.warning, [p.tile]),
        'exemplo do código': (p.placeholder, [p.tile]),
        'erro': (p.errorText, [p.errorFill]),
        'venceu': (p.lapseText, [p.lapseFill]),
        'botão claro': (p.onSolid, [p.solid]),
        'botão neutro': (p.text, p.neutral),
        'cancelar': (p.danger, p.sheet),
        'texto na folha': (p.support, p.sheet),
      };
      for (final MapEntry(key: name, value: (ink, grounds)) in cases.entries) {
        for (final ground in grounds) {
          expect(
            contrastRatio(ink, ground),
            greaterThanOrEqualTo(_text),
            reason: '$name sobre $ground',
          );
        }
      }
    });
  }

  test('o que está escrito nos cartões é legível', () {
    for (final card in WalletCard.values) {
      final material = WalletMaterial.of(card);
      for (final face in material.face) {
        for (final ink in [material.ink, material.support]) {
          expect(
            contrastRatio(ink, face),
            greaterThanOrEqualTo(_text),
            reason: '${card.name}: $ink sobre $face',
          );
        }
      }
      for (final thumb in material.thumb) {
        expect(
          contrastRatio(material.onThumb, thumb),
          greaterThanOrEqualTo(_text),
        );
      }
      expect(
        contrastRatio(material.ink, over(material.recess, material.face[1])),
        greaterThanOrEqualTo(_text),
      );
    }
    expect(
      contrastRatio(WalletLook.paperPaid, const Color(0xFFE9E9EE)),
      greaterThanOrEqualTo(_text),
    );
  });
}
