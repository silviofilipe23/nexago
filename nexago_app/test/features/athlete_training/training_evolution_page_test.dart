import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/core/time/nexago_event_timezone.dart';
import 'package:nexago_app/features/athlete/domain/agenda/athlete_agenda_providers.dart';
import 'package:nexago_app/features/athlete/domain/agenda/class_agenda_entry.dart';
import 'package:nexago_app/features/athlete_training/application/athlete_training_providers.dart';
import 'package:nexago_app/features/athlete_training/presentation/athlete_training_routes.dart';
import 'package:nexago_app/features/athlete_training/presentation/widgets/evolution/evolution_radar.dart';
import 'package:nexago_app/features/messages/application/messages_providers.dart';
import 'package:nexago_app/features/professor_links/application/professor_links_providers.dart';
import 'package:nexago_app/features/professor_mode/application/professor_availability_providers.dart';
import 'package:nexago_app/features/professor_mode/application/professor_evaluations_providers.dart';
import 'package:nexago_app/features/professor_mode/application/professor_lesson_plans_providers.dart';
import 'package:nexago_app/features/professor_mode/domain/professor_evaluations.dart';

// Qua 21/10/2026 12:00 em São Paulo.
final _now = DateTime.utc(2026, 10, 21, 15);

ClassAgendaEntry _class(String date, String mark) => ClassAgendaEntry(
      sessionId: date,
      arenaId: 'a1',
      arenaName: 'Arena CFC',
      classId: 'c1',
      className: 'Intermediário B',
      teacherName: 'Camila Duarte',
      courtName: 'Quadra 2',
      date: date,
      startTime: '19:00',
      endTime: '20:00',
      startAt: null,
      status: 'scheduled',
      role: 'student',
      kind: 'regular',
      myMark: mark,
    );

/// Notas na ordem dos eixos do esporte.
ProfessorEvaluation _evaluation(
  String period,
  double overall,
  List<double> scores, {
  List<double>? previous,
  double? previousOverall,
  String sport = 'beachVolleyball',
  String professor = 'Camila Duarte',
  String comment = '',
  List<String> focus = const [],
  String? level,
}) {
  Map<String, double> map(List<double> v) => {
        for (final (i, f) in evaluationFundamentals(sport).indexed)
          f.$1: v[i],
      };
  return ProfessorEvaluation(
    id: '${professor}_$period',
    professorUid: professor,
    professorName: professor,
    athleteId: 'me',
    period: period,
    sport: sport,
    scores: map(scores),
    previousScores: previous == null ? null : map(previous),
    overall: overall,
    previousOverall: previousOverall,
    comment: comment,
    focus: focus,
    suggestedLevel: level,
    status: ProfessorEvaluationStatus.sent,
  );
}

const _sepScores = [7.0, 6.5, 6.0, 7.5, 6.0, 6.5];

// Mais recente primeiro, como o provider entrega.
final _two = [
  _evaluation(
    '2026-10',
    6.9,
    const [7.5, 6.5, 7, 8, 5.5, 7],
    previous: _sepScores,
    previousOverall: 6.6,
    comment: 'O bloqueio caiu um pouco.',
    focus: const ['Tempo de salto no bloqueio', 'Levantamento de costas'],
    level: 'intermediario',
  ),
  _evaluation('2026-09', 6.6, _sepScores, comment: 'Bom começo.'),
];

Future<void> _pump(
  WidgetTester tester, {
  List<ProfessorEvaluation> evaluations = const [],
  Stream<List<ProfessorEvaluation>> Function()? stream,
  Future<List<ClassAgendaEntry>>? history,
  Size size = const Size(400, 1800),
  double textScale = 1,
  bool light = false,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final router = GoRouter(
    initialLocation: AppRoutes.athleteTrainingEvolution,
    routes: athleteTrainingRoutes(),
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        professorLinksUidProvider.overrideWithValue('me'),
        professorLinksClockProvider.overrideWithValue(() => _now),
        myClassAgendaProvider.overrideWith((ref) async => const []),
        athleteTrainingClassHistoryProvider.overrideWith(
          (ref) =>
              history ??
              Future.value([
                _class('2026-09-08', 'present'),
                _class('2026-09-15', 'absent'),
                _class('2026-10-06', 'present'),
              ]),
        ),
        athletePrivateLessonsProvider
            .overrideWith((ref) => Stream.value(const [])),
        athleteLessonPlanViewsProvider
            .overrideWith((ref) => Stream.value(const [])),
        receivedEvaluationsProvider.overrideWith(
          (ref) => stream?.call() ?? Stream.value(evaluations),
        ),
        myProfessorsProvider.overrideWith((ref) async => const []),
        myClassChargesProvider.overrideWith((ref) async => const []),
        unreadMessagesCountProvider.overrideWith((ref) => 0),
      ],
      child: MaterialApp.router(
        theme: light ? AppTheme.light : AppTheme.dark,
        routerConfig: router,
      ),
    ),
  );
  await _settle(tester);
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 60));
  }
}

