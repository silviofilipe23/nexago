import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../../domain/credential_pose.dart';

/// Onde a peça e o texto de apoio ficam numa tela.
///
/// Em repouso a peça está no meio exato da tela, onde o sistema desenha a
/// marca ao abrir o app. Na demora e na falha ela abre lugar para o texto.
@immutable
class CredentialLayout {
  const CredentialLayout._({
    required this.center,
    required this.scale,
    required this.lift,
    required this.footer,
  });

  factory CredentialLayout.of({
    required Size size,
    required EdgeInsets padding,
    required double textHeight,
  }) {
    final isShort = size.height < _shortHeight && size.width > size.height;
    return isShort
        ? CredentialLayout._sideBySide(size, padding, textHeight)
        : CredentialLayout._stacked(size, padding, textHeight);
  }

  factory CredentialLayout._stacked(
    Size size,
    EdgeInsets padding,
    double textHeight,
  ) {
    const gap = CredentialStage.textGap;
    const card = CredentialStage.card;
    final bottom = math.max(padding.bottom + 8, _minBottomInset);
    final footerHeight = textHeight + actionsGap + actionsHeight;
    final anchored = size.height - bottom - footerHeight;
    final room = anchored - gap - padding.top - _topInset;
    final scale = math
        .min(size.width / CredentialStage.width, room / card.height)
        .clamp(_minScale, _maxScale)
        .toDouble();
    final middle = size.height / 2;
    final raised = middle + (card.height / 2 - _naturalLift) * scale + gap;
    final top = math.min(anchored, raised);
    final cardBottom = top - gap;
    final lift = cardBottom - (middle + card.height / 2 * scale);
    final width = math.min(size.width, _maxFooterWidth);
    return CredentialLayout._(
      center: size.center(Offset.zero),
      scale: scale,
      lift: Offset(0, math.min(0, lift) / scale),
      footer: Rect.fromLTWH(
        (size.width - width) / 2,
        top,
        width,
        footerHeight,
      ),
    );
  }

  /// Celular deitado: a peça vai para o lado do texto.
  factory CredentialLayout._sideBySide(
    Size size,
    EdgeInsets padding,
    double textHeight,
  ) {
    final height = textHeight + actionsGap + actionsHeight;
    final scale = (size.height / (CredentialStage.card.height + 48))
        .clamp(_minScale, 1)
        .toDouble();
    final left = size.width * 0.48;
    final width = math.min(
      size.width - left - padding.right - _topInset,
      _maxFooterWidth,
    );
    return CredentialLayout._(
      center: size.center(Offset.zero),
      scale: scale,
      lift: Offset((size.width * 0.27 - size.width / 2) / scale, 0),
      footer: Rect.fromLTWH(left, (size.height - height) / 2, width, height),
    );
  }

  static const double actionsGap = 34;
  static const double primaryHeight = 54;
  static const double secondaryHeight = 44;
  static const double actionsSpacing = 8;
  static const double actionsHeight =
      primaryHeight + actionsSpacing + secondaryHeight;

  static const double _shortHeight = 560;
  static const double _topInset = 12;
  static const double _minBottomInset = 16;
  static const double _naturalLift = 58;
  static const double _minScale = 0.35;
  static const double _maxScale = 1.25;
  static const double _maxFooterWidth = 440;

  /// Meio da peça em repouso.
  final Offset center;
  final double scale;

  /// Quanto a peça se desloca na demora e na falha, no palco.
  final Offset lift;

  /// O texto de apoio e as ações.
  final Rect footer;

  /// De coordenadas da tela para o palco.
  Offset toStage(Offset point) =>
      (point - center) / scale + CredentialStage.center;

  Rect rectToStage(Rect rect) =>
      Rect.fromPoints(toStage(rect.topLeft), toStage(rect.bottomRight));
}
