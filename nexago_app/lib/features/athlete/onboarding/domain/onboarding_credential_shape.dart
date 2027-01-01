import 'dart:ui' show Offset, Rect, Size;

import 'package:flutter/foundation.dart';

import '../../../auth/domain/credential_motion.dart';
import 'onboarding_credential_motion.dart';

/// A peça do desenho aprovado, em pontos dela mesma.
abstract final class OnboardingCredentialCard {
  static const Size size = Size(312, OnboardingCredentialShape.fullHeight);
}

/// Onde fica uma linha da peça: o meio dela, o começo do rótulo e do valor, e o
/// tamanho em relação à peça inteira.
typedef OnboardingCredentialRow = ({
  double middle,
  double label,
  double value,
  double scale,
});

/// A forma da credencial. Inteira nas boas-vindas e na faixa; no passo 3 só com
/// foto, nome, esporte e nível; e, com os campos rolando, só com foto e nome.
///
/// A troca acontece com a borda de cima fora da tela: quem vê, vê a peça descer.
@immutable
class OnboardingCredentialShape {
  const OnboardingCredentialShape._({
    required this.height,
    required this.radius,
    required this.punchRadius,
    required this.slot,
    required this.mark,
    required this.reveal,
    required this.tuck,
  });

  factory OnboardingCredentialShape.at(double reveal, double tuck) {
    if (reveal == 0) return full;
    double lerp(double whole, double open, double tucked) => credentialLerp(
          whole,
          credentialLerp(open, tucked, tuck),
          reveal,
        );
    return OnboardingCredentialShape._(
      height: lerp(fullHeight, profileHeight, tuckedHeight),
      radius: lerp(28, 26, 20),
      punchRadius: lerp(_fullPunch, 10, 5),
      slot: credentialUnit(lerp(1, 1, -1)),
      mark: lerp(1, 0.6, 0),
      reveal: reveal,
      tuck: tuck,
    );
  }

  static const double fullHeight = 376;
  static const double profileHeight = 152;
  static const double tuckedHeight = 62;
  static const double _fullPunch = 15;

  static const OnboardingCredentialShape full = OnboardingCredentialShape._(
    height: fullHeight,
    radius: 28,
    punchRadius: _fullPunch,
    slot: 1,
    mark: 1,
    reveal: 0,
    tuck: 0,
  );

  final double height;
  final double radius;
  final double punchRadius;

  /// Quanto a fenda do cordão está aberta.
  final double slot;

  /// O tamanho do N do canto.
  final double mark;

  final double reveal;
  final double tuck;

  static const double _width = 312;

  /// O meio de cada linha da peça inteira, e do picote dela.
  static const Map<OnboardingCredentialField, double> _rows = {
    OnboardingCredentialField.account: 207,
    OnboardingCredentialField.sport: 250,
    OnboardingCredentialField.level: 293,
    OnboardingCredentialField.profile: 336,
  };

  static double _middleOf(OnboardingCredentialField field) => _rows[field] ?? 0;

  Offset punchOf(OnboardingCredentialField field) => Offset(
        _width,
        credentialLerp(
          _middleOf(field),
          credentialLerp(
            38 + 27.0 * field.index,
            12.5 + 12.3 * field.index,
            tuck,
          ),
          reveal,
        ),
      );

  OnboardingCredentialRow rowOf(OnboardingCredentialField field) => (
        middle: credentialLerp(
          _middleOf(field),
          109 + 23.0 * (field.index - 1),
          reveal,
        ),
        label: credentialLerp(24, 124, reveal),
        value: credentialLerp(102, 174, reveal),
        scale: credentialLerp(1, 0.78, reveal),
      );

  /// O disco da foto na peça inteira.
  static const Rect fullDisc = Rect.fromLTWH(226, 40, 62, 62);

  /// O disco do passo 3.
  Rect get profileDisc =>
      Rect.lerp(
        const Rect.fromLTWH(18, 36, 94, 94),
        const Rect.fromLTWH(10, 8, 46, 46),
        tuck,
      ) ??
      fullDisc;

  /// Onde tocar para trocar a foto.
  Rect get disc => reveal == 0 ? fullDisc : profileDisc;
}
