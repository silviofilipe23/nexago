import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/features/class_directory/application/class_directory_providers.dart';
import 'package:nexago_app/features/class_directory/domain/class_directory.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_badge.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_classes_tile.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_metrics.dart';

import 'hub_mosaic_extra_test_support.dart';

void main() {
  const tile = HubMosaicClassesTile();
  final byKey = find.byKey(const Key('compete-hub-classes'));

  testWidgets('nome sobre a foto e selo NOVO do tamanho do texto',
      (tester) async {
    await pumpHubTile(tester, tile, overrides: hubPeopleOverrides());

    expect(find.text('Aulas e treinos'), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);
    expect(tester.getSize(find.byType(HubMosaicBadge)).width, lessThan(60));
    expect(
      find.bySemanticsLabel('Aulas e treinos, novo. Arenas, CTs e professores'),
      findsOneWidget,
    );
    expect(
      tester.getSize(byKey).height,
      HubMosaicMetrics.mediaHeight(HubMosaicDensity.regular),
    );
  });

  testWidgets('letra 1,3x na peça compacta não estoura', (tester) async {
    await pumpHubTile(
      tester,
      const HubMosaicClassesTile(density: HubMosaicDensity.compact),
      overrides: hubPeopleOverrides(),
      textScale: 1.3,
    );

    expect(tester.takeException(), isNull);
  });

  testWidgets('o toque abre aulas e treinos', (tester) async {
    await pumpHubTile(tester, tile, overrides: hubPeopleOverrides());

    await tester.tap(byKey);
    await tester.pumpAndSettle();

    expect(find.text('ROTA:${AppRouteNames.classDirectory}'), findsOneWidget);
  });

  const kinds = {
    'Professores': ClassProviderKind.professor,
    'Arenas': ClassProviderKind.arena,
    'CTs': ClassProviderKind.center,
  };
  for (final MapEntry(key: label, value: kind) in kinds.entries) {
    testWidgets('"$label" abre a tela com o segmento escolhido',
        (tester) async {
      final container = await pumpHubTile(
        tester,
        tile,
        overrides: hubPeopleOverrides(),
        pages: {
          AppRouteNames.classDirectory: (_) => Consumer(
                builder: (_, ref, _) => Scaffold(
                  body: Text(
                    'tipo=${ref.watch(classDirectoryFiltersProvider).kind?.name}',
                  ),
                ),
              ),
        },
      );

      await tapShortcut(tester, tile: 'Aulas e treinos', label: label);
      expect(find.text('tipo=${kind.name}'), findsOneWidget);

      tester.state<NavigatorState>(find.byType(Navigator).last).pop();
      await tester.pumpAndSettle();
      expect(container.exists(classDirectoryFiltersProvider), isFalse);
    });
  }
}
