import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/arenas/domain/arena_amenities.dart';
import 'package:nexago_app/features/arenas/domain/arena_club_providers.dart';
import 'package:nexago_app/features/arenas/domain/arena_club_session.dart';
import 'package:nexago_app/features/arenas/domain/arena_detail_hours_logic.dart';
import 'package:nexago_app/features/arenas/domain/arena_events_providers.dart';
import 'package:nexago_app/features/arenas/domain/arena_popular_times_providers.dart';
import 'package:nexago_app/features/arenas/presentation/widgets/arena_detail/arena_detail_about_tab.dart';
import 'package:nexago_app/features/arenas/presentation/widgets/arena_detail/arena_detail_club_section.dart';
import 'package:nexago_app/features/arenas/presentation/widgets/arena_detail/arena_detail_compact_header.dart';
import 'package:nexago_app/features/arenas/presentation/widgets/arena_detail/arena_detail_info_sections.dart';
import 'package:nexago_app/features/arenas/presentation/widgets/arena_detail/arena_detail_other_offers.dart';
import 'package:nexago_app/features/arenas/presentation/widgets/arena_detail/arena_detail_play_sections.dart';
import 'package:nexago_app/features/arenas/presentation/widgets/arena_detail/arena_detail_play_tab.dart';
import 'package:nexago_app/features/arenas/presentation/widgets/arena_detail/arena_detail_reviews_tab.dart';
import 'package:nexago_app/features/arenas/presentation/widgets/arena_detail/arena_detail_tabs.dart';
import 'package:nexago_app/features/athlete/domain/arena_reputation.dart';
import 'package:nexago_app/features/athlete/domain/arena_review.dart';
import 'package:nexago_app/features/class_agreements/application/class_agreements_providers.dart';
import 'package:nexago_app/features/professor_links/application/professor_links_providers.dart';
import 'package:nexago_app/features/schedule_plans/application/schedule_plans_providers.dart';
import 'package:nexago_app/features/schedule_plans/domain/schedule_plan_models.dart';

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  List<Override> overrides = const [],
}) {
  return tester.pumpWidget(
    ProviderScope(
      overrides: overrides,
      child: MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(body: SingleChildScrollView(child: child)),
      ),
    ),
  );
}

ArenaReview _review(
  String id, {
  int rating = 5,
  String? comment,
  String name = 'Marina Alves',
}) {
  return ArenaReview(
    id: id,
    arenaId: 'a1',
    userId: 'u-$id',
    bookingId: 'b-$id',
    rating: rating,
    comment: comment,
    createdAt: DateTime(2026, 12, 1),
    likesCount: 0,
    reported: false,
    athleteName: name,
  );
}

/// "Quem joga aqui" sem resumo: some e não interfere nos outros testes.
final _noPopularTimes =
    arenaPopularTimesProvider('a1').overrideWith((ref) => Stream.value(null));

