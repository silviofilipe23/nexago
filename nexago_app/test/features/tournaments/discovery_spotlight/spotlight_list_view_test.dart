import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_colors.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/tournaments/data/tournament_inscriptions_repository.dart';
import 'package:nexago_app/features/tournaments/domain/discovery_spotlight_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/discovery_spotlight/spotlight_list_cover.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/discovery_spotlight/spotlight_list_view.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/discovery_spotlight/spotlight_my_card.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/discovery_spotlight/spotlight_row_tile.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/discovery_spotlight/spotlight_steps_bar.dart';

const _mineA = SpotlightMyCard(
  id: 't:1',
  kind: SpotlightItemKind.tournament,
  sport: 'beachVolleyball',
  statusLabel: 'Chaves prontas',
  statusTone: SpotlightTone.brand,
  dateBig: '10',
  dateMonth: 'JAN',
  title: 'Desafio das Arenas',
  subtitle: 'Fem Intermediário',
);
const _mineB = SpotlightMyCard(
  id: 't:2',
  kind: SpotlightItemKind.tournament,
  sport: 'beachVolleyball',
  statusLabel: 'Inscrições abertas',
  statusTone: SpotlightTone.win,
  dateBig: '31',
  dateMonth: 'JAN',
  title: 'Liga Areia Viva de Verão · 3ª etapa classificatória',
  subtitle: 'em 40 dias',
);
const _live = SpotlightRow(
  id: 't:3',
  kind: SpotlightItemKind.tournament,
  sport: 'beachTennis',
  dateBig: '19–22',
  dateMonth: 'DEZ',
  statusLabel: 'Em andamento',
  statusTone: SpotlightTone.live,
  trailingLabel: '3 jogos ao vivo',
  trailingTone: SpotlightTone.live,
  title: 'Torneio de Natal',
  subtitle: 'Arena Jardim · Goiânia',
  fill: 1,
  fillTone: SpotlightTone.muted,
  fillLabel: '40/40',
);
const _league = SpotlightRow(
  id: 'l:1',
  kind: SpotlightItemKind.league,
  sport: 'beachVolleyball',
  dateBig: '',
  dateMonth: '',
  statusLabel: 'Inscrito',
  statusTone: SpotlightTone.brand,
  trailingLabel: 'Goiânia',
  title: 'Liga Areia Viva de Vôlei de Praia',
  subtitle: 'Próxima: 3ª etapa em 31 jan',
  steps: [
    SpotlightStepState.done,
    SpotlightStepState.current,
    SpotlightStepState.upcoming,
  ],
  fillLabel: '1/3',
);
const _open = SpotlightRow(
  id: 't:4',
  kind: SpotlightItemKind.tournament,
  sport: 'beachVolleyball',
  dateBig: '17–18',
  dateMonth: 'JAN',
  statusLabel: 'Inscrições abertas',
  statusTone: SpotlightTone.win,
  trailingLabel: 'desde R\$ 120',
  title: 'Open de Verão Areia Viva com um nome bem comprido',
  subtitle: 'Arena Areia Viva · Goiânia',
  fill: 0.79,
  fillLabel: '38/48',
);
const _soon = SpotlightRow(
  id: 't:5',
  kind: SpotlightItemKind.tournament,
  sport: 'beachVolleyball',
  dateBig: '7',
  dateMonth: 'FEV',
  statusLabel: 'Inscrições em breve',
  statusTone: SpotlightTone.muted,
  title: 'Rainha da Praia',
  subtitle: 'Arena Areia Viva · Goiânia',
  note: 'Abrem em 05/01 às 12:00',
);
const _done = SpotlightRow(
  id: 't:6',
  kind: SpotlightItemKind.tournament,
  sport: 'beachVolleyball',
  dateBig: '13',
  dateMonth: 'DEZ',
  statusLabel: 'Concluído',
  statusTone: SpotlightTone.muted,
  title: 'Festival de Primavera',
  subtitle: 'Arena Central · Goiânia',
  note: '64 duplas inscritas',
  dimmed: true,
);

