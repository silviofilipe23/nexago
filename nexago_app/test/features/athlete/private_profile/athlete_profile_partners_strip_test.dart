import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile_stats_providers.dart';
import 'package:nexago_app/features/athlete/domain/athlete_public_profile_models.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/private_profile/athlete_profile_partners_strip.dart';
import 'package:nexago_app/features/ranking/domain/ranking_display_helpers.dart';

import '../../squad/squad_test_support.dart';

AthletePublicPartnerEntry _partner(String id, String name, String initials) =>
    AthletePublicPartnerEntry(
      userId: id,
      name: name,
      initials: initials,
      avatarUrl: null,
    );

final _partners = [
  _partner('p1', 'Bia Rocha', 'BR'),
  _partner('p2', 'Carol Lima', 'CL'),
  _partner('p3', 'Júlia Prado', 'JP'),
];

Future<void> _pump(
  WidgetTester tester, {
  Future<List<AthletePublicPartnerEntry>> Function()? partners,
  Future<Map<String, int>> Function()? counts,
  ValueChanged<String>? onOpenPartner,
  double edgePadding = 0,
  ThemeData? theme,
  double width = 390,
  double textScale = 1,
}) async {
  tester.view.physicalSize = Size(width, 700);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        currentAthletePlayPartnersProvider.overrideWith(
          (ref) => partners == null ? Future.value(_partners) : partners(),
        ),
        athleteProfilePartnerMatchCountsProvider.overrideWith(
          (ref) => counts == null
              ? Future.value(const {'p1': 18, 'p2': 1})
              : counts(),
        ),
      ],
      child: MaterialApp(
        theme: theme ?? AppTheme.dark,
        home: Scaffold(
          body: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
            child: Align(
              alignment: Alignment.topLeft,
              child: AthleteProfilePartnersStrip(
                onOpenPartner: onOpenPartner ?? (_) {},
                edgePadding: edgePadding,
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
}

double _contrast(Color a, Color b) {
  final (la, lb) = (a.computeLuminance(), b.computeLuminance());
  final (hi, lo) = la > lb ? (la, lb) : (lb, la);
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  setUpAll(loadSquadFonts);

  for (final (name, theme) in [
    ('escuro', AppTheme.dark),
    ('claro', AppTheme.light),
  ]) {
    testWidgets('tema $name: iniciais legíveis em toda a paleta', (
      tester,
    ) async {
      final many = [
        for (var i = 0; i < 40; i++) _partner('atleta-$i', 'Bia Rocha', 'I$i'),
      ];
      expect(
        many.map((p) => rankingAvatarColor(p.userId)).toSet(),
        hasLength(6),
      );
      await _pump(tester, partners: () async => many, theme: theme);

      expect(tester.takeException(), isNull);
      for (final p in many) {
        final text = find.text(p.initials);
        final avatar = tester.widget<CircleAvatar>(
          find.ancestor(of: text, matching: find.byType(CircleAvatar)),
        );
        expect(
          _contrast(
            tester.widget<Text>(text).style!.color!,
            avatar.backgroundColor!,
          ),
          greaterThanOrEqualTo(4.5),
        );
      }
    });
  }

  testWidgets('nome curto, iniciais e rótulos de contagem', (tester) async {
    await _pump(tester);

    expect(find.text('BR'), findsOneWidget);
    expect(find.text('Bia R.'), findsOneWidget);
    expect(find.text('18 JOGOS'), findsOneWidget);
    expect(find.text('1 JOGO'), findsOneWidget);
    expect(find.text('DUPLA'), findsOneWidget);
  });

  testWidgets('contagem com erro: todos como DUPLA', (tester) async {
    await _pump(tester, counts: () => Future.error(StateError('offline')));

    expect(find.text('DUPLA'), findsNWidgets(3));
  });

  testWidgets('toque devolve o userId', (tester) async {
    final opened = <String>[];
    await _pump(tester, onOpenPartner: opened.add);

    await tester.tap(find.text('CL'));
    expect(opened, ['p2']);
  });

  testWidgets('edgePadding recua o conteúdo, não a área de rolagem', (
    tester,
  ) async {
    await _pump(tester);
    final base = tester.getTopLeft(find.text('BR')).dx;
    await _pump(tester, edgePadding: 20);

    expect(tester.getTopLeft(find.text('BR')).dx, base + 20);
    expect(tester.getSize(find.byType(SingleChildScrollView)).width, 390);
  });

  for (final (name, load) in [
    ('carregando', () => Completer<List<AthletePublicPartnerEntry>>().future),
    ('vazio', () async => <AthletePublicPartnerEntry>[]),
    (
      'erro',
      () => Future<List<AthletePublicPartnerEntry>>.error(StateError('x')),
    ),
  ]) {
    testWidgets('$name: não ocupa espaço', (tester) async {
      await _pump(tester, partners: load);

      expect(
        tester.getSize(find.byType(AthleteProfilePartnersStrip)),
        Size.zero,
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('320 pt com texto a 1,3x não estoura', (tester) async {
    await _pump(tester, width: 320, textScale: 1.3);
    expect(tester.takeException(), isNull);
  });
}
