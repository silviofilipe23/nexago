import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/organizer_public_profile/domain/organizer_public_profile_models.dart';
import 'package:nexago_app/features/organizer_public_profile/domain/organizer_public_profile_providers.dart';
import 'package:nexago_app/features/tournaments/data/tournament_inscriptions_repository.dart';
import 'package:nexago_app/features/tournaments/domain/discovery_spotlight_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/discovery_spotlight/spotlight_mode_toggle_button.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/discovery_spotlight/spotlight_pager.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/discovery_spotlight/spotlight_poster_card.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/discovery_spotlight/spotlight_stage_view.dart';

const _mine = SpotlightItem(
  id: 't:1',
  kind: SpotlightItemKind.tournament,
  sport: 'beachVolleyball',
  badgeLabel: 'Você está inscrito',
  badgeTone: SpotlightTone.brand,
  eyebrow: 'VÔLEI DE PRAIA · DUPLA',
  title: 'Desafio das Arenas',
  posterSubtitle: 'Arena Jardim · Goiânia',
  statusLabel: 'Chaves prontas',
  statusTone: SpotlightTone.brand,
  countdownLabel: 'em 19 dias',
  dateBig: '10',
  dateMonth: 'JAN',
  placeTitle: 'Arena Jardim',
  placeSubtitle: 'Goiânia',
  organizerId: 'org1',
  capacity: SpotlightCapacity(
    label: 'VAGAS',
    valueLabel: '32/32 duplas',
    bars: [SpotlightCapacityBar(fill: 1, tone: SpotlightTone.muted)],
  ),
  note: 'Você joga na Fem Intermediário.',
  ctaLabel: 'Ver inscrição',
);

const _open = SpotlightItem(
  id: 't:2',
  kind: SpotlightItemKind.tournament,
  sport: 'beachVolleyball',
  badgeLabel: 'Destaque',
  badgeTone: SpotlightTone.pending,
  eyebrow: 'VÔLEI DE PRAIA · DUPLA',
  title: 'Open de Verão Areia Viva com um nome bem comprido mesmo',
  posterSubtitle: 'Arena Areia Viva · Goiânia',
  statusLabel: 'Inscrições abertas',
  statusTone: SpotlightTone.win,
  countdownLabel: 'em 26 dias',
  dateBig: '17–18',
  dateMonth: 'JAN',
  placeTitle: 'Arena Areia Viva',
  placeSubtitle: 'Goiânia',
  capacity: SpotlightCapacity(
    label: 'VAGAS POR CATEGORIA',
    valueLabel: '38/48 duplas',
    bars: [
      SpotlightCapacityBar(
        fill: 0.9,
        tone: SpotlightTone.pending,
        title: 'Masc',
        subtitle: 'Intermediário',
        valueLabel: '14/16',
      ),
      SpotlightCapacityBar(
        fill: 0.75,
        tone: SpotlightTone.win,
        title: 'Fem',
        subtitle: 'Intermediário',
        valueLabel: '12/16',
      ),
      SpotlightCapacityBar(
        fill: 0.75,
        tone: SpotlightTone.win,
        title: 'Misto',
        subtitle: 'Iniciante',
        valueLabel: '12/16',
      ),
    ],
    moreLabel: '+2 categorias',
  ),
  ctaLabel: 'Inscrever',
  ctaDetail: r'a partir de R$ 120',
);

const _league = SpotlightItem(
  id: 'l:1',
  kind: SpotlightItemKind.league,
  sport: 'beachTennis',
  badgeLabel: 'Liga',
  badgeTone: SpotlightTone.neutral,
  eyebrow: 'BEACH TENNIS · CIRCUITO',
  title: 'Liga Areia Viva',
  posterSubtitle: 'Temporada 2027 · Goiânia',
  statusLabel: 'Em andamento',
  statusTone: SpotlightTone.live,
  countdownLabel: 'Agora: 3ª etapa',
  dateBig: '3/6',
  dateMonth: 'ETAPAS',
  placeTitle: 'Liga de circuito',
  placeSubtitle: 'Goiânia',
  capacity: SpotlightCapacity(
    label: 'ETAPAS',
    valueLabel: '3 de 6',
    steps: [
      SpotlightStepState.done,
      SpotlightStepState.done,
      SpotlightStepState.current,
      SpotlightStepState.upcoming,
      SpotlightStepState.upcoming,
      SpotlightStepState.upcoming,
    ],
  ),
  ctaLabel: 'Ver liga',
);

