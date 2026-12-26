import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_bracket_rounds.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_bracket_tracks.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/bracket_rounds/bracket_rounds_rail.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/bracket_rounds/bracket_rounds_view.dart';

import '../bracket_plants_fixture.dart';
import 'bracket_plant_simulation.dart';
import 'bracket_redesign_fixtures.dart';

/// "Chave completa" da dupla eliminação, sobre as plantas reais do servidor.

final _athlete = {plantTeamId(1)};

BracketRounds _roundsOf(PlantSimulation sim, Set<String> teams) =>
    buildBracketRounds(categoryMatches: sim.matches, athleteTeamIds: teams);

Widget _view(
  PlantSimulation sim, {
  Set<String>? teams,
  String? focus,
  ValueChanged<String>? onOpen,
  VoidCallback? onTree,
}) =>
    BracketRoundsView(
      rounds: _roundsOf(sim, teams ?? _athlete),
      cardsById: sim.cardsById,
      athleteTeamIds: teams ?? _athlete,
      onOpenMatch: onOpen ?? (_) {},
      initialFocusMatchId: focus,
      onOpenInteractiveBracket: onTree,
      now: () => sim.now,
    );

/// O ponto "ao vivo" pulsa para sempre: `pumpAndSettle` nunca terminaria.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 60; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

/// Imagem com as sombras de verdade, que o ambiente de teste desliga.
Future<void> _shot(WidgetTester tester, String name) async {
  void repaint(RenderObject node) {
    node.markNeedsPaint();
    node.visitChildren(repaint);
  }

  final root = tester.renderObject(find.byKey(bracketShotKey));
  debugDisableShadows = false;
  repaint(root);
  await tester.pump();
  await saveBracketSnapshot(tester, name);
  debugDisableShadows = true;
  repaint(root);
  await tester.pump();
}

Finder _tab(BracketTrack track) =>
    find.byKey(ValueKey('bracket-track-${track.name}'));
Finder _rail(String key) => find.byKey(ValueKey('bracket-rail-$key'));
Finder _card(int number) => find.byKey(ValueKey('bracket-card-m$number'));
final _shortcut = find.byKey(const ValueKey('bracket-my-match'));

Semantics _semanticsAround(WidgetTester tester, Finder finder) => tester
    .widget(find.ancestor(of: finder, matching: find.byType(Semantics)).first);

Semantics _tabSemantics(WidgetTester tester, BracketTrack track) =>
    tester.widget(
      find.descendant(of: _tab(track), matching: find.byType(Semantics)).first,
    );

BracketTrack _track(WidgetTester tester) => BracketTrack.values.singleWhere(
      (t) => _tabSemantics(tester, t).properties.selected!,
    );

/// Chave da fase em foco, pela pílula selecionada no trilho.
String _phaseKey(WidgetTester tester) {
  final rail = tester.widget<BracketRoundsRail>(find.byType(BracketRoundsRail));
  return rail.phases
      .singleWhere(
        (p) =>
            _semanticsAround(tester, _rail(p.key)).properties.selected ?? false,
      )
      .key;
}

double _shortcutOpacity(WidgetTester tester) =>
    tester.widget<AnimatedOpacity>(_shortcut).opacity;

const _semis = BracketRoundsPhase.semifinalsKey;
const _finals = BracketRoundsPhase.finalsKey;

