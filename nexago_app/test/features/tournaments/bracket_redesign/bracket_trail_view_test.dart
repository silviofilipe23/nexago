import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_bracket_trail.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_card_view_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_set.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_status.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/bracket_trail/bracket_trail_view.dart';

import 'bracket_redesign_fixtures.dart';

/// Trilha montada à mão sobre as partidas do exemplo: o que se prova aqui é o
/// desenho, não a regra que monta a trilha.

typedef _Cards = Map<String, TournamentMatchCardViewModel>;

const _me = bracketSampleAthleteTeamId;

/// Cópia de [m] com o que o cenário precisa mudar.
TournamentMatch _with(
  TournamentMatch m, {
  String? status,
  String? queueStatus,
  List<TournamentMatchSet>? sets,
  ({DateTime? value})? time,
  ({String? value})? court,
  String? teamB,
  String? descB,
  int? bestOf,
  bool isGroup = false,
  String? teamA,
  ({String? value})? winner,
  int? loserTo,
  String? loserSlot,
}) =>
    TournamentMatch(
      id: m.id,
      tournamentId: m.tournamentId,
      categoryId: m.categoryId,
      round: m.round,
      matchType: isGroup ? 'group' : m.matchType,
      poolId: isGroup ? 'A' : m.poolId,
      teamAId: teamA ?? m.teamAId,
      teamBId: teamB ?? m.teamBId,
      status: status ?? m.status,
      resultA: m.resultA,
      resultB: m.resultB,
      isGroupMatch: isGroup,
      matchNumber: m.matchNumber,
      sets: sets ?? m.sets,
      winnerId: winner == null ? m.winnerId : winner.value,
      loserAdvanceMatchNumber: loserTo,
      loserAdvanceSlot: loserSlot,
      scheduleTime: time == null ? m.scheduleTime : time.value,
      matchStartedAt: m.matchStartedAt,
      matchEndedAt: m.matchEndedAt,
      teamADescription: m.teamADescription,
      teamBDescription: descB ?? m.teamBDescription,
      courtName: court == null ? m.courtName : court.value,
      bestOf: bestOf ?? m.bestOf,
      scoringProfile: m.scoringProfile,
      winnerAdvanceMatchNumber: m.winnerAdvanceMatchNumber,
      winnerAdvanceSlot: m.winnerAdvanceSlot,
      queueStatus: queueStatus ?? m.queueStatus,
    );

class _Scene {
  _Scene(this.trail, this.cards);

  final BracketTrail trail;
  final _Cards cards;
}

_Cards _replace(_Cards cards, TournamentMatch match, {String? opponentName}) {
  final old = cards[match.id]!;
  return {
    ...cards,
    match.id: TournamentMatchCardViewModel(
      match: match,
      teamA: old.teamA,
      teamB: opponentName == null
          ? old.teamB
          : TournamentMatchCardTeamViewModel(
              displayName: opponentName,
              players: match.teamBId.isEmpty ? const [] : old.teamB.players,
            ),
    ),
  };
}

/// Quartas a jogar, com [edit] mudando a #25.
_Scene _inPlay({
  TournamentMatch Function(TournamentMatch)? edit,
  String? opponentName,
  bool feederOnCurrent = false,
}) {
  var cards = bracketSampleCardsById();
  if (edit != null) {
    cards = _replace(
      cards,
      edit(cards['m25']!.match),
      opponentName: opponentName,
    );
  } else if (opponentName != null) {
    cards = _replace(cards, cards['m25']!.match, opponentName: opponentName);
  }
  TournamentMatch m(int n) => cards['m$n']!.match;
  return _Scene(
    BracketTrail(
      teamId: _me,
      outcome: BracketTrailOutcome.inPlay,
      steps: [
        BracketTrailStep(
          match: m(17),
          phaseLabel: 'Oitavas de final',
          kind: BracketTrailStepKind.played,
          won: true,
        ),
        BracketTrailStep(
          match: m(25),
          phaseLabel: 'Quartas de final',
          kind: BracketTrailStepKind.current,
          opponentFeeder: feederOnCurrent ? m(28) : null,
        ),
        BracketTrailStep(
          match: m(29),
          phaseLabel: 'Semifinais',
          kind: BracketTrailStepKind.projected,
          opponentFeeder: m(26),
        ),
        BracketTrailStep(
          match: m(32),
          phaseLabel: 'Final',
          kind: BracketTrailStepKind.projected,
        ),
      ],
    ),
    cards,
  );
}

_Scene _live() => _inPlay(
      edit: (m) => _with(
        m,
        status: TournamentMatchStatus.inProgress,
        queueStatus: 'on_court',
        sets: const [TournamentMatchSet(a: 4, b: 2)],
      ),
    );

