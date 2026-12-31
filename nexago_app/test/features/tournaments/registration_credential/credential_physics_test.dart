import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/registration_credential/credential_physics.dart';

void main() {
  int settle(CredentialPhysics p) {
    var frames = 0;
    while (!p.isSettled && frames < 1200) {
      p.step(1 / 60);
      frames++;
    }
    return frames;
  }

  test('vira para o verso e assenta sem passar do ponto', () {
    final p = CredentialPhysics()..turnTo(back: true);
    var furthest = 0.0;
    for (var i = 0; i < 90; i++) {
      p.step(1 / 60);
      if (p.angle > furthest) furthest = p.angle;
    }
    expect(p.angle, closeTo(180, 0.5));
    expect(furthest, lessThan(190));
    expect(p.isHeadingBack, isTrue);
    expect(settle(p), lessThan(600));
  });

  test('um arrasto curto volta; um longo ou um impulso vira', () {
    CredentialPhysics dragged(double dx, double velocity) => CredentialPhysics()
      ..hold()
      ..drag(dx)
      ..release(velocity);
    expect(dragged(40, 0).isHeadingBack, isFalse);
    expect(dragged(150, 0).isHeadingBack, isTrue);
    expect(dragged(-150, 0).isHeadingBack, isTrue);
    expect(dragged(40, 900).isHeadingBack, isTrue);
  });

  test('de novo na frente depois de uma volta inteira', () {
    final p = CredentialPhysics()
      ..turnTo(back: true)
      ..settle()
      ..turnTo(back: false);
    settle(p);
    p.settle();
    expect(p.angle, 0);
    expect(p.turned, 0);
  });

  test('um quadro muito lento não desanda a mola', () {
    final p = CredentialPhysics()
      ..push(3.4)
      ..turnTo(back: true);
    for (var i = 0; i < 40; i++) {
      p.step(2);
    }
    expect(p.angle.isFinite, isTrue);
    expect(p.angle, closeTo(180, 2));
  });
}
