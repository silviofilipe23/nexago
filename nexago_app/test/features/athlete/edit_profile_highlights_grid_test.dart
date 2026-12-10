import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/edit_profile/edit_profile_highlights_section.dart';

/// PNG 1×1 transparente: o bastante para o `Image.memory` dos pendentes.
final _pixel = Uint8List.fromList(const [
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D, //
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
  0x0D, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49,
  0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
]);

/// Quantas fotos caem na primeira linha da grade, com [width] de largura útil.
Future<int> _firstRowCount(WidgetTester tester, double width) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.dark,
      home: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: width,
            child: EditProfileHighlightsGrid(
              existingUrls: const [],
              pendingBytes: List.filled(6, _pixel),
              maxPhotos: 6,
              onAdd: () {},
              onRemoveExisting: (_) {},
              onRemovePending: (_) {},
            ),
          ),
        ),
      ),
    ),
  );
  final tops = find
      .byType(Image)
      .evaluate()
      .map((e) => tester.getTopLeft(find.byWidget(e.widget)).dy)
      .toList();
  final firstRow = tops.reduce((a, b) => a < b ? a : b);
  return tops.where((dy) => dy == firstRow).length;
}

void main() {
  testWidgets('grade de destaques: 3 colunas em todo celular', (tester) async {
    // 320, 390 e 440 de tela menos 20 de cada lado.
    expect(await _firstRowCount(tester, 280), 3);
    expect(await _firstRowCount(tester, 350), 3);
    expect(await _firstRowCount(tester, 400), 3);
  });

  testWidgets(
      'grade de destaques: mais colunas na largura de leitura do tablet',
      (tester) async {
    // 720 da coluna de leitura menos 20 de cada lado.
    expect(await _firstRowCount(tester, 680), 5);
  });
}
