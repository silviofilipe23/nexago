import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_colors.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/tournaments/data/tournament_inscriptions_repository.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_bracket_tracks.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_detail_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_card_view_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_set.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_status.dart';
import 'package:nexago_app/features/tournaments/presentation/tournament_bracket_page.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/bracket_page/bracket_page_content.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/bracket_rounds/bracket_rounds_rail.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/bracket_rounds/bracket_rounds_view.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/bracket_trail/bracket_trail_view.dart';

import '../podium/podium_view_fixtures.dart' show tournamentOf;
import 'bracket_plant_simulation.dart';
import 'bracket_redesign_fixtures.dart';

const _masc = TournamentCategoryOffer(
  id: bracketSampleCategoryId,
  name: 'Masculino C',
  entryFee: 0,
  bracketFormat: 'single elimination',
);
const _fem = TournamentCategoryOffer(
  id: 'fem-b',
  name: 'Feminino B',
  entryFee: 0,
  bracketFormat: 'single elimination',
);
const _doubleElimination = TournamentCategoryOffer(
  id: bracketSampleCategoryId,
  name: 'Masculino C',
  entryFee: 0,
  bracketFormat: 'double elimination',
);

const _mine = {bracketSampleCategoryId: bracketSampleAthleteTeamId};

/// Cópia do card com o que o teste muda. [prefix] dá ids próprios à partida e
/// às equipes: outra categoria, outras inscrições.
TournamentMatchCardViewModel _copy(
  TournamentMatchCardViewModel card, {
  String? categoryId,
  String prefix = '',
  String? poolId,
  String? status,
  List<TournamentMatchSet>? sets,
}) {
  final m = card.match;
  String team(String? id) => (id ?? '').isEmpty ? '' : '$prefix$id';
  return TournamentMatchCardViewModel(
    match: TournamentMatch(
      id: '$prefix${m.id}',
      tournamentId: m.tournamentId,
      categoryId: categoryId ?? m.categoryId,
      round: m.round,
      matchType: poolId == null ? m.matchType : 'pool',
      poolId: poolId ?? m.poolId,
      teamAId: team(m.teamAId),
      teamBId: team(m.teamBId),
      status: status ?? m.status,
      resultA: m.resultA,
      resultB: m.resultB,
      isGroupMatch: poolId != null || m.isGroupMatch,
      matchNumber: m.matchNumber,
      sets: sets ?? m.sets,
      winnerId: m.winnerId == null ? null : team(m.winnerId),
      scheduleTime: m.scheduleTime,
      teamADescription: m.teamADescription,
      teamBDescription: m.teamBDescription,
      courtName: m.courtName,
      bestOf: m.bestOf,
      scoringProfile: m.scoringProfile,
      winnerAdvanceMatchNumber: m.winnerAdvanceMatchNumber,
      winnerAdvanceSlot: m.winnerAdvanceSlot,
    ),
    teamA: card.teamA,
    teamB: card.teamB,
  );
}

