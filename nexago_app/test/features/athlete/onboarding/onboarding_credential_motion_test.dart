import 'dart:ui';

import 'package:flutter/painting.dart' show EdgeInsets;
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/athlete/onboarding/domain/onboarding_credential_layout.dart';
import 'package:nexago_app/features/athlete/onboarding/domain/onboarding_credential_motion.dart';

const _welcome = OnboardingOpeningStage.welcome;
const _step = OnboardingOpeningStage.primarySport;
const _sport = OnboardingCredentialField.sport;

void _run(OnboardingCredentialMotion motion, int ms) {
  for (var t = 0; t < ms; t += 16) {
    motion.advance(16);
  }
}

void main() {
  group('queda', () {
    test('o cordão desce, prende e levanta a peça', () {
      final motion = OnboardingCredentialMotion();
      expect([motion.lanyardAway, motion.waiting], [1, 1]);
      _run(motion, 420);
      expect(motion.lanyardAway, closeTo(0, 0.01));
      expect(motion.waiting, greaterThan(0.1));
      _run(motion, 600);
      expect(motion.waiting, 0);
      expect(motion.swing.abs(), greaterThan(0.01));
    });

    test('segurada, só cai depois de solta', () {
      final motion = OnboardingCredentialMotion(held: true);
      _run(motion, 3000);
      expect([motion.lanyardAway, motion.introduced(480)], [1, 0]);
      motion.drop();
      _run(motion, 1100);
      expect([motion.lanyardAway, motion.introduced(480)], [0, 1]);
    });
  });

  group('puxar', () {
    OnboardingCredentialMotion hanging([OnboardingOpeningStage at = _welcome]) {
      final motion = OnboardingCredentialMotion(stage: at);
      _run(motion, 9000);
      return motion..grab();
    }

    test('resiste cada vez mais e nunca passa do máximo', () {
      final motion = hanging();
      var last = 0.0;
      for (var dy = 100.0; dy <= 900; dy += 100) {
        motion.drag(0, dy);
        expect(motion.pull, inExclusiveRange(last, dy));
        last = motion.pull;
      }
      expect(last, lessThan(OnboardingCredentialMotion.maxPull));
    });

    test('abaixo do limite volta ao lugar; acima, começa', () {
      final short = hanging()..drag(0, 80);
      expect(short.isArmed, isFalse);
      expect(short.release(), OnboardingCredentialRelease.none);
      _run(short, 9000);
      expect(short.pull, closeTo(0, 0.01));

      final far = hanging()..drag(0, 200);
      expect(far.isArmed, isTrue);
      expect(far.release(), OnboardingCredentialRelease.start);
    });

    test('gesto tomado pelo sistema nunca começa', () {
      final motion = hanging()..drag(0, 300);
      expect(
        motion.release(cancelled: true),
        OnboardingCredentialRelease.none,
      );
    });

    test('no passo 1 puxar a faixa volta', () {
      final motion = hanging(_step)..drag(0, 90);
      expect(motion.isArmed, isFalse);
      expect(motion.release(), OnboardingCredentialRelease.goBack);
    });

    test('para o lado, inclina dentro do limite', () {
      final motion = hanging();
      final before = motion.tilt.y;
      motion.drag(2000, 0);
      _run(motion, 1500);
      expect(motion.tilt.y - before, inInclusiveRange(20, 46));
    });
  });

  group('relógio', () {
    test('para quando nada mais se move, em todas as telas', () {
      for (final stage in OnboardingOpeningStage.values) {
        final motion = OnboardingCredentialMotion(stage: stage);
        _run(motion, 1000);
        expect(motion.isResting, isFalse);
        _run(motion, 11000);
        expect(motion.isResting, isTrue, reason: stage.name);
      }
    });

    test('uma mudança no fim do balanço ainda roda até o fim', () {
      final motion = OnboardingCredentialMotion();
      _run(motion, 7400);
      motion.goTo(_step);
      while (!motion.isResting) {
        motion.advance(16);
      }
      expect(motion.travel, closeTo(1, 0.01));
      expect(motion.entered(360), 1);
    });

    test('um quadro perdido não faz as molas explodirem', () {
      final motion = OnboardingCredentialMotion()..goTo(_step);
      motion.advance(900);
      expect(motion.travel, inInclusiveRange(0.9, 1.1));
    });
  });

  test('escrever o esporte fura uma vez e solta um só pedaço', () {
    final motion = OnboardingCredentialMotion(stage: _step);
    expect(motion.cut(_sport), isNull);
    motion.writeSport();
    expect(motion.chad, 0);
    _run(motion, 1000);
    expect([motion.cut(_sport), motion.written, motion.chad], [1, 1, null]);

    motion.writeSport();
    expect([motion.cut(_sport), motion.written, motion.chad], [1, 0, null]);
  });

  group('passos', () {
    test('entre dois passos o que sai se apaga antes de o outro ficar', () {
      final motion = OnboardingCredentialMotion(stage: _step);
      _run(motion, 1000);
      motion.goTo(OnboardingOpeningStage.level);
      expect(motion.shown(_step), 1);
      _run(motion, 200);
      expect(motion.shown(_step), 0);
      expect(motion.shown(OnboardingOpeningStage.level), 1);
      expect(motion.travel, 1);
    });

    test('só o passo 3 mostra foto e nome, e puxar volta de qualquer um', () {
      for (final stage in OnboardingOpeningStage.values.skip(1)) {
        final motion = OnboardingCredentialMotion(stage: stage);
        final isProfile = stage == OnboardingOpeningStage.profile;
        expect(motion.reveal, isProfile ? 1 : 0);
        motion
          ..grab()
          ..drag(0, 90);
        expect(motion.release(), OnboardingCredentialRelease.goBack);
      }
    });

    test('ao concluir fura o perfil, abre a peça e só então a leva', () {
      final motion =
          OnboardingCredentialMotion(stage: OnboardingOpeningStage.profile)
            ..tuck = 1;
      expect(motion.tuck, 1);
      motion.leave();
      _run(motion, 600);
      expect(motion.cut(OnboardingCredentialField.profile), 1);
      expect(motion.tuck, closeTo(0, 0.01));
      expect(motion.exit, 0);
      _run(motion, 400);
      expect(motion.exit, 1);
    });
  });

  test('com "reduzir movimento" tudo vai direto ao lugar', () {
    final motion = OnboardingCredentialMotion(still: true)..advance(16);
    expect(motion.isResting, isTrue);
    expect([motion.lanyardAway, motion.waiting, motion.swing], [0, 0, 0]);
    expect(motion.introduced(600), 1);
    motion
      ..goTo(_step)
      ..writeSport()
      ..advance(16);
    expect([motion.travel, motion.written, motion.chad], [1, 1, null]);
    expect(motion.isResting, isTrue);
  });

  group('layout', () {
    OnboardingCredentialLayout of(
      Size size, {
      EdgeInsets padding = EdgeInsets.zero,
      double footer = 253,
    }) =>
        OnboardingCredentialLayout.of(
          size: size,
          padding: padding,
          footerHeight: footer,
          hintHeight: 64,
        );

    test('390 × 844 é o desenho aprovado', () {
      final layout = of(
        const Size(390, 844),
        padding: const EdgeInsets.only(top: 59, bottom: 34),
      );
      expect(layout.rectOf(layout.welcome), const Rect.fromLTWH(39, 118, 312, 376));
      expect(layout.footer.top, 540);
      expect(layout.pullHint.top, 676);
      expect(layout.panel.top, closeTo(222.4, 0.2));
    });

    test('a peça e o texto nunca se cruzam nem saem da tela', () {
      for (final size in const [
        Size(320, 568),
        Size(360, 640),
        Size(430, 932),
        Size(568, 320),
        Size(844, 390),
        Size(1024, 1366),
        Size(1366, 1024),
      ]) {
        for (final footer in [230.0, 330.0]) {
          final layout = of(size, footer: footer);
          final card = layout.rectOf(layout.welcome);
          final screen = Offset.zero & size;
          expect(card.overlaps(layout.footer), isFalse, reason: '$size');
          for (final rect in [card, layout.footer, layout.panel]) {
            expect(screen.expandToInclude(rect), screen, reason: '$size $rect');
          }
        }
      }
    });
  });
}
