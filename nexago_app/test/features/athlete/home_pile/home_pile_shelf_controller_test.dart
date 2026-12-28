import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/home_pile/home_pile_shelf_controller.dart';

const double _travel = 336;

void main() {
  late HomePileShelfController controller;

  Future<void> attach(WidgetTester tester, {bool reducesMotion = false}) async {
    controller = HomePileShelfController()
      ..attach(vsync: tester, reducesMotion: () => reducesMotion);
    addTearDown(controller.dispose);
    await tester.pumpWidget(const SizedBox());
  }

  test('sem a prateleira montada, abre e fecha direto', () {
    final loose = HomePileShelfController();
    addTearDown(loose.dispose);

    loose.open();
    expect((loose.progress.value, loose.isOpen.value), (1, true));
    loose.toggle();
    expect((loose.progress.value, loose.isOpen.value), (0, false));
  });

  testWidgets('abre com mola: passa pelo meio e para em 1', (tester) async {
    await attach(tester);
    controller.open();
    expect(controller.isOpen.value, isTrue);

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    expect(controller.progress.value, inExclusiveRange(0, 1));

    await tester.pumpAndSettle();
    expect(controller.progress.value, 1);
    expect(controller.position.value, 1);
  });

  testWidgets('soltar devagar vai para o encaixe mais perto', (tester) async {
    await attach(tester);
    controller
      ..grab()
      ..dragBy(0.45)
      ..release(velocity: 100, travel: _travel);
    await tester.pumpAndSettle();
    expect(controller.progress.value, 0);

    controller
      ..grab()
      ..dragBy(0.55)
      ..release(velocity: -100, travel: _travel);
    await tester.pumpAndSettle();
    expect(controller.progress.value, 1);
  });

  testWidgets('peteleco decide pela direção, em qualquer ponto', (
    tester,
  ) async {
    await attach(tester);
    controller
      ..grab()
      ..dragBy(0.1)
      ..release(velocity: 900, travel: _travel);
    await tester.pumpAndSettle();
    expect(controller.progress.value, 1);

    controller
      ..grab()
      ..dragBy(-0.1)
      ..release(velocity: -900, travel: _travel);
    await tester.pumpAndSettle();
    expect(controller.progress.value, 0);
  });

  testWidgets('a velocidade do dedo alimenta a mola', (tester) async {
    await attach(tester);
    Future<double> after(double velocity) async {
      controller
        ..reset()
        ..grab()
        ..dragBy(0.6)
        ..release(velocity: velocity, travel: _travel);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
      final reached = controller.position.value;
      await tester.pumpAndSettle();
      return reached;
    }

    expect(await after(2000), greaterThan(await after(0)));
  });

  testWidgets('além dos encaixes o dedo encontra resistência', (tester) async {
    await attach(tester);
    controller
      ..grab()
      ..dragBy(-0.5);
    expect(controller.position.value, closeTo(-0.1, 1e-9));
    expect(controller.progress.value, 0);

    controller.dragBy(2);
    expect(controller.position.value, closeTo(1.1, 1e-9));
    expect(controller.progress.value, 1);
  });

  testWidgets('pegar no meio do caminho continua de onde está', (tester) async {
    await attach(tester);
    controller.open();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    final caught = controller.position.value;

    controller
      ..grab()
      ..dragBy(0.05);
    expect(controller.position.value, closeTo(caught + 0.05, 1e-9));
  });

  testWidgets('reduzir movimento: vai direto', (tester) async {
    await attach(tester, reducesMotion: true);
    controller.open();
    expect(controller.progress.value, 1);
  });

  testWidgets('desmontada no meio, volta já no encaixe', (tester) async {
    await attach(tester);
    controller.open();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    controller.detach();
    controller.attach(vsync: tester, reducesMotion: () => false);
    await tester.pump();
    expect(controller.position.value, 1);
    expect(controller.progress.value, 1);
  });
}