_Scene _courtCall() => _inPlay(edit: (m) => _with(m, queueStatus: 'on_court'));

_Scene _eliminated() {
  final cards = bracketSampleCardsById(
    scenario: BracketSampleScenario.eliminated,
  );
  return _Scene(
    BracketTrail(
      teamId: _me,
      outcome: BracketTrailOutcome.eliminated,
      stoppedAtPhaseLabel: 'Quartas de final',
      steps: [
        BracketTrailStep(
          match: cards['m17']!.match,
          phaseLabel: 'Oitavas de final',
          kind: BracketTrailStepKind.played,
          won: true,
        ),
        BracketTrailStep(
          match: cards['m25']!.match,
          phaseLabel: 'Quartas de final',
          kind: BracketTrailStepKind.played,
          won: false,
        ),
      ],
    ),
    cards,
  );
}

/// Torneio encerrado, com o fim da campanha coerente com [outcome].
_Scene _finished(BracketTrailOutcome outcome) {
  var cards = bracketSampleCardsById(scenario: BracketSampleScenario.champion);
  TournamentMatch lost(String id) => _with(
        cards[id]!.match,
        sets: const [TournamentMatchSet(a: 4, b: 6)],
        winner: (value: cards[id]!.match.teamBId),
      );
  if (outcome == BracketTrailOutcome.runnerUp) {
    cards = _replace(cards, lost('m32'));
  }
  if (outcome == BracketTrailOutcome.thirdPlace) {
    cards = _replace(cards, lost('m29'));
    final me = cards['m17']!.teamA;
    final third = cards['m31']!;
    cards = {
      ...cards,
      'm31': TournamentMatchCardViewModel(
        match: _with(third.match, teamA: _me, winner: (value: _me)),
        teamA: me,
        teamB: third.teamB,
      ),
      // A final foi entre outros: sai o atleta, entra quem o venceu.
      'm32': TournamentMatchCardViewModel(
        match: _with(
          cards['m32']!.match,
          teamA: 'team-leal-duarte',
          winner: (value: 'team-leal-duarte'),
        ),
        teamA: cards['m29']!.teamB,
        teamB: cards['m32']!.teamB,
      ),
    };
  }
  final scene = _built(cards);
  expect(scene.trail.outcome, outcome);
  return scene;
}

_Scene _awaiting() {
  final card = bracketSampleCardsById()['m17']!;
  final cards = _replace({'m17': card}, _with(card.match, isGroup: true));
  return _built(cards);
}

/// Trilha montada pelo domínio de verdade.
_Scene _built(_Cards cards) => _Scene(
      buildBracketTrail(
        categoryMatches: [for (final card in cards.values) card.match],
        athleteTeamIds: const {_me},
      )!,
      cards,
    );

/// Fase de grupos no meio: um jogo vencido, um cancelado, o atual e outro já
/// marcado.
_Scene _groups() {
  final sample = bracketSampleCardsById(
    scenario: BracketSampleScenario.champion,
  );
  var cards = {
    for (final id in ['m17', 'm25', 'm29', 'm32']) id: sample[id]!,
  };
  TournamentMatch pending(String id, Duration fromNow, String court) => _with(
        cards[id]!.match,
        isGroup: true,
        status: TournamentMatchStatus.scheduled,
        sets: const [],
        winner: (value: null),
        time: (value: bracketSampleNow.add(fromNow)),
        court: (value: court),
      );
  cards = _replace(cards, _with(cards['m17']!.match, isGroup: true));
  cards = _replace(
    cards,
    _with(
      cards['m25']!.match,
      isGroup: true,
      status: TournamentMatchStatus.canceled,
      sets: const [],
      winner: (value: null),
    ),
  );
  cards = _replace(
    cards,
    pending('m29', const Duration(minutes: 25), 'Quadra 2'),
  );
  cards = _replace(
    cards,
    pending('m32', const Duration(hours: 1, minutes: 45), 'Quadra 1'),
  );
  return _built(cards);
}

/// Semifinal a jogar: vencer leva à final, perder leva ao 3º lugar.
_Scene _viaLoss() {
  final sample = bracketSampleCardsById();
  final done = bracketSampleCardsById(scenario: BracketSampleScenario.champion);
  var cards = {
    ...sample,
    for (final id in ['m25', 'm26', 'm28', 'm29', 'm30']) id: done[id]!,
  };
  TournamentMatch semi(String id, {required bool live}) => _with(
        cards[id]!.match,
        status: live
            ? TournamentMatchStatus.inProgress
            : TournamentMatchStatus.scheduled,
        sets: live ? const [TournamentMatchSet(a: 3, b: 2)] : const [],
        winner: (value: null),
        loserTo: 31,
        loserSlot: id == 'm29' ? 'A' : 'B',
      );
  cards = _replace(cards, semi('m29', live: false));
  cards = _replace(cards, semi('m30', live: true));
  return _built(cards);
}