/// Monta a página numa rota de verdade: ela lê a query e empilha o detalhe.
/// Devolve as localizações para onde a página navegou.
Future<List<Uri>> _open(
  WidgetTester tester, {
  Stream<TournamentDetail?>? tournament,
  List<TournamentCategoryOffer> offers = const [_masc],
  Stream<List<TournamentMatchCardViewModel>>? cardStream,
  List<TournamentMatchCardViewModel>? cards,
  Map<String, String> teamIds = _mine,
  Stream<Map<String, String>>? teamIdStream,
  String query = '',
  Size size = bracketFrameSize,
  EdgeInsets safeArea = const EdgeInsets.only(top: 47, bottom: 34),
  double textScale = 1,
  bool disableAnimations = false,
  bool settle = true,
  DateTime? now,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final visited = <Uri>[];
  GoRoute target(String name, String path) => GoRoute(
        name: name,
        path: path,
        builder: (_, state) {
          visited.add(state.uri);
          return Scaffold(body: Text('destino $name'));
        },
      );
  final router = GoRouter(
    initialLocation:
        '/torneios/$bracketSampleTournamentId/chave${query.isEmpty ? '' : '?$query'}',
    routes: [
      GoRoute(
        path: AppRoutes.tournamentBracket,
        builder: (_, state) => TournamentBracketPage(
          tournamentId: state.pathParameters['tournamentId']!,
          now: () => now ?? bracketSampleNow,
        ),
      ),
      target(AppRouteNames.athleteMatchDetail, AppRoutes.athleteMatchDetail),
      target(
        AppRouteNames.tournamentDoubleEliminationBracket,
        AppRoutes.tournamentDoubleEliminationBracket,
      ),
      target(
        AppRouteNames.tournamentPredictions,
        AppRoutes.tournamentPredictions,
      ),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        tournamentDetailProvider.overrideWith(
          (ref, id) => tournament ?? Stream.value(tournamentOf(offers)),
        ),
        tournamentMatchCardsProvider.overrideWith(
          (ref, id) =>
              cardStream ?? Stream.value(cards ?? bracketSampleCards()),
        ),
        tournamentUserTeamIdsByCategoryProvider.overrideWith(
          (ref, id) => teamIdStream ?? Stream.value(teamIds),
        ),
      ],
      child: MaterialApp.router(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.dark,
        routerConfig: router,
        builder: (context, child) => RepaintBoundary(
          key: bracketShotKey,
          child: MediaQuery(
            data: MediaQuery.of(context).copyWith(
              padding: safeArea,
              viewPadding: safeArea,
              textScaler: TextScaler.linear(textScale),
              disableAnimations: disableAnimations,
            ),
            child: child!,
          ),
        ),
      ),
    ),
  );
  if (settle) await _settle(tester);
  return visited;
}

/// Em passos: o ponto "ao vivo" pulsa para sempre e `pumpAndSettle` não volta.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 30; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Texto da fase em cena, lido da geometria: título com a borda na margem.
String _phaseInView(WidgetTester tester) {
  final view = tester.widget<BracketRoundsView>(
    find.byType(BracketRoundsView),
  );
  final titles = <String>[];
  for (final phase in view.rounds.phases) {
    final title = find.descendant(
      of: find.byType(BracketRoundsView),
      matching: find.text(phase.label),
    );
    for (final element in title.evaluate()) {
      if (element.findAncestorWidgetOfExactType<BracketRoundsRail>() != null) {
        continue;
      }
      final box = element.renderObject! as RenderBox;
      final x = box.localToGlobal(Offset.zero).dx;
      if (x >= 0 && x < 60) titles.add(phase.label);
    }
  }
  return titles.join(' | ');
}

