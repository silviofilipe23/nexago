import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/formatting/app_currency_format.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_text_scaler.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/private_profile/athlete_profile_more_group.dart';
import 'package:nexago_app/features/squad/application/squad_providers.dart';
import 'package:nexago_app/features/squad/domain/squad_models.dart';
import 'package:nexago_app/features/squad/presentation/widgets/squad_ui.dart';

import '../../squad/squad_test_support.dart';

const _squadRow = Key('profile-squad-row');
const _settingsRow = Key('profile-settings-row');

MySquad _member({String cycleId = '2026-2', String tier = 'amb'}) =>
    MySquad.fromMap({
      'member': {
        'tier': tier,
        'code': 'MARI10',
        'cycleId': cycleId,
        'earnings': {'totalCents': 18000},
      },
    });

const _invite = MySquad(
  member: null,
  invite: SquadInviteSummary(id: 'inv-1', tier: SquadTier.amb, expiresAt: null),
);

// O nome de nível mais longo do Squad.
const _proInvite = MySquad(
  member: null,
  invite: SquadInviteSummary(id: 'inv-2', tier: SquadTier.pro, expiresAt: null),
);

Future<void> _pump(
  WidgetTester tester, {
  MySquad squad = MySquad.none,
  VoidCallback? onOpenSettings,
  ThemeData? theme,
  double width = 390,
  double textScale = 1,
  bool appTextScale = false,
}) async {
  tester.view.physicalSize = Size(width, 700);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final system = TextScaler.linear(textScale);
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, __) => Scaffold(
          body: MediaQuery(
            data: MediaQueryData(
              textScaler: appTextScale ? AppTextScaler(system) : system,
            ),
            child: Column(
              children: [
                AthleteProfileMoreGroup(onOpenSettings: onOpenSettings),
              ],
            ),
          ),
        ),
      ),
      GoRoute(
        path: '/squad',
        name: AppRouteNames.squad,
        builder: (_, __) => const Text('tela squad'),
      ),
      GoRoute(
        path: '/squad/convite/:inviteId',
        name: AppRouteNames.squadInvite,
        builder: (_, state) =>
            Text('convite ${state.pathParameters['inviteId']}'),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [squadEntryProvider.overrideWithValue(squad)],
      child: MaterialApp.router(
        theme: theme ?? AppTheme.dark,
        routerConfig: router,
      ),
    ),
  );
  await tester.pump();
}

void main() {
  setUpAll(loadSquadFonts);

  for (final (name, theme) in [
    ('escuro', AppTheme.dark),
    ('claro', AppTheme.light),
  ]) {
    testWidgets('tema $name: as duas linhas num cartão só', (tester) async {
      await _pump(
        tester,
        squad: _member(),
        onOpenSettings: () {},
        theme: theme,
      );

      expect(tester.takeException(), isNull);
      expect(find.byType(Divider), findsOneWidget);
      for (final key in [_squadRow, _settingsRow]) {
        expect(
          tester.getSize(find.byKey(key)).height,
          greaterThanOrEqualTo(56),
        );
      }
    });
  }

  testWidgets('embaixador: ganhos e código; toque abre o Squad', (
    tester,
  ) async {
    await _pump(tester, squad: _member());

    expect(find.text('NexaGO Squad'), findsOneWidget);
    expect(
      find.text('${formatBRLFromCents(18000)} no ciclo · código MARI10'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(_squadRow));
    await tester.pumpAndSettle();
    expect(find.text('tela squad'), findsOneWidget);
  });

  testWidgets('selo do nível: só para embaixador, ao lado do título', (
    tester,
  ) async {
    await _pump(tester, squad: _member());
    final badge = find.byType(SquadTierBadge);
    expect(tester.widget<SquadTierBadge>(badge).tier, SquadTier.amb);
    final title = tester.getRect(find.text('NexaGO Squad'));
    expect(tester.getRect(badge).left, title.right + 8);
    expect(tester.getRect(badge).center.dy, closeTo(title.center.dy, 1));

    await tester.pumpWidget(const SizedBox());
    await _pump(tester, squad: _invite);
    expect(badge, findsNothing);
  });

  for (final (name, squad, subtitle) in [
    ('convite', _invite, 'Veja o convite de'),
    ('convite Pro', _proInvite, 'convite de Pro Ambassador'),
    ('embaixador', _member(), 'código MARI10'),
  ]) {
    testWidgets('$name: subtítulo inteiro em 320 pt', (tester) async {
      await _pump(tester, squad: squad, width: 280, appTextScale: true);

      final paragraph = tester.renderObject<RenderParagraph>(
        find.textContaining(subtitle),
      );
      expect(paragraph.didExceedMaxLines, isFalse);
    });
  }

  testWidgets('embaixador no piloto', (tester) async {
    await _pump(tester, squad: _member(cycleId: 'piloto'));

    expect(find.textContaining('no piloto · código MARI10'), findsOneWidget);
  });

  testWidgets('convite em aberto: texto e destino do convite', (tester) async {
    await _pump(tester, squad: _invite);

    expect(find.text('Você foi convidado pro NexaGO Squad'), findsOneWidget);
    expect(
      find.text('Veja o convite de Ambassador e escolha seu código'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(_squadRow));
    await tester.pumpAndSettle();
    expect(find.text('convite inv-1'), findsOneWidget);
  });

  testWidgets('sem Squad: só Ajustes, sem divisória', (tester) async {
    var taps = 0;
    await _pump(tester, onOpenSettings: () => taps++);

    expect(find.byKey(_squadRow), findsNothing);
    expect(find.byType(Divider), findsNothing);
    expect(find.text('Ajustes'), findsOneWidget);
    expect(find.text('Conta, privacidade, aparência'), findsOneWidget);
    await tester.tap(find.byKey(_settingsRow));
    expect(taps, 1);
  });

  testWidgets('sem onOpenSettings: a linha Ajustes não existe', (tester) async {
    await _pump(tester, squad: _member());

    expect(find.byKey(_settingsRow), findsNothing);
    expect(find.byType(Divider), findsNothing);
  });

  testWidgets('sem nenhuma linha: não ocupa espaço', (tester) async {
    await _pump(tester);

    expect(tester.getSize(find.byType(AthleteProfileMoreGroup)).height, 0);
  });

  testWidgets('320 pt com texto a 1,3x não estoura', (tester) async {
    for (final squad in [
      for (final tier in SquadTier.values) _member(tier: tier.name),
      _invite,
    ]) {
      await tester.pumpWidget(const SizedBox());
      await _pump(
        tester,
        squad: squad,
        onOpenSettings: () {},
        // 320 menos as margens laterais da tela.
        width: 280,
        textScale: 1.3,
      );
      expect(tester.takeException(), isNull);
      if (squad.member != null) {
        final title = tester.renderObject<RenderParagraph>(
          find.text('NexaGO Squad'),
        );
        expect(title.didExceedMaxLines, isFalse);
      }
    }
  });
}
