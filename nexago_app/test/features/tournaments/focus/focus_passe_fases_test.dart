import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/features/tournaments/domain/kob/kob_category.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_detail_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match.dart';
import 'package:nexago_app/features/tournaments/presentation/focus/focus_section.dart';

import '../kob/kob_fixtures.dart';
import 'focus_passe_fixtures.dart';

const _names = {
  'a': 'Maria Eduarda Albuquerque',
  'b': 'Júlia',
  'c': 'Ana Carolina',
  'd': 'Lia',
  'e': 'Gabriela',
  'f': 'Isadora',
  'g': 'Valentina',
  'h': 'Bia',
};

TournamentDetail _tournament() {
  final base = passeTournament();
  return TournamentDetail(
    id: base.id,
    name: 'Rainha do Verão',
    location: base.location,
    city: base.city,
    dateLabel: base.dateLabel,
    startDate: base.startDate,
    endDate: base.endDate,
    categories: base.categories,
    format: TournamentFormat.individual,
    priceLabel: base.priceLabel,
    priceValue: base.priceValue,
    spotsLeft: base.spotsLeft,
    spotsTotal: base.spotsTotal,
    status: base.status,
    featured: base.featured,
    enrolledCount: base.enrolledCount,
    liveMatchesNow: base.liveMatchesNow,
    categoryOffers: const [
      TournamentCategoryOffer(
        id: kobCategoryId,
        name: 'Feminino Open',
        entryFee: 0,
        genderType: 'Feminino',
        bracketFormat: kingOfBeachBracketFormat,
        kob: KobCategoryState(
          config: KobConfig.fallback,
          groups: [
            KobGroupRoster(id: 'A', teamIds: ['a', 'b', 'c', 'd']),
            KobGroupRoster(id: 'B', teamIds: ['e', 'f', 'g', 'h']),
          ],
        ),
      ),
    ],
  );
}

/// Dois grupos de quatro; falta a última rodada do grupo da atleta ("a").
List<TournamentMatch> _matches({String? court}) => [
  ...kobGroupOfFour(lastPending: true).take(2),
  kobMatch(
    id: 'A-3',
    round: 3,
    matchNumber: 3,
    sideA: const ['a', 'c'],
    sideB: const ['b', 'd'],
    scheduleTime: DateTime.now().add(const Duration(minutes: 30)).toUtc(),
    courtName: court,
  ),
  ...kobGroupOfFour(
    groupId: 'B',
    ids: const ['e', 'f', 'g', 'h'],
    firstMatchNumber: 4,
  ),
];

Future<void> pumpFases(
  WidgetTester tester, {
  String? court,
  Size size = const Size(390, 844),
  double textScale = 1,
  double pixelRatio = 1,
}) async {
  await pumpPasse(
    tester,
    passeApp(
      [for (final m in _matches(court: court)) kobCard(m, _names)],
      tournament: _tournament(),
      teamIds: const {kobCategoryId: 'a'},
      textScale: textScale,
    ),
    size: size,
    pixelRatio: pixelRatio,
  );
  await tester.tap(find.byKey(Key('focus-dock-${FocusSection.fases.name}')));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  setUpAll(() => initializeDateFormatting('pt_BR'));
  const pill = Key('focus-primary-action');

  testWidgets('Fases publica a quadra da próxima partida', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpFases(tester, court: 'Quadra 2');

    expect(find.text('Grupo A'), findsOneWidget);
    expect(
      tester.getSemantics(find.byKey(pill)),
      isSemantics(label: 'Como chegar na quadra 2', isButton: true),
    );
    semantics.dispose();
  });

  testWidgets('sem quadra marcada não há atalho', (tester) async {
    await pumpFases(tester);
    expect(find.text('Grupo A'), findsOneWidget);
    expect(find.byKey(pill), findsNothing);
  });

  testWidgets('sem overflow em 320 px com letra 1.3', (tester) async {
    await pumpFases(
      tester,
      court: 'Quadra 2',
      size: const Size(320, 700),
      textScale: 1.3,
    );
    expect(tester.takeException(), isNull);
  });
}
