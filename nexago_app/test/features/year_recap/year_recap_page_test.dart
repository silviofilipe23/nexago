import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/year_recap/data/year_recap_repository.dart';
import 'package:nexago_app/features/year_recap/domain/year_recap.dart';
import 'package:nexago_app/features/year_recap/domain/year_recap_slides.dart';
import 'package:nexago_app/features/year_recap/presentation/widgets/year_recap_home_card.dart';
import 'package:nexago_app/features/year_recap/presentation/widgets/year_recap_slide_art.dart';
import 'package:nexago_app/features/year_recap/presentation/year_recap_page.dart';

import 'year_recap_fixtures.dart';

class _FakeDataSource implements YearRecapDataSource {
  _FakeDataSource(this.response);

  final Map<String, dynamic>? response;

  @override
  Future<YearRecapBundle> fetch(int year) async {
    final data = response;
    if (data == null) throw StateError('falhou');
    return bundleOf(data);
  }
}

Future<void> pumpPage(
    WidgetTester tester, Map<String, dynamic>? response) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        yearRecapDataSourceProvider
            .overrideWithValue(_FakeDataSource(response)),
      ],
      child: const MaterialApp(home: YearRecapPage(year: 2026)),
    ),
  );
  await tester.pump();
  await tester.pump();
}

void main() {
  group('artes da retrospectiva', () {
    for (final entry in {
      'ano cheio': fullRecapResponse,
      'versão curta': lightRecapResponse,
    }.entries) {
      testWidgets('${entry.key}: toda tela cabe em 360×640 sem estourar',
          (tester) async {
        final bundle = bundleOf(entry.value());
        for (final slide in yearRecapSlides(bundle.recap)) {
          await tester.pumpWidget(
            MaterialApp(
              home: Center(
                child: SizedBox(
                  width: 360,
                  height: 640,
                  child: YearRecapSlideArt(slide: slide, bundle: bundle),
                ),
              ),
            ),
          );
          expect(tester.takeException(), isNull, reason: 'tela ${slide.name}');
          expect(find.text('RETROSPECTIVA 2026'), findsOneWidget);
        }
      });
    }

    testWidgets('a arte de torneios mostra títulos, pódios e destaques',
        (tester) async {
      final bundle = bundleOf(fullRecapResponse());
      await tester.pumpWidget(
        MaterialApp(
          home: YearRecapSlideArt(
            slide: YearRecapSlide.tournaments,
            bundle: bundle,
          ),
        ),
      );

      expect(find.text('2 TÍTULOS'), findsOneWidget);
      expect(find.text('3 PÓDIOS'), findsOneWidget);
      expect(find.text('Open de Verão'), findsOneWidget);
      expect(find.text('GOIÂNIA · MAR'), findsOneWidget);
    });

    testWidgets('o rival mostra o retrospecto e de quem é a vantagem',
        (tester) async {
      final bundle = bundleOf(fullRecapResponse());
      await tester.pumpWidget(
        MaterialApp(
          home: YearRecapSlideArt(slide: YearRecapSlide.rival, bundle: bundle),
        ),
      );

      expect(find.text('4–2'), findsOneWidget);
      expect(find.text('VANTAGEM SUA'), findsOneWidget);
      expect(find.text('V'), findsNWidgets(4));
      expect(find.text('D'), findsNWidgets(2));
    });
  });

  group('YearRecapPage', () {
    testWidgets('avança, volta e fecha na última tela', (tester) async {
      await pumpPage(tester, lightRecapResponse());

      expect(find.text('Seu 2026\nna areia.'), findsOneWidget);
      expect(find.text('Compartilhar'), findsOneWidget);

      await tester.tap(find.byKey(const Key('year-recap-next')));
      await tester.pump();
      expect(find.text('TEMPO EM QUADRA'), findsOneWidget);

      await tester.tap(find.byKey(const Key('year-recap-previous')));
      await tester.pump();
      expect(find.text('Seu 2026\nna areia.'), findsOneWidget);

      for (var i = 0; i < 3; i++) {
        await tester.tap(find.byKey(const Key('year-recap-next')));
        await tester.pump();
      }
      expect(find.text('Meu 2026\nna areia.'), findsOneWidget);
      expect(find.text('Postar meu 2026'), findsOneWidget);
    });

    testWidgets('ano sem atividade mostra o aviso em vez das telas',
        (tester) async {
      await pumpPage(tester, emptyRecapResponse());

      expect(find.text('Seu 2026 ainda está em branco'), findsOneWidget);
      expect(find.byKey(const Key('year-recap-share')), findsNothing);
    });

    testWidgets('erro mostra mensagem amigável e o botão de tentar de novo',
        (tester) async {
      await pumpPage(tester, null);

      expect(find.text('Não deu para abrir'), findsOneWidget);
      expect(find.text('Tentar de novo'), findsOneWidget);
      expect(find.textContaining('StateError'), findsNothing);
    });
  });

  group('YearRecapHomeCard', () {
    Future<void> pumpCard(WidgetTester tester, Map<String, dynamic>? config) {
      return tester.pumpWidget(
        ProviderScope(
          overrides: [
            yearRecapConfigProvider.overrideWith((ref) => Stream.value(config)),
          ],
          child: const MaterialApp(home: Scaffold(body: YearRecapHomeCard())),
        ),
      );
    }

    testWidgets('aparece com a campanha ligada', (tester) async {
      await pumpCard(tester, {'enabled': true, 'year': 2026});
      await tester.pump();

      expect(find.text('Seu 2026 na areia'), findsOneWidget);
    });

    testWidgets('some com a campanha desligada', (tester) async {
      await pumpCard(tester, {'enabled': false, 'year': 2026});
      await tester.pump();

      expect(find.byKey(const Key('year-recap-home-card')), findsNothing);
    });
  });
}
