import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_text_scaler.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/features/arenas/presentation/widgets/pelada/sumula/sumula_look.dart'
    show SumulaTextScale;
import 'package:nexago_app/features/class_directory/domain/class_directory.dart';
import 'package:nexago_app/features/class_directory/domain/class_provider_palco.dart';
import 'package:nexago_app/features/class_directory/presentation/widgets/imersiva/class_look.dart';
import 'package:nexago_app/features/class_directory/presentation/widgets/palco/palco_about.dart';
import 'package:nexago_app/features/class_directory/presentation/widgets/palco/palco_class_card.dart';
import 'package:nexago_app/features/class_directory/presentation/widgets/palco/palco_day_rail.dart';
import 'package:nexago_app/features/class_directory/presentation/widgets/palco/palco_dock_bar.dart';
import 'package:nexago_app/features/class_directory/presentation/widgets/palco/palco_glyph.dart';
import 'package:nexago_app/features/class_directory/presentation/widgets/palco/palco_places.dart';
import 'package:nexago_app/features/class_directory/presentation/widgets/palco/palco_plans.dart';
import 'package:nexago_app/features/class_directory/presentation/widgets/palco/palco_program_chips.dart';
import 'package:nexago_app/features/class_directory/presentation/widgets/palco/palco_seat_ring.dart';
import 'package:nexago_app/features/class_directory/presentation/widgets/palco/palco_sheet_header.dart';
import 'package:nexago_app/features/class_directory/presentation/widgets/palco/palco_staff.dart';
import 'package:nexago_app/features/class_directory/presentation/widgets/palco/palco_trial_card.dart';

import 'class_directory_test_support.dart';

const _mid = 'intermediario';
const _monday = DateTime.monday;

const _t2 = DirectoryClass(
  classId: 't2',
  name: 'Vôlei Intermediário A',
  level: _mid,
  sport: 'Vôlei de praia',
  weekdays: [1, 5],
  startTime: '19:00',
  endTime: '20:30',
  professorName: 'Bruno Lima',
  place: 'Quadra 2',
  capacity: 12,
  taken: 9,
);

const _s1 = DirectoryClass(
  classId: 's1',
  name: 'Beach Iniciante',
  level: 'iniciante',
  sport: 'Beach tennis',
  weekdays: [1],
  startTime: '18:00',
  endTime: '19:00',
  professorName: 'Lia Prates',
  place: 'Quadra 1',
  capacity: 8,
  taken: 8,
);

DirectoryClass _class(
  String id,
  List<int> weekdays, {
  String level = 'iniciante',
  String name = 'Vôlei Iniciante',
  required int capacity,
  required int taken,
}) =>
    DirectoryClass(
      classId: id,
      name: name,
      level: level,
      weekdays: weekdays,
      startTime: '18:00',
      endTime: '19:00',
      professorName: 'Carla Souza',
      place: 'Quadra 1',
      capacity: capacity,
      taken: taken,
    );

/// A Arena CFC e a Arena Sul Beach do desenho aprovado.
final _cfc = ClassProviderDetail(
  kind: ClassProviderKind.arena,
  id: 'cfc',
  name: 'Arena CFC',
  description: 'Vôlei de praia e futevôlei em três quadras de areia, do '
      'iniciante ao avançado, em turmas pequenas.',
  city: 'Porto Alegre',
  makeupNoticeHours: 12,
  trial: const DirectoryTrial(
    note: 'Chegue 10 minutos antes. A arena empresta a bola.',
  ),
  classes: [
    _class('t1', [2, 4], capacity: 12, taken: 7),
    _t2,
    _class('t3', [3], level: _mid, capacity: 12, taken: 12),
    _class('t4', [4], level: 'avancado', capacity: 10, taken: 9),
    _class('t5', [6], capacity: 10, taken: 10),
    _class('t6', [6], level: 'kids', capacity: 8, taken: 8),
  ],
  plans: const [
    DirectoryPlan(
      name: 'Mensal 1×',
      kind: 'monthly',
      priceReais: 180,
      classesPerWeek: 1,
    ),
    DirectoryPlan(
      name: 'Mensal 2×',
      kind: 'monthly',
      priceReais: 260,
      classesPerWeek: 2,
      featured: true,
    ),
    DirectoryPlan(
      name: 'Mensal 3×',
      kind: 'monthly',
      priceReais: 330,
      classesPerWeek: 3,
    ),
    DirectoryPlan(name: 'Aula avulsa', kind: 'single', priceReais: 60),
  ],
  professors: const [
    DirectoryStaff(name: 'Bruno Lima', professorUid: 'bruno'),
    DirectoryStaff(name: 'Carla Souza', professorUid: 'carla'),
    DirectoryStaff(name: 'Rafa Dias', professorUid: 'rafa'),
  ],
  places: const [
    DirectoryPlace(
      name: 'Arena CFC',
      address: 'Av. Beira-Rio, 1200 · Praia de Belas',
      notes: 'Estacionamento no local',
      distanceKm: 1.2,
    ),
  ],
);

