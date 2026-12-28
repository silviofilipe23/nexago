import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/features/class_directory/domain/class_directory.dart';
import 'package:nexago_app/features/class_directory/domain/class_provider_palco.dart';
import 'package:nexago_app/features/class_directory/presentation/widgets/imersiva/class_look.dart';
import 'package:nexago_app/features/class_directory/presentation/widgets/palco/palco_day_pager.dart';
import 'package:nexago_app/features/class_directory/presentation/widgets/palco/palco_metrics.dart';
import 'package:nexago_app/features/class_directory/presentation/widgets/palco/palco_sheet.dart';
import 'package:nexago_app/features/class_directory/presentation/widgets/palco/palco_sheet_controller.dart';
import 'package:nexago_app/features/class_directory/presentation/widgets/palco/palco_stage.dart';

import 'class_directory_test_support.dart';

/// A casca com conteúdo de mentira: encaixes, gestos e o que o palco faz com
/// o progresso. A página de verdade está em `class_provider_palco_test.dart`.
void main() {
  setUpAll(loadClassDirectoryFonts);

  const rail = Key('rail');
  const plans = Key('plans');
  const grab = Key('class-provider-grab');

  double railTop(WidgetTester t) => t.getTopLeft(find.byKey(rail)).dy;

  testWidgets('abre no encaixe do meio, nas medidas do desenho', (t) async {
    final shell = await _pump(t);
    expect(shell.controller.travel, closeTo(265, 0.01));
    expect(shell.controller.progress, 0);
    expect(railTop(t), closeTo(384 + 24 + 48, 0.01));
    expect(t.getTopLeft(find.text('Arena CFC')).dy, closeTo(272, 0.5));
  });

  testWidgets('arrastar para cima encaixa na cheia; para baixo, volta',
      (t) async {
    final shell = await _pump(t);
    await t.drag(find.byKey(rail), const Offset(0, -170));
    await t.pumpAndSettle();
    expect(shell.controller.progress, 1);
    expect(shell.controller.scrolled, 0);
    expect(railTop(t), closeTo(119 + 24 + 48, 0.01));

    await t.drag(find.byKey(rail), const Offset(0, 170));
    await t.pumpAndSettle();
    expect(shell.controller.progress, 0);
  });

  testWidgets('arrastar pouco e devagar volta ao encaixe de onde saiu',
      (t) async {
    final shell = await _pump(t);
    await t.timedDrag(
      find.byKey(rail),
      const Offset(0, -90),
      const Duration(seconds: 1),
    );
    await t.pumpAndSettle();
    expect(shell.controller.progress, 0);
  });

  testWidgets('impulso curto basta, e o embalo não rola o conteúdo', (t) async {
    final shell = await _pump(t);
    await t.fling(find.byKey(rail), const Offset(0, -60), 2500);
    await t.pumpAndSettle();
    expect(shell.controller.offset, closeTo(265, 0.6));
  });

  testWidgets('na cheia o conteúdo rola e a régua prende sob a alça',
      (t) async {
    final shell = await _pump(t);
    await shell.open(t);
    await t.drag(find.byKey(rail), const Offset(0, -300));
    await t.pumpAndSettle();
    expect(shell.controller.scrolled, greaterThan(200));
    expect(railTop(t), closeTo(119 + 24, 0.01));
  });

  testWidgets('o embalo de volta para na cheia; daí, puxar desce à meia',
      (t) async {
    final shell = await _pump(t);
    await shell.open(t);
    shell.controller.scroll.jumpTo(265 + 300);
    await t.pump();
    await t.fling(find.byKey(plans), const Offset(0, 120), 4000);
    expect(await _idleAfterStop(t, shell, 265), lessThanOrEqualTo(32));
    expect(shell.controller.offset, closeTo(265, 0.6));
    expect(shell.controller.progress, closeTo(1, 0.01));

    await t.fling(find.byKey(rail), const Offset(0, 60), 1200);
    await t.pumpAndSettle();
    expect(shell.controller.progress, 0);
  });

  // `pumpAndSettle` esperaria o tempo morto que estes casos procuram.
  for (final (name, from, drag, speed, stop) in [
    ('para baixo, na cheia', 345.0, 60.0, 600.0, 265.0),
    ('para baixo, na cheia', 365.0, 80.0, 2500.0, 265.0),
    ('para cima, na cheia', 0.0, -80.0, 1500.0, 265.0),
    ('para cima, na cheia', 0.0, -80.0, 6000.0, 265.0),
    ('para baixo, na meia', 265.0, 60.0, 6000.0, 0.0),
  ]) {
    testWidgets('embalo $name a $speed: parou, está livre', (t) async {
      final shell = await _pump(t);
      shell.controller.scroll.jumpTo(from);
      await t.pump();
      await t.flingFrom(const Offset(195, 620), Offset(0, drag), speed);
      expect(await _idleAfterStop(t, shell, stop), lessThanOrEqualTo(32));
      expect(shell.controller.offset, closeTo(stop, 0.6));
    });
  }

  testWidgets('com a folha cheia, rolar o conteúdo não refaz o palco',
      (t) async {
    final shell = await _pump(t);
    await shell.open(t);
    Widget photo() => t.widget(
          find.descendant(
            of: find.byType(PalcoStage),
            matching: find.byType(ImageFiltered),
          ),
        );
    final before = photo();
    shell.controller.scroll.jumpTo(265 + 120);
    await t.pump();
    expect(photo(), same(before));
    shell.controller.scroll.jumpTo(200);
    await t.pump();
    expect(photo(), isNot(same(before)));
  });

  testWidgets('tocar na alça alterna, e ela tem alvo de 44', (t) async {
    final shell = await _pump(t);
    expect(t.getSize(find.byKey(grab)).height, greaterThanOrEqualTo(44));
    await t.tap(find.byKey(grab));
    await t.pumpAndSettle();
    expect(shell.controller.progress, 1);
    await t.tap(find.byKey(grab));
    await t.pumpAndSettle();
    expect(shell.controller.progress, 0);
  });

  testWidgets('o palco segue o dedo, quadro a quadro', (t) async {
    final shell = await _pump(t);
    Finder badge() => find.byKey(const Key('class-provider-capsule-badge'));
    expect(badge(), findsNothing);
    expect(find.text('Vôlei de praia'), findsOneWidget);

    final finger = await t.startGesture(t.getCenter(find.byKey(rail)));
    await finger.moveBy(const Offset(0, -20));
    await finger.moveBy(const Offset(0, -150));
    await t.pump();
    final halfway = shell.controller.progress;
    expect(halfway, inExclusiveRange(0.3, 0.7));
    final top = t.getTopLeft(find.text('Arena CFC')).dy;
    expect(top, inExclusiveRange(59, 272));
    expect(find.text('Vôlei de praia'), findsNothing);
    await finger.up();
    await t.pumpAndSettle();
    expect(t.widget<Opacity>(badge()).opacity, 1);
  });

  testWidgets('deslizar de lado troca o dia sem mover a folha', (t) async {
    final shell = await _pump(t);
    await t.drag(find.byKey(const Key('page-1')), const Offset(-140, 0));
    await t.pumpAndSettle();
    expect(shell.days, [3]);
    expect(shell.controller.progress, 0);
    expect(t.getTopLeft(find.byKey(const Key('page-3'))).dx, closeTo(16, 0.5));

    // Depois do último, volta ao lugar.
    await t.drag(find.byKey(const Key('page-3')), const Offset(-140, 0));
    await t.pumpAndSettle();
    expect(shell.days, [3, 5]);
    await t.drag(find.byKey(const Key('page-5')), const Offset(-200, 0));
    await t.pumpAndSettle();
    expect(shell.days, [3, 5]);
    expect(t.getTopLeft(find.byKey(const Key('page-5'))).dx, closeTo(28, 0.5));
  });

  testWidgets('tocar no vizinho que espia vai para o dia dele', (t) async {
    final shell = await _pump(t);
    final y = t.getCenter(find.byKey(const Key('page-1'))).dy;
    await t.tapAt(Offset(382, y));
    await t.pumpAndSettle();
    expect(shell.days, [3]);
    expect(shell.tapped, isEmpty);
  });

  testWidgets('a altura das turmas acompanha o dia', (t) async {
    await _pump(t);
    final pager = find.byType(PalcoDayPager);
    expect(t.getSize(pager).height, 146);
    await t.drag(find.byKey(const Key('page-1')), const Offset(-140, 0));
    await t.pumpAndSettle();
    expect(t.getSize(pager).height, 302);
  });

  testWidgets('movimento reduzido: encaixe e dia mudam de uma vez', (t) async {
    final shell = await _pump(t, still: true);
    await t.tap(find.byKey(grab));
    await t.pump();
    expect(shell.controller.progress, 1);
    await t.drag(find.byKey(const Key('page-1')), const Offset(-140, 0));
    await t.pump();
    expect(t.getTopLeft(find.byKey(const Key('page-3'))).dx, closeTo(16, 0.5));
    await t.drag(find.byKey(rail), const Offset(0, 170));
    await t.pump();
    await t.pump(const Duration(milliseconds: 16));
    expect(shell.controller.progress, 0);
  });

  testWidgets('celular deitado: só o encaixe cheio', (t) async {
    final shell = await _pump(
      t,
      size: const Size(844, 390),
      safeArea: const EdgeInsets.fromLTRB(59, 0, 59, 21),
    );
    expect(shell.controller.travel, 0);
    expect(shell.controller.progress, 1);
    expect(find.byKey(grab), findsNothing);
  });

  testWidgets('girar a tela mantém a folha cheia', (t) async {
    final shell = await _pump(t);
    await shell.open(t);
    t.view.physicalSize = const Size(430, 932);
    await t.pumpAndSettle();
    expect(shell.controller.travel, isNot(265));
    expect(shell.controller.progress, 1);
  });

  group('deitado não tem meia: na volta, cada um no seu encaixe', () {
    for (final open in [false, true]) {
      testWidgets(open ? 'saiu da cheia' : 'saiu da meia', (t) async {
        final shell = await _pump(t);
        if (open) await shell.open(t);
        await _rotate(t, landscape: true);
        expect(shell.controller.travel, 0);
        expect(shell.controller.full.value, isTrue);
        await _rotate(t, landscape: false);
        expect(shell.controller.progress, open ? 1 : 0);
        expect(shell.controller.full.value, open);
        await t.tap(find.byKey(grab));
        await t.pumpAndSettle();
        expect(shell.controller.progress, open ? 0 : 1);
      });
    }

    testWidgets('abriu deitado: fica cheia, e a alça recolhe', (t) async {
      final shell = await _pump(
        t,
        size: const Size(844, 390),
        safeArea: const EdgeInsets.fromLTRB(59, 0, 59, 21),
      );
      await _rotate(t, landscape: false);
      expect(shell.controller.progress, 1);
      expect(find.bySemanticsLabel('Recolher a folha'), findsOneWidget);
      await t.tap(find.byKey(grab));
      await t.pumpAndSettle();
      expect(shell.controller.progress, 0);
    });

    testWidgets('rolou deitado: não perde o lugar', (t) async {
      final shell = await _pump(t);
      await _rotate(t, landscape: true);
      shell.controller.scroll.jumpTo(180);
      await _rotate(t, landscape: false);
      expect(shell.controller.progress, 1);
      expect(shell.controller.scrolled, closeTo(180, 0.6));
    });
  });
}

