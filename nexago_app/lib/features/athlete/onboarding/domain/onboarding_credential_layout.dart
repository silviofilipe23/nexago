import 'dart:math' as math;
import 'dart:ui' show Offset, Rect, Size;

import 'package:flutter/painting.dart' show EdgeInsets;
import 'package:flutter/foundation.dart';

import '../../../auth/domain/credential_motion.dart';
import 'onboarding_credential_shape.dart';

/// Onde a peça fica numa tela, e quanto ela cresce.
typedef OnboardingCredentialSeat = ({double top, double scale});

/// Onde ficam a credencial e o que vai em volta dela, numa tela qualquer. O
/// desenho aprovado é o caso 390 × 844.
@immutable
class OnboardingCredentialLayout {
  const OnboardingCredentialLayout._({
    required this.centerX,
    required this.welcome,
    required this.step,
    required this.profile,
    required this.tucked,
    required this.footer,
    required this.pullHint,
    required this.panel,
    required this.profilePanel,
    required this.isSideBySide,
  });

  /// [footerHeight] é a altura do texto e do botão das boas-vindas na letra do
  /// aparelho; [hintHeight], a do recado de quem está puxando.
  factory OnboardingCredentialLayout.of({
    required Size size,
    required EdgeInsets padding,
    required double footerHeight,
    required double hintHeight,
  }) =>
      isSideBySideAt(size)
          ? OnboardingCredentialLayout._sideBySide(
              size,
              padding,
              footerHeight,
              hintHeight,
            )
          : OnboardingCredentialLayout._stacked(
              size,
              padding,
              footerHeight,
              hintHeight,
            );

  factory OnboardingCredentialLayout._stacked(
    Size size,
    EdgeInsets padding,
    double footerHeight,
    double hintHeight,
  ) {
    final card = OnboardingCredentialCard.size;
    final bottom = padding.bottom + _bottomInset;
    final room = size.height - padding.top - bottom - footerHeight;
    final widest = size.width / _designWidth;
    final scale = math
        .min(widest, room / (_lanyard + card.height + _footerGap))
        .clamp(_minScale, _maxScale)
        .toDouble();
    final used = (_lanyard + card.height + _footerGap) * scale;
    final slack = math.max(0.0, room - used);
    // Sobra pouca: fica em volta da peça, com o botão no polegar. Sobra muita
    // (tablet): a peça e o texto descem juntos para o meio.
    final lift = math.max(0.0, slack - _looseSlack) / 2;
    final top = padding.top + _lanyard * scale + (slack - lift) / 2;
    final cardBottom = top + card.height * scale;
    final footerTop = math.max(
      cardBottom + _footerGap * scale,
      size.height - bottom - footerHeight - lift,
    );
    final footerWidth = footerWidthOf(size, padding);

    final shrink = size.height < _shortHeight ? _shortStrip : 1.0;
    final stripScale =
        math.min(size.width / _designWidth, _maxScale) * _stripGrowth * shrink;
    final stripBottom = padding.top + _stripHeight * stripScale;
    final panelWidth = math.min(size.width, _maxPanelWidth);
    final panel = Rect.fromLTWH(
      (size.width - panelWidth) / 2,
      stripBottom,
      panelWidth,
      math.min(size.height - bottom - stripBottom, _maxPanelHeight),
    );
    final profileScale =
        math.min(size.width / _designWidth, _maxScale) * _stripGrowth;
    final tucked = (top: padding.top + _tuckedTop, scale: profileScale);
    return OnboardingCredentialLayout._(
      centerX: size.width / 2,
      welcome: (top: top, scale: scale),
      step: (top: stripBottom - card.height * stripScale, scale: stripScale),
      profile: (
        top: padding.top + _profileLanyard * profileScale,
        scale: profileScale,
      ),
      tucked: tucked,
      footer: Rect.fromLTRB(
        (size.width - footerWidth) / 2,
        footerTop,
        (size.width + footerWidth) / 2,
        math.min(size.height - bottom, footerTop + footerHeight),
      ),
      pullHint: Rect.fromLTWH(
        0,
        math.min(cardBottom + _hintGap, size.height - bottom - hintHeight),
        size.width,
        hintHeight,
      ),
      panel: panel,
      profilePanel: Rect.fromLTRB(
        panel.left,
        tucked.top +
            OnboardingCredentialShape.tuckedHeight * profileScale +
            _tuckedGap,
        panel.right,
        panel.bottom,
      ),
      isSideBySide: false,
    );
  }