/// Torneio com os contadores do documento parados em zero.
final _staleTournament = DiscoveryTournament(
  id: 'open-verao',
  name: 'Open de Verão Areia Viva',
  location: 'Arena Areia Viva',
  city: 'Goiânia',
  dateLabel: '17–18 jan',
  startDate: DateTime(2027, 1, 17),
  categories: const [TournamentGenderCat.m],
  format: TournamentFormat.dupla,
  priceLabel: 'R\$ 120',
  priceValue: 120,
  spotsLeft: 48,
  spotsTotal: 48,
  status: TournamentListingStatus.open,
  featured: false,
  enrolledCount: 0,
  liveMatchesNow: 0,
);
final _staleRow = SpotlightRow(
  id: 't:open-verao',
  kind: SpotlightItemKind.tournament,
  sport: 'beachVolleyball',
  dateBig: '17–18',
  dateMonth: 'JAN',
  statusLabel: 'Inscrições abertas',
  statusTone: SpotlightTone.win,
  title: 'Open de Verão Areia Viva',
  subtitle: 'Arena Areia Viva · Goiânia',
  tournament: _staleTournament,
  fill: 0,
  fillLabel: '0/48',
);
const _all = SpotlightListSections(
  mine: [_mineA, _mineB],
  live: [_live],
  leagues: [_league],
  upcoming: [_open, _soon],
  completed: [_done],
);
const _titles = [
  'Seus torneios',
  'Ao vivo agora',
  'Ligas',
  'Próximos torneios',
  'Concluídos',
];