class _Taps {
  final matches = <String>[];
  final bracket = <String?>[];
}

Future<_Taps> _pump(
  WidgetTester tester,
  _Scene scene, {
  Size size = bracketFrameSize,
  double textScale = 1,
  DateTime Function()? now,
  bool light = false,
}) async {
  final taps = _Taps();
  final view = BracketTrailView(
    trail: scene.trail,
    cardsById: scene.cards,
    athleteTeamIds: const {_me},
    onOpenMatch: taps.matches.add,
    onOpenFullBracket: ({focusMatchId}) => taps.bracket.add(focusMatchId),
    now: now ?? () => bracketSampleNow,
  );
  // Os testes giram o cenário no mesmo tester: sem desmontar, a segunda
  // montagem reaproveitaria a rolagem da primeira.
  await tester.pumpWidget(const SizedBox());
  final child = !light
      ? view
      : Theme(
          data: AppTheme.light,
          child: Builder(
            builder: (context) => ColoredBox(
              color: Theme.of(context).colorScheme.surfaceContainerLowest,
              child: view,
            ),
          ),
        );
  await pumpBracketFrame(
    tester,
    Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child,
      ),
    ),
    size: size,
  );
  await tester.pump();
  return taps;
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  setUpAll(loadBracketRedesignFonts);

  group('toques', () {
    testWidgets('herói e passos jogado/atual abrem a partida', (tester) async {
      final taps = await _pump(tester, _inPlay());
      await _tap(tester, find.text('Começa em'));
      await _tap(tester, find.text('Oitavas'));
      await _tap(tester, find.text('Quartas'));
      expect(taps.matches, ['m25', 'm17', 'm25']);
      expect(taps.bracket, isEmpty);
    });

    testWidgets('"De olho" abre a partida que decide o adversário', (
      tester,
    ) async {
      final taps = await _pump(tester, _inPlay());
      await _tap(tester, find.text('Leal / Duarte'));
      expect(taps.matches, ['m26']);
      expect(taps.bracket, isEmpty);
    });

    testWidgets('passo projetado leva à chave com o jogo em foco', (
      tester,
    ) async {
      final taps = await _pump(tester, _inPlay());
      await _tap(tester, find.text('Semifinal'));
      await _tap(tester, find.text('Final'));
      expect(taps.bracket, ['m29', 'm32']);
      expect(taps.matches, isEmpty);
    });

    testWidgets('botão do rodapé abre a chave sem foco', (tester) async {
      final taps = await _pump(tester, _inPlay());
      await _tap(tester, find.text('Ver chave completa'));
      expect(taps.bracket, [null]);
    });

    testWidgets('leitor de tela aciona o herói pela frase inteira', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, _inPlay());
      expect(
        find.bySemanticsLabel(
          RegExp(
            'começa em 25 min, às 10:40, Quadra 2.*jogo 25.*contra Rocha / Vidal',
          ),
        ),
        findsOneWidget,
      );
      handle.dispose();
    });
  });

  group('quando', () {
    Future<void> at(WidgetTester tester, Duration fromNow, _Scene scene) =>
        _pump(tester, scene, now: () => bracketSampleNow.add(fromNow));

    testWidgets('conta minutos e anda sozinha', (tester) async {
      var now = bracketSampleNow;
      await _pump(tester, _inPlay(), now: () => now);
      expect(find.text('25'), findsOneWidget);

      for (final expected in ['24', '23']) {
        now = now.add(const Duration(minutes: 1));
        await tester.pump(const Duration(minutes: 1));
        expect(find.text(expected), findsOneWidget);
      }
    });

    testWidgets('mais de uma hora vira "2 h 10"', (tester) async {
      await at(tester, const Duration(hours: -1, minutes: -45), _inPlay());
      expect(find.text('2'), findsOneWidget);
      expect(find.text('h'), findsOneWidget);
      expect(find.text('10'), findsOneWidget);
    });

    testWidgets('na hora marcada diz "Agora"', (tester) async {
      await at(tester, const Duration(minutes: 27), _inPlay());
      expect(find.text('Agora'), findsWidgets);
    });

    testWidgets('atraso mostra a hora prevista, sem contagem negativa', (
      tester,
    ) async {
      await at(tester, const Duration(minutes: 50), _inPlay());
      expect(find.text('Aguardando início, previsto'), findsOneWidget);
      expect(find.text('10:40'), findsOneWidget);
      expect(find.text('Agora'), findsNothing);
    });

    testWidgets('amanhã e outro dia trocam a contagem pela data', (
      tester,
    ) async {
      await at(tester, const Duration(days: -1), _inPlay());
      expect(find.text('Amanhã'), findsOneWidget);
      expect(find.text('10:40'), findsOneWidget);

      await at(tester, const Duration(days: -3), _inPlay());
      expect(find.text('Dom 27/12'), findsOneWidget);
    });

    testWidgets('sem horário e sem quadra não inventa nenhum dos dois', (
      tester,
    ) async {
      await _pump(
        tester,
        _inPlay(
          edit: (m) => _with(m, time: (value: null), court: (value: null)),
        ),
      );
      expect(find.text('Horário\na definir'), findsOneWidget);
      expect(find.text('Quadra 2'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('estados', () {
    testWidgets('agendado', (tester) async {
      await _pump(tester, _inPlay());
      expect(find.text('SEU PRÓXIMO JOGO'), findsOneWidget);
      expect(find.text('6–4 × Paiva / Sena'), findsOneWidget);
      expect(find.text('Contra o vencedor do jogo\u00A0#30'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await saveBracketSnapshot(tester, 'trail_upcoming');

      // A altura que sobra na página, já sem barra, categoria e segmentado.
      await _pump(tester, _inPlay(), size: const Size(390, 640));

      await tester.drag(
        find.byType(SingleChildScrollView),
        const Offset(0, -2000),
      );
      await tester.pump(const Duration(seconds: 1));
      await saveBracketSnapshot(tester, 'trail_upcoming_scrolled');
    });

    testWidgets('ao vivo troca a contagem pelo placar do atleta', (
      tester,
    ) async {
      await _pump(tester, _live());
      expect(find.text('4–2', findRichText: true), findsOneWidget);
      expect(find.text('Começa em'), findsNothing);
      expect(tester.takeException(), isNull);
      await saveBracketSnapshot(tester, 'trail_live');
    });

    testWidgets('chamada de quadra', (tester) async {
      await _pump(tester, _courtCall());
      expect(find.text('CHAMADA DE QUADRA'), findsOneWidget);
      expect(find.text('Quadra 2'), findsOneWidget);
      expect(find.text('Começa em'), findsNothing);
      expect(tester.takeException(), isNull);
      await saveBracketSnapshot(tester, 'trail_court_call');
    });

    testWidgets('adversário indefinido diz de onde ele sai', (tester) async {
      await _pump(
        tester,
        _inPlay(
          edit: (m) => _with(m, teamB: '', descB: 'Vencedor Jogo #28'),
          opponentName: 'Vencedor Jogo #28',
          feederOnCurrent: true,
        ),
      );
      expect(find.text('Vencedor do jogo\u00A0#28'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await saveBracketSnapshot(tester, 'trail_undefined_opponent');
    });

    testWidgets('eliminado', (tester) async {
      await _pump(
        tester,
        _eliminated(),
        now: () => bracketSampleNow.add(const Duration(hours: 1, minutes: 15)),
      );
      expect(find.text('FIM DA CAMPANHA'), findsOneWidget);
      expect(find.text('Quartas de final'), findsOneWidget);
      expect(find.text('vitória'), findsOneWidget);
      expect(find.text('derrota'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await saveBracketSnapshot(tester, 'trail_eliminated');
    });

    testWidgets('campeão, vice e 3º lugar', (tester) async {
      for (final (outcome, title, shot) in const [
        (BracketTrailOutcome.champion, 'Campeões', 'trail_champion'),
        (BracketTrailOutcome.runnerUp, 'Vice-campeões', 'trail_runner_up'),
        (BracketTrailOutcome.thirdPlace, '3º lugar', 'trail_third_place'),
      ]) {
        await _pump(
          tester,
          _finished(outcome),
          now: () => bracketSampleNow.add(const Duration(hours: 7)),
        );
        expect(find.text(title), findsWidgets);
        expect(tester.takeException(), isNull);
        await saveBracketSnapshot(tester, shot);
      }
    });

    testWidgets('aguardando não promete próximo jogo', (tester) async {
      final scene = _awaiting();
      expect(scene.trail.outcome, BracketTrailOutcome.awaitingBracket);
      await _pump(tester, scene);
      expect(find.text('Sem jogo marcado agora'), findsOneWidget);
      expect(find.text('vitória'), findsOneWidget);
      expect(find.text('Ver chave completa'), findsOneWidget);
      expect(find.textContaining('mata-mata'), findsNothing);
      expect(tester.takeException(), isNull);
      await saveBracketSnapshot(tester, 'trail_awaiting');
    });

    testWidgets('grupos: jogo já marcado não depende de resultado', (
      tester,
    ) async {
      final scene = _groups();
      expect(scene.trail.steps.last.isConfirmed, isTrue);
      final taps = await _pump(
        tester,
        scene,
        now: () => bracketSampleNow,
      );
      expect(find.textContaining('Se vencer'), findsNothing);
      expect(find.textContaining('Se perder'), findsNothing);
      expect(
        find.text('Depois, contra Matos / Prates', findRichText: true),
        findsOneWidget,
      );
      expect(find.text('Cancelada', findRichText: true), findsOneWidget);
      expect(find.text('Derrota', findRichText: true), findsNothing);
      await saveBracketSnapshot(tester, 'trail_groups');
      await _tap(
        tester,
        find.text('Depois, contra Matos / Prates', findRichText: true),
      );
      expect(taps.matches, ['m32']);
      expect(taps.bracket, isEmpty);
      expect(tester.takeException(), isNull);
    });

    testWidgets('encerrada sem vencedor não vira derrota', (tester) async {
      var cards = bracketSampleCardsById();
      cards = _replace(
        cards,
        _with(cards['m17']!.match, sets: const [], winner: (value: null)),
      );
      await _pump(tester, _built(cards));
      expect(find.text('Sem resultado', findRichText: true), findsOneWidget);
      expect(find.textContaining('Derrota'), findsNothing);
    });

    testWidgets('perder a semi leva ao 3º lugar, num ramo à parte', (
      tester,
    ) async {
      final scene = _viaLoss();
      final taps = await _pump(
        tester,
        scene,
        now: () => bracketSampleNow.add(const Duration(hours: 2)),
      );
      final loss = find.text(
        'Se perder, contra o perdedor do jogo\u00A0#30',
        findRichText: true,
      );
      expect(loss, findsOneWidget);
      expect(
        find.text('Se vencer, seu adversário sai daqui', findRichText: true),
        findsOneWidget,
      );
      // O ramo fica recuado; a final continua no trilho principal.
      expect(
        tester.getTopLeft(find.text('3º lugar')).dx,
        greaterThan(tester.getTopLeft(find.text('Final')).dx),
      );
      await saveBracketSnapshot(tester, 'trail_via_loss');
      await _tap(tester, loss);
      expect(taps.bracket, ['m31']);
      expect(tester.takeException(), isNull);
    });
  });

  group('não estoura', () {
    const longName =
        'Vasconcellos de Albuquerque Neto / Cavalcanti Figueiredo da Silva';
    final scenes = <String, _Scene Function()>{
      'agendado': _inPlay,
      'nome longo': () => _inPlay(opponentName: longName),
      'quadra longa': () => _inPlay(
            edit: (m) =>
                _with(m, court: (value: 'Quadra Central Arena Patrocinador')),
          ),
      'ao vivo': _live,
      'chamada': _courtCall,
      'indefinido': () => _inPlay(
            edit: (m) => _with(m, teamB: '', descB: 'Vencedor Jogo #28'),
            opponentName: 'Vencedor Jogo #28',
            feederOnCurrent: true,
          ),
      'eliminado': _eliminated,
      'campeão': () => _finished(BracketTrailOutcome.champion),
      'vice': () => _finished(BracketTrailOutcome.runnerUp),
      '3º': () => _finished(BracketTrailOutcome.thirdPlace),
      'aguardando': _awaiting,
      'grupos': _groups,
      'ramo de derrota': _viaLoss,
    };
    for (final MapEntry(key: name, value: scene) in scenes.entries) {
      testWidgets('$name em 320 e com letra 1.3', (tester) async {
        for (final (width, scale) in const [
          (320.0, 1.0),
          (390.0, 1.3),
          (320.0, 1.3)
        ]) {
          await _pump(
            tester,
            scene(),
            size: Size(width, 844),
            textScale: scale,
          );
          expect(tester.takeException(), isNull, reason: '$width @ $scale');
        }
        if (name == 'nome longo' || name == 'agendado') {
          await saveBracketSnapshot(
            tester,
            name == 'agendado' ? 'trail_320_130' : 'trail_long_320_130',
          );
        }
      });
    }

    testWidgets('tema claro', (tester) async {
      await _pump(tester, _inPlay(), light: true);
      expect(tester.takeException(), isNull);
      await saveBracketSnapshot(tester, 'trail_light');
    });
  });
}
