import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_tile_title.dart';

Widget _host(double width, {Widget? trailing, double textScale = 1}) {
  return MaterialApp(
    home: MediaQuery(
      data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
      child: Center(
        child: SizedBox(
          width: width,
          child: HubMosaicTileTitle(
            icon: Icons.school_outlined,
            label: 'Aulas e treinos',
            iconColor: Colors.white,
            textColor: Colors.white,
            trailing: trailing,
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('mostra ícone e nome quando cabem', (tester) async {
    await tester.pumpWidget(_host(260));

    expect(find.byIcon(Icons.school_outlined), findsOneWidget);
    expect(find.text('Aulas e treinos'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tira o ícone antes de cortar o nome do destino', (tester) async {
    // Meia peça num Android de 360 pt: sobram ~78 pt para o cabeçalho.
    await tester.pumpWidget(_host(78));

    expect(find.byIcon(Icons.school_outlined), findsNothing);
    expect(find.text('Aulas e treinos'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('encolhe a letra em vez de cortar, com texto 1,3×',
      (tester) async {
    await tester.pumpWidget(_host(78, textScale: 1.3));

    final text = tester.widget<Text>(find.text('Aulas e treinos'));
    expect(text.softWrap, isFalse);
    expect(text.overflow, isNull);
    final box = tester.getSize(find.byType(HubMosaicTileTitle));
    expect(box.width, lessThanOrEqualTo(78));
    expect(tester.takeException(), isNull);
  });

  testWidgets('com selo ao lado, o ícone fica', (tester) async {
    await tester.pumpWidget(
      _host(120, trailing: const SizedBox(width: 30, height: 18)),
    );

    expect(find.byIcon(Icons.school_outlined), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