final _sul = ClassProviderDetail(
  kind: ClassProviderKind.arena,
  id: 'sul',
  name: 'Arena Sul Beach',
  classes: [
    _s1,
    _class('s2', [2], level: 'avancado', capacity: 6, taken: 6),
    _class('s3', [3], level: _mid, capacity: 8, taken: 8),
    _class('s4', [5], level: _mid, capacity: 8, taken: 8),
    _class('s5', [6], capacity: 12, taken: 12),
  ],
  plans: const [
    DirectoryPlan(
      name: 'Mensal 1×',
      kind: 'monthly',
      priceReais: 160,
      classesPerWeek: 1,
    ),
    DirectoryPlan(
      name: 'Mensal 2×',
      kind: 'monthly',
      priceReais: 240,
      classesPerWeek: 2,
    ),
  ],
  professors: const [
    DirectoryStaff(name: 'Lia Prates', professorUid: 'lia'),
    DirectoryStaff(name: 'Téo Nunes', professorUid: 'teo'),
  ],
  places: const [
    DirectoryPlace(
      name: 'Arena Sul Beach',
      address: 'Rua da Praia, 480 · Ipanema',
      distanceKm: 3.1,
    ),
  ],
);

/// CT com tudo o que costuma quebrar: nomes longos, vários locais, foto.
const _ct = ClassProviderDetail(
  kind: ClassProviderKind.center,
  id: 'ct',
  name: 'CT Elevação Beach',
  programs: [
    DirectoryProgram(programId: 'base', name: 'Formação de base'),
    DirectoryProgram(programId: 'alto', name: 'Alto rendimento feminino'),
    DirectoryProgram(programId: 'adulto', name: 'Adulto'),
  ],
  professors: [
    DirectoryStaff(
      name: 'Maria Eduarda Figueiredo de Albuquerque Cavalcanti',
      role: 'Coordenadora técnica e preparadora física',
      professorUid: 'maria',
      photoUrl: 'https://exemplo.test/foto.jpg',
    ),
    DirectoryStaff(name: 'Nina', role: 'Técnica'),
    DirectoryStaff(name: 'Gustavo Reis', professorUid: 'gustavo'),
    DirectoryStaff(name: 'Ana Dias'),
  ],
  places: [
    DirectoryPlace(
      name: 'Clube Náutico União de Porto Alegre, sede Ilha do Pavão',
      address: 'Av. Presidente Castelo Branco, 1200 · Marcílio Dias',
      notes: 'Entrada pelo portão lateral',
      distanceKm: 0.8,
    ),
    DirectoryPlace(name: 'Praia de Ipanema'),
  ],
);

const _longClass = DirectoryClass(
  classId: 'longa',
  name: 'Beach tennis intermediário e avançado feminino da manhã',
  level: 'Intermediário A para competição',
  startTime: '07:00',
  endTime: '08:30',
  professorName: 'Maria Eduarda Figueiredo de Albuquerque',
  place: 'Quadra central coberta',
  capacity: 30,
  taken: 11,
);

const _bareClass = DirectoryClass(classId: 'crua', name: 'Turma');

ClassOriginTone _toneOf(BuildContext context, ClassProviderKind kind) =>
    ClassOriginTone.of(kind, context.themeColors);