const _deck = [_mine, _open, _league];

/// Torneio com vaga por categoria, para a contagem viva recalcular o bloco.
DiscoveryTournament _tournamentWithOffers() {
  final start = DateUtils.addDaysToDate(DateTime.now(), 20);
  return DiscoveryTournament(
    id: 'tv',
    name: 'Copa Pôr do Sol',
    location: 'Arena Central',
    city: 'Goiânia',
    dateLabel: '',
    startDate: start,
    endDate: start,
    categories: const [TournamentGenderCat.m],
    format: TournamentFormat.dupla,
    priceLabel: r'R$ 120,00',
    priceValue: 120,
    spotsLeft: 16,
    spotsTotal: 16,
    status: TournamentListingStatus.open,
    featured: false,
    enrolledCount: 0,
    liveMatchesNow: 0,
    sport: 'beachVolleyball',
    categoryOffers: const [
      TournamentCategoryOffer(
        id: 'c1',
        name: 'Masc Intermediário',
        entryFee: 120,
        spotsLeft: 16,
        maxTeams: 16,
        spotsTotal: 16,
      ),
    ],
  );
}

/// Baralho controlado como a página faz: o índice mora fora do palco.
class _Host extends StatefulWidget {
  const _Host({
    required this.items,
    this.initialIndex = 0,
    this.onOpen,
    this.onToggle,
    this.changes,
    this.notice,
  });

  final Widget? notice;
  final List<SpotlightItem> items;
  final int initialIndex;
  final ValueChanged<SpotlightItem>? onOpen;
  final VoidCallback? onToggle;
  final List<int>? changes;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  late int _index = widget.initialIndex;
  late List<SpotlightItem> _items = widget.items;

  void replaceItems(List<SpotlightItem> items, int index) => setState(() {
        _items = items;
        _index = index;
      });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SpotlightStageView(
        items: _items,
        index: _index,
        onIndexChanged: (next) {
          widget.changes?.add(next);
          setState(() => _index = next);
        },
        onOpenItem: widget.onOpen ?? (_) {},
        onToggleMode: widget.onToggle ?? () {},
        topInset: 74,
        notice: widget.notice,
      ),
    );
  }
}