Future<void> _loadFont(String family, List<String> assets) async {
  final loader = FontLoader(family);
  for (final asset in assets) {
    loader.addFont(rootBundle.load(asset));
  }
  await loader.load();
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await _loadFont('Sora', const ['assets/fonts/Sora/Sora-Variable.ttf']);
    await _loadFont('JetBrains Mono', const [
      'assets/fonts/JetBrainsMono/JetBrainsMono-SemiBold.ttf',
    ]);
  });

  Future<void> pumpList(
    WidgetTester tester, {
    SpotlightListSections sections = _all,
    String summary = '2 inscrições · 3 jogos ao vivo · 5 abertos',
    Size size = const Size(390, 2400),
    double textScale = 1,
    ThemeData? theme,
    Object? leaguesError,
    ValueChanged<SpotlightRow>? onOpenRow,
    ValueChanged<SpotlightMyCard>? onOpenMine,
    Future<void> Function()? onRefresh,
    Stream<Map<String, int>>? liveCounts,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final app = MaterialApp(
      theme: theme ?? AppTheme.dark,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(textScale),
          disableAnimations: true,
        ),
        child: child!,
      ),
      home: Scaffold(
        body: SpotlightListView(
          sections: sections,
          summaryLabel: summary,
          onOpenRow: onOpenRow ?? (_) {},
          onOpenMine: onOpenMine ?? (_) {},
          onRefresh: onRefresh ?? () async {},
          topInset: 66,
          heroSport: 'beachVolleyball',
          leaguesError: leaguesError,
        ),
      ),
    );
    // Sem contagem viva não há ProviderScope: linha de liga e linha sem
    // torneio não podem depender dele.
    await tester.pumpWidget(
      liveCounts == null
          ? app
          : ProviderScope(
              overrides: [
                tournamentCategoryEnrollmentCountsProvider(
                  _staleTournament.id,
                ).overrideWith((ref) => liveCounts),
              ],
              child: app,
            ),
    );
    await tester.pump();
  }

  Finder inRow(SpotlightRow row, Finder matching) => find.descendant(
        of: find.byKey(ValueKey('spotlight-row-${row.id}')),
        matching: matching,
      );

  testWidgets('mostra título, resumo e as seções na ordem', (tester) async {
    await pumpList(tester);

    expect(find.text('Torneios e ligas'), findsOneWidget);
    expect(
      find.text('2 inscrições · 3 jogos ao vivo · 5 abertos'),
      findsOneWidget,
    );
    final tops = [for (final t in _titles) tester.getTopLeft(find.text(t)).dy];
    expect(tops, [...tops]..sort());
  });

  testWidgets('cada seção só aparece quando tem item', (tester) async {
    const onlyOne = {
      'Seus torneios': SpotlightListSections(mine: [_mineA]),
      'Ao vivo agora': SpotlightListSections(live: [_live]),
      'Ligas': SpotlightListSections(leagues: [_league]),
      'Próximos torneios': SpotlightListSections(upcoming: [_open]),
      'Concluídos': SpotlightListSections(completed: [_done]),
    };
    for (final entry in onlyOne.entries) {
      await pumpList(tester, sections: entry.value);
      for (final title in _titles) {
        expect(
          find.text(title),
          title == entry.key ? findsOneWidget : findsNothing,
          reason: '$title com só ${entry.key}',
        );
      }
    }
  });

  testWidgets('sem nada mostra só o topo, sem resumo vazio', (tester) async {
    await pumpList(
      tester,
      sections: const SpotlightListSections(),
      summary: '',
    );

    expect(tester.takeException(), isNull);
    expect(find.byType(Text), findsOneWidget);
    expect(find.text('Torneios e ligas'), findsOneWidget);
  });

  testWidgets('a linha mostra barra, régua ou nota', (tester) async {
    await pumpList(tester);

    expect(inRow(_open, find.byType(SpotlightFillBar)), findsOneWidget);
    expect(inRow(_open, find.text('38/48')), findsOneWidget);
    expect(inRow(_open, find.byType(SpotlightStepsBar)), findsNothing);

    expect(inRow(_league, find.byType(SpotlightStepsBar)), findsOneWidget);
    expect(inRow(_league, find.text('1/3')), findsOneWidget);
    expect(inRow(_league, find.byType(SpotlightFillBar)), findsNothing);

    expect(inRow(_soon, find.text('Abrem em 05/01 às 12:00')), findsOneWidget);
    expect(inRow(_soon, find.byType(SpotlightFillBar)), findsNothing);
  });

  testWidgets('a barra usa a contagem viva de inscritos', (tester) async {
    await pumpList(
      tester,
      sections: SpotlightListSections(upcoming: [_staleRow]),
      liveCounts: Stream.value(const {'masc': 38}),
    );
    await tester.pump();

    expect(find.text('38/48'), findsOneWidget);
    expect(find.text('0/48'), findsNothing);
    final bar = tester.widget<SpotlightFillBar>(find.byType(SpotlightFillBar));
    expect(bar.fill, closeTo(38 / 48, 0.001));
  });

  testWidgets('sem a contagem viva a linha aparece como veio', (tester) async {
    final streams = {
      'carregando': const Stream<Map<String, int>>.empty(),
      'erro': Stream<Map<String, int>>.error(StateError('permission-denied')),
    };
    for (final MapEntry(key: label, value: stream) in streams.entries) {
      await tester.pumpWidget(const SizedBox.shrink());
      await pumpList(
        tester,
        sections: SpotlightListSections(upcoming: [_staleRow]),
        liveCounts: stream,
      );
      await tester.pump();

      expect(find.text('0/48'), findsOneWidget, reason: label);
      expect(find.text(_staleRow.title), findsOneWidget, reason: label);
      expect(find.textContaining('permission-denied'), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(tester.takeException(), isNull, reason: label);
    }
  });

  testWidgets('concluído perde a cor da miniatura e do título', (tester) async {
    await pumpList(tester);

    final cover = tester.widget<SpotlightListCover>(
      inRow(_done, find.byType(SpotlightListCover)),
    );
    expect(cover.dimmed, isTrue);
    expect(inRow(_done, find.byType(ColorFiltered)), findsOneWidget);
    expect(inRow(_open, find.byType(ColorFiltered)), findsNothing);
    final title = tester.widget<Text>(
      inRow(_done, find.text('Festival de Primavera')),
    );
    expect(title.style?.color, AppColors.onSurfaceMuted);
  });

  testWidgets('os toques devolvem o objeto certo', (tester) async {
    final rows = <SpotlightRow>[];
    final mine = <SpotlightMyCard>[];
    await pumpList(tester, onOpenRow: rows.add, onOpenMine: mine.add);

    await tester.tap(find.text('Torneio de Natal'));
    await tester.tap(find.text('Liga Areia Viva de Vôlei de Praia'));
    await tester.tap(find.text('Desafio das Arenas'), warnIfMissed: false);

    expect(rows, [same(_live), same(_league)]);
    expect(mine, [same(_mineA)]);
  });

  testWidgets('a miniatura também abre a linha e o alvo passa de 48', (
    tester,
  ) async {
    final rows = <SpotlightRow>[];
    await pumpList(tester, onOpenRow: rows.add);

    final tile = find.byKey(ValueKey('spotlight-row-${_open.id}'));
    expect(tester.getSize(tile).height, greaterThanOrEqualTo(88));
    await tester.tapAt(tester.getTopLeft(tile) + const Offset(40, 40));
    expect(rows, [same(_open)]);
  });

  testWidgets('falha das ligas vira aviso sem detalhe técnico', (tester) async {
    await pumpList(tester);
    expect(find.text('Não foi possível carregar as ligas.'), findsNothing);

    await pumpList(tester, leaguesError: StateError('permission-denied'));
    expect(find.text('Não foi possível carregar as ligas.'), findsOneWidget);
    expect(find.textContaining('permission-denied'), findsNothing);
  });

  testWidgets('puxar para baixo atualiza', (tester) async {
    var refreshes = 0;
    await pumpList(
      tester,
      size: const Size(390, 844),
      onRefresh: () async => refreshes++,
    );

    await tester.fling(find.text('Seus torneios'), const Offset(0, 400), 1200);
    await tester.pumpAndSettle();
    expect(refreshes, 1);
  });

  testWidgets('rolar a lista fecha o teclado', (tester) async {
    await pumpList(tester);
    final scroll = tester.widget<CustomScrollView>(
      find.byType(CustomScrollView),
    );
    expect(
      scroll.keyboardDismissBehavior,
      ScrollViewKeyboardDismissBehavior.onDrag,
    );
  });

  testWidgets('lista longa monta só o que está à vista', (tester) async {
    await pumpList(
      tester,
      size: const Size(390, 844),
      sections: SpotlightListSections(
        upcoming: [
          for (var i = 0; i < 200; i++)
            SpotlightRow(
              id: 't:long-$i',
              kind: SpotlightItemKind.tournament,
              sport: '',
              dateBig: '1',
              dateMonth: 'FEV',
              statusLabel: 'Inscrições abertas',
              statusTone: SpotlightTone.win,
              title: 'Copa Jardim $i',
              subtitle: 'Arena Jardim',
            ),
        ],
      ),
    );

    expect(find.byType(SpotlightRowTile).evaluate().length, lessThan(20));
  });

  testWidgets('um torneio só ocupa a largura; dois ficam lado a lado', (
    tester,
  ) async {
    await pumpList(
      tester,
      sections: const SpotlightListSections(mine: [_mineA]),
    );
    expect(tester.getSize(find.byType(SpotlightMyCardTile)).width, 350);

    await pumpList(tester);
    expect(tester.getSize(find.byType(SpotlightMyCardTile).first).width, 169);
    expect(
      tester.getTopRight(find.byType(SpotlightMyCardTile).last).dx,
      closeTo(370, 0.1),
    );
  });

  testWidgets('tablet centraliza numa coluna de leitura', (tester) async {
    await pumpList(tester, size: const Size(1024, 2400));

    final tile = find.byKey(ValueKey('spotlight-row-${_open.id}'));
    expect(tester.getSize(tile).width, 720);
    expect(tester.getTopLeft(find.text('Torneios e ligas')).dx, 172);
  });

  for (final (label, theme) in [
    ('escuro', AppTheme.dark),
    ('claro', AppTheme.light),
  ]) {
    for (final scale in [1.0, 1.3]) {
      testWidgets('cabe em 320x568 no tema $label com texto ${scale}x', (
        tester,
      ) async {
        await pumpList(
          tester,
          size: const Size(320, 568),
          textScale: scale,
          theme: theme,
        );
        expect(tester.takeException(), isNull);

        for (var i = 0; i < 6; i++) {
          await tester.drag(
            find.byType(CustomScrollView),
            const Offset(0, -350),
          );
          await tester.pump();
          expect(tester.takeException(), isNull);
        }
        expect(find.text('Festival de Primavera'), findsOneWidget);
      });
    }
  }
}
