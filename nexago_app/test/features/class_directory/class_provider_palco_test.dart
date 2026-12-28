import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/features/class_directory/domain/class_directory.dart';
import 'package:nexago_app/features/class_directory/domain/class_directory_logic.dart';
import 'package:nexago_app/features/class_directory/infrastructure/class_directory_repository.dart'
    show ClassDirectoryException;
import 'package:nexago_app/features/class_directory/presentation/widgets/imersiva/class_look.dart';
import 'package:nexago_app/features/class_directory/presentation/widgets/palco/palco_class_card.dart';
import 'package:nexago_app/features/class_directory/presentation/widgets/palco/palco_day_pager.dart';
import 'package:nexago_app/features/class_directory/presentation/widgets/palco/palco_day_rail.dart';
import 'package:nexago_app/features/class_directory/presentation/widgets/palco/palco_dock_bar.dart';
import 'package:nexago_app/features/class_directory/presentation/widgets/palco/palco_plans.dart';
import 'package:nexago_app/features/class_directory/presentation/widgets/palco/palco_program_chips.dart';
import 'package:nexago_app/features/class_directory/presentation/widgets/palco/palco_sheet.dart';
import 'package:nexago_app/features/class_directory/presentation/widgets/palco/palco_sheet_header.dart';
import 'package:nexago_app/features/class_directory/presentation/widgets/palco/palco_stage.dart';

import 'class_provider_palco_test_support.dart';