void main() {
  setUpAll(() async {
    final sora = FontLoader('Sora')
      ..addFont(rootBundle.load('assets/fonts/Sora/Sora-Variable.ttf'));
    final mono = FontLoader('JetBrains Mono')
      ..addFont(
        rootBundle.load('assets/fonts/JetBrainsMono/JetBrainsMono-Bold.ttf'),
      );
    await Future.wait([sora.load(), mono.load()]);
  });

  Future<void> pumpStage(
    WidgetTester tester, {
    List<SpotlightItem> items = _deck,
    int initialIndex = 0,
    ValueChanged<SpotlightItem>? onOpen,
    VoidCallback? onToggle,
    List<int>? changes,
    ThemeData? theme,
    Size size = const Size(390, 844),
    double textScale = 1,
    bool reduceMotion = false,
    Map<String, int>? liveCounts,
    OrganizerPublicProfile? organizer,
    Widget? notice,
    List<String>? watchedCounts,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          tournamentCategoryEnrollmentCountsProvider.overrideWith((
            ref,
            tournamentId,
          ) {
            watchedCounts?.add(tournamentId);
            return liveCounts == null
                ? const Stream<Map<String, int>>.empty()
                : Stream.value(liveCounts);
          }),
          organizerPublicProfileProvider.overrideWith(
            (ref, id) => Stream.value(organizer),
          ),
        ],
        child: MaterialApp(
          theme: theme ?? AppTheme.dark,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(textScale),
              disableAnimations: reduceMotion,
            ),
            child: child ?? const SizedBox.shrink(),
          ),
          home: _Host(
            items: items,
            initialIndex: initialIndex,
            onOpen: onOpen,
            onToggle: onToggle,
            changes: changes,
            notice: notice,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  SpotlightPosterCard currentPoster(WidgetTester tester) => tester
      .widgetList<SpotlightPosterCard>(find.byType(SpotlightPosterCard))
      .singleWhere((poster) => poster.isCurrent);

  testWidgets('mostra o pôster atual, o painel e a ação dele', (tester) async {
    await pumpStage(tester);

    expect(currentPoster(tester).item.id, 't:1');
    expect(find.text('Chaves prontas'), findsOneWidget);
    expect(find.text('em 19 dias'), findsOneWidget);
    expect(find.text('10'), findsOneWidget);
    expect(find.text('JAN'), findsOneWidget);
    expect(find.text('Arena Jardim'), findsOneWidget);
    expect(find.text('32/32 duplas'), findsOneWidget);
    expect(find.text('Você joga na Fem Intermediário.'), findsOneWidget);
    expect(find.text('Ver inscrição'), findsOneWidget);
    expect(find.text('1 de 3'), findsOneWidget);
  });

  testWidgets('o botão principal abre o item atual', (tester) async {
    final opened = <String>[];
    await pumpStage(
      tester,
      initialIndex: 1,
      onOpen: (item) => opened.add(item.id),
    );

    expect(find.text(r'a partir de R$ 120'), findsOneWidget);
    await tester.tap(find.text('Inscrever'));

    expect(opened, ['t:2']);
  });

  testWidgets('tocar no pôster atual também abre', (tester) async {
    final opened = <String>[];
    await pumpStage(tester, onOpen: (item) => opened.add(item.id));

    await tester.tap(find.byType(SpotlightPosterCard).first);

    expect(opened, ['t:1']);
  });

  testWidgets('tocar no vizinho traz ele para o centro, sem abrir', (
    tester,
  ) async {
    final opened = <String>[];
    final changes = <int>[];
    await pumpStage(
      tester,
      onOpen: (item) => opened.add(item.id),
      changes: changes,
    );

    await tester.tapAt(const Offset(382, 300));
    await tester.pumpAndSettle();

    expect(opened, isEmpty);
    expect(changes, [1]);
    expect(currentPoster(tester).item.id, 't:2');
    expect(find.text('Inscrições abertas'), findsOneWidget);
  });

  testWidgets('arrastar o baralho troca o item e o painel', (tester) async {
    final changes = <int>[];
    await pumpStage(tester, changes: changes);

    await tester.fling(find.byType(PageView), const Offset(-300, 0), 1200);
    await tester.pumpAndSettle();

    expect(changes, [1]);
    expect(find.text('2 de 3'), findsOneWidget);
    expect(find.text('VAGAS POR CATEGORIA'), findsOneWidget);
    expect(find.text('14/16'), findsOneWidget);
    expect(find.text('+2 categorias'), findsOneWidget);
  });

  testWidgets('as setas andam um a um e param nas pontas', (tester) async {
    final changes = <int>[];
    await pumpStage(tester, changes: changes);

    await tester.tap(find.bySemanticsLabel('Pôster anterior'));
    await tester.pumpAndSettle();
    expect(changes, isEmpty);

    await tester.tap(find.bySemanticsLabel('Próximo pôster'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Próximo pôster'));
    await tester.pumpAndSettle();
    expect(changes, [1, 2]);
    expect(find.text('3 de 3'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Próximo pôster'));
    await tester.pumpAndSettle();
    expect(changes, [1, 2]);
  });

  testWidgets('liga mostra a régua de etapas no lugar das vagas', (
    tester,
  ) async {
    await pumpStage(tester, initialIndex: 2);

    expect(find.text('ETAPAS'), findsNWidgets(2));
    expect(find.text('3 de 6'), findsOneWidget);
    expect(find.text('Agora: 3ª etapa'), findsOneWidget);
    expect(find.text('Ver liga'), findsOneWidget);
  });

  testWidgets('o botão redondo pede a lista', (tester) async {
    var toggled = 0;
    await pumpStage(tester, onToggle: () => toggled++);

    await tester.tap(find.byType(SpotlightModeToggleButton));

    expect(toggled, 1);
    expect(find.bySemanticsLabel('Ver em lista'), findsOneWidget);
  });

  testWidgets('quando o baralho muda, vai direto ao índice recebido', (
    tester,
  ) async {
    final changes = <int>[];
    await pumpStage(tester, initialIndex: 2, changes: changes);

    tester.state<_HostState>(find.byType(_Host)).replaceItems(const [
      _open,
      _mine,
    ], 1);
    await tester.pumpAndSettle();

    expect(changes, isEmpty);
    expect(currentPoster(tester).item.id, 't:1');
    expect(find.text('2 de 2'), findsOneWidget);
    expect(find.text('Chaves prontas'), findsOneWidget);
  });

  testWidgets('as vagas do painel usam a contagem viva de inscritos', (
    tester,
  ) async {
    final item = SpotlightItem(
      id: 't:tv',
      kind: SpotlightItemKind.tournament,
      tournament: _tournamentWithOffers(),
      sport: 'beachVolleyball',
      badgeLabel: '',
      badgeTone: SpotlightTone.neutral,
      eyebrow: 'VÔLEI DE PRAIA · DUPLA',
      title: 'Copa Pôr do Sol',
      posterSubtitle: 'Arena Central · Goiânia',
      statusLabel: 'Inscrições abertas',
      statusTone: SpotlightTone.win,
      dateBig: '11',
      dateMonth: 'JAN',
      placeTitle: 'Arena Central',
      capacity: const SpotlightCapacity(
        label: 'VAGAS POR CATEGORIA',
        valueLabel: '0/16 duplas',
      ),
      ctaLabel: 'Inscrever',
    );

    await pumpStage(tester, items: [item], liveCounts: const {'c1': 9});

    expect(find.text('9/16 duplas'), findsOneWidget);
    expect(find.text('0/16 duplas'), findsNothing);
  });

  testWidgets('sem a contagem viva o painel mostra o que veio', (tester) async {
    await pumpStage(tester);

    expect(find.text('32/32 duplas'), findsOneWidget);
  });

  testWidgets('organizador verificado aparece com o selo', (tester) async {
    await pumpStage(
      tester,
      organizer: const OrganizerPublicProfile(
        uid: 'org1',
        name: 'Areia Viva Eventos',
        isOrganizer: true,
        verified: true,
      ),
    );

    expect(find.text('Areia Viva Eventos'), findsOneWidget);
    expect(find.bySemanticsLabel('Organizador verificado'), findsOneWidget);
  });

  testWidgets('organizador sem selo não aparece', (tester) async {
    await pumpStage(
      tester,
      organizer: const OrganizerPublicProfile(
        uid: 'org1',
        name: 'Areia Viva Eventos',
        isOrganizer: true,
      ),
    );

    expect(find.text('Areia Viva Eventos'), findsNothing);
  });

  testWidgets('leitor de tela aciona setas, pôster e troca de modo', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final changes = <int>[];
    final opened = <String>[];
    var toggled = 0;
    await pumpStage(
      tester,
      changes: changes,
      onOpen: (item) => opened.add(item.id),
      onToggle: () => toggled++,
    );

    void semanticTap(Pattern label) =>
        tester.semantics.tap(find.semantics.byLabel(label).first);

    semanticTap('Ver em lista');
    semanticTap(RegExp('^Ver inscrição'));
    semanticTap('Próximo pôster');
    await tester.pumpAndSettle();

    expect(toggled, 1);
    expect(opened, ['t:1']);
    expect(changes, [1]);
    handle.dispose();
  });

  testWidgets('com movimento reduzido a troca é imediata', (tester) async {
    await pumpStage(tester, reduceMotion: true);

    await tester.tap(find.bySemanticsLabel('Próximo pôster'));
    await tester.pump();
    await tester.pump();

    expect(currentPoster(tester).item.id, 't:2');
    expect(tester.widget<PageView>(find.byType(PageView)).controller?.page, 1);
  });

  testWidgets('baralho com muitos itens limita os traços do paginador', (
    tester,
  ) async {
    final many = [
      for (var i = 0; i < 24; i++)
        SpotlightItem(
          id: 't:m$i',
          kind: SpotlightItemKind.tournament,
          sport: 'beachVolleyball',
          badgeLabel: '',
          badgeTone: SpotlightTone.neutral,
          eyebrow: 'VÔLEI DE PRAIA',
          title: 'Torneio $i',
          posterSubtitle: 'Goiânia',
          statusLabel: 'Inscrições abertas',
          statusTone: SpotlightTone.win,
          dateBig: '${i + 1}',
          dateMonth: 'MAR',
          placeTitle: 'Arena $i',
          capacity: const SpotlightCapacity(label: 'VAGAS', valueLabel: ''),
          ctaLabel: 'Inscrever',
        ),
    ];

    await pumpStage(tester, items: many, initialIndex: 12);

    expect(find.text('13 de 24'), findsOneWidget);
    expect(tester.takeException(), isNull);
    expect(SpotlightPager.windowStart(12, 24, 11), 7);
    expect(SpotlightPager.windowStart(0, 24, 11), 0);
    expect(SpotlightPager.windowStart(23, 24, 11), 13);
    expect(SpotlightPager.ticksThatFit(40, 24), 2);
  });

  testWidgets('toque que interrompe a troca não separa pôster e painel', (
    tester,
  ) async {
    final changes = <int>[];
    await pumpStage(tester, changes: changes);

    await tester.tap(find.bySemanticsLabel('Próximo pôster'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    // Segurar o baralho para a animação e ele volta para a página de antes.
    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(PageView)),
    );
    await tester.pump(const Duration(milliseconds: 20));
    await gesture.up();
    await tester.pumpAndSettle();

    final page = tester
        .widget<PageView>(find.byType(PageView))
        .controller
        ?.page
        ?.round();
    expect(currentPoster(tester).item.id, _deck[page ?? -1].id);
    expect(find.text('${(page ?? -1) + 1} de 3'), findsOneWidget);
  });

  testWidgets('mostra o aviso recebido acima do painel', (tester) async {
    await pumpStage(
      tester,
      notice: const Text('Não foi possível carregar as ligas.'),
    );

    final notice = tester.getTopLeft(
      find.text('Não foi possível carregar as ligas.'),
    );
    expect(notice.dy, lessThan(tester.getTopLeft(find.text('10')).dy));
    expect(tester.takeException(), isNull);
  });

  testWidgets('mantém aberta a contagem do item atual e dos vizinhos', (
    tester,
  ) async {
    final tournament = _tournamentWithOffers();
    SpotlightItem item(String id) => SpotlightItem(
          id: 't:$id',
          kind: SpotlightItemKind.tournament,
          tournament: DiscoveryTournament(
            id: id,
            name: 'Torneio $id',
            location: tournament.location,
            city: tournament.city,
            dateLabel: '',
            startDate: tournament.startDate,
            endDate: tournament.endDate,
            categories: tournament.categories,
            format: tournament.format,
            priceLabel: tournament.priceLabel,
            priceValue: tournament.priceValue,
            spotsLeft: 16,
            spotsTotal: 16,
            status: tournament.status,
            featured: false,
            enrolledCount: 0,
            liveMatchesNow: 0,
            sport: tournament.sport,
          ),
          sport: 'beachVolleyball',
          badgeLabel: '',
          badgeTone: SpotlightTone.neutral,
          eyebrow: 'VÔLEI DE PRAIA',
          title: 'Torneio $id',
          posterSubtitle: 'Goiânia',
          statusLabel: 'Inscrições abertas',
          statusTone: SpotlightTone.win,
          dateBig: '11',
          dateMonth: 'JAN',
          placeTitle: 'Arena Central',
          capacity: const SpotlightCapacity(label: 'VAGAS', valueLabel: ''),
          ctaLabel: 'Inscrever',
        );
    final watched = <String>[];

    await pumpStage(
      tester,
      items: [item('a'), item('b'), item('c'), item('d'), _league],
      initialIndex: 1,
      liveCounts: const {},
      watchedCounts: watched,
    );

    expect(watched.toSet(), {'a', 'b', 'c'});
  });

  for (final size in [const Size(800, 360), const Size(844, 390)]) {
    testWidgets(
        'celular deitado (${size.width.toInt()}x'
        '${size.height.toInt()}) rola em vez de estourar', (tester) async {
      await pumpStage(tester, initialIndex: 1, size: size);

      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(
        find.text('VAGAS POR CATEGORIA'),
        120,
        scrollable: find
            .descendant(
              of: find.byType(SingleChildScrollView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(find.text('14/16'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('texto do sistema em 2x não estoura o pôster', (tester) async {
    await pumpStage(
      tester,
      initialIndex: 1,
      size: const Size(320, 568),
      textScale: 2,
    );

    expect(tester.takeException(), isNull);
  });

  for (final (label, theme) in [
    ('escuro', AppTheme.dark),
    ('claro', AppTheme.light),
  ]) {
    for (final scale in [1.0, 1.3]) {
      testWidgets('cabe em 320x568 no tema $label com texto ${scale}x', (
        tester,
      ) async {
        for (var index = 0; index < _deck.length; index++) {
          await pumpStage(
            tester,
            initialIndex: index,
            theme: theme,
            size: const Size(320, 568),
            textScale: scale,
          );
          expect(tester.takeException(), isNull, reason: 'item $index');
        }
      });
    }
  }

  testWidgets('tablet mantém painel e ação numa coluna de leitura', (
    tester,
  ) async {
    await pumpStage(tester, size: const Size(1024, 1366));

    expect(tester.takeException(), isNull);
    expect(
      tester.getSize(find.byType(SpotlightPager)).width,
      lessThanOrEqualTo(480),
    );
    expect(
      tester.getSize(find.byType(SpotlightPosterCard).first).width,
      lessThanOrEqualTo(432),
    );
  });
}