/// Uma peça na escala da página, na largura [width], com o tema do app.
Future<void> _pump(
  WidgetTester tester,
  Widget Function(ClassOriginTone tone) build, {
  ClassProviderKind kind = ClassProviderKind.arena,
  double width = 358,
  double textScale = 1,
  Brightness brightness = Brightness.dark,
  bool disableAnimations = false,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(500, 6000);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  tester.platformDispatcher.accessibilityFeaturesTestValue =
      FakeAccessibilityFeatures(disableAnimations: disableAnimations);
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
  await tester.pumpWidget(
    MaterialApp(
      theme: brightness == Brightness.dark ? AppTheme.dark : AppTheme.light,
      builder: (_, child) => AppTextScale(child: child!),
      home: SumulaTextScale(
        child: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: SizedBox(
                width: width,
                child: Builder(builder: (c) => build(_toneOf(c, kind))),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 400));
}

PalcoDockState _dock(
  ClassProviderDetail d,
  DirectoryClass? selected, {
  bool hasContact = true,
}) =>
    palcoDock(
      d,
      classes: d.classes,
      selected: selected,
      weekday: _monday,
      hasContact: hasContact,
    );

Widget _card(
  DirectoryClass item,
  ClassOriginTone tone, {
  bool selected = false,
  bool mine = false,
  VoidCallback? onTap,
}) =>
    PalcoClassCard(
      key: Key('class-row-${item.classId}'),
      item: item,
      weekday: _monday,
      selected: selected,
      athleteLevel: mine,
      tone: tone,
      onTap: onTap ?? () {},
    );

void main() {
  setUpAll(loadClassDirectoryFonts);

  group('cabeçalho', () {
    Widget header(ClassOriginTone tone, {VoidCallback? onSeePlans}) =>
        PalcoSheetHeader(
          summary: palcoSummary(_cfc.classes, athleteLevel: _mid),
          priceFrom: palcoPriceFrom(_cfc.plans),
          tone: tone,
          onSeePlans: onSeePlans,
        );

    testWidgets('vagas, nível e menor preço, na altura do desenho',
        (tester) async {
      var taps = 0;
      await _pump(tester, (t) => header(t, onSeePlans: () => taps++));

      expect(find.text('9 vagas abertas'), findsOneWidget);
      expect(find.text('Seu nível: Seg, Qua e Sex'), findsOneWidget);
      expect(find.text('A PARTIR DE'), findsOneWidget);
      expect(find.text('R\$ 180/mês'), findsOneWidget);
      expect(tester.getSize(find.byType(PalcoSheetHeader)).height, 48);
      expect(
        find.bySemanticsLabel('Planos a partir de R\$ 180/mês. Ver planos'),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('class-provider-plans-link')));
      expect(taps, 1);
    });

    testWidgets('sem plano, só o resumo', (tester) async {
      await _pump(
        tester,
        (t) => PalcoSheetHeader(
          summary: palcoSummary(const []),
          priceFrom: null,
          tone: t,
        ),
      );
      expect(find.text('Sem turmas abertas'), findsOneWidget);
      expect(find.text('A PARTIR DE'), findsNothing);
    });

    testWidgets('com fonte grande o preço desce', (tester) async {
      await _pump(tester, header, width: 280, textScale: 2);
      expect(
        tester.getTopLeft(find.text('A PARTIR DE')).dy,
        greaterThan(
          tester.getBottomLeft(find.text('Seu nível: Seg, Qua e Sex')).dy,
        ),
      );
    });

    testWidgets('título e preço param em 1,3; o resto segue a fonte',
        (tester) async {
      double heightOf(String text) => tester.getSize(find.text(text)).height;
      await _pump(tester, header, width: 480, textScale: 1.3);
      final title = heightOf('9 vagas abertas');
      final price = heightOf('R\$ 180/mês');
      await _pump(tester, header, width: 480, textScale: 2);
      expect(heightOf('9 vagas abertas'), title);
      expect(heightOf('R\$ 180/mês'), price);
      expect(heightOf('A PARTIR DE'), closeTo(32, 1));
      expect(heightOf('Seu nível: Seg, Qua e Sex'), closeTo(36, 1));
    });
  });

  testWidgets('programas: "Todos" devolve nulo, os outros o id',
      (tester) async {
    final picked = <String?>[];
    await _pump(
      tester,
      (t) => PalcoProgramChips(
        programs: _ct.programs,
        selected: 'base',
        onChanged: picked.add,
        tone: t,
      ),
      kind: ClassProviderKind.center,
    );

    await tester.tap(find.byKey(const Key('class-program-base')));
    // O chip tocado vem para a vista; espera a fileira parar.
    await tester.pumpAndSettle();
    expect(picked, isEmpty, reason: 'já escolhido');

    await tester.tap(find.text('Todos'));
    await tester.pumpAndSettle();
    expect(picked, [null]);

    await tester.tap(find.byKey(const Key('class-program-alto')));
    expect(picked, [null, 'alto']);
    expect(
      tester.getSize(find.byKey(const Key('class-program-alto'))).height,
      44,
    );
  });

  group('régua de dias', () {
    Widget rail(
      ClassOriginTone tone,
      ClassProviderDetail d, {
      int selected = _monday,
      ValueChanged<int>? onChanged,
    }) =>
        PalcoDayRail(
          days: palcoDays(d.classes, today: _monday, athleteLevel: _mid),
          selected: selected,
          onChanged: onChanged ?? (_) {},
          tone: tone,
        );

    testWidgets('vagas por dia, HOJE e toque', (tester) async {
      final picked = <int>[];
      await _pump(tester, (t) => rail(t, _cfc, onChanged: picked.add));

      expect(find.text('3 vagas'), findsNWidgets(2));
      expect(find.text('6 vagas'), findsOneWidget);
      expect(find.text('Lotada'), findsNWidgets(2));
      expect(find.text('HOJE'), findsOneWidget);
      expect(
        find.bySemanticsLabel(
          'Segunda, hoje. 3 vagas. Tem turma do seu nível',
        ),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('class-day-4')));
      await tester.tap(find.byKey(const Key('class-day-1')));
      expect(picked, [4], reason: 'o dia já escolhido não repete');
    });

    testWidgets('dia sem turma não responde', (tester) async {
      final picked = <int>[];
      await _pump(tester, (t) => rail(t, _sul, onChanged: picked.add));
      expect(find.text('Sem aula'), findsOneWidget);
      await tester.tap(find.byKey(const Key('class-day-4')));
      expect(picked, isEmpty);
      expect(
        tester.getSemantics(find.byKey(const Key('class-day-4'))),
        matchesSemantics(
          label: 'Quinta. Sem aula',
          isButton: true,
          hasEnabledState: true,
        ),
      );
    });

    testWidgets('o polegar desliza; com movimento reduzido, salta',
        (tester) async {
      double thumb() => tester
          .getTopLeft(
            find.descendant(
              of: find.byType(AnimatedPositioned),
              matching: find.byType(DecoratedBox),
            ),
          )
          .dx;
      for (final still in [false, true]) {
        final selected = ValueNotifier(_monday);
        addTearDown(selected.dispose);
        await _pump(
          tester,
          (t) => ValueListenableBuilder(
            valueListenable: selected,
            builder: (_, day, _) => rail(t, _cfc, selected: day),
          ),
          disableAnimations: still,
        );
        final from = thumb();
        selected.value = DateTime.saturday;
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 60));
        final midway = thumb();
        await tester.pump(const Duration(milliseconds: 400));
        expect(thumb(), greaterThan(from));
        expect(midway, still ? thumb() : lessThan(thumb()));
      }
    });

    testWidgets('alvos de 44 com seis dias a 320', (tester) async {
      await _pump(tester, (t) => rail(t, _cfc), width: 288);
      for (var d = 1; d <= 6; d++) {
        final size = tester.getSize(find.byKey(Key('class-day-$d')));
        expect(size.width, greaterThanOrEqualTo(44), reason: 'dia $d');
        expect(size.height, PalcoDayRail.height);
      }
    });
  });

  group('cartão de turma', () {
    testWidgets('com vaga, do nível do atleta', (tester) async {
      var taps = 0;
      await _pump(
        tester,
        (t) => _card(_t2, t, selected: true, mine: true, onTap: () => taps++),
        width: 346,
      );
      for (final text in [
        'SEU NÍVEL',
        '19:00',
        'às 20:30',
        'Vôlei Intermediário A',
        'BL',
        'Bruno Lima · Quadra 2',
        '3',
        'vagas',
        '9 de 12',
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
      expect(tester.getSize(find.byType(PalcoClassCard)).height, 146);
      expect(
        tester.getSemantics(find.byKey(const Key('class-row-t2'))),
        isSemantics(
          label: 'Segunda, 19:00 às 20:30. Vôlei Intermediário A, seu nível. '
              'Bruno Lima, Quadra 2. 3 vagas, 9 de 12 lugares ocupados',
          isButton: true,
          isSelected: true,
        ),
      );
      await tester.tap(find.byKey(const Key('class-row-t2')));
      expect(taps, 1);
    });

    testWidgets('lotada, e sem capacidade publicada', (tester) async {
      await _pump(tester, (t) => _card(_s1, t));
      expect(find.text('Lotada'), findsOneWidget);
      expect(find.text('INICIANTE'), findsOneWidget);
      expect(find.text('8 de 8'), findsOneWidget);

      await _pump(tester, (t) => _card(_bareClass, t));
      expect(find.text('Lotada'), findsOneWidget);
      expect(find.text('0 de 0'), findsNothing);
      expect(find.text('Sem horário'), findsOneWidget);
      expect(
        find.bySemanticsLabel('Segunda, Sem horário. Turma. Lotada'),
        findsOneWidget,
      );
    });

    test('a altura acompanha a fonte e nunca fica abaixo do desenho', () {
      double at(double scale) =>
          PalcoClassCard.heightFor(TextScaler.linear(scale));
      expect(at(0.85), 146);
      expect(at(1), 146);
      expect(at(1.3), greaterThan(at(1)));
      expect(at(2), greaterThan(at(1.3)));
      expect(at(3), at(2), reason: 'o texto do cartão para no dobro');
      expect(PalcoClassCard.gap, 10);
    });
  });

  testWidgets('anel: um traço por lugar até 16, depois arco proporcional',
      (tester) async {
    Future<void> pumpRing(int capacity, int taken) => _pump(
          tester,
          (_) => PalcoSeatRing(
            item: _class('x', [1], capacity: capacity, taken: taken),
          ),
        );

    RenderObject ring() => tester.renderObject(
          find
              .descendant(
                of: find.byType(PalcoSeatRing),
                matching: find.byType(CustomPaint),
              )
              .first,
        );

    await pumpRing(12, 9);
    expect(ring(), paintsExactlyCountTimes(#drawArc, 12));
    await pumpRing(16, 0);
    expect(ring(), paintsExactlyCountTimes(#drawArc, 16));
    await pumpRing(30, 11);
    expect(ring(), paintsExactlyCountTimes(#drawArc, 2));
    await pumpRing(30, 30);
    expect(ring(), paintsExactlyCountTimes(#drawCircle, 1));
    await pumpRing(0, 0);
    expect(ring(), paintsExactlyCountTimes(#drawCircle, 1));
  });

  testWidgets('anel de turma grande: um lugar só, ocupado ou livre, aparece',
      (tester) async {
    for (final taken in [1, 79]) {
      await _pump(
        tester,
        (_) => PalcoSeatRing(
          item: _class('x', [1], capacity: 80, taken: taken),
        ),
      );
      final arcs = <({double start, double sweep})>[];
      expect(
        find.descendant(
          of: find.byType(PalcoSeatRing),
          matching: find.byType(CustomPaint),
        ),
        paints
          ..everything((method, arguments) {
            if (method == #drawArc) {
              arcs.add(
                (
                  start: arguments[1] as double,
                  sweep: arguments[2] as double,
                ),
              );
            }
            return true;
          }),
      );
      final [occupied, open] = arcs;
      expect(occupied.sweep, greaterThan(0), reason: '$taken de 80');
      expect(open.sweep, greaterThan(0), reason: '$taken de 80');
      expect(occupied.sweep > open.sweep, taken == 79);
      // Um não passa por cima do outro, em nenhuma das duas pontas.
      expect(open.start, greaterThan(occupied.start + occupied.sweep));
      expect(
        open.start + open.sweep,
        lessThan(occupied.start + 2 * math.pi),
      );
    }
  });

  group('planos', () {
    Widget plans(ClassOriginTone tone, List<DirectoryPlan> list) => PalcoPlans(
          plans: list,
          note: palcoPlansNote(_cfc),
          tone: tone,
          padding: const EdgeInsets.symmetric(horizontal: 16),
        );

    testWidgets('nome, preço, detalhe e a nota; o destacado é maior',
        (tester) async {
      await _pump(tester, (t) => plans(t, _cfc.plans), width: 390);
      expect(find.text('Mensal 2×'), findsOneWidget);
      expect(find.text('R\$ 260/mês'), findsOneWidget);
      expect(find.text('2× por semana'), findsOneWidget);
      expect(find.text('R\$ 60/aula'), findsOneWidget);
      expect(find.textContaining('Cobrado pela arena.'), findsOneWidget);

      Size card(String label) => tester.getSize(find.bySemanticsLabel(label));
      expect(
        card('Mensal 1×. R\$ 180/mês. 1× por semana'),
        const Size(138, 112),
      );
      expect(
        card('Mensal 2×, em destaque. R\$ 260/mês. 2× por semana'),
        const Size(164, 128),
      );
      expect(card('Aula avulsa. R\$ 60/aula'), const Size(138, 112));
    });

    testWidgets('a rolagem para com o destacado no meio', (tester) async {
      await _pump(tester, (t) => plans(t, _cfc.plans), width: 390);
      await tester.drag(find.text('Mensal 2×'), const Offset(-60, 0));
      await tester.pumpAndSettle();
      final featured = tester.getCenter(
        find.bySemanticsLabel(RegExp('em destaque')),
      );
      expect(
        featured.dx,
        closeTo(tester.getCenter(find.byType(PalcoPlans)).dx, 1),
      );
    });

    /// Com o carrossel já montado em outra medida, dá para chegar ao último
    /// plano e, na volta, o destacado para no meio.
    Future<void> expectReachesEnds(WidgetTester tester) async {
      final carousel = find.descendant(
        of: find.byType(PalcoPlans),
        matching: find.byType(Scrollable),
      );
      final position = tester.state<ScrollableState>(carousel).position;
      expect(position.maxScrollExtent, greaterThan(0));

      await tester.drag(carousel, Offset(-position.maxScrollExtent * 0.9, 0));
      await tester.pumpAndSettle();
      expect(position.pixels, closeTo(position.maxScrollExtent, 1));

      final middle = tester.getCenter(find.byType(PalcoPlans)).dx;
      double featured() =>
          tester.getCenter(find.bySemanticsLabel(RegExp('em destaque'))).dx;
      await tester.drag(carousel, Offset(middle - featured() - 15, 0));
      await tester.pumpAndSettle();
      expect(featured(), closeTo(middle, 1));
    }

    testWidgets('a tela estreita com o carrossel montado', (tester) async {
      final width = ValueNotifier<double>(844);
      addTearDown(width.dispose);
      await _pump(
        tester,
        (t) => ValueListenableBuilder(
          valueListenable: width,
          builder: (_, w, _) => Align(
            alignment: Alignment.topLeft,
            child: SizedBox(width: w, child: plans(t, _cfc.plans)),
          ),
        ),
        width: 844,
      );
      tester.view.physicalSize = const Size(900, 6000);
      await tester.pump();
      expect(tester.getSize(find.byType(PalcoPlans)).width, 844);

      width.value = 390;
      await tester.pump();
      await expectReachesEnds(tester);
    });

    testWidgets('a lista de planos cresce com o carrossel montado',
        (tester) async {
      final list = ValueNotifier([_cfc.plans.first]);
      addTearDown(list.dispose);
      await _pump(
        tester,
        (t) => ValueListenableBuilder(
          valueListenable: list,
          builder: (_, value, _) => plans(t, value),
        ),
        width: 390,
      );
      list.value = _cfc.plans;
      await tester.pump();
      await expectReachesEnds(tester);
    });

    testWidgets('um plano só ocupa a linha; nenhum some', (tester) async {
      await _pump(tester, (t) => plans(t, [_cfc.plans.last]), width: 390);
      expect(
        tester.getSize(find.bySemanticsLabel('Aula avulsa. R\$ 60/aula')).width,
        358,
      );
      await _pump(tester, (t) => plans(t, const []), width: 390);
      expect(tester.getSize(find.byType(PalcoPlans)).height, 0);
    });
  });

  testWidgets('experimental: grátis com observação, e paga sem',
      (tester) async {
    var taps = 0;
    await _pump(
      tester,
      (_) => PalcoTrialCard(
        key: const Key('class-provider-trial'),
        trial: _cfc.trial!,
        onTap: () => taps++,
      ),
    );
    expect(
      find.bySemanticsLabel(
        'Experimental grátis. Chegue 10 minutos antes. A arena empresta a bola.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('class-provider-trial')));
    expect(taps, 1);

    await _pump(
      tester,
      (_) => PalcoTrialCard(
        trial: const DirectoryTrial(priceReais: 49.9),
        onTap: () {},
      ),
    );
    expect(find.text('Experimental R\$ 49,90'), findsOneWidget);
    expect(find.text('Escolha a turma e o dia para agendar.'), findsOneWidget);
  });

  testWidgets('professores: quem tem conta abre o perfil', (tester) async {
    final opened = <String>[];
    await _pump(
      tester,
      (t) => PalcoStaff(
        people: _cfc.professors,
        tone: t,
        onOpenProfile: opened.add,
      ),
    );
    expect(find.text('Ver perfil'), findsNWidgets(3));
    expect(find.text('CS'), findsOneWidget);
    expect(find.bySemanticsLabel('Ver perfil de Rafa Dias'), findsOneWidget);
    await tester.tap(find.byKey(const Key('class-staff-carla')));
    expect(opened, ['carla']);

    await _pump(
      tester,
      (t) => PalcoStaff(people: _ct.professors, tone: t, onOpenProfile: (_) {}),
      kind: ClassProviderKind.center,
    );
    expect(find.byType(CachedNetworkImage), findsOneWidget);
    expect(find.text('Ver perfil'), findsNWidgets(2));
    expect(find.bySemanticsLabel('Nina, Técnica'), findsOneWidget);
  });

  group('locais', () {
    testWidgets('endereço, distância e WhatsApp', (tester) async {
      var taps = 0;
      await _pump(
        tester,
        (t) => PalcoPlaces(detail: _cfc, tone: t, onContact: () => taps++),
      );
      expect(find.text('CFC'), findsOneWidget);
      expect(find.text('1,2 km'), findsOneWidget);
      expect(find.text('Estacionamento no local'), findsOneWidget);
      expect(find.text('Fale com a arena'), findsOneWidget);
      expect(
        find.bySemanticsLabel(
          'Arena CFC, a 1,2 km. Av. Beira-Rio, 1200 · Praia de Belas. '
          'Estacionamento no local',
        ),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('class-provider-whatsapp')));
      expect(taps, 1);
    });

    testWidgets('CT com vários locais, sem telefone', (tester) async {
      await _pump(
        tester,
        (t) => PalcoPlaces(detail: _ct, tone: t, onContact: null),
        kind: ClassProviderKind.center,
      );
      expect(find.text('Praia de Ipanema'), findsOneWidget);
      expect(find.byIcon(Icons.location_on_outlined), findsNWidgets(2));
      expect(find.byKey(const Key('class-provider-whatsapp')), findsNothing);
    });
  });

  testWidgets('sobre: sem descrição fica só a contagem', (tester) async {
    final count = palcoCountLine(_cfc.classes);
    await _pump(
      tester,
      (_) => PalcoAbout(description: _cfc.description, countLine: count),
    );
    expect(find.text('6 turmas · 8 aulas por semana'), findsOneWidget);
    expect(find.byType(Text), findsNWidgets(2));
    await _pump(tester, (_) => PalcoAbout(description: '', countLine: count));
    expect(find.byType(Text), findsOneWidget);
  });

  group('doca', () {
    final button = find.byKey(const Key('class-provider-contact'));

    testWidgets('experimental: 72 de altura e o toque', (tester) async {
      var taps = 0;
      await _pump(
        tester,
        (t) => PalcoDockBar(
          state: _dock(_cfc, _t2),
          tone: t,
          onAction: () => taps++,
        ),
      );
      expect(find.text('Agendar'), findsOneWidget);
      expect(find.text('Seg 19:00 · Experimental grátis'), findsOneWidget);
      expect(tester.getSize(find.byType(PalcoDockBar)).height, 72);
      expect(tester.getSize(button).height, 56);
      expect(
        tester.widget<PalcoIcon>(find.byType(PalcoIcon)).glyph,
        PalcoGlyph.calendar,
      );
      await tester.tap(button);
      expect(taps, 1);
    });

    testWidgets('sem telefone o botão fica desligado', (tester) async {
      var taps = 0;
      await _pump(
        tester,
        (t) => PalcoDockBar(
          state: _dock(_sul, _s1, hasContact: false),
          tone: t,
          onAction: () => taps++,
        ),
      );
      await tester.tap(button);
      expect(taps, 0);
      expect(find.text('Seg 18:00 · Sem contato publicado'), findsOneWidget);
      expect(
        tester.getSemantics(button),
        matchesSemantics(
          label: 'Pedir lista de espera de Beach Iniciante pelo WhatsApp',
          isButton: true,
          hasEnabledState: true,
        ),
      );
    });

    testWidgets('nada escolhido a 390 cabe na linha do desenho',
        (tester) async {
      await _pump(
        tester,
        (t) => PalcoDockBar(state: _dock(_sul, null), tone: t, onAction: () {}),
      );
      expect(find.text('Sem vaga na semana'), findsOneWidget);
      expect(find.byType(PalcoIcon), findsOneWidget);
      expect(tester.getSize(find.byType(PalcoDockBar)).height, 72);
    });

    testWidgets('sem espaço o botão desce para a linha de baixo',
        (tester) async {
      await _pump(
        tester,
        (t) => PalcoDockBar(state: _dock(_sul, null), tone: t, onAction: () {}),
        width: 288,
        textScale: 2,
      );
      expect(
        tester.getTopLeft(button).dy,
        greaterThan(tester.getBottomLeft(find.text('Sem vaga na semana')).dy),
      );
      expect(tester.getSize(button).width, 288 - 16);
    });
  });

  group('nada estoura', () {
    /// As peças todas em coluna, com os dados do desenho e os que quebram.
    Widget everything(ClassOriginTone tone, double page) {
      final inner = page - 32;
      Widget boxed(Widget child) => Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: child,
          );
      final sunday = _class('dom', [7], capacity: 40, taken: 1);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final d in [_cfc, _sul]) ...[
            boxed(
              PalcoSheetHeader(
                summary: palcoSummary(d.classes, athleteLevel: _mid),
                priceFrom: palcoPriceFrom(d.plans),
                tone: tone,
                onSeePlans: () {},
              ),
            ),
            for (final extra in [
              const <DirectoryClass>[],
              [sunday]
            ])
              boxed(
                PalcoDayRail(
                  days: palcoDays(
                    [...d.classes, ...extra],
                    today: _monday,
                    athleteLevel: _mid,
                  ),
                  selected: _monday,
                  onChanged: (_) {},
                  tone: tone,
                ),
              ),
            PalcoPlans(
              plans: d.plans,
              note: palcoPlansNote(d),
              tone: tone,
              padding: const EdgeInsets.symmetric(horizontal: 16),
            ),
          ],
          PalcoProgramChips(
            programs: _ct.programs,
            selected: null,
            onChanged: (_) {},
            tone: tone,
            padding: const EdgeInsets.symmetric(horizontal: 16),
          ),
          PalcoPlans(
            plans: const [
              DirectoryPlan(
                name: 'Pacote família com acompanhamento individual',
                kind: 'package',
                priceReais: 12999.9,
                description: 'Quatro pessoas da mesma família, com horário '
                    'livre em qualquer turma que tenha vaga na semana.',
                featured: true,
              ),
              DirectoryPlan(name: 'Avulsa', kind: 'single', priceReais: 60),
            ],
            note: '',
            tone: tone,
            padding: const EdgeInsets.symmetric(horizontal: 16),
          ),
          // A página do dia é mais estreita que a coluna.
          for (final item in [_t2, _s1, _longClass, _bareClass])
            Align(
              alignment: Alignment.centerLeft,
              child: SizedBox(
                width: inner - 28,
                child: _card(item, tone, selected: item == _t2, mine: true),
              ),
            ),
          for (final d in [_cfc, _sul, _ct]) ...[
            boxed(
              PalcoStaff(
                people: d.professors,
                tone: tone,
                onOpenProfile: (_) {},
              ),
            ),
            boxed(PalcoPlaces(detail: d, tone: tone, onContact: () {})),
          ],
          boxed(PalcoTrialCard(trial: _cfc.trial!, onTap: () {})),
          boxed(
            PalcoAbout(
              description: _cfc.description,
              countLine: palcoCountLine(_cfc.classes),
            ),
          ),
          for (final state in [
            _dock(_cfc, _t2),
            _dock(_cfc, _longClass),
            _dock(_sul, _s1),
            _dock(_sul, null),
            _dock(_ct, null, hasContact: false),
          ])
            boxed(PalcoDockBar(state: state, tone: tone, onAction: () {})),
        ],
      );
    }

    for (final (width, scale) in [
      (390.0, 1.0),
      (390.0, 1.3),
      (320.0, 1.0),
      (320.0, 1.3),
      (320.0, 2.0),
      (640.0, 1.0),
    ]) {
      for (final brightness in Brightness.values) {
        testWidgets(
            '${width.toInt()} a ${(scale * 100).toInt()}%, ${brightness.name}',
            (tester) async {
          await _pump(
            tester,
            (t) => SingleChildScrollView(child: everything(t, width)),
            kind: brightness == Brightness.dark
                ? ClassProviderKind.arena
                : ClassProviderKind.center,
            width: width,
            textScale: scale,
            brightness: brightness,
          );
          expect(tester.takeException(), isNull);
        });
      }
    }
  });
}
