import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/auth/active_role_providers.dart';
import 'package:nexago_app/core/auth/app_mobile_role.dart';
import 'package:nexago_app/core/auth/auth_providers.dart';
import 'package:nexago_app/core/observability/analytics_service.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/core/theme/app_theme_mode_preference.dart';
import 'package:nexago_app/core/theme/theme_mode_provider.dart';
import 'package:nexago_app/features/arena_contract/application/arena_contract_providers.dart';
import 'package:nexago_app/features/arena_contract/domain/arena_contract.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/athlete_account/athlete_account_pass_card.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/athlete_account/athlete_account_stage.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/athlete_home/athlete_account_sheet.dart';
import 'package:nexago_app/features/athlete_billing/application/athlete_billing_providers.dart';
import 'package:nexago_app/features/athlete_billing/domain/athlete_billing.dart';

import '../../support/recording_analytics.dart';

const _identity = AthleteAccountIdentityView(
  identity: AccountIdentity(
    name: 'Rafa Monteiro',
    tagline: 'Vôlei de praia · Nível 7',
    level: 7,
    xp: 40,
    xpGoal: 100,
    artAsset: 'assets/images/home/hero_masculino.webp',
  ),
  initials: 'RM',
);

const _contract = ArenaContract(
  id: 'c1',
  arenaId: 'a1',
  arenaName: 'Arena Balada',
  planName: 'Mensal',
  period: 'monthly',
  dueDay: 10,
  weeklyHours: 2,
  monthlyPriceReais: 180,
  startDate: '2026-01-10',
  autoRenew: true,
  status: ArenaContractStatus.active,
  overdueCount: 0,
  overdueReais: 0,
  paidInstallments: 3,
);

const _overdue = AthleteChargesSummary(
  total: 180,
  overdueCount: 1,
  overdueTotal: 180,
);

const _open180 = AthleteChargesSummary(total: 180, dueCount: 1);

/// Papel ativo de mentira: guarda a troca pedida, sem auth nem preferências.
class _FakeActiveRole extends ActiveMobileRoleNotifier {
  final confirmed = <AppMobileRole>[];

  @override
  AppMobileRole? build() => AppMobileRole.athlete;

  @override
  Future<void> confirmRole({required AppMobileRole role}) async {
    confirmed.add(role);
    state = role;
  }
}

class _SystemTheme extends AppThemeModePreferenceNotifier {
  @override
  AppThemeModePreference build() => AppThemeModePreference.system;
}

GoRoute _stub(String path, String name, String label) => GoRoute(
      path: path,
      name: name,
      builder: (_, _) => Scaffold(body: Text(label)),
    );

Widget _harness({
  List<AppMobileRole> roles = const [AppMobileRole.athlete],
  AthleteChargesSummary? billing = const AthleteChargesSummary(),
  bool hasContract = false,
  AnalyticsService? analytics,
  _FakeActiveRole? activeRole,
  Future<void> Function()? signOut,
  ThemeData? theme,
}) {
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => Consumer(
          builder: (context, ref, _) => Scaffold(
            body: Center(
              child: TextButton(
                key: const Key('open'),
                onPressed: () =>
                    openAthleteAccountMenu(context, ref, origin: 'inicio'),
                child: const Text('avatar'),
              ),
            ),
          ),
        ),
      ),
      _stub(AppRoutes.athleteProfile, AppRouteNames.athleteProfile, 'PERFIL'),
      _stub(
        AppRoutes.athleteBilling,
        AppRouteNames.athleteBilling,
        'COBRANCAS',
      ),
      _stub(
        AppRoutes.myArenaContract,
        AppRouteNames.myArenaContract,
        'MEU CONTRATO',
      ),
      _stub(
        AppRoutes.athleteSettings,
        AppRouteNames.athleteSettings,
        'AJUSTES',
      ),
      _stub(
        AppRoutes.athleteReferral,
        AppRouteNames.athleteReferral,
        'CONVITE',
      ),
      _stub(
        AppRoutes.athleteProfileEdit,
        AppRouteNames.athleteProfileEdit,
        'EDITAR PERFIL',
      ),
      _stub(AppRoutes.appGuide, AppRouteNames.appGuide, 'AJUDA'),
      _stub(
        AppRoutes.professorHome,
        AppRouteNames.professorHome,
        'MODO PROFESSOR',
      ),
    ],
  );
  return ProviderScope(
    overrides: [
      athleteAccountIdentityProvider.overrideWithValue(_identity),
      availableMobileRolesProvider.overrideWith((ref) async => roles),
      activeMobileRoleProvider.overrideWith(
        () => activeRole ?? _FakeActiveRole(),
      ),
      appThemeModePreferenceProvider.overrideWith(_SystemTheme.new),
      athleteChargesSummaryProvider.overrideWith((ref) => billing),
      hasArenaContractProvider.overrideWith((ref) => Stream.value(hasContract)),
      athleteArenaContractsProvider.overrideWith(
        (ref) async => hasContract ? const [_contract] : const [],
      ),
      if (signOut != null) appSignOutProvider.overrideWithValue(signOut),
      if (analytics != null)
        analyticsServiceProvider.overrideWithValue(analytics),
    ],
    child: MaterialApp.router(
      theme: theme ?? AppTheme.dark,
      routerConfig: router,
    ),
  );
}