/// O detalhe das aulas (arena H4 e CT H5) no desenho "Palco", com a página
/// inteira. Os gestos da casca estão em `class_provider_palco_sheet_test.dart`.
void main() {
  setUpAll(loadClassDirectoryFonts);

  Finder key(String value) => find.byKey(Key(value));
  Finder inDock(String text) =>
      find.descendant(of: find.byType(PalcoDockBar), matching: find.text(text));

  int dayOf(WidgetTester t) =>
      t.widget<PalcoDayRail>(find.byType(PalcoDayRail)).selected;
  String? selectedClass(WidgetTester t) => t
      .widgetList<PalcoClassCard>(find.byType(PalcoClassCard))
      .where((c) => c.selected)
      .map((c) => c.item.classId)
      .singleOrNull;

  /// Distância da folha ao encaixe do meio.
  double sheetAt(WidgetTester t) => palcoScroll(t).pixels;
  bool capsule(WidgetTester t) =>
      key('class-provider-capsule-badge').evaluate().isNotEmpty;

  Future<void> tap(WidgetTester t, Finder target) async {
    await t.tap(target);
    await settlePalco(t);
  }

  /// Endereços que a tela mandou abrir fora do app.
  List<String> captureLinks(WidgetTester t) {
    final opened = <String>[];
    const channel = MethodChannel('plugins.flutter.io/url_launcher');
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel,
        (call) async {
      if (call.method == 'launch') {
        opened.add((call.arguments as Map)['url'] as String);
      }
      return true;
    });
    addTearDown(
      () => t.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null),
    );
    return opened;
  }

  group('dia e turma', () {
    testWidgets('abre em hoje, com a turma do nível escolhida', (t) async {
      await pumpPalco(t);
      expect(dayOf(t), 1);
      expect(selectedClass(t), 't2');
      expect(find.text('9 vagas abertas'), findsOneWidget);
      expect(inDock('Vôlei Intermediário A'), findsOneWidget);
      expect(inDock('Agendar'), findsOneWidget);
      expect(sheetAt(t), 0);
    });

    testWidgets('tocar no dia troca as turmas; "Sem aula" não responde',
        (t) async {
      await pumpPalco(t, detail: palcoSul);
      await tap(t, key('class-day-3'));
      expect(dayOf(t), 3);
      expect(key('class-row-s3'), findsOneWidget);
      expect(key('class-row-s1'), findsNothing);
      await t.tap(key('class-day-4'), warnIfMissed: false);
      await settlePalco(t);
      expect(dayOf(t), 3);
    });

    testWidgets('deslizar as turmas troca o dia e a régua acompanha',
        (t) async {
      await pumpPalco(t);
      await t.drag(key('class-row-t2'), const Offset(-150, 0));
      await settlePalco(t);
      expect(dayOf(t), 2);
      expect(selectedClass(t), 't1');
      expect(sheetAt(t), 0);
      await t.drag(key('class-row-t1'), const Offset(150, 0));
      await settlePalco(t);
      expect(dayOf(t), 1);
    });

    testWidgets('sem nível no perfil, escolhe a primeira com vaga', (t) async {
      await pumpPalco(t, level: null);
      await tap(t, key('class-day-4'));
      expect(selectedClass(t), 't1');
    });

    testWidgets('trocar de dia com a folha rolada volta às turmas', (t) async {
      await pumpPalco(t);
      await tap(t, key('class-provider-plans-link'));
      final atPlans = sheetAt(t);
      await tap(t, key('class-day-4'));
      expect(sheetAt(t), lessThan(atPlans));
      final rail = t.getBottomLeft(find.byType(PalcoDayRail)).dy;
      final first = t.getTopLeft(key('class-row-t1')).dy;
      expect(first - rail, inInclusiveRange(0, 16));
    });
  });

  group('doca', () {
    testWidgets('"Agendar" abre o calendário na turma escolhida', (t) async {
      await pumpPalco(t);
      await tap(t, key('class-provider-contact'));
      expect(key('class-trial-booking'), findsOneWidget);
      expect(find.bySemanticsLabel('Agendar Seg 4 · 19:00'), findsOneWidget);
    });

    testWidgets('turma lotada pede a lista de espera pelo WhatsApp', (t) async {
      final opened = captureLinks(t);
      await pumpPalco(t);
      await tap(t, key('class-day-3'));
      expect(selectedClass(t), isNull);
      expect(inDock('Fale com a arena'), findsOneWidget);
      await tap(t, key('class-row-t3'));
      expect(inDock('Lista de espera'), findsOneWidget);
      await tap(t, key('class-provider-contact'));
      expect(opened.single, startsWith('https://wa.me/'));
      expect(Uri.decodeComponent(opened.single), contains('lista de espera'));
    });

    testWidgets('arena toda lotada e sem experimental', (t) async {
      await pumpPalco(t, detail: palcoSul);
      expect(find.text('Turmas lotadas'), findsOneWidget);
      expect(selectedClass(t), isNull);
      expect(inDock('Sem vaga na semana'), findsOneWidget);
      expect(inDock('Fale com a arena'), findsOneWidget);
      expect(key('class-provider-trial'), findsNothing);
      await tap(t, key('class-row-s1'));
      expect(selectedClass(t), 's1');
      expect(inDock('Lista de espera'), findsOneWidget);
    });

    testWidgets('sem telefone, o botão do WhatsApp desliga', (t) async {
      final opened = captureLinks(t);
      await pumpPalco(t, detail: palcoCfc(phone: null));
      await tap(t, key('class-day-3'));
      await t.tap(key('class-provider-contact'), warnIfMissed: false);
      await settlePalco(t);
      expect(opened, isEmpty);
      expect(key('class-provider-whatsapp'), findsNothing);
      // A experimental não depende do telefone.
      await tap(t, key('class-day-1'));
      await tap(t, key('class-provider-contact'));
      expect(key('class-trial-booking'), findsOneWidget);
    });
  });

  group('folha', () {
    testWidgets('sobe e desce; a cápsula aparece com ela cheia', (t) async {
      await pumpPalco(t);
      expect(capsule(t), isFalse);
      await t.drag(find.text('9 vagas abertas'), const Offset(0, -200));
      await settlePalco(t);
      expect(capsule(t), isTrue);
      expect(
        find.descendant(
          of: find.byType(PalcoStage),
          matching: find.text('9 vagas'),
        ),
        findsOneWidget,
      );
      expect(find.text('Vôlei de praia · Futevôlei'), findsNothing);
      await tap(t, key('class-provider-grab'));
      expect(sheetAt(t), 0);
      expect(capsule(t), isFalse);
    });

    testWidgets('"A PARTIR DE" abre a folha cheia nos planos', (t) async {
      await pumpPalco(t);
      await tap(t, key('class-provider-plans-link'));
      expect(capsule(t), isTrue);
      final rail = t.getBottomLeft(find.byType(PalcoDayRail)).dy;
      // 10 de respiro da régua e 14 até os planos.
      expect(
        t.getTopLeft(find.byType(PalcoPlans)).dy - rail,
        closeTo(24, 1),
      );
    });

    testWidgets('deslizar os planos não mexe na folha nem no dia', (t) async {
      await pumpPalco(t);
      await tap(t, key('class-provider-plans-link'));
      final before = sheetAt(t);
      final plans = t
          .state<ScrollableState>(
            find.descendant(
              of: find.byType(PalcoPlans),
              matching: find.byType(Scrollable),
            ),
          )
          .position;
      expect(plans.pixels, 0);
      await t.drag(find.text('Mensal 2×'), const Offset(-150, 0));
      await settlePalco(t);
      expect(plans.pixels, greaterThan(50));
      expect(sheetAt(t), before);
      expect(dayOf(t), 1);
    });

    for (final speed in [600.0, 1000.0, 2500.0]) {
      testWidgets('embalo a $speed: o toque logo depois de parar vale',
          (t) async {
        await pumpPalco(t);
        await tap(t, key('class-provider-grab'));
        final position = palcoScroll(t);
        final stop = position.pixels;
        position.jumpTo(stop + 100);
        await settlePalco(t);
        await t.flingFrom(const Offset(195, 480), const Offset(0, 80), speed);
        var frames = 0;
        while ((position.pixels - stop).abs() >= 0.5 && frames++ < 300) {
          await t.pump(const Duration(milliseconds: 16));
        }
        expect(position.pixels, closeTo(stop, 0.5));
        await t.pump(const Duration(milliseconds: 200));
        await tap(t, key('class-day-4'));
        expect(dayOf(t), 4);
      });
    }

    testWidgets('o meio que surge sem girar: a alça recolhe a folha',
        (t) async {
      // 320 a 200%: só um programa sem turmas deixa a folha ter meia.
      await pumpPalco(
        t,
        detail: _emptyProgram,
        size: const Size(320, 568),
        safeArea: const EdgeInsets.only(top: 24),
        textScale: 2,
      );
      expect(key('class-provider-grab'), findsNothing);
      await tap(t, key('class-program-c'));
      expect(find.bySemanticsLabel('Recolher a folha'), findsOneWidget);
      expect(sheetAt(t), greaterThan(0));
      await tap(t, key('class-provider-grab'));
      expect(sheetAt(t), 0);
    });

    testWidgets('voltar funciona com a folha cheia', (t) async {
      await pumpPalco(t);
      await tap(t, key('class-provider-grab'));
      await tap(t, find.byTooltip('Voltar'));
      expect(find.text('a lista'), findsOneWidget);
    });

    testWidgets('o professor abre o perfil', (t) async {
      final router = await pumpPalco(t);
      final list = find
          .descendant(
            of: key('class-provider-detail'),
            matching: find.byType(Scrollable),
          )
          .first;
      await t.scrollUntilVisible(key('class-staff-uBruno'), 150,
          scrollable: list);
      await settlePalco(t);
      await tap(t, key('class-staff-uBruno'));
      expect(router.state.uri.path, '/treinos/professor/uBruno');
    });
  });

  group('centro de treinamento', () {
    testWidgets('lilás, com "Fale com o centro"', (t) async {
      await pumpPalco(t, detail: palcoCenter);
      final context = t.element(find.byType(PalcoStage));
      final lilac =
          ClassOriginTone.of(ClassProviderKind.center, context.themeColors);
      expect(
        t.widget<PalcoStage>(find.byType(PalcoStage)).tone.base,
        lilac.base,
      );
      await tap(t, key('class-day-2'));
      expect(inDock('Fale com o centro'), findsOneWidget);
    });

    testWidgets('os chips de programa filtram turmas e planos', (t) async {
      await pumpPalco(t, detail: palcoCenter);
      expect(find.byType(PalcoProgramChips), findsOneWidget);
      expect(key('class-row-c1'), findsOneWidget);
      expect(key('class-row-c2'), findsOneWidget);
      await tap(t, key('class-program-comp'));
      expect(key('class-row-c1'), findsNothing);
      expect(key('class-row-c2'), findsOneWidget);
      final plans = t.widget<PalcoPlans>(find.byType(PalcoPlans)).plans;
      expect(plans.map((p) => p.name), ['Competição 3×']);
      await tap(t, find.text('Todos'));
      expect(key('class-row-c1'), findsOneWidget);
    });
  });

  group('dados incompletos', () {
    testWidgets('sem turma nenhuma: sem régua, com a linha no lugar',
        (t) async {
      await pumpPalco(
        t,
        detail: const ClassProviderDetail(
          kind: ClassProviderKind.arena,
          id: 'vazia',
          name: 'Arena Nova',
        ),
      );
      expect(find.byType(PalcoDayRail), findsNothing);
      expect(find.byType(PalcoDayPager), findsNothing);
      expect(find.text('Nenhuma turma aberta no momento.'), findsOneWidget);
      expect(find.textContaining('0 turmas'), findsNothing);
      await tap(t, key('class-provider-grab'));
      expect(capsule(t), isTrue);
    });

    testWidgets('carregando e erro, com voltar e tentar de novo', (t) async {
      final first = Completer<ClassProviderDetail>();
      var calls = 0;
      await pumpPalco(
        t,
        load: () => ++calls == 1 ? first.future : Future.value(palcoCfc()),
      );
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      first.completeError(StateError('fora do ar'));
      await settlePalco(t);
      final retry = find.textContaining('Não foi possível carregar as aulas.');
      expect(retry, findsOneWidget);
      expect(find.bySemanticsLabel('Voltar'), findsOneWidget);
      await tap(t, retry);
      expect(find.byType(PalcoStage), findsOneWidget);
    });

    for (final (name, error, shown) in <(String, Object, String)>[
      (
        'técnico não aparece cru',
        Exception('[firebase_functions/internal] INTERNAL'),
        'Não foi possível carregar as aulas. Tente de novo em instantes.',
      ),
      (
        'sem internet',
        TimeoutException('callable'),
        'Não foi possível carregar as aulas. '
            'Sem conexão. Confira sua internet e tente de novo.',
      ),
      (
        'do repositório não repete a frase',
        const ClassDirectoryException(
          'Não foi possível carregar as aulas. Tente novamente.',
        ),
        'Não foi possível carregar as aulas. Tente novamente.',
      ),
    ]) {
      testWidgets('erro $name', (t) async {
        await pumpPalco(t, load: () => Future.error(error));
        expect(
          find.text('$shown Toque para tentar de novo.'),
          findsOneWidget,
        );
      });
    }
  });

  group('nada estoura', () {
    const phone = EdgeInsets.only(top: 59, bottom: 34);
    for (final (name, size, safe, scale) in [
      ('320×568 a 200%', const Size(320, 568), EdgeInsets.zero, 2.0),
      ('320×568', const Size(320, 568), const EdgeInsets.only(top: 20), 1.0),
      ('390×844 a 130%', const Size(390, 844), phone, 1.3),
      ('390×844 a 200%', const Size(390, 844), phone, 2.0),
      ('tablet', const Size(834, 1194), const EdgeInsets.only(top: 24), 1.0),
      (
        'deitado',
        const Size(844, 390),
        const EdgeInsets.fromLTRB(59, 0, 59, 21),
        1.0,
      ),
    ]) {
      for (final brightness in Brightness.values) {
        testWidgets('$name, ${brightness.name}', (t) async {
          for (final detail in [
            palcoCfc(),
            palcoSul,
            palcoCenter,
            palcoLong,
          ]) {
            await pumpPalco(
              t,
              detail: detail,
              size: size,
              safeArea: safe,
              textScale: scale,
              brightness: brightness,
            );
            await _sweep(t, detail);
            await t.pumpWidget(const SizedBox.shrink());
          }
        });
      }
    }
  });

  // O encaixe do meio é decidido por estas alturas antes de a folha existir.
  testWidgets('cabeçalho e régua medem o que a conta prevê', (t) async {
    for (final width in [320.0, 390.0, 834.0]) {
      for (final scale in [1.0, 1.3, 1.6, 2.0]) {
        for (final d in [palcoCfc(), palcoSul, palcoCenter, palcoLong]) {
          await pumpPalco(
            t,
            detail: d,
            size: Size(width, 844),
            textScale: scale,
          );
          final sheet = t.widget<PalcoSheet>(find.byType(PalcoSheet));
          final reason = '${d.name}, $width a $scale';
          expect(
            t.getSize(find.byType(PalcoSheetHeader)).height,
            closeTo(sheet.metrics.headerHeight, 1),
            reason: reason,
          );
          expect(
            t.getSize(find.byWidget(sheet.rail!)).height,
            closeTo(sheet.metrics.railHeight, 1),
            reason: reason,
          );
          await t.pumpWidget(const SizedBox.shrink());
        }
      }
    }
  });

  testWidgets('movimento reduzido: dia e folha mudam de uma vez', (t) async {
    await pumpPalco(t, still: true);
    await t.tap(key('class-provider-grab'));
    await t.pump();
    expect(capsule(t), isTrue);
    await t.tap(key('class-day-4'));
    await t.pump();
    final row = t.getTopLeft(key('class-row-t1'));
    await t.pump(const Duration(milliseconds: 400));
    expect(t.getTopLeft(key('class-row-t1')), row);
  });
}

