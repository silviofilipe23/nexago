import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/features/tournaments/data/tournament_announcements_repository.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_card_view_model.dart';
import 'package:nexago_app/features/tournaments/presentation/focus/focus_primary_action.dart';
import 'package:nexago_app/features/tournaments/presentation/focus/focus_section.dart';
import 'package:nexago_app/features/tournaments/presentation/focus/widgets/focus_called_pass.dart';
import 'package:nexago_app/features/tournaments/presentation/focus/widgets/focus_dock.dart';
import 'package:nexago_app/features/tournaments/presentation/focus/widgets/focus_glyph.dart';
import 'package:nexago_app/features/tournaments/presentation/focus/widgets/focus_koc_round_card.dart';
import 'package:nexago_app/features/tournaments/presentation/focus/widgets/focus_live_pass.dart';
import 'package:nexago_app/features/tournaments/presentation/focus/widgets/focus_next_pass.dart';

import 'focus_passe_fixtures.dart';

const _pill = Key('focus-primary-action');
const _story = Key('focus-share-campaign-story');

void main() {
  setUpAll(() => initializeDateFormatting('pt_BR'));

  final now = DateTime.now();
  final next = passeMatch(
    'n',
    at: now.add(const Duration(minutes: 42)),
    court: 'Quadra 3',
    checkIn: 'present',
  );
  final called = passeMatch(
    'n',
    at: now,
    startedAt: now,
    court: 'Quadra 3',
    queue: 'on_court',
    status: 'In Progress',
  );
  final live = passeMatch(
    'n',
    at: now,
    startedAt: now,
    court: 'Quadra 3',
    status: 'In Progress',
    sets: const [(21, 18), (14, 11)],
    currentSet: 1,
    serving: myTeam,
  );
  final openKnockout = passeMatch(
    'k',
    rival: const [],
    poolId: '',
    round: 1,
    involvesMe: false,
  );
  final lostKnockout = passeMatch(
    'k',
    poolId: '',
    round: 1,
    status: 'Completed',
    won: false,
    sets: const [(15, 21), (12, 21)],
    at: now,
    endedAt: now,
  );

  group('estados', () {
    testWidgets('próxima, antes do primeiro jogo: rota na pílula', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pumpPasse(tester, passeApp([next]));

      expect(find.byType(FocusNextPass), findsOneWidget);
      expect(find.text('CHECK-IN LIBERADO'), findsOneWidget);
      expect(find.text('Lucas\u00A0& Caio'), findsOneWidget);
      expect(
        tester.getSemantics(find.byKey(_pill)),
        isSemantics(
          label: 'Como chegar na quadra 3',
          isButton: true,
          hasTapAction: true,
        ),
      );
      expect(tester.getSize(find.byKey(_pill)).height, 64);
      // Compartilhar não some enquanto a pílula é a rota.
      expect(find.byTooltip('Compartilhar'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('próxima, depois do primeiro jogo: pílula compartilha', (
      tester,
    ) async {
      await pumpPasse(tester, passeApp([...passePast(), next]));

      expect(find.text('Compartilhar'), findsOneWidget);
      expect(find.textContaining('Como chegar'), findsNothing);
      expect(find.byTooltip('Compartilhar'), findsNothing);
      expect(find.text('Vitória 2–0'), findsOneWidget);
      expect(find.text('Derrota 1–2'), findsOneWidget);
      expect(find.text('3 de 3'), findsOneWidget);
    });

    testWidgets('chamado: "Estou indo pra quadra" reconhece e vira ao vivo', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pumpPasse(tester, passeApp([called]));

      expect(find.byType(FocusCalledPass), findsOneWidget);
      expect(find.text('VOCÊ FOI\nCHAMADO'), findsOneWidget);
      expect(
        tester.getSemantics(find.byKey(_pill)),
        isSemantics(label: 'Estou indo pra quadra', isButton: true),
      );
      // Rota e detalhe da partida continuam à mão, logo abaixo do passe.
      expect(find.text('Como chegar', skipOffstage: false), findsOneWidget);
      expect(find.text('Ver partida', skipOffstage: false), findsOneWidget);

      await tester.tap(find.byKey(_pill));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(FocusCalledPass), findsNothing);
      expect(find.byType(FocusLivePass), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('ao vivo: placar, saque e sets na ótica do atleta', (
      tester,
    ) async {
      await pumpPasse(tester, passeApp([...passePast(), live]));

      expect(find.text('AO VIVO'), findsOneWidget);
      expect(find.text('14'), findsOneWidget);
      expect(find.text('11'), findsOneWidget);
      expect(find.text('sacando'), findsOneWidget);
      expect(find.text('21–18'), findsOneWidget);
      expect(find.text('seu'), findsOneWidget);
      expect(find.text('Compartilhar placar'), findsOneWidget);
    });

    testWidgets('aguardando a chave: passe bloqueado, sem pílula', (
      tester,
    ) async {
      await pumpPasse(tester, passeApp([...passePast(), openKnockout]));
      expect(find.text('Aguardando definição da chave'), findsOneWidget);
      expect(find.byKey(_pill), findsNothing);
      expect(find.byKey(_story), findsNothing);
    });

    testWidgets('eliminado: manchete, campanha e story na pílula', (
      tester,
    ) async {
      await pumpPasse(tester, passeApp([...passePast(), lostKnockout]));
      expect(find.textContaining('JOGARAM COM ATITUDE.'), findsOneWidget);
      expect(find.text('Sua dupla foi eliminada'), findsOneWidget);
      expect(find.text('NOSSA CAMPANHA'), findsOneWidget);
      expect(find.byKey(_story), findsOneWidget);
    });

    testWidgets('sem partida nenhuma', (tester) async {
      await pumpPasse(tester, passeApp(const []));
      expect(find.text('Seu dia acabou por aqui'), findsOneWidget);
      expect(find.text('Nenhuma partida sua ainda.'), findsOneWidget);
      expect(find.byKey(_story), findsNothing);
    });
  });

  testWidgets('a contagem do W.O. aparece quando a mesa a informa', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Scaffold(
            body: ListView(
              children: const [
                FocusCalledPass(
                  view: null,
                  kicker: 'JOGO 14',
                  opponentLabel: 'Rafa & Leo',
                  calledAt: '12:06',
                  walkAwayLabel: '04:32',
                  minHeight: 500,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    expect(find.text('W.O. em'), findsOneWidget);
    expect(find.text('04:32'), findsOneWidget);
    expect(find.text('vs Rafa & Leo'), findsOneWidget);
    expect(find.text('SUA QUADRA'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('rodada King of the Court: relógio, tabela e trono em 320 px', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(
            children: [
              FocusKocRoundCard(
                match: kocMatch,
                round: kocRound,
                myTeamIds: const {'k2'},
                nameOf: (id) => 'Maria Eduarda / $id',
                phaseLabel: 'CLASSIFICATÓRIA',
              ),
            ],
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('5:00'), findsOneWidget);
    expect(find.textContaining('Quadra 2'), findsOneWidget);
    expect(find.textContaining('Na quadra:'), findsOneWidget);
    expect(find.text('Maria Eduarda / k2'), findsOneWidget);
  });

  testWidgets('aviso do organizador: uma linha que abre todos', (tester) async {
    await pumpPasse(
      tester,
      passeApp(
        [next],
        notices: [
          TournamentAnnouncement(
            id: 'b',
            message: 'Quadra 2 fechada',
            createdAt: now,
          ),
          TournamentAnnouncement(id: 'a', message: 'Bom dia', createdAt: now),
        ],
      ),
    );
    expect(find.text('Quadra 2 fechada'), findsOneWidget);
    expect(find.text('Bom dia'), findsNothing);

    await tester.tap(find.byKey(const Key('focus-notice')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Avisos do organizador'), findsOneWidget);
    expect(find.text('Bom dia'), findsOneWidget);
  });

  testWidgets('muitos jogos: os antigos viram uma aba que expande', (
    tester,
  ) async {
    await pumpPasse(
      tester,
      passeApp([for (var i = 0; i < 7; i++) _played(i), next]),
    );
    expect(find.byKey(const ValueKey('focus-deck-d0')), findsNothing);
    expect(find.byKey(const ValueKey('focus-deck-d6')), findsOneWidget);

    await tester.tap(find.byKey(const Key('focus-deck-more')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const ValueKey('focus-deck-d0')), findsOneWidget);
    expect(find.byKey(const Key('focus-deck-more')), findsNothing);
  });

  group('cabe em 320 px com nomes longos e fonte 1,3', () {
    const mine = ['Maria Eduarda', 'Ana Carolina'];
    const rival = ['Maria Fernanda', 'Ana Beatriz'];
    List<TournamentMatchCardViewModel> cards(String state) => switch (state) {
      'próxima' => [
        passeMatch(
          'n',
          mine: mine,
          rival: rival,
          at: now.add(const Duration(hours: 5)),
          court: 'Quadra Central Patrocinada',
          checkIn: 'present',
        ),
      ],
      'sem horário, quadra nem adversário' => [
        passeMatch('n', mine: mine, rival: const []),
      ],
      'chamada' => [
        passeMatch(
          'n',
          mine: mine,
          rival: rival,
          queue: 'on_court',
          court: 'Quadra Central',
          status: 'In Progress',
          startedAt: now,
          at: now,
        ),
      ],
      'ao vivo' => [
        passeMatch(
          'n',
          mine: mine,
          rival: rival,
          status: 'In Progress',
          at: now,
          sets: const [(21, 18), (18, 21), (14, 11)],
          currentSet: 2,
          serving: myTeam,
        ),
      ],
      'aguardando' => [...passePast(), openKnockout],
      'eliminado' => [...passePast(), lostKnockout],
      _ => [for (var i = 0; i < 7; i++) _played(i), next],
    };

    for (final state in [
      'próxima',
      'sem horário, quadra nem adversário',
      'chamada',
      'ao vivo',
      'aguardando',
      'eliminado',
      'oito jogos',
    ]) {
      testWidgets(state, (tester) async {
        await pumpPasse(
          tester,
          passeApp(
            cards(state),
            textScale: 1.3,
            // Com movimento: o halo e as entradas também não podem estourar.
            disableAnimations: false,
            tournament: passeTournament(
              name: 'Circuito Goiano de Beach Tennis 2026',
              categoryName: 'Feminino Iniciante Sub-18',
            ),
          ),
          size: const Size(320, 568),
        );
        expect(tester.takeException(), isNull);
        await tester.drag(
          find.byType(Scrollable).first,
          const Offset(0, -1500),
        );
        await tester.pump(const Duration(milliseconds: 300));
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('ação principal', () {
    Widget host(
      FocusPrimaryActionController actions,
      FocusSection current,
      Widget body,
    ) => MaterialApp(
      home: FocusPrimaryActionScope(
        controller: actions,
        child: Scaffold(
          body: body,
          bottomNavigationBar: FocusDock(
            sections: const [FocusSection.agora, FocusSection.grupo],
            current: current,
            onSelect: (_) {},
            actions: actions,
          ),
        ),
      ),
    );

    Widget publisher(String? label, [VoidCallback? onPressed]) =>
        FocusPrimaryActionPublisher(
          key: const ValueKey('grupo'),
          section: FocusSection.grupo,
          action: label == null
              ? null
              : FocusPrimaryAction(
                  label: label,
                  icon: FocusGlyph.route,
                  onPressed: onPressed ?? () {},
                ),
          child: const SizedBox.expand(),
        );

    testWidgets('mostra só a da seção corrente e chama o callback mais novo', (
      tester,
    ) async {
      final actions = FocusPrimaryActionController();
      addTearDown(actions.dispose);
      final calls = <String>[];

      await tester.pumpWidget(
        host(
          actions,
          FocusSection.agora,
          publisher('Quadra 3', () => calls.add('a')),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Quadra 3'), findsNothing);

      await tester.pumpWidget(
        host(
          actions,
          FocusSection.grupo,
          publisher('Quadra 3', () => calls.add('b')),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Quadra 3'));
      expect(calls, ['b']);
    });

    testWidgets('some quando a seção não tem ação ou sai da árvore', (
      tester,
    ) async {
      final actions = FocusPrimaryActionController();
      addTearDown(actions.dispose);

      await tester.pumpWidget(
        host(actions, FocusSection.grupo, publisher('Quadra 3')),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(_pill), findsOneWidget);

      await tester.pumpWidget(
        host(actions, FocusSection.grupo, publisher(null)),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(_pill), findsNothing);

      await tester.pumpWidget(
        host(actions, FocusSection.grupo, publisher('Quadra 4')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Quadra 4'), findsOneWidget);

      await tester.pumpWidget(
        host(actions, FocusSection.grupo, const SizedBox.expand()),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(_pill), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });
}

/// Um jogo já ganho; quanto maior [i], mais recente.
TournamentMatchCardViewModel _played(int i) {
  final at = DateTime.now().subtract(Duration(minutes: 20 * (8 - i)));
  return passeMatch(
    'd$i',
    rival: ['Rival $i', 'Par $i'],
    number: i + 1,
    round: i + 1,
    status: 'Completed',
    at: at,
    endedAt: at,
    sets: const [(21, 10), (21, 12)],
    won: true,
  );
}
