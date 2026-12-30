import 'package:flutter/widgets.dart';

/// A marca nexaGO (o N vazado) em vetor, igual a `assets/images/nexago_logo.png`.
///
/// Para onde a marca é pintada junto com outra coisa, ou tem de estar no
/// primeiro quadro: a imagem do asset só aparece depois de decodificar.
Path nexaMarkPath(Rect rect) {
  final path = Path()
    ..moveTo(0, 30)
    ..quadraticBezierTo(0, 0, 30, 0)
    ..quadraticBezierTo(48, 0, 60, 15)
    ..lineTo(335, 290)
    ..lineTo(335, 65)
    ..lineTo(270, 65)
    ..lineTo(270, 138)
    ..lineTo(130, 0)
    ..lineTo(400, 0)
    ..lineTo(400, 370)
    ..quadraticBezierTo(400, 400, 370, 400)
    ..quadraticBezierTo(352, 400, 340, 385)
    ..lineTo(65, 110)
    ..lineTo(65, 335)
    ..lineTo(130, 335)
    ..lineTo(130, 260)
    ..lineTo(270, 400)
    ..lineTo(0, 400)
    ..close();
  final fit = Matrix4.translationValues(rect.left, rect.top, 0)
    ..multiply(
      Matrix4.diagonal3Values(
        rect.width / _drawnSide,
        rect.height / _drawnSide,
        1,
      ),
    );
  return path.transform(fit.storage);
}

const double _drawnSide = 400;
