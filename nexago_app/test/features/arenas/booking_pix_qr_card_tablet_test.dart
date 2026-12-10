import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/arenas/presentation/widgets/booking_pix/booking_pix_qr_card.dart';

Future<Size> _pumpCard(WidgetTester tester, double width) async {
  await tester.binding.setSurfaceSize(Size(width, 1200));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    const MaterialApp(
      home: Scaffold(
        body: Align(
          alignment: Alignment.topCenter,
          child: BookingPixQrCard(base64: '', payload: '000201pix'),
        ),
      ),
    ),
  );
  return tester.getSize(find.byType(AspectRatio));
}

void main() {
  testWidgets('no celular o QR ocupa a largura toda, como antes', (
    tester,
  ) async {
    final size = await _pumpCard(tester, 390);

    // 390 de tela - 2 × 20 de respiro do cartão.
    expect(size.width, 350);
    expect(size.height, 350);
  });

  testWidgets('no tablet o QR para de crescer com a tela', (tester) async {
    final size = await _pumpCard(tester, 1024);

    // Teto de 420 no cartão - 2 × 20 de respiro.
    expect(size.width, 380);
    expect(size.height, 380);
  });
}