/// Milissegundos entre a folha parar em [stop] e a rolagem terminar.
Future<int> _idleAfterStop(WidgetTester t, _Shell shell, double stop) async {
  final position = shell.controller.scroll.position;
  int? stopped;
  for (var ms = 0; ms < 6000; ms += 16) {
    if (!position.isScrollingNotifier.value) return ms - (stopped ?? ms);
    if ((position.pixels - stop).abs() < 0.5) stopped ??= ms;
    await t.pump(const Duration(milliseconds: 16));
  }
  fail('a rolagem não terminou');
}

Future<void> _rotate(WidgetTester t, {required bool landscape}) async {
  t.view.physicalSize = landscape ? const Size(844, 390) : const Size(390, 844);
  t.view.padding = landscape
      ? const FakeViewPadding(left: 59, right: 59, bottom: 21)
      : const FakeViewPadding(top: 59, bottom: 34);
  await t.pumpAndSettle();
}

class _Shell {
  final PalcoSheetController controller = PalcoSheetController();
  final List<int> days = [];
  final List<int> tapped = [];

  Future<void> open(WidgetTester tester) async {
    controller.open();
    await tester.pumpAndSettle();
  }
}

Future<_Shell> _pump(
  WidgetTester tester, {
  Size size = const Size(390, 844),
  EdgeInsets safeArea = const EdgeInsets.only(top: 59, bottom: 34),
  bool still = false,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  tester.view.padding = FakeViewPadding(
    left: safeArea.left,
    top: safeArea.top,
    right: safeArea.right,
    bottom: safeArea.bottom,
  );
  tester.platformDispatcher.accessibilityFeaturesTestValue =
      FakeAccessibilityFeatures(disableAnimations: still);
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
  final shell = _Shell();
  addTearDown(shell.controller.dispose);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.dark,
      home: Scaffold(body: _Fake(shell)),
    ),
  );
  await tester.pump();
  return shell;
}

