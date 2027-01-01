import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/auth/domain/login_credential_layout.dart';
import 'package:nexago_app/features/auth/domain/login_credential_motion.dart';
import 'package:nexago_app/features/auth/domain/login_credential_shape.dart';
import 'package:nexago_app/features/auth/domain/login_form_check.dart';

void _run(LoginCredentialMotion motion, double ms) {
  for (var t = 0.0; t < ms; t += 16) {
    motion.advance(16);
  }
}

LoginCredentialMotion _hanging() {
  final motion = LoginCredentialMotion()..drop();
  _run(motion, 3000);
  return motion;
}

void main() {
  group('a credencial do login', () {
    test('cai, balança e para', () {
      final motion = LoginCredentialMotion()..drop();

      expect(motion.isResting, isFalse);
      _run(motion, 12000);

      expect(motion.isResting, isTrue);
      expect(motion.open, 0);
    });

    test('puxada até o ponto, pede os campos', () {
      final motion = _hanging()
        ..grab()
        ..drag(4, 110);

      expect(motion.isArmed, isTrue);
      expect(motion.release(), LoginCredentialRelease.openForm);
    });

    test('jogada para qualquer lado, pede o cadastro', () {
      for (final dx in [130.0, -130.0]) {
        final motion = _hanging()
          ..grab()
          ..drag(dx, 30);

        expect(motion.release(), LoginCredentialRelease.signUp);
      }
    });

    test('arrasto curto não pede nada e a peça volta', () {
      final motion = _hanging()
        ..grab()
        ..drag(50, 10);

      expect(motion.isArmed, isFalse);
      expect(motion.release(), LoginCredentialRelease.none);
      _run(motion, 12000);
      expect(motion.turn, closeTo(0, 0.1));
      expect(motion.isResting, isTrue);
    });

    test('gesto tomado pelo sistema não pede nada', () {
      final motion = _hanging()
        ..grab()
        ..drag(0, 120);

      expect(
        motion.release(cancelled: true),
        LoginCredentialRelease.none,
      );
    });

    test('com os campos abertos fica de frente e parada', () {
      final motion = _hanging()..openForm();

      _run(motion, 12000);

      expect(motion.open, 1);
      expect(motion.tilt, (x: 0.0, y: 0.0, z: 0.0));
      expect(motion.swing, 0);
      expect(motion.isResting, isTrue);
    });

    test('com os campos abertos, puxar envia e o lado não conta', () {
      final motion = _hanging()..openForm();
      _run(motion, 3000);

      motion
        ..grab()
        ..drag(160, 0);
      expect(motion.turn, 0);
      expect(motion.isArmed, isFalse);

      motion.drag(0, 110);
      expect(motion.release(), LoginCredentialRelease.submit);
    });

    test('vira inteira para o lado em que foi jogada', () {
      final motion = _hanging()
        ..grab()
        ..drag(-130, 0)
        ..release()
        ..toss();

      _run(motion, 4000);

      expect(motion.turn, closeTo(-180, 0.5));
    });

    test('recusada balança e volta ao lugar', () {
      final motion = _hanging()..openForm();
      _run(motion, 3000);

      motion.refuse();
      _run(motion, 48);
      expect(motion.shake.abs(), greaterThan(4));

      _run(motion, 12000);
      expect(motion.shake, closeTo(0, 0.1));
      expect(motion.isResting, isTrue);
    });

    test('a senha fura uma letra por vez e fecha as apagadas', () {
      final motion = _hanging()..punch(3);
      expect(motion.holes, 3);
      expect(motion.hole(2), 0);

      _run(motion, 900);
      expect(motion.hole(0), closeTo(1, 0.01));
      expect(motion.chad(0), isNull);

      motion.punch(1);
      expect(motion.holes, 1);
    });

    test('enviando a luz corre e o relógio não dorme', () {
      final motion = _hanging()..startSending();
      _run(motion, 12000);

      expect(motion.sweep, isNotNull);
      expect(motion.isResting, isFalse);

      motion.stopSending();
      _run(motion, 12000);
      expect(motion.sweep, isNull);
      expect(motion.isResting, isTrue);
    });

    test('com menos movimento tudo vai direto ao fim', () {
      final motion = LoginCredentialMotion(still: true)
        ..drop()
        ..openForm()
        ..punch(4)
        ..refuse();
      motion.advance(16);

      expect(motion.open, 1);
      expect(motion.hole(3), 1);
      expect(motion.chad(3), isNull);
      expect(motion.shake, 0);
      expect(motion.isResting, isTrue);
    });
  });

  group('o lugar das coisas', () {
    const cases = [
      (Size(320, 568), EdgeInsets.only(top: 20)),
      (Size(360, 640), EdgeInsets.only(top: 24)),
      (Size(390, 844), EdgeInsets.only(top: 59, bottom: 34)),
      (Size(430, 932), EdgeInsets.only(top: 59, bottom: 34)),
      (Size(1024, 1366), EdgeInsets.only(top: 24, bottom: 20)),
      (Size(844, 390), EdgeInsets.fromLTRB(59, 0, 59, 21)),
    ];

    for (final (size, padding) in cases) {
      test('cabe em ${size.width.toInt()}×${size.height.toInt()}', () {
        final layout = LoginCredentialLayout.of(
          size: size,
          padding: padding,
          shape: LoginCredentialShape.of(),
          footerHeight: 240,
        );
        final cover = layout.rectOf(layout.cover);

        expect(cover.left, greaterThanOrEqualTo(0));
        expect(cover.right, lessThanOrEqualTo(size.width));
        expect(layout.footer.overlaps(cover), isFalse);
        expect(layout.footer.bottom, lessThanOrEqualTo(size.height));
        expect(layout.submit.height, greaterThanOrEqualTo(48));
        expect(
          (layout.back & const Size.square(LoginCredentialLayout.backSide))
              .deflate(0.5)
              .overlaps(layout.rectOf(layout.form)),
          isFalse,
        );
      });
    }

    test('no celular do desenho os campos e o botão cabem sobre o teclado', () {
      final layout = LoginCredentialLayout.of(
        size: const Size(390, 844),
        padding: const EdgeInsets.only(top: 59, bottom: 34),
        shape: LoginCredentialShape.of(emailNoteLines: 2),
        footerHeight: 240,
      );

      expect(layout.formBottom, lessThanOrEqualTo(844 - 336));
    });

    test('as linhas não se atropelam em letra nenhuma', () {
      for (final letter in [0.9, 1.0, 1.3, 2.0]) {
        final shape = LoginCredentialShape.of(letter: letter, noteLines: 3);
        final rows = [
          shape.emailLabel,
          shape.emailInput,
          shape.emailNote,
          shape.passwordLabel,
          shape.passwordInput,
          shape.note,
          shape.forgot,
        ];
        for (var i = 1; i < rows.length; i++) {
          expect(rows[i].top, greaterThanOrEqualTo(rows[i - 1].bottom));
        }
        expect(shape.emailInput.overlaps(LoginCredentialShape.disc), isFalse);
      }
    });

    test('a senha comprida cabe na linha', () {
      final input = LoginCredentialShape.of().passwordInput;
      for (final count in [1, 8, 20, 64]) {
        final holes = LoginPasswordHoles.of(count, width: input.width);
        expect(
          holes.centerOf(count - 1, input).dx + holes.radius,
          lessThanOrEqualTo(input.right),
        );
      }
    });
  });

  group('a validação', () {
    test('pede o que falta', () {
      final errors = checkLoginForm(email: '', password: '');
      expect(errors.email, 'Informe o e-mail');
      expect(errors.password, 'Informe a senha');
    });

    test('recusa e-mail torto e aceita o certo', () {
      expect(
        checkLoginForm(email: 'bia@', password: 'x').email,
        'E-mail inválido',
      );
      final ok = checkLoginForm(email: 'bia@email.com', password: 'x');
      expect(ok.email, isNull);
      expect(ok.password, isNull);
    });
  });
}