void main() {
  setUpAll(loadBracketRedesignFonts);

  testWidgets('inscrito abre em "Minha trilha", com o segmentado', (
    tester,
  ) async {
    await _open(tester);

    expect(find.text('Minha trilha'), findsOneWidget);
    expect(find.text('Chave completa'), findsOneWidget);
    expect(find.byType(BracketTrailView), findsOneWidget);
    expect(find.byType(BracketRoundsView), findsNothing);
    expect(find.text('SEU PRÓXIMO JOGO'), findsOneWidget);
    // Uma categoria só: nada para escolher.
    expect(find.text('Masculino C'), findsNothing);
    expect(tester.takeException(), isNull);
    await saveBracketSnapshot(tester, 'page_trail');

    await tester.drag(find.byType(BracketTrailView), const Offset(0, -3000));
    await _settle(tester);
    final button = tester.getRect(find.text('Ver chave completa'));
    expect(button.bottom, lessThan(844 - 34));
    await saveBracketSnapshot(tester, 'page_trail_end');
  });

  testWidgets('"Chave completa" abre as rodadas na fase do atleta', (
    tester,
  ) async {
    await _open(tester);
    await tester.tap(find.text('Chave completa'));
    await _settle(tester);

    expect(find.byType(BracketTrailView), findsNothing);
    expect(_phaseInView(tester), 'Quartas de final');
    expect(tester.takeException(), isNull);
    await saveBracketSnapshot(tester, 'page_rounds');

    await tester.tap(find.text('Minha trilha'));
    await _settle(tester);
    expect(find.byType(BracketTrailView), findsOneWidget);
  });

  testWidgets('passo projetado leva à fase daquele jogo, e de novo', (
    tester,
  ) async {
    await _open(tester);

    Future<void> tapSemi() async {
      final semi = find.text('Semifinal').first;
      await tester.ensureVisible(semi);
      await _settle(tester);
      await tester.tap(semi);
      await _settle(tester);
    }

    await tapSemi();
    expect(_phaseInView(tester), 'Semifinais');
    expect(
      tester
          .widget<BracketRoundsView>(find.byType(BracketRoundsView))
          .initialFocusMatchId,
      'm29',
    );

    // Voltar e pedir o mesmo jogo leva a ele outra vez.
    await tester.tap(find.text('Minha trilha'));
    await _settle(tester);
    await tapSemi();
    expect(_phaseInView(tester), 'Semifinais');

    // Pelo segmentado não há jogo pedido: volta à fase do atleta.
    await tester.tap(find.text('Minha trilha'));
    await _settle(tester);
    await tester.tap(find.text('Chave completa'));
    await _settle(tester);
    expect(_phaseInView(tester), 'Quartas de final');
  });

  testWidgets('quem não joga a categoria cai direto na chave completa', (
    tester,
  ) async {
    await _open(tester, teamIds: const {});

    expect(find.text('Minha trilha'), findsNothing);
    expect(find.byType(BracketRoundsView), findsOneWidget);
    expect(_phaseInView(tester), 'Quartas de final');
    expect(tester.takeException(), isNull);
    await saveBracketSnapshot(tester, 'page_spectator');
  });

  testWidgets('eliminado vê a trilha com o desfecho', (tester) async {
    await _open(
      tester,
      cards: bracketSampleCards(scenario: BracketSampleScenario.eliminated),
    );

    expect(find.byType(BracketTrailView), findsOneWidget);
    expect(
      find.textContaining('Quartas de final', findRichText: true),
      findsWidgets,
    );
    expect(find.text('SEU PRÓXIMO JOGO'), findsNothing);
    expect(tester.takeException(), isNull);
    await saveBracketSnapshot(tester, 'page_eliminated');
  });

  testWidgets('jogo do atleta ao vivo: selo da linha do tempo em vermelho', (
    tester,
  ) async {
    await _open(
      tester,
      cards: [
        for (final card in bracketSampleCards())
          card.match.id == 'm25'
              ? _copy(
                  card,
                  status: TournamentMatchStatus.inProgress,
                  sets: const [TournamentMatchSet(a: 4, b: 2)],
                )
              : card,
      ],
    );
    final pill = tester.widget<Container>(
      find
          .ancestor(of: find.text('Ao vivo'), matching: find.byType(Container))
          .first,
    );
    expect((pill.decoration! as BoxDecoration).color, AppColors.live);
    await saveBracketSnapshot(tester, 'page_trail_live');
  });

  testWidgets('com "reduzir movimento" a troca de visão é imediata', (
    tester,
  ) async {
    await _open(tester, disableAnimations: true);
    await tester.tap(find.text('Chave completa'));
    await tester.pump();
    await tester.pump();
    expect(find.byType(BracketTrailView), findsNothing);
    expect(find.byType(BracketRoundsView), findsOneWidget);
  });

  testWidgets('sem partidas a chave ainda não foi publicada', (tester) async {
    await _open(tester, cards: const []);

    expect(find.text('Chave ainda não publicada'), findsOneWidget);
    expect(find.text('Esta categoria não tem chave'), findsNothing);
    expect(find.text('Minha trilha'), findsNothing);
    expect(tester.takeException(), isNull);
    await saveBracketSnapshot(tester, 'page_empty');
  });

  testWidgets('com partidas mas sem chave não promete uma', (tester) async {
    // Só grupos, num formato que não os mostra na chave.
    await _open(
      tester,
      cards: [
        for (final card in bracketSampleCards().take(3))
          _copy(card, poolId: 'A'),
      ],
    );
    expect(find.text('Esta categoria não tem chave'), findsOneWidget);
    expect(
      find.text('Os jogos dela ficam na página da categoria, no torneio.'),
      findsOneWidget,
    );
    expect(find.text('Chave ainda não publicada'), findsNothing);
    await saveBracketSnapshot(tester, 'page_no_bracket');
  });

  testWidgets('sem categorias publicadas', (tester) async {
    await _open(tester, offers: const []);
    expect(find.text('Sem categorias'), findsOneWidget);
  });

  testWidgets('torneio inexistente', (tester) async {
    await _open(tester, tournament: Stream.value(null));
    expect(find.text('Torneio não encontrado.'), findsOneWidget);
  });

  testWidgets('erro nas partidas é legível e deixa tentar de novo', (
    tester,
  ) async {
    await _open(tester, cardStream: Stream.error(Exception('[x/y] boom')));

    expect(
      find.textContaining('Não foi possível carregar a chave'),
      findsOneWidget,
    );
    expect(find.textContaining('boom'), findsNothing);
    expect(find.text('Tentar novamente'), findsOneWidget);
    await saveBracketSnapshot(tester, 'page_error');
  });

  testWidgets('erro depois da chave carregada não apaga a chave', (
    tester,
  ) async {
    final cards = StreamController<List<TournamentMatchCardViewModel>>();
    addTearDown(cards.close);
    await _open(tester, cardStream: cards.stream);
    cards.add(bracketSampleCards());
    await _settle(tester);
    cards.addError(Exception('queda'));
    await _settle(tester);
    expect(find.byType(BracketTrailView), findsOneWidget);
  });

  testWidgets('o prazo das equipes só corre com as partidas na mão', (
    tester,
  ) async {
    final cards = StreamController<List<TournamentMatchCardViewModel>>();
    final teamIds = StreamController<Map<String, String>>();
    addTearDown(cards.close);
    addTearDown(teamIds.close);
    await _open(
      tester,
      cardStream: cards.stream,
      teamIdStream: teamIds.stream,
    );
    // Três segundos já se passaram só esperando as partidas.
    cards.add(bracketSampleCards());
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pump(const Duration(milliseconds: 1000));
    expect(find.byType(BracketPageContent), findsNothing);
    teamIds.add(_mine);
    await _settle(tester);
    expect(find.byType(BracketTrailView), findsOneWidget);
  });

  group('equipes do atleta demoram', () {
    late StreamController<Map<String, String>> teamIds;

    Future<void> open(WidgetTester tester) async {
      teamIds = StreamController();
      addTearDown(teamIds.close);
      await _open(tester, teamIdStream: teamIds.stream, settle: false);
      // O torneio e as partidas chegam em quadros separados; o prazo só corre
      // a partir delas.
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 1));
      }
      await tester.pump(const Duration(milliseconds: 1400));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.byType(BracketPageContent), findsNothing);
    }

    testWidgets('dentro do teto, abre na trilha', (tester) async {
      await open(tester);
      teamIds.add(_mine);
      await _settle(tester);
      expect(find.byType(BracketTrailView), findsOneWidget);
    });

    testWidgets('depois do teto, abre na chave e ganha o segmentado', (
      tester,
    ) async {
      await open(tester);
      await tester.pump(const Duration(milliseconds: 200));
      await _settle(tester);
      expect(find.byType(BracketRoundsView), findsOneWidget);
      expect(find.text('Minha trilha'), findsNothing);

      teamIds.add(_mine);
      await _settle(tester);
      expect(find.text('Minha trilha'), findsOneWidget);
      expect(find.byType(BracketRoundsView), findsOneWidget);
      expect(find.byType(BracketTrailView), findsNothing);
      expect(
        tester
            .widget<BracketRoundsView>(find.byType(BracketRoundsView))
            .rounds
            .athleteMatchId,
        'm25',
      );
    });

    testWidgets('resposta que nunca vem não prende a tela', (tester) async {
      await open(tester);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump();
      expect(find.byType(BracketRoundsView), findsOneWidget);
    });

    testWidgets('sair durante a espera não deixa timer', (tester) async {
      await open(tester);
      // O próprio flutter_test acusa timer pendente ao desmontar.
      await tester.pumpWidget(const SizedBox());
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('falha ao buscar a equipe não esconde a chave', (tester) async {
    await _open(tester, teamIdStream: Stream.error(Exception('negado')));
    expect(find.byType(BracketRoundsView), findsOneWidget);
  });

  testWidgets('dado novo não tira o atleta da visão que ele escolheu', (
    tester,
  ) async {
    final cards = StreamController<List<TournamentMatchCardViewModel>>();
    addTearDown(cards.close);
    await _open(tester, cardStream: cards.stream);
    cards.add(bracketSampleCards());
    await _settle(tester);
    await tester.tap(find.text('Chave completa'));
    await _settle(tester);

    cards.add(bracketSampleCards(scenario: BracketSampleScenario.eliminated));
    await _settle(tester);
    expect(find.byType(BracketRoundsView), findsOneWidget);
    expect(find.byType(BracketTrailView), findsNothing);
  });

  testWidgets('trilha que surge depois não toma a tela', (tester) async {
    final teamIds = StreamController<Map<String, String>>();
    addTearDown(teamIds.close);
    await _open(tester, teamIdStream: teamIds.stream);
    teamIds.add(const {});
    await _settle(tester);
    expect(find.byType(BracketRoundsView), findsOneWidget);

    teamIds.add(_mine);
    await _settle(tester);
    expect(find.text('Minha trilha'), findsOneWidget);
    expect(find.byType(BracketRoundsView), findsOneWidget);
  });

  testWidgets('toque num jogo abre o detalhe daquela partida', (tester) async {
    final visited = await _open(tester);
    await tester.tap(find.text('Chave completa'));
    await _settle(tester);
    await tester.tap(find.textContaining('Matos / Prates').hitTestable().first);
    await _settle(tester);

    expect(visited.last.path, '/athlete/history/match/m27');
    expect(
      visited.last.queryParameters,
      {AppRoutes.matchDetailFromTournamentQuery: '1'},
    );
  });

  testWidgets('passo já jogado da trilha abre o detalhe', (tester) async {
    final visited = await _open(tester);
    final step = find.text('Oitavas');
    await tester.ensureVisible(step);
    await _settle(tester);
    await tester.tap(step);
    await _settle(tester);
    expect(visited.last.path, '/athlete/history/match/m17');
  });

  testWidgets('árvore interativa só na dupla eliminação', (tester) async {
    BracketRoundsView view() => tester.widget(find.byType(BracketRoundsView));

    final visited = await _open(
      tester,
      teamIds: const {},
      offers: const [_doubleElimination],
    );
    expect(view().onOpenInteractiveBracket, isNotNull);
    await saveBracketSnapshot(tester, 'page_double_elimination');
    view().onOpenInteractiveBracket!();
    await _settle(tester);
    expect(
      visited.last.path,
      AppRoutes.tournamentDoubleEliminationBracket
          .replaceFirst(':tournamentId', bracketSampleTournamentId)
          .replaceFirst(':categoryId', bracketSampleCategoryId),
    );
  });

  testWidgets('eliminação simples não oferece a árvore interativa', (
    tester,
  ) async {
    await _open(tester, teamIds: const {});
    expect(
      tester
          .widget<BracketRoundsView>(find.byType(BracketRoundsView))
          .onOpenInteractiveBracket,
      isNull,
    );
  });

  group('duas categorias', () {
    final cards = [
      ...bracketSampleCards(),
      for (final card in bracketSampleCards(
        scenario: BracketSampleScenario.champion,
      ))
        // Gravada pelo NOME, como no torneio legado.
        _copy(card, categoryId: _fem.name, prefix: 'f-'),
    ];

    testWidgets('chips trocam os dados e a visão recomeça', (tester) async {
      await _open(
        tester,
        offers: const [_masc, _fem],
        cards: cards,
        // Joga a masculina; na feminina ninguém é dele.
        teamIds: _mine,
      );
      expect(find.text('Masculino C'), findsOneWidget);
      expect(find.text('Feminino B'), findsOneWidget);
      expect(find.byType(BracketTrailView), findsOneWidget);
      await saveBracketSnapshot(tester, 'page_two_categories');

      await tester.tap(find.text('Chave completa'));
      await _settle(tester);
      await saveBracketSnapshot(tester, 'page_two_categories_rounds');

      await tester.tap(find.text('Feminino B'));
      await _settle(tester);
      // As partidas dela, e sem segmentado: o atleta não joga aqui.
      final rounds = tester.widget<BracketRoundsView>(
        find.byType(BracketRoundsView),
      );
      expect(rounds.cardsById.keys, everyElement(startsWith('f-')));
      expect(rounds.cardsById, hasLength(16));
      expect(find.text('Minha trilha'), findsNothing);
      await saveBracketSnapshot(tester, 'page_two_categories_other');

      // De volta à dele, recomeça na trilha.
      await tester.tap(find.text('Masculino C'));
      await _settle(tester);
      expect(
        tester
            .widget<BracketTrailView>(find.byType(BracketTrailView))
            .cardsById
            .keys,
        everyElement(startsWith('m')),
      );
    });

    testWidgets('a rota escolhe a categoria', (tester) async {
      await _open(
        tester,
        offers: const [_masc, _fem],
        cards: cards,
        teamIds: const {},
        query: 'categoryId=${_fem.id}',
      );
      final view = tester.widget<BracketRoundsView>(
        find.byType(BracketRoundsView),
      );
      expect(view.cardsById.keys, everyElement(startsWith('f-')));
    });
  });

  testWidgets('tablet: a trilha fica numa coluna, a chave usa a largura', (
    tester,
  ) async {
    await _open(
      tester,
      size: const Size(768, 1024),
      safeArea: const EdgeInsets.only(top: 24, bottom: 20),
    );
    expect(tester.getSize(find.byType(BracketTrailView)).width, 720);
    expect(tester.takeException(), isNull);
    await saveBracketSnapshot(tester, 'page_tablet_trail');

    await tester.tap(find.text('Chave completa'));
    await _settle(tester);
    expect(tester.getSize(find.byType(BracketRoundsView)).width, 768);
    expect(tester.takeException(), isNull);
    await saveBracketSnapshot(tester, 'page_tablet_rounds');
  });

  testWidgets('320 de largura com texto ampliado não estoura', (tester) async {
    await _open(
      tester,
      size: const Size(320, 568),
      safeArea: const EdgeInsets.only(top: 20),
      textScale: 1.3,
      offers: const [_masc, _fem],
    );
    expect(tester.takeException(), isNull);
    expect(find.text('Trilha'), findsOneWidget);
    expect(find.text('Chave completa'), findsNothing);
    await saveBracketSnapshot(tester, 'page_small_trail');
    await tester.tap(find.text('Chave'));
    await _settle(tester);
    expect(tester.takeException(), isNull);
    await saveBracketSnapshot(tester, 'page_small_rounds');
  });

  for (final (name, size, scale, visible) in [
    ('320 com texto 1.3', const Size(320, 568), 1.3, ['Trilha', 'Chave']),
    ('390', bracketFrameSize, 1.0, ['Minha trilha', 'Chave completa']),
  ]) {
    testWidgets('segmentado em $name: sem corte e lido por inteiro', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await _open(tester, size: size, textScale: scale);
      for (final label in visible) {
        final paragraph = tester.renderObject<RenderParagraph>(
          find.text(label),
        );
        expect(paragraph.didExceedMaxLines, isFalse);
      }
      expect(
        tester.getSemantics(find.bySemanticsLabel('Minha trilha')),
        isSemantics(isButton: true, isSelected: true, hasTapAction: true),
      );
      final rounds = find.bySemanticsLabel('Chave completa');
      expect(
        tester.getSemantics(rounds),
        isSemantics(isButton: true, isSelected: false, hasTapAction: true),
      );
      expect(find.bySemanticsLabel('Chave'), findsNothing);

      tester.semantics.tap(find.semantics.byLabel('Chave completa'));
      await _settle(tester);
      expect(find.byType(BracketRoundsView), findsOneWidget);
      semantics.dispose();
    });
  }

  group('dupla eliminação com planta real', () {
    const offer = TournamentCategoryOffer(
      id: plantSimulationCategoryId,
      name: 'Masculino C',
      entryFee: 0,
      bracketFormat: 'double elimination',
    );

    Future<void> open(
      WidgetTester tester,
      PlantSimulation sim, {
      bool plays = true,
      Size size = bracketFrameSize,
      EdgeInsets safeArea = const EdgeInsets.only(top: 47, bottom: 34),
      double textScale = 1,
    }) =>
        _open(
          tester,
          offers: const [offer],
          cards: sim.cardsById.values.toList(),
          teamIds:
              plays ? {plantSimulationCategoryId: plantTeamId(1)} : const {},
          now: sim.now,
          size: size,
          safeArea: safeArea,
          textScale: textScale,
        );

    bool isSelected(WidgetTester tester, BracketTrack track) => tester
        .widget<Semantics>(
          find
              .descendant(
                of: find.byKey(ValueKey('bracket-track-${track.name}')),
                matching: find.byType(Semantics),
              )
              .first,
        )
        .properties
        .selected!;

    testWidgets('abre na trilha e o "se perder" leva à repescagem', (
      tester,
    ) async {
      final sim = simulatePlant(16, playedThrough: 12);
      await open(tester, sim);
      expect(find.byType(BracketTrailView), findsOneWidget);
      await saveBracketSnapshot(tester, 'page_de_trilha');

      final step = find.textContaining('Repescagem R2', findRichText: true);
      await tester.ensureVisible(step.first);
      await _settle(tester);
      await saveBracketSnapshot(tester, 'page_de_trilha_se_perder');
      await tester.tap(step.first);
      await _settle(tester);

      expect(isSelected(tester, BracketTrack.losers), isTrue);
      final focus = tester
          .widget<BracketRoundsView>(find.byType(BracketRoundsView))
          .initialFocusMatchId;
      // Para onde a planta manda quem perde a #13.
      expect(focus, 'm${sim.match(13).loserAdvanceMatchNumber}');
      final card = find.byKey(ValueKey('bracket-card-$focus'));
      expect(card.hitTestable(), findsOneWidget);
      expect(tester.getTopLeft(card).dx, moreOrLessEquals(16));
      expect(find.text('Meu jogo · Principal R2'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await saveBracketSnapshot(tester, 'page_de_repescagem');

      // Pelo segmentado, sem jogo pedido, volta à chave do atleta.
      await tester.tap(find.text('Minha trilha'));
      await _settle(tester);
      await tester.tap(find.text('Chave completa'));
      await _settle(tester);
      expect(isSelected(tester, BracketTrack.winners), isTrue);
      await saveBracketSnapshot(tester, 'page_de_principal');
    });

    testWidgets('quem não joga abre onde há jogo em quadra', (tester) async {
      final sim = simulatePlant(16, playedThrough: 8, live: {10});
      await open(tester, sim, plays: false);
      expect(find.byType(BracketTrailView), findsNothing);
      expect(bracketTrackOf(sim.match(10)), BracketTrack.losers);
      expect(isSelected(tester, BracketTrack.losers), isTrue);
      expect(
        find.byKey(const ValueKey('bracket-card-m10')).hitTestable(),
        findsOneWidget,
      );
      await saveBracketSnapshot(tester, 'page_de_espectador');
    });

    testWidgets('320×568 com texto a 130%: ainda cabe um jogo', (tester) async {
      await open(
        tester,
        simulatePlant(16, playedThrough: 12),
        size: const Size(320, 568),
        safeArea: const EdgeInsets.only(top: 20),
        textScale: 1.3,
      );
      // Nesta largura o segmentado encurta os rótulos.
      await tester.tap(find.text('Chave'));
      await _settle(tester);
      expect(tester.takeException(), isNull);
      expect(
        find.byKey(const ValueKey('bracket-card-m13')).hitTestable(),
        findsOneWidget,
      );
      await saveBracketSnapshot(tester, 'page_de_320');
      await tester.tap(find.byKey(const ValueKey('bracket-track-losers')));
      await _settle(tester);
      expect(tester.takeException(), isNull);
      await saveBracketSnapshot(tester, 'page_de_320_repescagem');
    });
  });
}
