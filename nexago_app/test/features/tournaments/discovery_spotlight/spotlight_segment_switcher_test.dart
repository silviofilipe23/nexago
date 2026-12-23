import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/discovery_spotlight_models.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/discovery_spotlight/spotlight_segment_switcher.dart';

void main() {
  const half = Duration(milliseconds: 150);

  Future<void> pumpSwitcher(
    WidgetTester tester,
    DiscoveryListSegment segment, {
    String? label,
    bool reduceMotion = false,
    VoidCallback? onTap,
  }) {
    final text = label ?? segment.name;
    return tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(disableAnimations: reduceMotion),
          child: child!,
        ),
        home: SpotlightSegmentSwitcher(
          segment: segment,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: SizedBox.expand(
              key: ValueKey('content-$text'),
              child: Text(text),
            ),
          ),
        ),
      ),
    );
  }

  double left(WidgetTester tester, String label) =>
      tester.getTopLeft(find.byKey(ValueKey('content-$label'))).dx;

  // A rota do MaterialApp também tem FadeTransition: vale o mais próximo.
  double opacity(WidgetTester tester, String label) => tester
      .widget<FadeTransition>(
        find
            .ancestor(
              of: find.text(label),
              matching: find.byType(FadeTransition),
            )
            .first,
      )
      .opacity
      .value;

  testWidgets('avançar na pílula traz o conteúdo pela direita', (tester) async {
    await pumpSwitcher(tester, DiscoveryListSegment.all);
    await pumpSwitcher(tester, DiscoveryListSegment.tournaments);
    await tester.pump(half);

    expect(left(tester, 'tournaments'), greaterThan(0));
    expect(left(tester, 'all'), lessThan(0));
    expect(opacity(tester, 'tournaments'), inExclusiveRange(0, 1));
    expect(opacity(tester, 'all'), inExclusiveRange(0, 1));

    await tester.pumpAndSettle();
    expect(find.text('all'), findsNothing);
    expect(left(tester, 'tournaments'), 0);
    expect(opacity(tester, 'tournaments'), 1);
  });

  testWidgets('voltar na pílula traz o conteúdo pela esquerda', (tester) async {
    await pumpSwitcher(tester, DiscoveryListSegment.leagues);
    await pumpSwitcher(tester, DiscoveryListSegment.all);
    await tester.pump(half);

    expect(left(tester, 'all'), lessThan(0));
    expect(left(tester, 'leagues'), greaterThan(0));

    await tester.pumpAndSettle();
    expect(find.text('leagues'), findsNothing);
    expect(left(tester, 'all'), 0);
  });

  testWidgets('ir e voltar no meio do caminho termina só no último', (
    tester,
  ) async {
    await pumpSwitcher(tester, DiscoveryListSegment.all);
    await pumpSwitcher(tester, DiscoveryListSegment.tournaments);
    await tester.pump(half);
    await pumpSwitcher(tester, DiscoveryListSegment.all);
    await tester.pump(half);

    // O "Tudo" que saiu e o que entrou coexistem; o novo vem da esquerda.
    expect(find.text('all'), findsNWidgets(2));
    expect(left(tester, 'tournaments'), greaterThan(0));

    await tester.pumpAndSettle();
    expect(find.text('all'), findsOneWidget);
    expect(find.text('tournaments'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('conteúdo novo no mesmo recorte troca sem animar', (
    tester,
  ) async {
    await pumpSwitcher(tester, DiscoveryListSegment.all, label: 'antes');
    await pumpSwitcher(tester, DiscoveryListSegment.all, label: 'depois');

    expect(find.text('antes'), findsNothing);
    expect(left(tester, 'depois'), 0);
    expect(opacity(tester, 'depois'), 1);
  });

  testWidgets('quem está saindo não recebe toque', (tester) async {
    final taps = <String>[];
    await pumpSwitcher(
      tester,
      DiscoveryListSegment.all,
      onTap: () => taps.add('all'),
    );
    await pumpSwitcher(
      tester,
      DiscoveryListSegment.leagues,
      onTap: () => taps.add('leagues'),
    );
    await tester.pump(half);

    await tester.tapAt(const Offset(200, 300));
    expect(taps, ['leagues']);

    await tester.pumpAndSettle();
  });

  testWidgets('com movimento reduzido a troca é imediata', (tester) async {
    await pumpSwitcher(tester, DiscoveryListSegment.all, reduceMotion: true);
    await pumpSwitcher(
      tester,
      DiscoveryListSegment.leagues,
      reduceMotion: true,
    );
    await tester.pump();

    expect(find.text('all'), findsNothing);
    expect(left(tester, 'leagues'), 0);
    expect(opacity(tester, 'leagues'), 1);
  });
}
