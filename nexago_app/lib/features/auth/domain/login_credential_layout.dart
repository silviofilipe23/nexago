import 'dart:math' as math;
import 'dart:ui' show Offset, Rect, Size;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show EdgeInsets;

import 'credential_motion.dart';
import 'login_credential_shape.dart';

/// Onde a peça fica: o meio dela, a borda de cima e quanto cresce.
typedef LoginCredentialSeat = ({double centerX, double top, double scale});

/// Onde ficam a credencial do login e o que vai em volta, numa tela qualquer.
/// O desenho aprovado é o caso 390 × 844.
@immutable
class LoginCredentialLayout {
  const LoginCredentialLayout._({
    required this.shape,
    required this.cover,
    required this.form,
    required this.footer,
    required this.submit,
    required this.back,
    required this.isSideBySide,
  });

  /// [footerHeight] é a altura dos textos e botões da capa na letra do
  /// aparelho.
  factory LoginCredentialLayout.of({
    required Size size,
    required EdgeInsets padding,
    required LoginCredentialShape shape,
    required double footerHeight,
  }) =>
      isSideBySideAt(size)
          ? LoginCredentialLayout._sideBySide(
              size, padding, shape, footerHeight)
          : LoginCredentialLayout._stacked(size, padding, shape, footerHeight);

  factory LoginCredentialLayout._stacked(
    Size size,
    EdgeInsets padding,
    LoginCredentialShape shape,
    double footerHeight,
  ) {
    final centerX = size.width / 2;
    final bottom = math.max(padding.bottom + _bottomInset, _minBottom);
    final margin = size.width < _narrow ? _narrowMargin : _margin;
    final widest = math.min(
      (size.width - 2 * margin) / LoginCredentialShape.width,
      _maxScale,
    );

    final room = size.height - padding.top - bottom - footerHeight;
    final coverScale = math
        .min(widest, (room - _footerGap) / (_lanyard + shape.height))
        .clamp(_minScale, _maxScale)
        .toDouble();
    final used = (_lanyard + shape.height) * coverScale + _footerGap;
    final slack = math.max(0.0, room - used);
    // Sobra pouca: fica em volta da peça, com os botões no polegar. Sobra muita
    // (tablet): a peça e o texto descem juntos para o meio.
    final lift = math.max(0.0, slack - _looseSlack) / 2;
    final coverTop =
        padding.top + _lanyard * coverScale + (slack - lift) * _slackAbove;
    final footerTop = math.max(
      coverTop + shape.height * coverScale + _footerGap,
      size.height - bottom - footerHeight - lift,
    );
    final footerWidth = footerWidthOf(size, padding);

    final height = shape.height * widest;
    final needed = height + _submitGap + submitHeight;
    final formSlack = math.max(
      0.0,
      size.height * _aboveKeyboard - padding.top - _formLanyard - needed,
    );
    final formTop = padding.top + _formLanyard + formSlack / 2;
    return LoginCredentialLayout._(
      shape: shape,
      cover: (centerX: centerX, top: coverTop, scale: coverScale),
      form: (centerX: centerX, top: formTop, scale: widest),
      footer: Rect.fromLTRB(
        centerX - footerWidth / 2,
        footerTop,
        centerX + footerWidth / 2,
        math.max(footerTop, size.height - bottom - lift),
      ),
      submit: Rect.fromLTWH(
        centerX - LoginCredentialShape.width / 2 * widest,
        formTop + height + _submitGap,
        LoginCredentialShape.width * widest,
        submitHeight,
      ),
      back: Offset(_backInset, padding.top),
      isSideBySide: false,
    );
  }