void main() {
  setUpAll(loadBracketRedesignFonts);

  testWidgets('invicto: abre na principal e a repescagem fica a um toque', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    var tree = 0;
    await pumpBracketFrame(
      tester,
      _view(simulatePlant(16, playedThrough: 12), onTree: () => tree++),
    );
    await _settle(tester);

    expect(_track(tester), BracketTrack.winners);
    expect(find.text('Rodada 2'), findsOneWidget);
    expect(tester.getTopLeft(_card(13)).dx, 16);
    expect(tester.getSize(_tab(BracketTrack.losers)).height,
        greaterThanOrEqualTo(44));
    expect(
      _tabSemantics(tester, BracketTrack.winners).properties.label,
      'Chave principal, seu jogo está aqui',
    );
    expect(
      _tabSemantics(tester, BracketTrack.losers).properties.label,
      'Repescagem',
    );
    expect(
      _semanticsAround(tester, _rail(_phaseKey(tester))).properties.label,
      startsWith('Principal, rodada 2'),
    );
    expect(_shortcutOpacity(tester), 0);
    await tester.tap(find.byKey(const ValueKey('bracket-open-interactive')));
    expect(tree, 1);
    await _shot(tester, 'de_16_invicto_principal');

    await tester.tap(_tab(BracketTrack.losers));
    await _settle(tester);
    expect(_track(tester), BracketTrack.losers);
    expect(_card(13), findsNothing);
    // De uma rodada, a outra chave abre onde ela está.
    final losers = _roundsOf(simulatePlant(16, playedThrough: 12), _athlete)
        .tracks[BracketTrack.losers]!;
    expect(_phaseKey(tester), losers.phases[losers.initialPhaseIndex].key);
    // O jogo do atleta ficou na outra chave.
    expect(_shortcutOpacity(tester), 1);
    expect(find.text('Meu jogo · Principal R2'), findsOneWidget);
    await _shot(tester, 'de_16_invicto_repescagem');

    await tester.tap(_shortcut);
    await _settle(tester);
    expect(_track(tester), BracketTrack.winners);
    expect(tester.getTopLeft(_card(13)).dx, 16);
    expect(_shortcutOpacity(tester), 0);
    semantics.dispose();
  });

  testWidgets('perdeu a estreia: abre na repescagem, no jogo dele', (
    tester,
  ) async {
    await pumpBracketFrame(
      tester,
      _view(simulatePlant(16, playedThrough: 8, upsets: {1})),
    );
    await _settle(tester);
    expect(_track(tester), BracketTrack.losers);
    expect(find.text('Rodada 1'), findsOneWidget);
    expect(tester.getTopLeft(_card(11)).dx, 16);
    await _shot(tester, 'de_16_repescado');

    await tester.tap(_tab(BracketTrack.winners));
    await _settle(tester);
    expect(find.text('Meu jogo · Repescagem R1'), findsOneWidget);
    await tester.tap(_shortcut);
    // O destaque diz qual é o jogo assim que a chave troca.
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const ValueKey('bracket-focus-ring')), findsOneWidget);
    await _settle(tester);
    expect(_track(tester), BracketTrack.losers);
    expect(tester.getTopLeft(_card(11)).dx, 16);
  });

  testWidgets('fase comum às duas chaves não sai do lugar na troca', (
    tester,
  ) async {
    await pumpBracketFrame(tester, _view(simulatePlant(16, playedThrough: 26)));
    await _settle(tester);
    expect(_track(tester), BracketTrack.winners);
    expect(_phaseKey(tester), _semis);
    expect(tester.getTopLeft(_card(27)).dx, 16);
    await _shot(tester, 'de_16_semi_principal');

    await tester.tap(_tab(BracketTrack.losers));
    await _settle(tester);
    expect(_phaseKey(tester), _semis);
    // Em cada chave, a semifinal que ela alimenta vem primeiro.
    expect(
      tester.getTopLeft(_card(28)).dy,
      lessThan(tester.getTopLeft(_card(27)).dy),
    );
    // O jogo do atleta está à vista aqui também: nada para atalhar.
    expect(_shortcutOpacity(tester), 0);
    await _shot(tester, 'de_16_semi_repescagem');

    await tester.tap(_rail(_finals));
    await _settle(tester);
    // O caminho do atleta aparece igual visto da outra chave.
    expect(find.text('Seu caminho'), findsOneWidget);
    await tester.tap(_tab(BracketTrack.winners));
    await _settle(tester);
    expect(_phaseKey(tester), _finals);
    expect(find.text('Seu caminho'), findsOneWidget);
    expect(find.text('Meu jogo · Semi'), findsOneWidget);
  });

  testWidgets('derrotado na semifinal disputa o 3º lugar na decisão', (
    tester,
  ) async {
    await pumpBracketFrame(
      tester,
      _view(simulatePlant(16, playedThrough: 28, upsets: {27})),
    );
    await _settle(tester);
    expect(_phaseKey(tester), _finals);
    expect(_card(29).hitTestable(), findsOneWidget);
    await _shot(tester, 'de_16_decisao');
  });

  testWidgets('semifinais que cruzam as chaves', (tester) async {
    await pumpBracketFrame(tester, _view(simulatePlant(12, playedThrough: 18)));
    await _settle(tester);
    expect(_phaseKey(tester), _semis);
    expect(tester.takeException(), isNull);
    await _shot(tester, 'de_12_cruzadas');
  });

  testWidgets('planta de 25: rodada longa da repescagem e a prévia', (
    tester,
  ) async {
    await pumpBracketFrame(
      tester,
      _view(simulatePlant(25, playedThrough: 9, live: {10}), teams: const {}),
    );
    await _settle(tester);
    expect(_track(tester), BracketTrack.losers);
    expect(
      _tabSemantics(tester, BracketTrack.losers).properties.label,
      'Repescagem, jogo ao vivo',
    );
    expect(_card(10).hitTestable(), findsOneWidget);
    await _shot(tester, 'de_25_previa');
    await tester.dragFrom(const Offset(180, 300), const Offset(0, 1200));
    await _settle(tester);
    await _shot(tester, 'de_25_previa_topo');
  });

  testWidgets('sem atleta: abre onde há jogo em quadra', (tester) async {
    final sim = simulatePlant(8, playedThrough: 6, live: {7});
    await pumpBracketFrame(tester, _view(sim, teams: const {}));
    await _settle(tester);
    expect(_track(tester), bracketTrackOf(sim.match(7)));
    expect(_card(7).hitTestable(), findsOneWidget);
    expect(_shortcut, findsNothing);
    for (final track in BracketTrack.values) {
      expect(
        find.descendant(
          of: _tab(track),
          matching: find.byType(BracketRoundsLiveDot),
        ),
        track == _track(tester) ? findsOneWidget : findsNothing,
      );
    }
    await _shot(tester, 'de_8_espectador');
  });

  testWidgets('foco inicial abre a chave e a fase daquele jogo', (
    tester,
  ) async {
    final sim = simulatePlant(16, playedThrough: 12);
    final target = _roundsOf(sim, _athlete)
        .tracks[BracketTrack.losers]!
        .phases[1]
        .matches
        .last;
    await pumpBracketFrame(tester, _view(sim, focus: target.id));
    await _settle(tester);
    expect(_track(tester), BracketTrack.losers);
    expect(
      tester.getTopLeft(_card(target.matchNumber)).dx,
      moreOrLessEquals(16),
    );
    expect(_card(target.matchNumber).hitTestable(), findsOneWidget);
    expect(find.byKey(const ValueKey('bracket-focus-ring')), findsOneWidget);

    // Outro jogo pedido com a tela aberta também atravessa as chaves.
    await pumpBracketFrame(tester, _view(sim, focus: 'm13'));
    await _settle(tester);
    expect(_track(tester), BracketTrack.winners);
    expect(tester.getTopLeft(_card(13)).dx, 16);
  });

  testWidgets('dado novo mantém a chave escolhida e a fase', (tester) async {
    await pumpBracketFrame(tester, _view(simulatePlant(16, playedThrough: 12)));
    await _settle(tester);
    await tester.tap(_tab(BracketTrack.losers));
    await _settle(tester);
    final rail =
        tester.widget<BracketRoundsRail>(find.byType(BracketRoundsRail));
    final key = rail.phases[2].key;
    await tester.tap(_rail(key));
    await _settle(tester);

    await pumpBracketFrame(tester, _view(simulatePlant(16, playedThrough: 14)));
    await _settle(tester);
    expect(_track(tester), BracketTrack.losers);
    expect(_phaseKey(tester), key);
  });

  testWidgets('"reduzir movimento": a chave troca sem transição', (
    tester,
  ) async {
    await pumpBracketFrame(
      tester,
      MediaQuery(
        data: const MediaQueryData(
          size: bracketFrameSize,
          disableAnimations: true,
        ),
        child: _view(simulatePlant(16, playedThrough: 12)),
      ),
    );
    await _settle(tester);
    await tester.tap(_tab(BracketTrack.losers));
    await tester.pump();
    final fades = tester.widgetList<FadeTransition>(
      find.ancestor(
        of: find.byKey(const ValueKey('bracket-surface-losers')),
        matching: find.byType(FadeTransition),
      ),
    );
    expect(fades.first.opacity.value, 1);
  });

  testWidgets('arrastar logo após trocar de chave continua paginando', (
    tester,
  ) async {
    await pumpBracketFrame(tester, _view(simulatePlant(16)));
    await _settle(tester);
    await tester.tap(_tab(BracketTrack.losers));
    await tester.pump(const Duration(milliseconds: 40));
    final rail =
        tester.widget<BracketRoundsRail>(find.byType(BracketRoundsRail));
    await tester.dragFrom(const Offset(330, 400), const Offset(-240, 0));
    await _settle(tester);
    expect(_phaseKey(tester), rail.phases[1].key);
    expect(tester.takeException(), isNull);
  });

  testWidgets('trilho longo rola sozinho até a fase ativa', (tester) async {
    await pumpBracketFrame(
      tester,
      _view(simulatePlant(32), onTree: () {}),
    );
    await _settle(tester);
    await tester.tap(_tab(BracketTrack.losers));
    await _settle(tester);
    final phases =
        tester.widget<BracketRoundsRail>(find.byType(BracketRoundsRail)).phases;
    for (var i = 1; i < phases.length; i++) {
      await tester.flingFrom(
        const Offset(330, 400),
        const Offset(-120, 0),
        900,
      );
      await _settle(tester);
    }
    expect(_phaseKey(tester), _finals);
    expect(tester.getRect(_rail(_finals)).right, lessThanOrEqualTo(330));
  });

  testWidgets('tema claro', (tester) async {
    await pumpBracketFrame(
      tester,
      Theme(
        data: AppTheme.light,
        child: Builder(
          builder: (context) => ColoredBox(
            color: Theme.of(context).scaffoldBackgroundColor,
            child: _view(
              simulatePlant(16, playedThrough: 9, live: {10}, upsets: {1}),
            ),
          ),
        ),
      ),
    );
    await _settle(tester);
    await _shot(tester, 'de_claro');
  });

  testWidgets('320×568 com texto a 130% não estoura', (tester) async {
    await pumpBracketFrame(
      tester,
      MediaQuery(
        data: const MediaQueryData(
          size: Size(320, 568),
          textScaler: TextScaler.linear(1.3),
        ),
        child: _view(
          simulatePlant(16, playedThrough: 9, live: {10}, upsets: {1}),
          onTree: () {},
        ),
      ),
      size: const Size(320, 568),
    );
    await _settle(tester);
    expect(tester.takeException(), isNull);
    await _shot(tester, 'de_320_repescagem');
    await tester.tap(_tab(BracketTrack.winners));
    await _settle(tester);
    expect(tester.takeException(), isNull);
    expect(tester.getRect(_shortcut).right, lessThanOrEqualTo(308));
    await _shot(tester, 'de_320_principal');
  });

  testWidgets('tablet: a chave em duas colunas, com as abas em cima', (
    tester,
  ) async {
    await pumpBracketFrame(
      tester,
      _view(simulatePlant(16, playedThrough: 12)),
      size: const Size(768, 1024),
    );
    await _settle(tester);
    await _shot(tester, 'de_tablet_principal');
    await tester.tap(_tab(BracketTrack.losers));
    await _settle(tester);
    expect(tester.takeException(), isNull);
    await _shot(tester, 'de_tablet_repescagem');
  });

  testWidgets('toda planta abre nas duas chaves sem estourar', (tester) async {
    for (final teams in loadBracketPlants().keys) {
      await pumpBracketFrame(
        tester,
        KeyedSubtree(
          key: ValueKey(teams),
          child: _view(simulatePlant(teams, playedThrough: teams ~/ 2)),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));
      if (_tab(BracketTrack.losers).evaluate().isEmpty) {
        fail('planta de $teams sem seletor');
      }
      for (final track in BracketTrack.values) {
        await tester.tap(_tab(track));
        await tester.pump(const Duration(milliseconds: 400));
        await tester.tap(_rail(_finals), warnIfMissed: false);
        await _settle(tester);
        expect(tester.takeException(), isNull, reason: '$teams $track');
      }
    }
  });
}