const _emptyProgram = ClassProviderDetail(
  kind: ClassProviderKind.center,
  id: 'x',
  name: 'CT X',
  programs: [
    DirectoryProgram(programId: 'a', name: 'Aa'),
    DirectoryProgram(programId: 'c', name: 'Cc'),
  ],
  classes: [
    DirectoryClass(
      classId: 'ka',
      name: 'Turma A',
      weekdays: [1, 3],
      startTime: '10:00',
      capacity: 8,
      taken: 2,
      programId: 'a',
    ),
  ],
);

/// Passa por todos os dias e rola do topo ao fim; qualquer estouro de layout
/// vira exceção.
Future<void> _sweep(WidgetTester t, ClassProviderDetail detail) async {
  expect(t.takeException(), isNull, reason: '${detail.name}: ao abrir');
  final rail = find.byType(PalcoDayRail);
  for (final day in directoryWeekdays(detail.classes)) {
    t.widget<PalcoDayRail>(rail).onChanged(day);
    await settlePalco(t);
    expect(t.takeException(), isNull, reason: '${detail.name}: dia $day');
  }
  final position = palcoScroll(t);
  for (var y = 0.0; y < position.maxScrollExtent; y += 160) {
    position.jumpTo(y);
    await t.pump(const Duration(milliseconds: 16));
    expect(t.takeException(), isNull, reason: '${detail.name}: em $y');
  }
  position.jumpTo(position.maxScrollExtent);
  await settlePalco(t);
  expect(t.takeException(), isNull, reason: '${detail.name}: no fim');
}
