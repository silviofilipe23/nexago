import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../../domain/login_credential_layout.dart';
import '../../../domain/login_credential_shape.dart';
import 'login_credential_written.dart';

/// Os maiores recados de cada lugar da peça: eles têm a altura reservada, para
/// nada pular quando um aparece.
const String _longestEmailNote = 'Não encontramos uma conta com este e-mail.';
const String _longestNote =
    'Credenciais inválidas. Verifique e-mail e senha.';
const String _longestFailure =
    '⚠ Login com e-mail e senha não está habilitado no projeto.';

/// A forma da credencial na letra do aparelho.
LoginCredentialShape loginShapeFor(BuildContext context) {
  final scaler = MediaQuery.textScalerOf(context);
  int linesOf(String text) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: loginNoteStyle()),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout(maxWidth: LoginCredentialShape.lineWidth);
    final lines = painter.computeLineMetrics().length;
    painter.dispose();
    return lines;
  }

  return LoginCredentialShape.of(
    letter: loginLetterOf(context),
    emailNoteLines: linesOf(_longestEmailNote),
    noteLines: math.max(linesOf(_longestNote), linesOf(_longestFailure)),
  );
}

/// Da linha da senha até o fim do botão Entrar, em pontos da peça, sem passar do
/// que cabe na vista junto com a própria senha.
double loginSubmitReach(LoginCredentialLayout layout, double visibleHeight) {
  final scale = layout.form.scale;
  final shape = layout.shape;
  final field = shape.passwordInput.bottom - shape.passwordLabel.top;
  final wanted = layout.isSideBySide
      ? shape.height - shape.passwordInput.bottom
      : (layout.formBottom - layout.form.top) / scale -
          shape.passwordInput.bottom;
  return math.min(wanted, visibleHeight / scale - field - _breathing);
}

const double _breathing = 32;

/// Quanto rolar para o recado aparecer inteiro; se não couber, do começo.
double loginMessageReveal(
  LoginCredentialLayout layout, {
  required bool isEmail,
  required double visibleHeight,
}) {
  final note = isEmail ? layout.shape.emailNote : layout.shape.note;
  final scale = layout.form.scale;
  final top = layout.form.top + note.top * scale;
  final bottom = layout.form.top + note.bottom * scale;
  return math.min(bottom + _noteMargin - visibleHeight, top - _noteMargin);
}

const double _noteMargin = 8;
