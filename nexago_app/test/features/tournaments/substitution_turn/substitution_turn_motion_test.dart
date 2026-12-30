import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../registration_spot/registration_terms_test_support.dart'
    show loadSpotFonts, settleSpot;
import 'substitution_turn_page_test_support.dart';
import 'substitution_turn_test_support.dart';

const _done = 'A troca está valendo';
const _impact = 'HapticFeedbackType.mediumImpact';

/// Quadro a quadro, o ângulo da peça.
Future<List<double>> _angles(WidgetTester tester, {int frames = 60}) async {
  final angles = <double>[];
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 16));
    angles.add(turnMotion(tester).angle);
  }
  return angles;
}

void main() {
  setUpAll(loadSpotFonts);

  group('prévia', () {
    testWidgets('arrastar gira a peça; soltar volta e não chama nada', (
      tester,
    ) async {
      final screen = await pumpTurn(tester);
      final finger = await dragTurn(tester);
      expect(turnMotion(tester).angle, greaterThan(40));

      await finger.up();
      await settleSpot(tester);
      expect(turnMotion(tester).angle, 0);
      expect(find.text('Mari viu'), findsOneWidget);
      expect(screen.server.reminded, isEmpty);
      expect(screen.server.cancelled, isEmpty);
    });

    testWidgets('solta com a peça toda virada, volta do mesmo jeito', (
      tester,
    ) async {
      await pumpTurn(tester);
      final finger = await dragTurn(tester);
      final motion = turnMotion(tester)..drag(400);
      await tester.pump();
      expect(find.text('PRÉVIA'), findsOneWidget);
      expect(motion.angle, inInclusiveRange(180, 188));
      await finger.up();
      await settleSpot(tester);
      expect(motion.angle, 0);
      expect(find.text(_done), findsNothing);
    });

    testWidgets('o eixo mostra como fica e volta sozinho', (tester) async {
      final screen = await pumpTurn(tester);
      await tapTurn(tester, turnAxis);
      expect(find.text('PRÉVIA'), findsOneWidget);
      expect(find.text('Bia e Mari'), findsOneWidget);
      expect(find.text('Só uma prévia.\nNada mudou.'), findsOneWidget);
      expect(screen.haptics, ['HapticFeedbackType.selectionClick']);

      await tester.pump(const Duration(milliseconds: 2300));
      await settleSpot(tester);
      expect(find.text('PRÉVIA'), findsNothing);
      expect(turnMotion(tester).angle, 0);
      expect(screen.server.reminded, isEmpty);
    });

    testWidgets('tocar no eixo de novo volta antes', (tester) async {
      await pumpTurn(tester);
      await tapTurn(tester, turnAxis);
      await tapTurn(tester, turnAxis);
      expect(turnMotion(tester).angle, 0);
    });

    testWidgets('em tela baixa, o arraste vertical rola e não gira', (
      tester,
    ) async {
      await pumpTurn(
        tester,
        size: const Size(360, 640),
        safeArea: EdgeInsets.zero,
      );
      final before = tester.getTopLeft(find.byKey(turnLeaving)).dy;
      await tester.drag(find.byKey(turnIncoming), const Offset(0, -80));
      await tester.pump();
      expect(turnMotion(tester).angle, 0);
      expect(
        tester.getTopLeft(find.byKey(turnLeaving)).dy,
        lessThan(before - 20),
      );
    });

    testWidgets('em tela baixa, o arraste para o lado ainda gira', (
      tester,
    ) async {
      await pumpTurn(
        tester,
        size: const Size(360, 640),
        safeArea: EdgeInsets.zero,
      );
      final finger = await dragTurn(tester);
      expect(turnMotion(tester).angle, greaterThan(20));
      await finger.up();
      await settleSpot(tester);
      expect(turnMotion(tester).angle, 0);
    });

    testWidgets('acabada a espera, a peça não gira', (tester) async {
      await pumpTurn(tester, invite: turnInvite(status: 'declined'));
      await tester.drag(
        find.byKey(const Key('turn-open-seat')),
        const Offset(-60, -60),
      );
      await tester.pump();
      expect(turnMotion(tester).angle, 0);
    });
  });

  group('aceite', () {
    testWidgets('a tela que vê o aceite gira uma vez, com retorno tátil', (
      tester,
    ) async {
      final screen = await pumpTurn(tester);
      screen.invites.add(turnInvite(status: 'accepted'));
      await tester.pump();
      final angles = await _angles(tester);
      expect(angles.first, lessThan(20));
      expect(angles.last, 180);
      expect(find.text(_done), findsOneWidget);
      expect(find.text('O app avisou Ana agora'), findsOneWidget);
      expect(screen.haptics, [_impact]);

      // Outro retorno do mesmo convite não gira de novo.
      screen.invites.add(turnInvite(status: 'accepted'));
      await tester.pump();
      expect((await _angles(tester, frames: 10)).toSet(), {180.0});
      expect(screen.haptics, [_impact]);
    });

    testWidgets('aberta já aceita, a cena final vem direto', (tester) async {
      final screen = await pumpTurn(
        tester,
        invite: turnInvite(status: 'accepted'),
      );
      expect(turnMotion(tester).angle, 180);
      expect(turnMotion(tester).isTurning, isFalse);
      expect(find.text(_done), findsOneWidget);
      expect(find.text('O app avisou Ana'), findsOneWidget);
      expect(screen.haptics, isEmpty);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('no meio do arraste, segue do ângulo em que está', (
      tester,
    ) async {
      final screen = await pumpTurn(tester);
      final finger = await dragTurn(tester);
      final held = turnMotion(tester).angle;
      expect(held, greaterThan(40));

      screen.invites.add(turnInvite(status: 'accepted'));
      await tester.pump();
      final angles = await _angles(tester, frames: 20);
      // O dedo que ainda está na tela não segura mais a peça.
      await finger.moveBy(const Offset(40, 40));
      await finger.up();
      angles.addAll(await _angles(tester));

      var last = held;
      for (final angle in angles) {
        expect(angle, greaterThanOrEqualTo(last - 0.01));
        expect(angle - last, lessThan(20), reason: 'sem salto');
        last = angle;
      }
      expect(last, 180);
      expect(find.text(_done), findsOneWidget);
    });

    testWidgets('no meio da prévia, também', (tester) async {
      final screen = await pumpTurn(tester);
      await tester.tap(find.byKey(turnAxis));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 310));
      final held = turnMotion(tester).angle;
      expect(held, inExclusiveRange(30, 150));

      screen.invites.add(turnInvite(status: 'accepted'));
      await tester.pump();
      final angles = await _angles(tester);
      expect(angles.first, greaterThanOrEqualTo(held));
      expect(angles.last, 180);
      await tester.pump(const Duration(seconds: 3));
      expect(turnMotion(tester).angle, 180);
    });
  });

  testWidgets('recusa com a peça virada: ela volta antes', (tester) async {
    final screen = await pumpTurn(tester);
    await tapTurn(tester, turnAxis);
    screen.invites.add(turnInvite(status: 'declined'));
    await settleSpot(tester);
    await settleSpot(tester);
    expect(turnMotion(tester).angle, 0);
    expect(turnMotion(tester).away, 1);
    expect(find.text('vai entrar'), findsOneWidget);
  });

  group('reduzir movimento', () {
    testWidgets('o aceite troca direto', (tester) async {
      final screen = await pumpTurn(tester, isStill: true);
      screen.invites.add(turnInvite(status: 'accepted'));
      await tester.pump();
      await tester.pump();
      expect(turnMotion(tester).angle, 180);
      expect(find.text(_done), findsOneWidget);
      expect(screen.haptics, [_impact]);
      await tester.pump();
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('a prévia e a recusa também', (tester) async {
      final screen = await pumpTurn(tester, isStill: true);
      await tester.tap(find.byKey(turnAxis));
      await tester.pump();
      expect(turnMotion(tester).angle, 180);
      await tester.tap(find.byKey(turnAxis));
      await tester.pump();
      expect(turnMotion(tester).angle, 0);

      screen.invites.add(turnInvite(status: 'declined'));
      await tester.pump();
      await tester.pump();
      expect(turnMotion(tester).away, 1);
    });
  });

  group('sair', () {
    // O teste falha sozinho se sobrar algum Timer ou Ticker.
    testWidgets('durante a prévia não deixa nada rodando', (tester) async {
      await pumpTurn(tester);
      await tapTurn(tester, turnAxis);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('durante o giro e logo após o lembrete, também não', (
      tester,
    ) async {
      final screen = await pumpTurn(tester);
      await tester.tap(find.byKey(turnPrimary));
      await tester.pump();
      screen.invites.add(turnInvite(status: 'accepted'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('só o brilho do anel se mexe na espera, e para com ela', (
      tester,
    ) async {
      final screen = await pumpTurn(tester);
      screen.invites.add(turnInvite(status: 'declined'));
      await settleSpot(tester);
      await tester.pump(const Duration(seconds: 1));
      expect(tester.hasRunningAnimations, isFalse);

      await tester.pumpWidget(const SizedBox());
      await pumpTurn(tester, isStill: true);
      await tester.pump(const Duration(seconds: 1));
      expect(tester.hasRunningAnimations, isFalse);
    });
  });
}
