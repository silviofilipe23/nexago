import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/auth/domain/credential_pose.dart';
import 'package:nexago_app/features/auth/domain/credential_progress.dart';
import 'package:nexago_app/features/auth/domain/post_login_step.dart';

const _home = CredentialHomeTarget(
  avatarRing: Rect.fromLTWH(16, 53, 48, 48),
  name: Offset(108, 77),
  nameSize: 22,
  card: Rect.fromLTWH(16, 180, 358, 412),
);

void main() {
  const start = CredentialProgress();
  final one = start.finish(PostLoginStep.account, 300);
  final two = one.finish(PostLoginStep.access, 800);
  final three = two.finish(PostLoginStep.profile, 1300);

  test('abre na marca de 96 no meio da tela, onde o sistema a deixou', () {
    final pose = CredentialPose.at(start, 0);

    expect(pose.mark.center, CredentialStage.center);
    expect(pose.mark.size, const Size.square(96));
    expect(pose.surface, 0);
    expect(pose.content, 0);
  });

  test('cada passo endireita a peça até ficar de frente', () {
    double tiltAt(CredentialProgress progress, double now) =>
        CredentialPose.at(progress, now).tilt.y.abs();

    final tilts = [
      tiltAt(start, 5000),
      tiltAt(one, 5000),
      tiltAt(two, 5000),
      tiltAt(three, 5000),
    ];
    expect(tilts[0], greaterThan(tilts[1]));
    expect(tilts[1], greaterThan(tilts[2]));
    expect(tilts[2], greaterThan(0));
    expect(CredentialPose.at(three, 5000).isFlat, isTrue);
  });

  test('só o picote em curso respira', () {
    List<double> glowAt(double now) => [
          for (final punch in CredentialPose.at(one, now).punches) punch.glow,
        ];

    expect(glowAt(2000)[1], isNot(closeTo(glowAt(2400)[1], 0.01)));
    expect([glowAt(2000)[0], glowAt(2000)[2]], [0, 0]);
  });

  test('na falha nada mais se mexe depois que a peça se acomoda', () {
    final failed = one.fail(2000);
    CredentialPose at(double now) => CredentialPose.at(failed, now);
    const rest = 2000 + CredentialPose.failureSettlesMs;

    for (final now in [rest + 400, rest + 5000]) {
      expect(at(now).card, at(rest).card);
      expect(at(now).tilt, at(rest).tilt);
      expect(at(now).punches, at(rest).punches);
      expect(at(now).failure, at(rest).failure);
    }
    expect(at(rest).failure.opacity, 1);
    expect(at(rest).card.top, lessThan(CredentialStage.card.top));
  });

  test('a demora e a falha usam o mesmo lugar, uma de cada vez', () {
    final slow = one.slowDown(5000);

    expect(CredentialPose.at(slow, 6000).slowText.opacity, 1);
    expect(CredentialPose.at(slow, 6000).failure.opacity, 0);
    final failed = CredentialPose.at(slow.fail(6000), 7000);
    expect(failed.slowText.opacity, 0);
    expect(failed.failure.opacity, 1);
  });

  test('com "reduzir movimento" a peça já nasce montada e parada', () {
    final first = CredentialPose.at(one, 300, still: true);
    final later = CredentialPose.at(one, 900, still: true);

    expect(first.isFlat, isTrue);
    expect([first.surface, first.content, first.lineOpacity], [1, 1, 1]);
    expect(first.card, CredentialStage.card);
    expect(later.punches, first.punches);
  });

  group('entrega', () {
    final leaving = three.leave(1540);

    test('o disco pousa no avatar e o nome na saudação', () {
      final landed = CredentialPose.at(
        leaving,
        1540 + 400,
        nameSize: 52,
        home: _home,
      );

      expect(landed.disc.origin, _home.avatarRing.topLeft);
      expect(landed.disc.scale * CredentialStage.discSide, closeTo(48, 0.01));
      expect(landed.name.scale * 52, closeTo(22, 0.01));
      expect(landed.name.greeting, 1);
      expect(landed.exit.backdrop, 0);
      expect(landed.exit.landing, 0);
    });

    test('o avatar de verdade aparece antes de o da peça sair', () {
      for (var now = 1540.0; now < 1540 + 400; now += 5) {
        final exit = CredentialPose.at(leaving, now, home: _home).exit;
        if (exit.landing < 1) expect(exit.cover, 0);
      }
    });

    test('para outro destino ela encolhe pouco e some em até 320 ms', () {
      final total = CredentialExitPose.totalMs(still: false, toHome: false);
      expect(total, lessThanOrEqualTo(320));

      final exit = CredentialPose.at(leaving, 1540 + total).exit;
      expect([exit.card, exit.backdrop], [0, 0]);
      expect(exit.scale, inInclusiveRange(0.9, 1));
    });

    test('nas boas-vindas a peça chega vazia e só então dá lugar à de lá', () {
      const card = Rect.fromLTWH(39, 200, 312, 376);
      const tilt = (x: 5.0, y: -17.0, z: -1.4);
      final total = CredentialExitPose.totalMs(
        still: false,
        toHome: false,
        toWelcome: true,
      );
      CredentialPose at(double now) => CredentialPose.at(
            leaving,
            now,
            welcome: const CredentialWelcomeTarget(card: card, tilt: tilt),
          );
      for (var now = 1540.0; now <= 1540 + total; now += 10) {
        final pose = at(now);
        // Dois nomes ao mesmo tempo seriam duas credenciais.
        if (pose.exit.card < 1) {
          expect([pose.name.opacity, pose.disc.opacity], [0, 0]);
        }
      }
      final landed = at(1540 + total);
      expect(landed.exit.card, 0);
      expect(landed.tilt.y, closeTo(tilt.y, 1));
      expect(
        CredentialStage.card.width * landed.exit.scale,
        closeTo(card.width, 2),
      );
    });

    test('com "reduzir movimento" sobra um fade curto, sem encolher', () {
      final exit = CredentialPose.at(leaving, 1540 + 80, still: true).exit;
      expect(exit.card, closeTo(0.5, 0.01));
      expect(exit.scale, 1);
    });
  });

  test('nenhuma opacidade sai de 0 a 1 em instante nenhum', () {
    final slow = one.slowDown(900);
    final stories = [
      three.leave(1540),
      slow.fail(1200),
      slow.fail(1200).resume(2100),
    ];
    for (final progress in stories) {
      for (final home in [null, _home]) {
        for (var now = 0.0; now < 3000; now += 4) {
          final pose = CredentialPose.at(progress, now, home: home);
          final opacities = [
            pose.cardOpacity,
            pose.surface,
            pose.content,
            pose.edge,
            pose.markOpacity,
            pose.slotOpacity,
            pose.lineOpacity,
            pose.name.opacity,
            pose.name.greeting,
            pose.name.lastName,
            pose.disc.opacity,
            pose.disc.avatar,
            pose.slowText.opacity,
            pose.failure.opacity,
            for (final punch in pose.punches) punch.outlineOpacity,
          ];
          expect(opacities, everyElement(inInclusiveRange(0, 1)));
        }
      }
    }
  });
}