const _summary = PalcoSummary(
  title: '9 vagas abertas',
  short: '9 vagas',
  hasOpening: true,
  subtitle: '',
  subtitleIsLevel: false,
);

class _Fake extends StatefulWidget {
  const _Fake(this.shell);

  final _Shell shell;

  @override
  State<_Fake> createState() => _FakeState();
}

class _FakeState extends State<_Fake> {
  int _day = 1;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          final tone = ClassOriginTone.of(
            ClassProviderKind.arena,
            context.themeColors,
          );
          final metrics = PalcoMetrics.of(
            context,
            size: constraints.biggest,
            name: 'Arena CFC',
            summary: _summary,
            priceFrom: null,
            hasSports: true,
            hasRail: true,
            hasChips: false,
            cardHeight: 146,
          );
          widget.shell.controller.configure(
            travel: metrics.travel,
            still: MediaQuery.disableAnimationsOf(context),
          );
          return Stack(
            fit: StackFit.expand,
            children: [
              PalcoStage(
                controller: widget.shell.controller,
                metrics: metrics,
                name: 'Arena CFC',
                kindLabel: 'Arena',
                sports: const ['Vôlei de praia'],
                meta: const ['1,2 km'],
                coverUrl: null,
                summary: _summary,
                tone: tone,
              ),
              PalcoSheet(
                controller: widget.shell.controller,
                metrics: metrics,
                tone: tone,
                header: const SizedBox(height: 48),
                rail: Container(
                  key: const Key('rail'),
                  height: 80,
                  color: Colors.blue,
                ),
                body: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    PalcoDayPager(
                      days: const [1, 3, 5],
                      selected: _day,
                      onChanged: (day) {
                        widget.shell.days.add(day);
                        setState(() => _day = day);
                      },
                      heightOf: (day) => day == 3 ? 302 : 146,
                      labelOf: (day) => 'dia $day',
                      pageBuilder: (_, day) => GestureDetector(
                        key: Key('page-$day'),
                        onTap: () => widget.shell.tapped.add(day),
                        child: Container(
                          height: day == 3 ? 302 : 146,
                          color: Colors.green,
                          child: Text('dia $day'),
                        ),
                      ),
                    ),
                    Container(
                      key: const Key('plans'),
                      height: 900,
                      color: Colors.red,
                    ),
                  ],
                ),
                dock: Container(height: 72, color: Colors.orange),
              ),
            ],
          );
        },
      );
}