String _text(WidgetTester tester, String key) {
  final text = tester.widget<Text>(find.byKey(Key(key)));
  return text.data ?? text.textSpan!.toPlainText();
}

EvolutionRadar _radar(WidgetTester tester) =>
    tester.widget(find.byKey(const Key('evolution-radar')));

void main() {
  setUpAll(() async {
    await initializeNexagoEventTimezone();
  });

  group('T8 · evolução', () {
    testWidgets('abre na avaliação mais recente', (tester) async {
      final semantics = tester.ensureSemantics();
      await _pump(tester, evaluations: _two);

      expect(find.text('VÔLEI DE PRAIA · CAMILA DUARTE'), findsOneWidget);
      expect(_text(tester, 'evolution-overall'), '6,9');
      expect(_text(tester, 'evolution-overall-delta'), '+0,3 vs. set');
      expect(_radar(tester).shape.values, [7.5, 6.5, 7, 8, 5.5, 7]);
      expect(_radar(tester).shape.previous, _sepScores);
      expect(find.text('Setembro'), findsOneWidget);
      expect(find.text('ESCALA 2–10'), findsOneWidget);
      expect(
        find.bySemanticsLabel('Bloqueio, nota 5,5, caiu 0,5'),
        findsOneWidget,
      );
      expect(find.text('Comentário de outubro'), findsOneWidget);
      expect(find.text('O bloqueio caiu um pouco.'), findsOneWidget);
      expect(find.text('Levantamento de costas'), findsOneWidget);
      expect(find.byKey(const Key('evolution-level')), findsOneWidget);
      for (final f in evaluationFundamentals('beachVolleyball')) {
        final size = tester.getSize(find.byKey(Key('evolution-chip-${f.$1}')));
        expect(size.height, greaterThanOrEqualTo(44));
        expect(size.width, greaterThanOrEqualTo(44));
      }
      semantics.dispose();
    });

    testWidgets('outra pílula troca notas, comentário e presença',
        (tester) async {
      await _pump(tester, evaluations: _two);
      // 1 de 1 em outubro; a falta de setembro zerou a sequência.
      expect(_text(tester, 'evolution-presence'), '100%');
      expect(find.text('1 de 1 aula'), findsOneWidget);
      expect(find.text('1 treino seguido'), findsOneWidget);
      expect(find.text('recorde 1'), findsOneWidget);

      await tester
          .tap(find.byKey(const Key('evolution-pill-Camila Duarte_2026-09')));
      await _settle(tester);
      expect(_text(tester, 'evolution-overall'), '6,6');
      expect(find.byKey(const Key('evolution-overall-delta')), findsNothing);
      expect(_radar(tester).shape.previous, isNull);
      expect(find.text('Agosto'), findsNothing);
      expect(find.text('Bom começo.'), findsOneWidget);
      expect(find.text('O bloqueio caiu um pouco.'), findsNothing);
      expect(find.byKey(const Key('evolution-level')), findsNothing);
      expect(_text(tester, 'evolution-presence'), '50%');
      expect(find.text('1 de 2 aulas'), findsOneWidget);
    });

    testWidgets('arrastar pela fileira troca a seleção com vibração',
        (tester) async {
      final haptics = <Object?>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'HapticFeedback.vibrate') {
            haptics.add(call.arguments);
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null),
      );
      await _pump(tester, evaluations: _two);
      await tester.timedDrag(
        find.byKey(const Key('evolution-pill-Camila Duarte_2026-10')),
        const Offset(-120, 0),
        const Duration(milliseconds: 300),
      );
      await _settle(tester);
      expect(_text(tester, 'evolution-overall'), '6,6');
      expect(haptics, ['HapticFeedbackType.selectionClick']);
    });

    testWidgets('mais avaliações do que cabem: rola e abre no fim',
        (tester) async {
      await _pump(
        tester,
        evaluations: [
          for (var m = 10; m >= 1; m--)
            _evaluation('2026-${'$m'.padLeft(2, '0')}', m.toDouble(),
                _sepScores),
        ],
      );
      expect(find.byKey(const Key('evolution-selector-scroll')),
          findsOneWidget);
      const last = Key('evolution-pill-Camila Duarte_2026-10');
      const first = Key('evolution-pill-Camila Duarte_2026-01');
      expect(tester.getRect(find.byKey(last)).right, lessThanOrEqualTo(380));
      expect(tester.getRect(find.byKey(first)).left, lessThan(0));

      await tester.drag(find.byKey(last), const Offset(400, 0));
      await _settle(tester);
      // Rolar não seleciona.
      expect(_text(tester, 'evolution-overall'), '10,0');
      await tester.tap(find.byKey(first));
      await _settle(tester);
      expect(_text(tester, 'evolution-overall'), '1,0');
      // Janeiro está fora dos 6 meses de aulas.
      expect(_text(tester, 'evolution-presence'), '—');
    });

    testWidgets('dois professores no mesmo mês: o cabeçalho diz de quem é',
        (tester) async {
      await _pump(tester, evaluations: [
        _two.first,
        _evaluation('2026-10', 5, const [5, 5, 5, 5, 5, 5],
            sport: 'beachTennis', professor: 'Paula Viana'),
      ]);
      expect(find.text('Out'), findsNWidgets(2));
      await tester
          .tap(find.byKey(const Key('evolution-pill-Paula Viana_2026-10')));
      await _settle(tester);
      expect(find.text('BEACH TENNIS · PAULA VIANA'), findsOneWidget);
      expect(
          find.byKey(const Key('evolution-chip-forehand')), findsOneWidget);
    });

    testWidgets('chip abre a folha do fundamento', (tester) async {
      await _pump(tester, evaluations: _two);
      await tester.tap(find.byKey(const Key('evolution-chip-bloqueio')));
      await _settle(tester);
      expect(find.byKey(const Key('evolution-sheet')), findsOneWidget);
      expect(_text(tester, 'evolution-sheet-title'), 'Bloqueio');
      expect(_text(tester, 'evolution-sheet-score'), '5,5');
      expect(_text(tester, 'evolution-sheet-delta'),
          '▼ \u22120,5 vs. setembro');
      expect(find.byKey(const Key('evolution-sheet-chart')), findsOneWidget);
      final focus = find.byKey(const Key('evolution-sheet-focus'));
      expect(
        find.descendant(
          of: focus,
          matching: find.text('Tempo de salto no bloqueio'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: focus,
          matching: find.text('Levantamento de costas'),
        ),
        findsNothing,
      );
      expect(_radar(tester).highlighted, 4);

      await tester.tapAt(const Offset(200, 5));
      await _settle(tester);
      expect(find.byKey(const Key('evolution-sheet')), findsNothing);
      expect(_radar(tester).highlighted, isNull);
    });

    testWidgets('folha com um ponto só e sem foco esconde os blocos',
        (tester) async {
      await _pump(tester, evaluations: [_two.last]);
      await tester.tap(find.byKey(const Key('evolution-chip-saque')));
      await _settle(tester);
      expect(_text(tester, 'evolution-sheet-title'), 'Saque');
      expect(find.byKey(const Key('evolution-sheet-delta')), findsNothing);
      expect(find.byKey(const Key('evolution-sheet-chart')), findsNothing);
      expect(find.byKey(const Key('evolution-sheet-focus')), findsNothing);
    });

    testWidgets('sem avaliação: vazio e a frequência', (tester) async {
      await _pump(tester);
      expect(find.byKey(const Key('training-evolution-empty')), findsOneWidget);
      expect(find.byKey(const Key('evolution-radar')), findsNothing);
      expect(find.byKey(const Key('training-frequency-chart')), findsOneWidget);
      expect(_text(tester, 'evolution-presence'), '100%');
      expect(find.textContaining('zera a sequência'), findsOneWidget);
    });

    testWidgets('erro nas avaliações: tentar de novo e a frequência',
        (tester) async {
      var calls = 0;
      await _pump(
        tester,
        stream: () => calls++ == 0 ? Stream.error('x') : Stream.value(_two),
      );
      expect(find.byKey(const Key('training-frequency-chart')), findsOneWidget);
      await tester.tap(find.textContaining('Não foi possível carregar suas'));
      await _settle(tester);
      expect(_text(tester, 'evolution-overall'), '6,9');
    });

    testWidgets('histórico carregando: a faixa não muda de altura',
        (tester) async {
      final history = Completer<List<ClassAgendaEntry>>();
      await _pump(tester, evaluations: _two, history: history.future);
      final loading = find.byKey(const Key('training-frequency-loading'));
      expect(find.byKey(const Key('evolution-radar')), findsOneWidget);
      final height = tester.getSize(loading).height;
      history.complete(const []);
      await _settle(tester);
      expect(loading, findsNothing);
      expect(
        tester.getSize(find.byKey(const Key('training-frequency-chart'))).height,
        height,
      );
    });

    testWidgets('recorde acima de 12: barra contínua, sem parecer cheia',
        (tester) async {
      String day(int d) => '2026-09-${'$d'.padLeft(2, '0')}';
      await _pump(
        tester,
        history: Future.value([
          for (var d = 1; d <= 20; d++) _class(day(d), 'present'),
          _class(day(21), 'absent'),
          for (var d = 1; d <= 12; d++)
            _class('2026-10-${'$d'.padLeft(2, '0')}', 'present'),
          // Ainda vai acontecer: não entra na presença do mês.
          _class('2026-10-28', ''),
        ]),
      );
      expect(find.text('12 treinos seguidos'), findsOneWidget);
      expect(find.text('recorde 20'), findsOneWidget);
      expect(find.text('12 de 12 aulas'), findsOneWidget);
      final bar = find.byKey(const Key('evolution-streak-progress'));
      expect(tester.widget<FractionallySizedBox>(bar).widthFactor, 0.6);
      final fill = find.descendant(of: bar, matching: find.byType(DecoratedBox));
      final track = find
          .ancestor(of: bar, matching: find.byType(Stack))
          .first;
      expect(tester.getSize(fill).width,
          closeTo(tester.getSize(track).width * 0.6, 0.1));
      expect(tester.getTopLeft(fill), tester.getTopLeft(track));
    });

    testWidgets('esporte com 4 fundamentos', (tester) async {
      await _pump(tester, evaluations: [
        _evaluation('2026-10', 6, const [6, 7, 5, 6],
            sport: 'other', previous: const [6, 6, 6, 6], previousOverall: 6),
      ]);
      expect(_radar(tester).shape.values, hasLength(4));
      expect(_text(tester, 'evolution-overall-delta'), 'igual a set');
      expect(find.byKey(const Key('evolution-chip-mental')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    for (final sport in ['beachVolleyball', 'beachTennis', 'other']) {
      testWidgets('320 px com fonte 1.3 cabe ($sport)', (tester) async {
        final n = evaluationFundamentals(sport).length;
        await _pump(
          tester,
          size: const Size(320, 1800),
          textScale: 1.3,
          evaluations: [
            for (var m = 10; m >= 5; m--)
              _evaluation(
                '2026-${'$m'.padLeft(2, '0')}',
                10,
                List.filled(n, 10),
                previous: List.filled(n, 9),
                previousOverall: 9,
                sport: sport,
                comment: 'Boa evolução no mês.',
                focus: const ['Saque'],
              ),
          ],
        );
        expect(tester.takeException(), isNull);
        final first = evaluationFundamentals(sport).first.$1;
        await tester.tap(find.byKey(Key('evolution-chip-$first')));
        await _settle(tester);
        expect(find.byKey(const Key('evolution-sheet')), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('tema claro', (tester) async {
      await _pump(tester, evaluations: _two, light: true);
      expect(find.byKey(const Key('evolution-radar')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('animação reduzida: troca sem interpolar', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
          tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await _pump(tester, evaluations: _two);
      final tween = find.descendant(
        of: find.byKey(const Key('evolution-radar')),
        matching: find.byType(TweenAnimationBuilder<EvolutionRadarShape>),
      );
      expect(
        tester
            .widget<TweenAnimationBuilder<EvolutionRadarShape>>(tween)
            .duration,
        Duration.zero,
      );
      await tester.tap(find.byKey(const Key('evolution-chip-saque')));
      await _settle(tester);
      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('evolution-sheet')), findsOneWidget);
    });
  });
}
