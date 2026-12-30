import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/features/athlete/domain/agenda/class_agenda_entry.dart';
import 'package:nexago_app/features/athlete_training/presentation/widgets/evolution_pile/evolution_deck.dart';
import 'package:nexago_app/features/professor_mode/domain/professor_evaluations.dart';

import 'evolution_fixtures.dart';
import 'evolution_test_support.dart';

String _text(WidgetTester tester, String id) =>
    tester.widget<Text>(evolutionKey(id)).data!;

EvolutionDeck _deck(WidgetTester tester) =>
    tester.widget(find.byType(EvolutionDeck));

String _front(WidgetTester tester) => _deck(tester).order.first;

Future<void> _fling(WidgetTester tester, Offset by) async {
  await tester.timedDrag(
    evolutionKey('front'),
    by,
    const Duration(milliseconds: 400),
  );
  await settleEvolution(tester);
}

void main() {
  setUpAll(setUpEvolutionTests);

  group('a pilha', () {
    testWidgets('abre no mês mais recente, com o foco na frente', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pumpEvolution(tester);
      expect(_text(tester, 'overall'), '6,9');
      expect(_text(tester, 'overall-delta'), '+0,3');
      expect(_text(tester, 'month'), 'Dez');
      expect(_front(tester), 'bloqueio');
      expect(_text(tester, 'score-bloqueio'), '5,5');
      expect(
        find.bySemanticsLabel(
          'Foco do próximo mês · 1 de 3. Tempo de salto no bloqueio. '
          'Bloqueio, nota 5,5, caiu 0,5',
        ),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(
          'Trazer para a frente: Levantamento, nota 7,0, subiu 1,0, '
          'foco do próximo mês',
        ),
        findsOneWidget,
      );
      semantics.dispose();
    });

    testWidgets('jogar para o lado ou para cima manda para o fim', (
      tester,
    ) async {
      await pumpEvolution(tester);
      await _fling(tester, const Offset(-160, 10));
      expect(_front(tester), 'levantamento');
      expect(_deck(tester).order.last, 'bloqueio');
      await _fling(tester, const Offset(5, -160));
      expect(_front(tester), 'focus-2');
    });

    testWidgets('um arrasto curto devolve a carta', (tester) async {
      await pumpEvolution(tester);
      await _fling(tester, const Offset(-40, 0));
      expect(_front(tester), 'bloqueio');
      expect(_deck(tester).isOpen, isFalse);
    });

    testWidgets('o botão passa a carta, e a borda traz outra', (tester) async {
      await pumpEvolution(tester);
      await tapEvolution(tester, 'next');
      expect(_front(tester), 'levantamento');
      await tapEvolution(tester, 'edge-ataque');
      expect(_front(tester), 'ataque');
      expect(find.text('Subiu em dezembro'), findsOneWidget);
    });

    testWidgets('puxar para baixo abre; empurrar para cima recolhe', (
      tester,
    ) async {
      await pumpEvolution(tester);
      await _fling(tester, const Offset(0, 120));
      expect(_deck(tester).isOpen, isTrue);
      await _fling(tester, const Offset(0, -120));
      expect(_deck(tester).isOpen, isFalse);
    });

    testWidgets('um peteleco para baixo abre, nunca joga', (tester) async {
      await pumpEvolution(tester);
      await tester.timedDrag(
        evolutionKey('front'),
        const Offset(0, 55),
        const Duration(milliseconds: 40),
      );
      await settleEvolution(tester);
      expect(_front(tester), 'bloqueio');
      expect(_deck(tester).isOpen, isTrue);
    });

    testWidgets('aberta, cada mês mostra a nota e o foco dele', (tester) async {
      await pumpEvolution(tester);
      await tapEvolution(tester, 'edge-levantamento');
      await tapEvolution(tester, 'toggle');
      await tapEvolution(tester, 'step-2026-11');
      expect(_text(tester, 'score-levantamento'), '6,0');
      expect(find.text('Foco dado em novembro'), findsOneWidget);
      await tapEvolution(tester, 'step-2026-10');
      expect(find.text('Nota de outubro'), findsOneWidget);
      // Recolher volta ao mês da pilha.
      await tapEvolution(tester, 'toggle');
      expect(_text(tester, 'score-levantamento'), '7,0');
    });

    testWidgets('as bordas são alvos de 44', (tester) async {
      await pumpEvolution(tester);
      for (final id in _deck(tester).order.skip(1)) {
        expect(
          tester.getSize(evolutionKey('edge-$id')).height,
          greaterThanOrEqualTo(44),
        );
      }
    });

    testWidgets('com movimento, cada gesto termina no lugar certo', (
      tester,
    ) async {
      await pumpEvolution(tester, still: false);
      final home = tester.getRect(evolutionKey('front'));
      await _fling(tester, const Offset(160, 0));
      expect(_front(tester), 'levantamento');
      expect(tester.getRect(evolutionKey('front')), home);
      await tapEvolution(tester, 'edge-saque');
      expect(tester.getRect(evolutionKey('front')), home);
      await tapEvolution(tester, 'month-before');
      expect(_text(tester, 'month'), 'Nov');
      // Novembro tem uma carta a menos: a da frente fica mais alta.
      expect(tester.getTopLeft(evolutionKey('front')), home.topLeft);
      // Outro gesto no meio do voo não perde carta.
      await tester.tap(evolutionKey('next'));
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tap(evolutionKey('next'), warnIfMissed: false);
      await settleEvolution(tester);
      expect(_deck(tester).order.toSet(), hasLength(6));
      expect(tester.takeException(), isNull);
    });
  });

  group('o mês', () {
    testWidgets('as setas andam e param nas pontas', (tester) async {
      await pumpEvolution(tester);
      expect(evolutionKey('month-after'), findsNothing);
      await tapEvolution(tester, 'month-before');
      expect(_text(tester, 'overall'), '6,6');
      expect(_front(tester), 'levantamento');
      expect(evolutionKey('month-after'), findsOneWidget);
    });

    testWidgets('o painel escolhe o mês, e a primeira não compara', (
      tester,
    ) async {
      await pumpEvolution(tester);
      await tapEvolution(tester, 'month-pick');
      await tapEvolution(tester, 'month-2026-07');
      expect(evolutionKey('months'), findsNothing);
      expect(_text(tester, 'overall'), '4,9');
      expect(_text(tester, 'overall-delta'), 'Primeira');
      expect(evolutionKey('month-before'), findsNothing);
    });

    testWidgets('mais de seis meses: o painel abre nos recentes', (
      tester,
    ) async {
      await pumpEvolution(
        tester,
        evaluations: [
          for (var m = 12; m >= 1; m--)
            evaluation(
              '2026-${'$m'.padLeft(2, '0')}',
              List.filled(6, m / 2),
              m / 2,
            ),
        ],
      );
      await tapEvolution(tester, 'month-pick');
      final panel = tester.getRect(evolutionKey('months'));
      final last = tester.getRect(evolutionKey('month-2026-12'));
      expect(last.right, closeTo(panel.right, 2));
      expect(tester.takeException(), isNull);
    });

    testWidgets('arrastar a avaliação troca o mês', (tester) async {
      await pumpEvolution(tester);
      await tester.drag(evolutionKey('overall'), const Offset(160, 0));
      await settleEvolution(tester);
      expect(_text(tester, 'month'), 'Nov');
      await tester.drag(evolutionKey('overall'), const Offset(-160, 0));
      await settleEvolution(tester);
      expect(_text(tester, 'month'), 'Dez');
    });

    testWidgets('uma avaliação só: sem setas nem painel', (tester) async {
      await pumpEvolution(tester, evaluations: [december]);
      expect(evolutionKey('month-pick'), findsNothing);
      expect(find.text('primeira avaliação'), findsWidgets);
    });

    testWidgets('dois professores no mês: notas não se misturam', (
      tester,
    ) async {
      await pumpEvolution(
        tester,
        evaluations: [december, footvolley, ...sixMonths.skip(1)],
      );
      expect(_text(tester, 'overall'), '6,9');
      await tapEvolution(tester, 'group-Rafael Costa|footvolley');
      expect(_text(tester, 'overall'), '5,8');
      expect(_text(tester, 'overall-delta'), 'Primeira');
      expect(_front(tester), 'saque');
      expect(_deck(tester).order, contains('posicionamento'));
    });
  });

  group('os painéis', () {
    testWidgets('o comentário abre inteiro, e um foco traz a carta', (
      tester,
    ) async {
      await pumpEvolution(tester);
      await tapEvolution(tester, 'comment-open');
      expect(find.text(december.comment), findsOneWidget);
      expect(_text(tester, 'level'), 'Intermediário');
      await tapEvolution(tester, 'focus-1');
      expect(evolutionKey('comment'), findsNothing);
      expect(_front(tester), 'levantamento');
    });

    testWidgets('a carta sem nota abre o comentário', (tester) async {
      await pumpEvolution(tester);
      await tapEvolution(tester, 'edge-focus-2');
      expect(find.text('Foco geral, sem nota'), findsOneWidget);
      await tapEvolution(tester, 'toggle');
      expect(evolutionKey('comment'), findsOneWidget);
    });

    testWidgets('sem comentário, foco nem nível', (tester) async {
      await pumpEvolution(
        tester,
        evaluations: [
          evaluation('2026-12', const [5, 5, 5, 5, 5, 5], 5),
        ],
      );
      await tapEvolution(tester, 'comment-open');
      expect(find.text('Foco do próximo mês'), findsNothing);
      expect(evolutionKey('level'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('voltar do sistema fecha o painel antes de sair', (
      tester,
    ) async {
      final router = await pumpEvolution(tester);
      await tapEvolution(tester, 'frequency-open');
      expect(evolutionKey('frequency'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await settleEvolution(tester);
      expect(evolutionKey('frequency'), findsNothing);
      expect(router.state.uri.path, AppRoutes.athleteTrainingEvolution);
    });

    testWidgets('voltar do sistema recolhe a carta aberta', (tester) async {
      await pumpEvolution(tester);
      await tapEvolution(tester, 'toggle');
      await tester.binding.handlePopRoute();
      await settleEvolution(tester);
      expect(_deck(tester).isOpen, isFalse);
    });

    testWidgets('em outra aba, o painel daqui não segura o voltar', (
      tester,
    ) async {
      final router = await pumpEvolution(tester);
      await tapEvolution(tester, 'frequency-open');
      router.go(AppRoutes.athleteTrainings);
      await settleEvolution(tester);
      await tester.binding.handlePopRoute();
      router.go(AppRoutes.athleteTrainingEvolution);
      await settleEvolution(tester);
      expect(evolutionKey('frequency'), findsOneWidget);
    });

    testWidgets('tocar fora fecha', (tester) async {
      await pumpEvolution(tester);
      await tapEvolution(tester, 'frequency-open');
      await tester.tapAt(const Offset(200, 130));
      await settleEvolution(tester);
      expect(evolutionKey('frequency'), findsNothing);
    });

    testWidgets('a seta do alto leva à aba Treinos', (tester) async {
      final router = await pumpEvolution(tester);
      await tester.tap(find.bySemanticsLabel('Voltar'));
      await settleEvolution(tester);
      expect(router.state.uri.path, AppRoutes.athleteTrainings);
    });
  });

  group('a frequência', () {
    testWidgets('segue o mês da pilha', (tester) async {
      await pumpEvolution(tester);
      expect(_text(tester, 'presence'), '88%');
      expect(find.text('6 treinos seguidos'), findsOneWidget);
      expect(find.text('recorde 14'), findsOneWidget);
      await tapEvolution(tester, 'month-before');
      expect(_text(tester, 'presence'), '—');
      await tapEvolution(tester, 'month-before');
      expect(_text(tester, 'presence'), '93%');
    });

    testWidgets('recorde longo: barra contínua, sem parecer cheia', (
      tester,
    ) async {
      String day(int m, int d) =>
          '2026-${'$m'.padLeft(2, '0')}-${'$d'.padLeft(2, '0')}';
      await pumpEvolution(
        tester,
        history: Future.value([
          for (var d = 1; d <= 30; d++) trainingClass(day(11, d), 'present'),
          trainingClass(day(12, 1), 'absent'),
          for (var d = 2; d <= 16; d++) trainingClass(day(12, d), 'present'),
        ]),
      );
      await tapEvolution(tester, 'frequency-open');
      final bar = tester.widget<FractionallySizedBox>(
        evolutionKey('streak-progress'),
      );
      expect(bar.widthFactor, 0.5);
      expect(tester.takeException(), isNull);
    });

    testWidgets('carregando, a pilha já aparece', (tester) async {
      final history = Completer<List<ClassAgendaEntry>>();
      await pumpEvolution(tester, history: history.future);
      const loading = Key('training-frequency-loading');
      expect(find.byKey(loading), findsOneWidget);
      expect(_front(tester), 'bloqueio');
      history.complete(const []);
      await settleEvolution(tester);
      expect(find.byKey(loading), findsNothing);
      expect(find.text('0 treinos seguidos'), findsOneWidget);
    });
  });

  group('sem a pilha', () {
    testWidgets('nenhuma avaliação: o aviso e a frequência', (tester) async {
      await pumpEvolution(tester, evaluations: const []);
      expect(find.byKey(const Key('training-evolution-empty')), findsOneWidget);
      expect(evolutionKey('frequency'), findsOneWidget);
      expect(find.text('Dezembro'), findsOneWidget);
    });

    testWidgets('erro: tentar de novo carrega', (tester) async {
      var calls = 0;
      await pumpEvolution(
        tester,
        stream: () =>
            calls++ == 0 ? Stream.error('x') : Stream.value(sixMonths),
      );
      expect(evolutionKey('frequency'), findsOneWidget);
      await tapEvolution(tester, 'retry');
      expect(_text(tester, 'overall'), '6,9');
    });

    testWidgets('carregando', (tester) async {
      await pumpEvolution(tester, stream: () => const Stream.empty());
      // Um stream que acaba sem valor não é uma lista vazia.
      expect(find.byKey(const Key('training-evolution-empty')), findsNothing);
    });
  });

  testWidgets('avaliação que chega ao vivo não desfaz a escolha', (
    tester,
  ) async {
    final live = StreamController<List<ProfessorEvaluation>>();
    addTearDown(live.close);
    await pumpEvolution(tester, stream: () => live.stream);
    live.add(sixMonths.skip(1).toList());
    await settleEvolution(tester);
    await tapEvolution(tester, 'edge-ataque');
    await tapEvolution(tester, 'month-before');
    expect(_text(tester, 'month'), 'Out');
    live.add(sixMonths);
    await settleEvolution(tester);
    expect(_text(tester, 'month'), 'Out');
    expect(tester.takeException(), isNull);
  });

  testWidgets('mês novo ao vivo, sem escolha: a pilha recomeça nele', (
    tester,
  ) async {
    final live = StreamController<List<ProfessorEvaluation>>();
    addTearDown(live.close);
    await pumpEvolution(tester, stream: () => live.stream);
    live.add(sixMonths.skip(1).toList());
    await settleEvolution(tester);
    await tapEvolution(tester, 'edge-ataque');
    live.add(sixMonths);
    await settleEvolution(tester);
    expect(_text(tester, 'month'), 'Dez');
    expect(_front(tester), 'bloqueio');
  });

  testWidgets('mês novo ao vivo não troca o que está sendo lido', (
    tester,
  ) async {
    final live = StreamController<List<ProfessorEvaluation>>();
    addTearDown(live.close);
    await pumpEvolution(tester, stream: () => live.stream);
    live.add(sixMonths.skip(1).toList());
    await settleEvolution(tester);
    await tapEvolution(tester, 'toggle');
    live.add(sixMonths);
    await settleEvolution(tester);
    expect(_text(tester, 'month'), 'Nov');
    expect(_deck(tester).isOpen, isTrue);
    expect(evolutionKey('month-after'), findsOneWidget);
  });

  testWidgets('avaliação editada: carta sem nota na frente não fica aberta', (
    tester,
  ) async {
    final live = StreamController<List<ProfessorEvaluation>>();
    addTearDown(live.close);
    await pumpEvolution(tester, stream: () => live.stream);
    ProfessorEvaluation month(List<String> focus) =>
        evaluation('2026-12', const [6, 6, 6, 6, 6, 6], 6, focus: focus);
    live.add([month(const [])]);
    await settleEvolution(tester);
    await tapEvolution(tester, 'toggle');
    expect(_deck(tester).isOpen, isTrue);
    live.add([
      month(const ['Constância nos pontos longos']),
    ]);
    await settleEvolution(tester);
    expect(_front(tester), 'focus-0');
    expect(_deck(tester).isOpen, isFalse);
  });

  testWidgets('trocar de carta vibra de leve', (tester) async {
    final haptics = <Object?>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') haptics.add(call.arguments);
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    await pumpEvolution(tester);
    await tapEvolution(tester, 'next');
    expect(haptics, ['HapticFeedbackType.selectionClick']);
  });

  group('cabe', () {
    final full = [
      evaluation(
        '2026-12',
        List.filled(6, 10),
        10,
        sport: 'beachTennis',
        comment: List.filled(12, december.comment).join(' '),
        focus: const [
          'Posicionamento defensivo e comunicação com a dupla no rali',
          'Constância e controle emocional nos pontos longos do jogo',
          'Forehand cruzado com mais altura e profundidade na rede toda',
        ],
        level: 'intermediario',
      ),
      for (var m = 11; m >= 7; m--)
        evaluation(
          '2026-${'$m'.padLeft(2, '0')}',
          List.filled(6, 0.5 * m),
          0.5 * m,
          sport: 'beachTennis',
        ),
    ];
    for (final (name, size, scale) in [
      ('320 com fonte 1,3', const Size(320, 568), 1.3),
      ('celular com fonte 2', evolutionPhone, 2.0),
      ('SE', const Size(375, 667), 1.0),
      ('deitado', const Size(844, 390), 1.0),
      ('tablet', const Size(1024, 1366), 1.0),
    ]) {
      testWidgets(name, (tester) async {
        await pumpEvolution(
          tester,
          evaluations: full,
          size: size,
          textScale: scale,
        );
        expect(tester.takeException(), isNull);
        await tapEvolution(tester, 'comment-open');
        expect(tester.takeException(), isNull);
        await tester.binding.handlePopRoute();
        await settleEvolution(tester);
        await tapEvolution(tester, 'next');
        await tapEvolution(tester, 'toggle');
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('na tela que rola, o dedo na vertical rola a página', (
      tester,
    ) async {
      await pumpEvolution(tester, size: const Size(375, 667));
      final before = tester.getTopLeft(evolutionKey('front')).dy;
      await _fling(tester, const Offset(0, -120));
      expect(_front(tester), 'bloqueio');
      expect(tester.getTopLeft(evolutionKey('front')).dy, lessThan(before));
      await _fling(tester, const Offset(-160, 0));
      expect(_front(tester), 'levantamento');
    });

    testWidgets('quatro fundamentos, no tema claro', (tester) async {
      await pumpEvolution(
        tester,
        brightness: Brightness.light,
        evaluations: [
          evaluation('2026-12', const [6, 7, 5, 6], 6, sport: 'other'),
        ],
      );
      expect(_deck(tester).order, hasLength(4));
      await tapEvolution(tester, 'toggle');
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('mais de seis notas: a primeira visível ainda compara', (
    tester,
  ) async {
    await pumpEvolution(
      tester,
      evaluations: [
        for (var m = 12; m >= 5; m--)
          evaluation(
            '2026-${'$m'.padLeft(2, '0')}',
            List.filled(6, m / 2),
            m / 2,
          ),
      ],
    );
    await tapEvolution(tester, 'toggle');
    await tapEvolution(tester, 'step-2026-07');
    expect(find.text('primeira nota'), findsNothing);
    expect(find.text('desde jun'), findsOneWidget);
  });
}