void main() {
  group('ArenaDetailAboutTab', () {
    testWidgets('shows each block in the canvas order', (tester) async {
      await _pump(
        tester,
        ArenaDetailAboutTab(
          amenities: const ArenaAmenities(parking: true, bar: true),
          weekHours: const [
            ArenaWeekHoursRow(
              daysLabel: 'Seg–Sex',
              hoursLabel: '06:00–23:00',
              firstWeekday: 1,
              lastWeekday: 5,
            ),
          ],
          todayWeekday: DateTime.tuesday,
          address: 'Av. T-10, 1200, Goiânia',
          rules: const [
            ArenaDetailRule(
              icon: Icons.event_busy_outlined,
              title: 'Cancelamento grátis até 24h antes',
              subtitle: 'Depois disso, sem reembolso.',
            ),
          ],
          onDirections: () {},
        ),
      );

      final titles = [
        'Comodidades',
        'Funcionamento',
        'Localização e contato',
        'Antes de reservar',
      ];
      final tops = [
        for (final t in titles) tester.getTopLeft(find.text(t)).dy,
      ];
      expect(tops, orderedEquals([...tops]..sort()));
      expect(find.text('Estacionamento'), findsOneWidget);
      expect(find.text('Seg–Sex · hoje'), findsOneWidget);
      expect(find.text('Como chegar'), findsOneWidget);
    });

    testWidgets('hides empty blocks and says so when all are empty',
        (tester) async {
      await _pump(
        tester,
        const ArenaDetailAboutTab(
          amenities: ArenaAmenities(),
          weekHours: [],
          todayWeekday: DateTime.monday,
          address: null,
          rules: [],
        ),
      );

      expect(find.text('Comodidades'), findsNothing);
      expect(find.text('Funcionamento'), findsNothing);
      expect(
        find.text('A arena ainda não preencheu essas informações.'),
        findsOneWidget,
      );
    });
  });

  group('ArenaDetailReviewsTab', () {
    final reviews = [
      _review('r1', rating: 5, comment: 'Areia nivelada', name: 'Marina A'),
      _review('r2', rating: 4, name: 'João P'),
    ];
    const reputation = ArenaReputation(
      arenaId: 'a1',
      ratingAverage: 4.8,
      reviewsCount: 126,
      star1: 1,
      star2: 1,
      star3: 5,
      star4: 15,
      star5: 104,
      responseRate: 0,
      avgResponseTimeMinutes: 0,
      score: 0,
    );

    testWidgets('summarizes the rating and lists the reviews', (tester) async {
      var opened = 0;
      await _pump(
        tester,
        ArenaDetailReviewsTab(
          arenaId: 'a1',
          reviews: reviews,
          reputation: reputation,
          loading: false,
          now: DateTime(2026, 12, 9),
          onViewAll: () => opened++,
        ),
        overrides: [_noPopularTimes],
      );

      expect(find.text('4,8'), findsOneWidget);
      expect(find.text('126 avaliações'), findsOneWidget);
      expect(find.text('Marina A'), findsOneWidget);
      expect(find.text('João P'), findsOneWidget);
      expect(find.text(ArenaDetailReviewsTab.whoReviewsNote), findsOneWidget);

      await tester.ensureVisible(find.text('Ver todas as avaliações'));
      await tester.tap(find.text('Ver todas as avaliações'));
      expect(opened, 1);
    });

    testWidgets('"Com comentário" hides reviews without a comment',
        (tester) async {
      await _pump(
        tester,
        ArenaDetailReviewsTab(
          arenaId: 'a1',
          reviews: reviews,
          reputation: reputation,
          loading: false,
          now: DateTime(2026, 12, 9),
          onViewAll: () {},
        ),
        overrides: [_noPopularTimes],
      );

      await tester.tap(find.text('Com comentário'));
      await tester.pump();

      expect(find.text('Marina A'), findsOneWidget);
      expect(find.text('João P'), findsNothing);
    });

    testWidgets('without reviews says so and keeps the note', (tester) async {
      await _pump(
        tester,
        ArenaDetailReviewsTab(
          arenaId: 'a1',
          reviews: const [],
          reputation: null,
          loading: false,
          now: DateTime(2026, 12, 9),
          onViewAll: () {},
        ),
        overrides: [_noPopularTimes],
      );

      expect(
        find.text('Ainda não há avaliações para esta arena.'),
        findsOneWidget,
      );
      expect(find.text('Mais recentes'), findsNothing);
      expect(find.text(ArenaDetailReviewsTab.whoReviewsNote), findsOneWidget);
    });
  });

  group('ArenaDetailPlayTab', () {
    List<Override> emptyArena() => [
          arenaDetailOtherOffersProvider('a1').overrideWithValue(const []),
          arenaUpcomingClubSessionsProvider('a1')
              .overrideWith((ref) => Stream.value(const [])),
          arenaActiveSchedulePlansProvider('a1')
              .overrideWith((ref) => Stream.value(const [])),
          arenaClassSignupOpenProvider('a1')
              .overrideWith((ref) => Stream.value(false)),
          arenaPublicProfessorsProvider('a1')
              .overrideWith((ref) => Stream.value(const [])),
          arenaEventsProvider('a1')
              .overrideWith((ref) => Stream.value(const [])),
          professorLinksUidProvider.overrideWithValue(''),
        ];

    testWidgets('an arena with nothing beyond booking says so', (tester) async {
      await _pump(
        tester,
        ArenaDetailPlayTab(
          arenaId: 'a1',
          arenaName: 'Arena',
          now: DateTime(2026, 12, 9),
          onOpenEvent: (_) {},
        ),
        overrides: emptyArena(),
      );
      await tester.pump();

      expect(
        find.text(
          'Esta arena ainda não oferece aulas, Clubinho ou torneios pelo app.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('no empty notice while the sources still load', (tester) async {
      await _pump(
        tester,
        ArenaDetailPlayTab(
          arenaId: 'a1',
          arenaName: 'Arena',
          now: DateTime(2026, 12, 9),
          onOpenEvent: (_) {},
        ),
        overrides: [
          ...emptyArena(),
          arenaEventsProvider('a1').overrideWith((ref) => const Stream.empty()),
        ],
      );
      await tester.pump();

      expect(find.textContaining('ainda não oferece'), findsNothing);
    });
  });

  group('Jogar no desenho do canvas', () {
    ArenaClubSession session({int confirmed = 8}) => ArenaClubSession(
          id: 's1',
          clubId: 'c1',
          arenaId: 'a1',
          arenaName: 'Arena',
          clubName: 'Clubinho',
          date: '2026-12-10',
          startTime: '19:00',
          endTime: '21:00',
          courtIds: const ['q1'],
          courtNames: const ['Quadra 1'],
          capacity: 12,
          priceReais: 35,
          cancelWindowHours: 12,
          allowOnsitePayment: true,
          confirmedCount: confirmed,
          pendingCount: 0,
          status: 'scheduled',
          source: 'manual',
        );

    testWidgets('Clubinho: dia, preço, vagas e "Entrar na lista"',
        (tester) async {
      await _pump(
        tester,
        const ArenaDetailClubSection(arenaId: 'a1'),
        overrides: [
          arenaUpcomingClubSessionsProvider('a1')
              .overrideWith((ref) => Stream.value([session()])),
        ],
      );
      await tester.pump();

      expect(find.text('Clubinho'), findsOneWidget);
      expect(find.text('Qui 10/12 · 19h às 21h'), findsOneWidget);
      expect(find.textContaining('por atleta'), findsOneWidget);
      expect(find.text('4 vagas'), findsOneWidget);
      expect(find.text('Entrar na lista'), findsOneWidget);
    });

    testWidgets('Clubinho lotado: "Lista cheia" e "Ver lista"', (tester) async {
      await _pump(
        tester,
        const ArenaDetailClubSection(arenaId: 'a1'),
        overrides: [
          arenaUpcomingClubSessionsProvider('a1')
              .overrideWith((ref) => Stream.value([session(confirmed: 12)])),
        ],
      );
      await tester.pump();

      expect(find.text('Lista cheia'), findsOneWidget);
      expect(find.text('Ver lista'), findsOneWidget);
    });

    testWidgets('Planos: plano de aulas e horário fixo num cartão só',
        (tester) async {
      await _pump(
        tester,
        const ArenaDetailPlansSection(arenaId: 'a1'),
        overrides: [
          arenaClassSignupOpenProvider('a1')
              .overrideWith((ref) => Stream.value(true)),
          arenaActiveSchedulePlansProvider('a1').overrideWith(
            (ref) => Stream.value(const [
              SchedulePlan(
                id: 'p1',
                arenaId: 'a1',
                name: 'Fixo Noite',
                monthlyPriceReais: 280,
              ),
            ]),
          ),
        ],
      );
      await tester.pump();

      expect(find.text('Planos'), findsOneWidget);
      expect(find.text('Plano de aulas'), findsOneWidget);
      expect(find.text('Turmas com vaga, contrato na hora'), findsOneWidget);
      expect(find.text('Horário fixo'), findsOneWidget);
      expect(find.text('por mês'), findsOneWidget);
    });

    testWidgets('Planos some sem plano de aulas nem horário fixo',
        (tester) async {
      await _pump(
        tester,
        const ArenaDetailPlansSection(arenaId: 'a1'),
        overrides: [
          arenaClassSignupOpenProvider('a1')
              .overrideWith((ref) => Stream.value(false)),
          arenaActiveSchedulePlansProvider('a1')
              .overrideWith((ref) => Stream.value(const [])),
        ],
      );
      await tester.pump();

      expect(find.text('Planos'), findsNothing);
    });
  });

  group('ArenaDetailCompactBar', () {
    testWidgets('shows name and status, favorites and goes back',
        (tester) async {
      var back = 0;
      var fav = 0;
      await _pump(
        tester,
        ArenaDetailCompactBar(
          name: 'Arena Pé na Areia',
          openStatus: const ArenaOpenStatus(
            isOpen: true,
            label: 'Aberta agora · até 23:00',
          ),
          onBack: () => back++,
          isFavorite: false,
          isFavoritePending: false,
          onToggleFavorite: () => fav++,
        ),
      );

      expect(find.text('Arena Pé na Areia'), findsOneWidget);
      expect(find.text('Aberta agora · até 23:00'), findsOneWidget);
      await tester.tap(find.byTooltip('Voltar'));
      await tester.tap(find.byTooltip('Favoritar arena'));
      expect(back, 1);
      expect(fav, 1);
    });
  });

  group('ArenaDetailTabBarDelegate', () {
    testWidgets('lists the four tabs and reports the tapped one',
        (tester) async {
      final tapped = <int>[];
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark,
          home: DefaultTabController(
            length: ArenaDetailTab.values.length,
            child: Builder(
              builder: (context) => Scaffold(
                body: CustomScrollView(
                  slivers: [
                    SliverPersistentHeader(
                      pinned: true,
                      delegate: ArenaDetailTabBarDelegate(
                        controller: DefaultTabController.of(context),
                        onTap: tapped.add,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

      for (final tab in ArenaDetailTab.values) {
        expect(find.text(tab.label), findsOneWidget);
      }
      await tester.tap(find.text('Sobre'));
      await tester.tap(find.text('Avaliações'));
      expect(tapped, [2, 3]);
    });
  });
}
