import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/core/theme/system_ui_overlay_style.dart';
import 'package:nexago_app/core/time/nexago_event_timezone.dart';
import 'package:nexago_app/features/arenas/domain/booking_result_record_providers.dart';
import 'package:nexago_app/features/arenas/domain/my_booking_item.dart';
import 'package:nexago_app/features/arenas/domain/my_booking_payment.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile_stats_logic.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile_stats_providers.dart';
import 'package:nexago_app/features/athlete/domain/athlete_public_profile_models.dart';
import 'package:nexago_app/features/athlete/domain/gamification_models.dart';
import 'package:nexago_app/features/athlete/domain/match_history/athlete_match_history_models.dart';
import 'package:nexago_app/features/athlete/domain/match_history/athlete_match_history_providers.dart';
import 'package:nexago_app/features/athlete/domain/profile_completion_models.dart';
import 'package:nexago_app/features/athlete/domain/sand_rank/sand_rank_models.dart';
import 'package:nexago_app/features/athlete/domain/sand_rank/sand_rank_providers.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/athlete_profile_main_view.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/athlete_profile_section_header.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/match_history/athlete_profile_history_section.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/private_profile/athlete_profile_complete_row.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/private_profile/athlete_profile_hero.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/private_profile/athlete_profile_hero_cover.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/private_profile/athlete_profile_highlight_tiles.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/private_profile/athlete_profile_more_group.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/private_profile/athlete_profile_next_booking_card.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/private_profile/athlete_profile_partners_strip.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/private_profile/athlete_profile_pinned_bar.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/private_profile/athlete_profile_stats_strip.dart';
import 'package:nexago_app/features/ranking/domain/ranking_providers.dart';
import 'package:nexago_app/features/squad/application/squad_providers.dart';
import 'package:nexago_app/features/squad/domain/squad_models.dart';
import 'package:nexago_app/features/tournaments/domain/compete_hub_models.dart';

const _profile = AthleteProfile(
  id: 'u1',
  name: 'Marina Duarte',
  sport: 'Vôlei de praia',
  primarySportFirestoreId: 'VOLEI_PRAIA',
  level: 'Intermediário',
  city: 'Goiânia',
  state: 'GO',
);

const _booking = MyBookingItem(
  id: 'b1',
  arenaName: 'Arena Praia Sul',
  courtName: 'Quadra 2',
  dateRaw: '2026-12-26',
  startTime: '19:00',
  endTime: '20:00',
  rawStatus: 'confirmed',
  paymentDisplay: MyBookingPaymentDisplay(label: 'PIX'),
);

const _partners = [
  AthletePublicPartnerEntry(
    userId: 'p1',
    name: 'Bia Rocha',
    initials: 'BR',
    avatarUrl: null,
  ),
];

final _matches = [
  AthleteMatchHistoryItem(
    id: 'm1',
    playedAt: DateTime(2026, 12, 14, 16),
    result: AthleteMatchResult.win,
    opponentLabel: 'com Bia Rocha',
    competitionLabel: 'Open de Verão · quartas',
    scoreDisplay: '2–0',
  ),
];

ProfileCompletionState _completion({required int done}) =>
    ProfileCompletionState(
      profile: _profile,
      steps: [
        for (final step in ProfileCompletionStep.values)
          ProfileCompletionStepStatus(
            step: step,
            isDone: step.index < done,
            subtitle: '',
          ),
      ],
    );

/// Barra de status e barra de gestos.
const _safeArea = EdgeInsets.only(top: 59, bottom: 34);