/// Tela de celular: a Central é quase tela cheia e a grade conta com ~390 de
/// largura.
void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> _open(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('open')));
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, String key) async {
  final finder = find.byKey(Key(key));
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('abre com o cartão do atleta, os blocos e a lista do rodapé', (
    tester,
  ) async {
    _phone(tester);
    await tester.pumpWidget(_harness());
    await _open(tester);

    expect(find.text('Sua conta'), findsOneWidget);
    expect(find.text('Rafa Monteiro'), findsOneWidget);
    expect(find.text('Vôlei de praia · Nível 7'), findsOneWidget);
    expect(find.text('40/100'), findsOneWidget);
    for (final key in [
      'athlete-account-profile',
      'athlete-account-billing',
      'athlete-account-settings',
      'athlete-account-invite',
      'athlete-account-edit-profile',
      'athlete-account-appearance',
      'athlete-account-help',
      'athlete-account-sign-out',
    ]) {
      expect(find.byKey(Key(key)), findsOneWidget, reason: key);
    }
  });

  testWidgets('em dia e um papel: cabe sem rolar e sem "Entrar como"', (
    tester,
  ) async {
    _phone(tester);
    await tester.pumpWidget(_harness());
    await _open(tester);

    expect(find.text('Em dia'), findsOneWidget);
    expect(find.text('Entrar como'), findsNothing);
    expect(find.text('Selecionado'), findsNothing);

    final scrollable = tester.state<ScrollableState>(
      find.descendant(
        of: find.byKey(const Key('athlete-account-scroll')),
        matching: find.byType(Scrollable),
      ),
    );
    expect(scrollable.position.maxScrollExtent, 0);

    // Cobranças e Configurações lado a lado, da mesma altura.
    final billing =
        tester.getRect(find.byKey(const Key('athlete-account-billing')));
    final settings =
        tester.getRect(find.byKey(const Key('athlete-account-settings')));
    expect(billing.top, settings.top);
    expect(billing.height, settings.height);
    expect(settings.left, greaterThan(billing.right));
  });

  testWidgets('carregando as cobranças: bloco calmo, sem afirmar "Em dia"', (
    tester,
  ) async {
    _phone(tester);
    await tester.pumpWidget(_harness(billing: null));
    await _open(tester);

    expect(find.byKey(const Key('athlete-account-billing')), findsOneWidget);
    expect(find.text('Em dia'), findsNothing);
  });

  testWidgets('cobrança vencida: bloco alto com valor, selo e botão', (
    tester,
  ) async {
    _phone(tester);
    await tester.pumpWidget(_harness(billing: _overdue));
    await _open(tester);

    expect(find.text('1 vencida'), findsOneWidget);
    expect(find.text('180,00'), findsOneWidget);
    expect(find.text('em aberto'), findsOneWidget);
    expect(find.text('Ver cobrança'), findsOneWidget);

    // Cobranças domina a grade: mais alta e mais larga que Configurações.
    final billing =
        tester.getRect(find.byKey(const Key('athlete-account-billing')));
    final settings =
        tester.getRect(find.byKey(const Key('athlete-account-settings')));
    expect(billing.height, greaterThanOrEqualTo(224));
    expect(billing.width, greaterThan(settings.width));

    await _tap(tester, 'athlete-account-billing');
    expect(find.text('COBRANCAS'), findsOneWidget);
  });

  testWidgets('em aberto sem vencida: selo "Em aberto" e "a pagar"', (
    tester,
  ) async {
    _phone(tester);
    await tester.pumpWidget(_harness(billing: _open180));
    await _open(tester);

    expect(find.text('Em aberto'), findsOneWidget);
    expect(find.text('a pagar'), findsOneWidget);
    expect(find.text('1 vencida'), findsNothing);
  });

  testWidgets('várias vencidas: selo e botão no plural, valor alto cabe', (
    tester,
  ) async {
    _phone(tester);
    await tester.pumpWidget(
      _harness(
        billing: const AthleteChargesSummary(
          total: 12345.5,
          overdueCount: 3,
          overdueTotal: 900,
          dueCount: 1,
        ),
      ),
    );
    await _open(tester);

    expect(find.text('3 vencidas'), findsOneWidget);
    expect(find.text('12.345,50'), findsOneWidget);
    expect(find.text('Ver cobranças'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('sem contrato de mensalista: sem "Meu contrato"', (
    tester,
  ) async {
    _phone(tester);
    await tester.pumpWidget(_harness());
    await _open(tester);

    expect(find.byKey(const Key('athlete-account-contract')), findsNothing);
    expect(find.text('Meu contrato'), findsNothing);
  });

  testWidgets(
      'mensalista com pendência: contrato empilha sobre Configurações '
      'ao lado de Cobranças e abre a tela', (tester) async {
    _phone(tester);
    await tester.pumpWidget(_harness(billing: _overdue, hasContract: true));
    await _open(tester);

    expect(find.text('Meu contrato'), findsOneWidget);
    expect(find.text('ARENA BALADA'), findsOneWidget);
    final billing =
        tester.getRect(find.byKey(const Key('athlete-account-billing')));
    final contract =
        tester.getRect(find.byKey(const Key('athlete-account-contract')));
    final settings =
        tester.getRect(find.byKey(const Key('athlete-account-settings')));
    expect(contract.left, greaterThan(billing.right));
    expect(contract.top, billing.top);
    expect(settings.top - contract.bottom, 12);
    expect(settings.bottom, billing.bottom);

    await _tap(tester, 'athlete-account-contract');
    expect(find.text('MEU CONTRATO'), findsOneWidget);
  });

  testWidgets('mensalista em dia: contrato vira linha larga abaixo da grade', (
    tester,
  ) async {
    _phone(tester);
    await tester.pumpWidget(_harness(hasContract: true));
    await _open(tester);

    final billing =
        tester.getRect(find.byKey(const Key('athlete-account-billing')));
    final contract =
        tester.getRect(find.byKey(const Key('athlete-account-contract')));
    expect(contract.top - billing.bottom, 12);
    expect(contract.left, billing.left);
    // O nome da arena fica na linha do título, encostado à direita, e o
    // subtítulo ganha a largura toda.
    final arena = tester.getRect(find.text('ARENA BALADA'));
    final title = tester.getRect(find.text('Meu contrato'));
    expect(arena.right, closeTo(contract.right - 17, 1));
    expect(arena.center.dy, closeTo(title.center.dy, 4));
  });

  testWidgets('o cartão do atleta fecha a folha e abre o perfil', (
    tester,
  ) async {
    _phone(tester);
    await tester.pumpWidget(_harness());
    await _open(tester);
    await _tap(tester, 'athlete-account-profile');

    expect(find.text('PERFIL'), findsOneWidget);
    expect(find.byKey(const Key('athlete-account-profile')), findsNothing);
  });

  for (final entry in const {
    'athlete-account-settings': ('AJUSTES', 'configuracoes'),
    'athlete-account-invite': ('CONVITE', 'convidar_amigos'),
    'athlete-account-edit-profile': ('EDITAR PERFIL', 'editar_perfil'),
    'athlete-account-help': ('AJUDA', 'ajuda'),
  }.entries) {
    testWidgets('${entry.key} abre ${entry.value.$1}', (tester) async {
      _phone(tester);
      final analytics = RecordingAnalytics();
      await tester.pumpWidget(_harness(analytics: analytics));
      await _open(tester);
      await _tap(tester, entry.key);

      expect(find.text(entry.value.$1), findsOneWidget);
      expect(
        analytics.of(#logAccountMenuAction).single.namedArguments[#action],
        entry.value.$2,
      );
    });
  }

  testWidgets('Aparência fecha a Central e abre a folha de aparência', (
    tester,
  ) async {
    _phone(tester);
    await tester.pumpWidget(_harness());
    await _open(tester);
    await _tap(tester, 'athlete-account-appearance');

    expect(find.byKey(const Key('athlete-account-profile')), findsNothing);
    expect(find.text('Aparência'), findsOneWidget);
    expect(find.byType(BottomSheet), findsOneWidget);
  });

  testWidgets('Sair da conta chama o logout do app', (tester) async {
    _phone(tester);
    var signedOut = 0;
    final analytics = RecordingAnalytics();
    await tester.pumpWidget(
      _harness(signOut: () async => signedOut++, analytics: analytics),
    );
    await _open(tester);
    await _tap(tester, 'athlete-account-sign-out');

    expect(signedOut, 1);
    expect(
      analytics.of(#logAccountMenuAction).single.namedArguments[#action],
      'sair',
    );
  });

  testWidgets('registra de onde o menu abriu e que o atleta fechou', (
    tester,
  ) async {
    _phone(tester);
    final analytics = RecordingAnalytics();
    await tester.pumpWidget(_harness(analytics: analytics));
    await _open(tester);
    expect(
      analytics.of(#logAccountMenuOpened).single.positionalArguments,
      ['inicio'],
    );

    // Fecha tocando fora da folha (a fresta da Início em cima).
    await tester.tapAt(const Offset(10, 6));
    await tester.pumpAndSettle();
    final action = analytics.of(#logAccountMenuAction).single;
    expect(action.namedArguments[#origin], 'inicio');
    expect(action.namedArguments[#action], 'fechou');
  });

  testWidgets('o X fecha a folha', (tester) async {
    _phone(tester);
    final analytics = RecordingAnalytics();
    await tester.pumpWidget(_harness(analytics: analytics));
    await _open(tester);
    await tester.tap(find.byKey(const Key('athlete-account-close')));
    await tester.pumpAndSettle();

    expect(find.text('Sua conta'), findsNothing);
    expect(
      analytics.of(#logAccountMenuAction).single.namedArguments[#action],
      'fechou',
    );
  });

  testWidgets('arrastar o topo para baixo fecha a folha', (tester) async {
    _phone(tester);
    await tester.pumpWidget(_harness());
    await _open(tester);

    await tester.drag(find.text('Sua conta'), const Offset(0, 500));
    await tester.pumpAndSettle();

    expect(find.text('Sua conta'), findsNothing);
  });

  testWidgets('rolou: o topo vira a identidade compacta com nível e XP', (
    tester,
  ) async {
    _phone(tester);
    await tester.pumpWidget(
      _harness(
        billing: _overdue,
        hasContract: true,
        roles: const [AppMobileRole.athlete, AppMobileRole.professor],
      ),
    );
    await _open(tester);
    expect(find.text('Nível 7 · 40/100 XP'), findsNothing);

    await tester.drag(
      find.byKey(const Key('athlete-account-scroll')),
      const Offset(0, -220),
    );
    await tester.pumpAndSettle();

    expect(find.text('Nível 7 · 40/100 XP'), findsOneWidget);
    expect(find.text('Sua conta'), findsNothing);
  });

  group('Entrar como', () {
    const roles = [
      AppMobileRole.athlete,
      AppMobileRole.professor,
      AppMobileRole.arena,
      AppMobileRole.organizer,
    ];

    testWidgets('mostra os papéis em grade e marca o ativo', (tester) async {
      _phone(tester);
      await tester.pumpWidget(_harness(roles: roles));
      await _open(tester);

      expect(find.text('Entrar como'), findsOneWidget);
      expect(find.text('Ativo'), findsOneWidget);
      final athlete =
          tester.getRect(find.byKey(const Key('athlete-account-role-athlete')));
      final professor = tester
          .getRect(find.byKey(const Key('athlete-account-role-professor')));
      final arena =
          tester.getRect(find.byKey(const Key('athlete-account-role-arena')));
      // Duas colunas: o segundo ao lado do primeiro, o terceiro embaixo.
      expect(professor.top, athlete.top);
      expect(professor.left, greaterThan(athlete.right));
      expect(arena.top, greaterThan(athlete.bottom));
      expect(arena.left, athlete.left);
    });

    testWidgets('tocar num papel só seleciona; quem troca é o botão', (
      tester,
    ) async {
      _phone(tester);
      final activeRole = _FakeActiveRole();
      final analytics = RecordingAnalytics();
      await tester.pumpWidget(
        _harness(roles: roles, activeRole: activeRole, analytics: analytics),
      );
      await _open(tester);

      await _tap(tester, 'athlete-account-role-professor');
      expect(find.text('Selecionado'), findsOneWidget);
      expect(find.text('Entrar como Professor'), findsOneWidget);
      // Selecionar não troca nada nem fecha a folha.
      expect(activeRole.confirmed, isEmpty);
      expect(find.text('Entrar como'), findsOneWidget);

      await tester.tap(find.byKey(const Key('athlete-account-switch-role')));
      await tester.pumpAndSettle();

      expect(activeRole.confirmed, [AppMobileRole.professor]);
      expect(find.text('MODO PROFESSOR'), findsOneWidget);
      expect(
        analytics.of(#logAccountMenuAction).single.namedArguments[#action],
        'trocar_papel',
      );
    });

    testWidgets('trocar a seleção muda o alvo do botão', (tester) async {
      _phone(tester);
      await tester.pumpWidget(_harness(roles: roles));
      await _open(tester);

      await _tap(tester, 'athlete-account-role-professor');
      await _tap(tester, 'athlete-account-role-organizer');

      expect(find.text('Entrar como Organizador'), findsOneWidget);
      expect(find.text('Entrar como Professor'), findsNothing);
      expect(find.text('Selecionado'), findsOneWidget);
    });

    testWidgets('tocar no papel ativo desfaz a seleção e some com o botão', (
      tester,
    ) async {
      _phone(tester);
      final activeRole = _FakeActiveRole();
      await tester.pumpWidget(_harness(roles: roles, activeRole: activeRole));
      await _open(tester);

      await _tap(tester, 'athlete-account-role-professor');
      await _tap(tester, 'athlete-account-role-athlete');

      expect(find.text('Selecionado'), findsNothing);
      // O botão sai de cena e deixa de receber toque.
      await tester.tap(
        find.byKey(const Key('athlete-account-switch-role')),
        warnIfMissed: false,
      );
      await tester.pumpAndSettle();
      expect(activeRole.confirmed, isEmpty);
      expect(find.text('Entrar como'), findsOneWidget);
    });
  });

  testWidgets('aberta, a tela de trás recua; fechou, volta ao lugar', (
    tester,
  ) async {
    _phone(tester);
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: AccountCentralStage(
            child: Scaffold(key: Key('home'), body: SizedBox.expand()),
          ),
        ),
      ),
    );
    final home = find.byKey(const Key('home'));
    final container = ProviderScope.containerOf(tester.element(home));
    expect(tester.getRect(home), const Rect.fromLTWH(0, 0, 390, 844));

    container.read(athleteAccountCentralOpenProvider.notifier).state = true;
    await tester.pumpAndSettle();
    final receded = tester.getRect(home);
    expect(receded.width, closeTo(390 * 0.92, 0.5));
    expect(receded.center.dx, closeTo(195, 0.5));

    container.read(athleteAccountCentralOpenProvider.notifier).state = false;
    await tester.pumpAndSettle();
    expect(tester.getRect(home), const Rect.fromLTWH(0, 0, 390, 844));
  });

  testWidgets('abrir liga o recuo da tela de trás e fechar desliga', (
    tester,
  ) async {
    _phone(tester);
    await tester.pumpWidget(_harness());
    final container = ProviderScope.containerOf(
      tester.element(find.byKey(const Key('open'))),
    );
    expect(container.read(athleteAccountCentralOpenProvider), isFalse);

    await _open(tester);
    expect(container.read(athleteAccountCentralOpenProvider), isTrue);

    await tester.tap(find.byKey(const Key('athlete-account-close')));
    await tester.pumpAndSettle();
    expect(container.read(athleteAccountCentralOpenProvider), isFalse);
  });

  testWidgets('tema claro: abre sem estourar nem lançar', (tester) async {
    _phone(tester);
    await tester.pumpWidget(
      _harness(
        theme: AppTheme.light,
        billing: _overdue,
        hasContract: true,
        roles: const [AppMobileRole.athlete, AppMobileRole.professor],
      ),
    );
    await _open(tester);

    expect(find.text('Rafa Monteiro'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('texto grande (1.3×) em tela estreita: nada estoura', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await tester.pumpWidget(
      _harness(
        billing: _overdue,
        hasContract: true,
        roles: const [
          AppMobileRole.athlete,
          AppMobileRole.professor,
          AppMobileRole.arena,
          AppMobileRole.center,
        ],
      ),
    );
    await _open(tester);
    expect(tester.takeException(), isNull);

    await _tap(tester, 'athlete-account-role-center');
    expect(tester.takeException(), isNull);
  });

  test('subtítulo de cobranças: neutro sem pendência, valor quando há', () {
    const neutro = 'Aulas, horário fixo, reservas e torneios';
    expect(athleteBillingMenuSubtitle(null), neutro);
    expect(athleteBillingMenuSubtitle(const AthleteChargesSummary()), neutro);
    expect(athleteBillingMenuSubtitle(_open180), contains('em aberto'));
    expect(athleteBillingMenuSubtitle(_overdue), startsWith('1 vencida · '));
    expect(
      athleteBillingMenuSubtitle(
        const AthleteChargesSummary(total: 90, overdueCount: 3),
      ),
      startsWith('3 vencidas · '),
    );
  });
}
