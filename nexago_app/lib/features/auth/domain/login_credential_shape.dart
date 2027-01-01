import 'dart:math' as math;
import 'dart:ui' show Offset, Rect;

import 'package:flutter/foundation.dart';

/// As linhas da credencial do login, em pontos dela (312 de largura). A altura
/// de cada uma acompanha a letra do aparelho: ali se escreve de verdade.
@immutable
class LoginCredentialShape {
  const LoginCredentialShape._({
    required this.emailLabel,
    required this.emailInput,
    required this.emailNote,
    required this.passwordLabel,
    required this.passwordInput,
    required this.note,
    required this.forgot,
  });

  /// [letter] é quanto a letra do aparelho cresce; [emailNoteLines] e
  /// [noteLines], as linhas que o maior recado de cada campo ocupa.
  factory LoginCredentialShape.of({
    double letter = 1,
    int emailNoteLines = 1,
    int noteLines = 2,
  }) {
    final label = labelHeight * letter;
    final input = inputHeight * math.max(1, letter);
    final line = noteHeight * letter;
    Rect row(double top, double height, {double right = _right}) =>
        Rect.fromLTRB(inset, top, right, top + height);

    final emailLabel = row(_labelTop, label, right: _besideDisc);
    final emailInput = row(math.max(emailLabel.bottom, _belowDisc), input);
    final emailNote = row(emailInput.bottom + _noteGap, line * emailNoteLines);
    final passwordLabel = row(emailNote.bottom + _rowGap, label);
    final passwordInput = row(passwordLabel.bottom, input, right: _besideEye);
    final note = row(passwordInput.bottom + _noteGap, line * noteLines);
    return LoginCredentialShape._(
      emailLabel: emailLabel,
      emailInput: emailInput,
      emailNote: emailNote,
      passwordLabel: passwordLabel,
      passwordInput: passwordInput,
      note: note,
      forgot: row(note.bottom, math.max(_forgotHeight, 24 * letter)),
    );
  }

  static const double width = 312;
  static const double radius = 28;
  static const double inset = 22;
  static const double punchRadius = 15;
  static const double labelHeight = 17;
  static const double inputHeight = 38;
  static const double noteHeight = 16;

  /// A marca e o disco do canto.
  static const Rect mark = Rect.fromLTWH(22, 22, 30, 30);
  static const Rect disc = Rect.fromLTWH(234, 22, 56, 56);

  static const double _right = width - inset;
  static const double _besideDisc = 226;
  static const double _belowDisc = 84;
  static const double _labelTop = 70;
  static const double _noteGap = 3;
  static const double _rowGap = 4;
  static const double _forgotHeight = 40;
  static const double _bottom = 6;

  /// O olho tem a ponta da linha só para ele.
  static const double eyeSide = 46;
  static const double _besideEye = _right - eyeSide + 8;

  final Rect emailLabel;
  final Rect emailInput;

  /// O recado do e-mail, embaixo da linha dele.
  final Rect emailNote;
  final Rect passwordLabel;
  final Rect passwordInput;

  /// O recado da senha, ou da falha que não é de campo nenhum.
  final Rect note;
  final Rect forgot;

  double get height => forgot.bottom + _bottom;

  Rect get bounds => Rect.fromLTWH(0, 0, width, height);

  /// Onde cada campo é escrito, de ponta a ponta.
  Offset get emailLine => Offset(inset, emailInput.bottom + 1);
  Offset get passwordLine => Offset(inset, passwordInput.bottom + 1);
  static const double lineWidth = _right - inset;

  Offset get emailPunch => Offset(width, emailInput.center.dy);
  Offset get passwordPunch => Offset(width, passwordInput.center.dy);

  /// O olho, na ponta da linha da senha.
  Rect get eye => Rect.fromCenter(
        center: Offset(_right - eyeSide / 2 + 8, passwordInput.center.dy),
        width: eyeSide,
        height: eyeSide,
      );

  @override
  bool operator ==(Object other) =>
      other is LoginCredentialShape &&
      other.emailInput == emailInput &&
      other.passwordInput == passwordInput &&
      other.note == note &&
      other.forgot == forgot;

  @override
  int get hashCode => Object.hash(emailInput, passwordInput, note, forgot);
}

/// Os furos da senha: um a cada [step], e mais juntos quando não cabem.
@immutable
class LoginPasswordHoles {
  const LoginPasswordHoles._(this.step, this.radius);

  factory LoginPasswordHoles.of(int count, {required double width}) {
    final step = math.min(_step, width / math.max(1, count));
    return LoginPasswordHoles._(step, math.min(_radius, step * 0.34));
  }

  static const double _step = 16.5;
  static const double _radius = 5.3;

  final double step;
  final double radius;

  Offset centerOf(int index, Rect input) =>
      Offset(input.left + step * (index + 0.5), input.center.dy);
}