/// Razão de contraste WCAG entre [fg] (composto sobre [bg]) e [bg].
double _contrastRatio(Color fg, Color bg) {
  final a = Color.alphaBlend(fg, bg).computeLuminance();
  final b = bg.computeLuminance();
  final (hi, lo) = a > b ? (a, b) : (b, a);
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  late List<String> calls;
  setUp(() => calls = []);
  setUpAll(() async {
    initializeNexagoEventTimezone();
    await initializeDateFormatting('pt_BR');
  });

  Future<void> pumpView(
    WidgetTester tester, {
    ThemeData? theme,
    Size size = const Size(390, 2400),
    double textScale = 1,
    bool embedded = true,
    bool readOnly = false,
    ProfileCompletionState? completion,
    Future<List<AthletePublicPartnerEntry>> Function()? partners,
    List<AthleteMatchHistoryItem>? matches,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    VoidCallback log(String name) =>
        () => calls.add(name);

    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, __) => Scaffold(
            body: AthleteProfileMainView(
              profile: _profile,
              embedded: embedded,
              readOnly: readOnly,
              totalBookings: 1,
              nextBooking: _booking,
              gamificationSummary: const GamificationSummary(
                xp: 820,
                level: 5,
                streak: 5,
                totalGames: 48,
                lastGameDate: null,
                updatedAt: null,
              ),
              badges: const [],
              profileCompletion: completion,
              onBack: log('back'),
              onEdit: log('edit'),
              onShare: log('share'),
              onOpenSettings: log('settings'),
              onCompleteProfile: log('complete'),
              onOpenAgenda: log('agenda'),
              onOpenAchievements: log('achievements'),
              onOpenMatchHistory: log('history'),
              onOpenPartner: (id) => calls.add('partner:$id'),
              onOpenLevels: log('levels'),
              onInvite: log('invite'),
              onOpenRanking: log('ranking'),
            ),
          ),
        ),
        GoRoute(
          name: AppRouteNames.athleteHowItWorks,
          path: AppRoutes.athleteHowItWorks,
          builder: (_, state) => Scaffold(body: Text('${state.uri}')),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        // Chave nova a cada pump: um segundo pump no mesmo teste não herda
        // o estado dos providers do primeiro.
        key: UniqueKey(),
        overrides: [
          sandRankEnabledProvider.overrideWith((ref) => Stream.value(true)),
          sandRankCosmeticsProvider.overrideWith(
            (ref) => Stream.value(const SandRankCosmetics()),
          ),
          athleteProfileStatsProvider.overrideWith(
            (ref) async => const AthleteProfileStats(
              games: 48,
              wins: 31,
              streak: 5,
              rankingLabel: '#12',
            ),
          ),
          athleteProfilePartnerMatchCountsProvider.overrideWith(
            (ref) async => const {'p1': 18},
          ),
          currentAthletePlayPartnersProvider.overrideWith(
            (ref) => partners == null ? Future.value(_partners) : partners(),
          ),
          competeHubUserRankingProvider.overrideWith(
            (ref) async => const CompeteHubUserRanking(
              rank: 12,
              seasonLabel: 'TEMPORADA 2026',
              subtitle: '6 torneios disputados',
              points: 1240,
              tournamentsCount: 6,
            ),
          ),
          squadEntryProvider.overrideWithValue(MySquad.none),
          bookingResultUidProvider.overrideWithValue('u1'),
          myBookingResultsProvider.overrideWith(
            (ref) => Stream.value(const []),
          ),
          currentAthleteMatchHistoryBundleProvider.overrideWith(
            (ref) async => AthleteMatchHistoryBundle(
              matches: matches ?? _matches,
              tournaments: const [],
              seasonSummary: const AthleteSeasonSummary(
                year: 2026,
                winRatePercent: 100,
                wins: 1,
                losses: 0,
              ),
            ),
          ),
        ],
        child: MaterialApp.router(
          theme: theme ?? AppTheme.dark,
          routerConfig: router,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              padding: _safeArea,
              textScaler: TextScaler.linear(textScale),
            ),
            child: child ?? const SizedBox.shrink(),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  Finder header(String title) =>
      find.widgetWithText(AthleteProfileSectionHeader, title);

  for (final (label, theme) in [
    ('escuro', AppTheme.dark),
    ('claro', AppTheme.light),
  ]) {
    testWidgets('tema $label: seções na ordem do desenho', (tester) async {
      await pumpView(tester, theme: theme, completion: _completion(done: 3));

      expect(tester.takeException(), isNull);
      final sections = [
        find.byType(AthleteProfileHero),
        find.byType(AthleteProfileStatsStrip),
        find.byType(AthleteProfileCompleteRow),
        header('Próxima reserva'),
        find.byType(AthleteProfileNextBookingCard),
        find.byType(AthleteProfileHighlightTiles),
        header('Histórico'),
        header('Joga com'),
        find.byType(AthleteProfilePartnersStrip),
        find.byType(AthleteProfileMoreGroup),
      ];
      var bottom = 0.0;
      for (final section in sections) {
        expect(section, findsOneWidget);
        final rect = tester.getRect(section);
        expect(rect.top, greaterThanOrEqualTo(bottom), reason: '$section');
        bottom = rect.bottom;
      }
    });
  }

  testWidgets('capa colada no topo, coluna a 20 e faixa até a borda', (
    tester,
  ) async {
    await pumpView(tester);

    expect(
      tester.getTopLeft(find.byType(AthleteProfileHeroCover)),
      Offset.zero,
    );
    final stats = tester.getRect(find.byType(AthleteProfileStatsStrip));
    expect((stats.left, stats.right), (20, 370));
    final strip = tester.getRect(find.byType(AthleteProfilePartnersStrip));
    expect((strip.left, strip.right), (0, 390));
    expect(
      tester.getSize(find.widgetWithText(TextButton, 'AGENDA')).height,
      greaterThanOrEqualTo(44),
    );
  });

  testWidgets('em tela larga a faixa começa alinhada com a coluna de 420', (
    tester,
  ) async {
    await pumpView(tester, size: const Size(1024, 2400));

    final column = tester.getRect(header('Joga com'));
    expect(column.width, 420);
    final strip = tester.widget<AthleteProfilePartnersStrip>(
      find.byType(AthleteProfilePartnersStrip),
    );
    expect(strip.edgePadding, column.left);
  });

  testWidgets('o fim da rolagem deixa 24 + a barra de baixo livres', (
    tester,
  ) async {
    await pumpView(tester, size: const Size(390, 700));

    final position = tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position;
    position.jumpTo(position.maxScrollExtent);
    await tester.pump();

    expect(
      tester.getRect(find.byType(AthleteProfileMoreGroup)).bottom,
      closeTo(700 - 24 - _safeArea.bottom, 0.01),
    );
  });

  testWidgets(
    'readOnly: sem ações, completar, ranking, histórico nem ajustes',
    (tester) async {
      await pumpView(tester, readOnly: true, completion: _completion(done: 3));

      for (final text in [
        'Editar',
        'Níveis',
        'Convidar',
        'AGENDA',
        'VER TUDO',
        'RANKING 2026',
      ]) {
        expect(find.text(text), findsNothing, reason: text);
      }
      expect(find.byTooltip('Compartilhar perfil'), findsNothing);
      expect(find.byTooltip('Ajustes'), findsNothing);
      expect(find.byType(AthleteProfileCompleteRow), findsNothing);
      expect(find.byType(AthleteProfileHistorySection), findsNothing);
      expect(find.byType(AthleteProfileMoreGroup), findsNothing);
      expect(find.text('CONQUISTAS'), findsOneWidget);
      expect(header('Joga com'), findsOneWidget);
      expect(
        tester
            .widget<AthleteProfileHero>(find.byType(AthleteProfileHero))
            .onOpenElo,
        isNull,
      );
    },
  );

  testWidgets('linha de completar só com passo pendente', (tester) async {
    await pumpView(tester);
    expect(find.byType(AthleteProfileCompleteRow), findsNothing);

    await pumpView(tester, completion: _completion(done: 5));
    expect(find.byType(AthleteProfileCompleteRow), findsNothing);

    await pumpView(tester, completion: _completion(done: 3));
    expect(find.text('3/5'), findsOneWidget);
    // WhatsApp (30) + objetivos (40).
    expect(find.text('Faltam 2 passos · ganhe +70 XP'), findsOneWidget);
  });

  testWidgets('"Joga com" só aparece com parceiro carregado', (tester) async {
    await pumpView(tester, partners: () async => const []);
    expect(find.text('Joga com'), findsNothing);
    expect(find.byType(AthleteProfilePartnersStrip), findsNothing);

    await pumpView(tester, partners: () => Future.error(Exception('rede')));
    expect(find.text('Joga com'), findsNothing);
    expect(find.byType(AthleteProfilePartnersStrip), findsNothing);

    await pumpView(tester, partners: () => Completer<Never>().future);
    expect(find.text('Joga com'), findsNothing);
    expect(find.byType(AthleteProfilePartnersStrip), findsNothing);

    await pumpView(tester);
    expect(find.text('Joga com'), findsOneWidget);
    expect(find.text('BR'), findsOneWidget);
  });

  testWidgets('sem histórico nem parceiros não sobra buraco', (tester) async {
    await pumpView(tester, matches: [], partners: () async => const []);

    expect(find.text('Histórico'), findsNothing);
    final tiles = tester.getRect(find.byType(AthleteProfileHighlightTiles));
    final more = tester.getRect(find.byType(AthleteProfileMoreGroup));
    expect(more.top - tiles.bottom, 28);
  });

  testWidgets('cada toque chega ao callback certo', (tester) async {
    await pumpView(tester, embedded: false, completion: _completion(done: 3));

    final taps = <(Finder, String)>[
      (find.byTooltip('Voltar'), 'back'),
      (find.byTooltip('Compartilhar perfil'), 'share'),
      (find.byTooltip('Ajustes'), 'settings'),
      (find.text('Editar'), 'edit'),
      (find.text('Níveis'), 'levels'),
      (find.text('Convidar'), 'invite'),
      (find.text('Complete seu perfil'), 'complete'),
      (find.text('AGENDA'), 'agenda'),
      (find.text('Arena Praia Sul'), 'agenda'),
      (find.text('RANKING 2026'), 'ranking'),
      (find.text('CONQUISTAS'), 'achievements'),
      (find.text('VER TUDO'), 'history'),
      (find.text('BR'), 'partner:p1'),
      (find.byKey(const Key('profile-settings-row')), 'settings'),
    ];
    for (final (target, name) in taps) {
      calls.clear();
      await tester.tap(target);
      await tester.pump();
      expect(calls, [name], reason: '$target');
    }
  });

  testWidgets('em aba não há "Voltar"', (tester) async {
    await pumpView(tester);
    expect(find.byTooltip('Voltar'), findsNothing);
  });

  testWidgets('o elo abre "Como funciona" na aba do elo', (tester) async {
    await pumpView(tester);

    await tester.tap(find.text('COMPETIDOR II'));
    await tester.pumpAndSettle();

    expect(find.text('${AppRoutes.athleteHowItWorks}?aba=elo'), findsOneWidget);
  });

  for (final (label, theme) in [
    ('escuro', AppTheme.dark),
    ('claro', AppTheme.light),
  ]) {
    testWidgets('320 pt com texto a 1,3x não estoura até o fim ($label)', (
      tester,
    ) async {
      await pumpView(
        tester,
        theme: theme,
        size: const Size(320, 640),
        textScale: 1.3,
        embedded: false,
        completion: _completion(done: 3),
      );
      expect(tester.takeException(), isNull);

      final position = tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position;
      while (position.pixels < position.maxScrollExtent) {
        position.jumpTo(
          (position.pixels + 400).clamp(0, position.maxScrollExtent),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
      }
      expect(find.text('Ajustes').hitTestable(), findsOneWidget);
    });
  }

  group('barra fixa', () {
    const phone = Size(390, 844);
    final barHeight = _safeArea.top + 52;
    final fadeEnd = AthleteProfileHeroCover.heightFor(390) - barHeight;
    final bar = find.byType(AthleteProfilePinnedBar);
    Finder inBar(Finder matching) =>
        find.descendant(of: bar, matching: matching);

    Future<void> scrollTo(WidgetTester tester, double offset) async {
      tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position
          .jumpTo(offset);
      await tester.pump();
    }

    double opacityOf(WidgetTester tester) =>
        tester.widget<Opacity>(inBar(find.byType(Opacity)).first).opacity;

    testWidgets('no topo não existe para o toque nem para a semântica', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pumpView(tester, embedded: false, size: phone);

      expect(inBar(find.text('Marina Duarte')), findsNothing);
      expect(find.semantics.byLabel('Marina Duarte'), findsOne);
      expect(find.byTooltip('Voltar'), findsOneWidget);
      await tester.tap(find.byTooltip('Voltar'));
      expect(calls, ['back']);
      semantics.dispose();
    });

    testWidgets('no começo do fade ainda não captura toque nem semântica', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pumpView(tester, embedded: false, size: phone);
      await scrollTo(tester, fadeEnd - 36);

      expect(opacityOf(tester), closeTo(0.25, 0.01));
      expect(inBar(find.byTooltip('Voltar')).hitTestable(), findsNothing);
      expect(find.semantics.byLabel('Marina Duarte'), findsOne);
      semantics.dispose();
    });

    testWidgets('com a capa fora da tela, cobre o topo e volta', (
      tester,
    ) async {
      await pumpView(tester, embedded: false, size: phone);
      await tester.drag(
        find.byType(CustomScrollView),
        Offset(0, -fadeEnd - 100),
      );
      await tester.pump();

      expect(opacityOf(tester), 1);
      expect(tester.getRect(bar), Rect.fromLTRB(0, 0, 390, barHeight));
      final name = inBar(find.text('Marina Duarte'));
      expect(tester.getCenter(name).dx, closeTo(195, 0.5));
      expect(tester.getRect(name).top, greaterThanOrEqualTo(_safeArea.top));
      final back = inBar(find.byTooltip('Voltar'));
      expect(tester.getSize(back).shortestSide, greaterThanOrEqualTo(44));
      await tester.tap(back);
      expect(calls, ['back']);
    });

    testWidgets('some de novo ao voltar para o topo', (tester) async {
      await pumpView(tester, embedded: false, size: phone);
      await scrollTo(tester, fadeEnd);
      expect(opacityOf(tester), 1);

      await scrollTo(tester, 0);
      expect(inBar(find.text('Marina Duarte')), findsNothing);
    });

    testWidgets('rolar a faixa de parceiros não mexe na barra', (tester) async {
      await pumpView(
        tester,
        size: const Size(390, 2400),
        partners: () async => [
          for (var i = 0; i < 12; i++)
            AthletePublicPartnerEntry(
              userId: 'p$i',
              name: 'Bia Rocha',
              initials: 'BR',
              avatarUrl: null,
            ),
        ],
      );
      await tester.drag(
        find.byType(AthleteProfilePartnersStrip),
        const Offset(-300, 0),
      );
      await tester.pump();
      expect(inBar(find.text('Marina Duarte')), findsNothing);
    });

    testWidgets('em aba mostra o nome, sem "Voltar"', (tester) async {
      await pumpView(tester, size: phone);
      await scrollTo(tester, fadeEnd);

      expect(inBar(find.text('Marina Duarte')), findsOneWidget);
      expect(find.byTooltip('Voltar'), findsNothing);
    });

    testWidgets('tablet: largura toda, conteúdo na coluna de 420', (
      tester,
    ) async {
      await pumpView(tester, embedded: false, size: const Size(1024, 800));
      await scrollTo(tester, 600);

      expect(tester.getSize(bar).width, 1024);
      expect(tester.getRect(inBar(find.byTooltip('Voltar'))).left, 302);
    });

    for (final (label, theme, brightness) in [
      ('escuro', AppTheme.dark, Brightness.dark),
      ('claro', AppTheme.light, Brightness.light),
    ]) {
      testWidgets('tema $label: contraste do nome e ícones do sistema', (
        tester,
      ) async {
        SystemUiOverlayStyle? styleAtTop() => tester
            .binding
            .renderViews
            .first
            .debugLayer!
            .find<SystemUiOverlayStyle>(const Offset(195, 20));

        await pumpView(tester, theme: theme, size: phone);
        expect(styleAtTop(), systemUiOverlayForBrightness(Brightness.dark));

        await scrollTo(tester, fadeEnd);
        expect(styleAtTop(), systemUiOverlayForBrightness(brightness));

        final name = inBar(find.text('Marina Duarte'));
        final canvas = tester.element(name).themeColors.canvas;
        final color = tester.widget<Text>(name).style!.color!;
        expect(_contrastRatio(color, canvas), greaterThanOrEqualTo(4.5));
      });
    }
  });
}