  /// Celular deitado: a peça fica à esquerda e o resto ao lado dela. Com o
  /// teclado a peça rola; o botão fica parado, sempre à mão.
  factory LoginCredentialLayout._sideBySide(
    Size size,
    EdgeInsets padding,
    LoginCredentialShape shape,
    double footerHeight,
  ) {
    final split = size.width * _sideSplit;
    final left = padding.left + _backInset;
    final width = footerWidthOf(size, padding);
    final coverScale = ((size.height - padding.vertical - _sideInset) /
            (_sideLanyard + shape.height))
        .clamp(_minScale, 1)
        .toDouble();
    final formLeft = left + backSide + _sideInset;
    final formScale = math.min(
      1.0,
      (split - _sideInset - formLeft) / LoginCredentialShape.width,
    );
    final available = size.height - padding.vertical - 2 * _sideInset;
    final height = math.min(footerHeight, available);
    return LoginCredentialLayout._(
      shape: shape,
      cover: (
        centerX: (padding.left + split) / 2,
        top: padding.top + _sideLanyard * coverScale,
        scale: coverScale,
      ),
      form: (
        centerX: formLeft + LoginCredentialShape.width / 2 * formScale,
        top: padding.top + _sideLanyard * formScale,
        scale: formScale,
      ),
      footer: Rect.fromLTWH(
        split,
        padding.top + _sideInset + (available - height) / 2,
        width,
        height,
      ),
      submit: Rect.fromLTWH(
        split + _margin,
        padding.top + _sideInset,
        width - 2 * _margin,
        submitHeight,
      ),
      back: Offset(left, math.max(padding.top, _sideInset)),
      isSideBySide: true,
    );
  }

  static bool isSideBySideAt(Size size) =>
      size.height < 560 && size.width > size.height;

  /// A largura dos textos da capa, margens incluídas.
  static double footerWidthOf(Size size, EdgeInsets padding) =>
      isSideBySideAt(size)
          ? math.min(
              size.width * (1 - _sideSplit) - padding.right - _sideInset,
              _maxFooterWidth,
            )
          : math.min(size.width, _maxFooterWidth);

  static const double submitHeight = 58;
  static const double backSide = 48;

  static const double _margin = 24;
  static const double _narrowMargin = 20;
  static const double _narrow = 360;
  static const double _bottomInset = 6;
  static const double _minBottom = 20;

  /// Da zona segura ao topo da peça: o que se vê do cordão.
  static const double _lanyard = 54;
  static const double _sideLanyard = 44;
  static const double _formLanyard = 48;
  static const double _footerGap = 26;
  static const double _looseSlack = 130;
  static const double _slackAbove = 0.4;
  static const double _submitGap = 9;

  /// O teclado come mais ou menos a outra parte da tela.
  static const double _aboveKeyboard = 0.55;
  static const double _aboveKeys = 4;
  static const double _backInset = 16;
  static const double _minScale = 0.24;
  static const double _maxScale = 1.35;
  static const double _maxFooterWidth = 440;
  static const double _sideInset = 12;
  static const double _sideSplit = 0.5;

  final LoginCredentialShape shape;

  /// A peça pendurada na capa e de frente com os campos.
  final LoginCredentialSeat cover;
  final LoginCredentialSeat form;

  /// Título, frase e botões da capa.
  final Rect footer;

  /// O botão Entrar, sem a rolagem.
  final Rect submit;

  /// Canto de cima do botão Voltar.
  final Offset back;

  /// Deitado, o botão Entrar não rola com a peça.
  final bool isSideBySide;

  /// Até onde os campos precisam rolar.
  double get formBottom => isSideBySide
      ? rectOf(form).bottom + _sideInset
      : submit.bottom + _aboveKeys;

  LoginCredentialSeat seatAt(double open) => (
        centerX: credentialLerp(cover.centerX, form.centerX, open),
        top: credentialLerp(cover.top, form.top, open),
        scale: credentialLerp(cover.scale, form.scale, open),
      );

  Rect rectOf(LoginCredentialSeat seat) => Rect.fromLTWH(
        seat.centerX - LoginCredentialShape.width / 2 * seat.scale,
        seat.top,
        LoginCredentialShape.width * seat.scale,
        shape.height * seat.scale,
      );
}
