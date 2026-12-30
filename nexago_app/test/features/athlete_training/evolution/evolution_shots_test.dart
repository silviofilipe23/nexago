import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/athlete/domain/agenda/class_agenda_entry.dart';
import 'package:nexago_app/features/professor_mode/domain/professor_evaluations.dart';

import 'evolution_fixtures.dart';
import 'evolution_test_support.dart';

/// Só gera imagem, para comparar com o desenho a olho:
///
/// `EVOLUTION_SHOTS=/caminho flutter test <este arquivo>`
void main() {
  setUpAll(setUpEvolutionTests);

  void shot(
    String name, {
    List<ProfessorEvaluation>? evaluations,
    Stream<List<ProfessorEvaluation>> Function()? stream,
    Future<List<ClassAgendaEntry>>? history,
    Size size = evolutionPhone,
    EdgeInsets safeArea = evolutionPhoneSafe,
    Brightness brightness = Brightness.dark,
    double textScale = 1,
    bool still = true,
    Future<void> Function(WidgetTester)? steps,
  }) => testWidgets(name, skip: evolutionShotsDir == null, (tester) async {
    // O teste desenha sombra como mancha dura; aqui interessa a de verdade.
    debugDisableShadows = false;
    await pumpEvolution(
      tester,
      evaluations: evaluations,
      stream: stream,
      history: history,
      size: size,
      safeArea: safeArea,
      brightness: brightness,
      textScale: textScale,
      still: still,
    );
    await steps?.call(tester);
    await saveEvolutionShot(tester, name);
    debugDisableShadows = true;
    expect(tester.takeException(), isNull);
  });

  Future<void> tap(WidgetTester tester, String id) => tapEvolution(tester, id);
  final long = [
    evaluation(
      '2026-12',
      const [10, 10, 9.5, 10, 9, 10],
      9.8,
      comment: List.filled(12, december.comment).join(' '),
      focus: const [
        'Posicionamento defensivo e comunicação com a dupla no rali',
        'Bloqueio, ataque e saque com mais variação de direção e força',
      ],
      level: 'avancado',
    ),
    ...sixMonths.skip(1),
  ];

  shot('abrir');
  shot('abrir-claro', brightness: Brightness.light);
  shot('detalhe', steps: (t) => tap(t, 'toggle'));
  shot(
    'detalhe-outubro',
    steps: (t) async {
      await tap(t, 'edge-levantamento');
      await tap(t, 'toggle');
      await tap(t, 'step-2026-11');
    },
  );
  shot('comentario', steps: (t) => tap(t, 'comment-open'));
  shot(
    'comentario-claro',
    brightness: Brightness.light,
    steps: (t) => tap(t, 'comment-open'),
  );
  shot(
    'comentario-longo',
    evaluations: long,
    steps: (t) => tap(t, 'comment-open'),
  );
  shot('longo', evaluations: long);
  shot('longo-aberto', evaluations: long, steps: (t) => tap(t, 'toggle'));
  shot('dez', evaluations: long, steps: (t) => tap(t, 'edge-saque'));
  shot(
    'dez-aberto',
    evaluations: long,
    steps: (t) async {
      await tap(t, 'edge-saque');
      await tap(t, 'toggle');
    },
  );
  shot('meses', steps: (t) => tap(t, 'month-pick'));
  shot('frequencia', steps: (t) => tap(t, 'frequency-open'));
  shot('solta', steps: (t) => tap(t, 'edge-focus-2'));
  shot('subiu', steps: (t) => tap(t, 'edge-ataque'));
  shot('igual', steps: (t) => tap(t, 'edge-recepcao'));
  shot('outubro', steps: (t) => tap(t, 'month-before'));
  shot('primeira', evaluations: [december]);
  shot('dois', evaluations: [december, footvolley, ...sixMonths.skip(1)]);
  shot('vazio', evaluations: const []);
  shot('vazio-claro', evaluations: const [], brightness: Brightness.light);
  shot('erro', stream: () => Stream.error('x'));
  shot('carregando', stream: () => const Stream.empty());
  shot(
    'se',
    size: const Size(375, 667),
    safeArea: const EdgeInsets.only(top: 20),
  );
  shot(
    '320',
    size: const Size(320, 568),
    safeArea: const EdgeInsets.only(top: 20),
  );
  shot('fonte-grande', textScale: 1.6);
  shot(
    'fonte-grande-comentario',
    textScale: 1.6,
    steps: (t) => tap(t, 'comment-open'),
  );
  shot(
    'grande',
    size: const Size(440, 956),
    safeArea: const EdgeInsets.only(top: 62, bottom: 34),
  );
  shot(
    'ipad',
    size: const Size(1024, 1366),
    safeArea: const EdgeInsets.only(top: 24, bottom: 20),
  );
  shot(
    'deitado',
    size: const Size(844, 390),
    safeArea: const EdgeInsets.only(bottom: 21),
  );
  shot(
    'arrastando',
    still: false,
    steps: (t) async {
      final finger = await t.startGesture(t.getCenter(evolutionKey('front')));
      await finger.moveBy(const Offset(40, -10));
      await finger.moveBy(const Offset(60, -30));
      await t.pump();
      addTearDown(finger.removePointer);
    },
  );
  shot(
    'trazendo',
    still: false,
    steps: (t) async {
      await t.tap(evolutionKey('edge-saque'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 90));
    },
  );
  shot(
    'distribuindo',
    still: false,
    steps: (t) async {
      await t.tap(evolutionKey('month-before'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 90));
    },
  );
}