  /// Celular deitado: a peça fica pendurada à esquerda em todas as telas.
  factory OnboardingCredentialLayout._sideBySide(
    Size size,
    EdgeInsets padding,
    double footerHeight,
    double hintHeight,
  ) {
    final card = OnboardingCredentialCard.size;
    final scale = ((size.height - padding.vertical - _sideInset) /
            (_sideLanyard + card.height))
        .clamp(_minScale, 1)
        .toDouble();
    final seat = (
      top: padding.top + _sideLanyard * scale,
      scale: scale,
    );
    final left = size.width * _sideSplit;
    final width = footerWidthOf(size, padding);
    final available = size.height - padding.vertical - 2 * _sideInset;
    final height = math.min(footerHeight, available);
    final panel = Rect.fromLTWH(
      left,
      padding.top,
      width,
      size.height - padding.vertical - _sideInset,
    );
    return OnboardingCredentialLayout._(
      centerX: padding.left + (left - padding.left) / 2,
      welcome: seat,
      step: seat,
      profile: seat,
      tucked: seat,
      footer: Rect.fromLTWH(
        left,
        padding.top + _sideInset + (available - height) / 2,
        width,
        height,
      ),
      pullHint: Rect.fromLTWH(
        left,
        math.max(padding.top, (size.height - hintHeight) / 2),
        width,
        hintHeight,
      ),
      panel: panel,
      profilePanel: panel,
      isSideBySide: true,
    );
  }

  static bool isSideBySideAt(Size size) =>
      size.height < 560 && size.width > size.height;

  /// A largura do texto das boas-vindas, margens incluídas.
  static double footerWidthOf(Size size, EdgeInsets padding) =>
      isSideBySideAt(size)
          ? math.min(
              size.width * (1 - _sideSplit) - padding.right - _sideInset,
              _maxPanelWidth,
            )
          : math.min(size.width, _maxFooterWidth);

  static const double _designWidth = 390;
  static const double _bottomInset = 17;

  /// Da zona segura ao topo da peça: o que se vê do cordão.
  static const double _lanyard = 59;
  static const double _sideLanyard = 44;
  static const double _footerGap = 46;
  static const double _hintGap = 182;
  static const double _looseSlack = 90;

  /// A faixa do passo 1 mostra a peça de "Esporte" para baixo.
  static const double _stripHeight = 148.5;
  static const double _stripGrowth = 1.1;
  static const double _shortHeight = 700;
  static const double _shortStrip = 0.78;

  /// No passo 3 a borda de cima aparece, com um pedaço do cordão.
  static const double _profileLanyard = 20;
  static const double _tuckedTop = 4;
  static const double _tuckedGap = 2;

  static const double _minScale = 0.36;
  static const double _maxScale = 1.35;
  static const double _maxFooterWidth = 440;
  static const double _maxPanelWidth = 560;
  static const double _maxPanelHeight = 820;
  static const double _sideInset = 12;
  static const double _sideSplit = 0.46;

  final double centerX;
  final OnboardingCredentialSeat welcome;
  final OnboardingCredentialSeat step;

  /// O passo 3, com a peça aberta e encolhida.
  final OnboardingCredentialSeat profile;
  final OnboardingCredentialSeat tucked;

  /// Título, frase, botão e dica das boas-vindas.
  final Rect footer;

  /// "Solte para começar".
  final Rect pullHint;

  /// Os passos 1 e 2, da base da faixa até embaixo.
  final Rect panel;

  /// O passo 3, da base da peça encolhida até embaixo.
  final Rect profilePanel;

  /// Deitado a peça não sobe: o que está nela continua à vista.
  final bool isSideBySide;

  /// Quanto a peça do passo 3 encolhe na tela: os campos rolam isto e só
  /// então passam por baixo dela.
  double get profileCollapse => isSideBySide
      ? 0
      : rectOf(profile, height: OnboardingCredentialShape.profileHeight)
              .bottom -
          rectOf(tucked, height: OnboardingCredentialShape.tuckedHeight).bottom;

  OnboardingCredentialSeat seatAt(
    double travel, {
    double reveal = 0,
    double tuck = 0,
  }) {
    final strip = _between(welcome, step, travel);
    if (reveal == 0) return strip;
    return _between(strip, _between(profile, tucked, tuck), reveal);
  }

  static OnboardingCredentialSeat _between(
    OnboardingCredentialSeat from,
    OnboardingCredentialSeat to,
    double at,
  ) =>
      (
        top: credentialLerp(from.top, to.top, at),
        scale: credentialLerp(from.scale, to.scale, at),
      );

  /// A forma da peça. Deitado ela é sempre a inteira.
  OnboardingCredentialShape shapeAt(double reveal, double tuck) =>
      isSideBySide
          ? OnboardingCredentialShape.full
          : OnboardingCredentialShape.at(reveal, tuck);

  Rect rectOf(
    OnboardingCredentialSeat seat, {
    double height = OnboardingCredentialShape.fullHeight,
  }) =>
      Rect.fromLTWH(
        centerX - OnboardingCredentialCard.size.width / 2 * seat.scale,
        seat.top,
        OnboardingCredentialCard.size.width * seat.scale,
        height * seat.scale,
      );

  /// Onde a peça espera o cordão, solta: o ponto de encontro com a credencial
  /// da abertura do app.
  Rect get waitingRect =>
      rectOf(welcome).shift(Offset(0, waitingDrop * welcome.scale));

  static const double waitingDrop = 100;
}
