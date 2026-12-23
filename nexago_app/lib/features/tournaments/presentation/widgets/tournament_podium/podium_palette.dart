import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';

/// Cores de um degrau, apagado e aceso.
@immutable
class PodiumStepTones {
  const PodiumStepTones({
    required this.face,
    required this.faceLit,
    required this.top,
    required this.topLit,
    required this.numeral,
    required this.numeralLit,
    required this.beam,
  });

  /// Gradiente vertical da face: de cima para a base.
  final (Color, Color) face;
  final (Color, Color) faceLit;

  /// Tampo do bloco, sempre mais claro que a face.
  final Color top;
  final Color topLit;
  final Color numeral;
  final Color numeralLit;

  /// Facho de luz atrás do degrau aceso, já com a transparência.
  final Color beam;
}

/// Cores do pódio resolvidas pelo tema.
///
/// O ouro fica no bloco do campeão sempre; prata e bronze acendem em tom
/// médio, para nunca passarem o 1º.
@immutable
class PodiumPalette {
  const PodiumPalette._(this._colors);

  factory PodiumPalette.of(BuildContext context) =>
      PodiumPalette._(context.themeColors);

  final AppThemeColors _colors;

  static const _metals = [
    Color(0xFFE3B341),
    Color(0xFFB8C0CC),
    Color(0xFFCE8946),
  ];

  /// No claro o metal cru some no fundo (ouro ~1,8:1): o texto usa o mesmo
  /// matiz escurecido, ≥ 4,5:1 no canvas e nas superfícies.
  static const _metalTextLight = [
    Color(0xFF7A5608),
    Color(0xFF515B69),
    Color(0xFF87491A),
  ];

  static const _litFills = [
    Color(0xFFE3B341),
    Color(0xFF626A77),
    Color(0xFF84552B),
  ];

  static const _dark = [
    PodiumStepTones(
      face: (Color(0xFFCF9F35), Color(0xFF8A661F)),
      faceLit: (Color(0xFFF0C252), Color(0xFFC6942A)),
      top: Color(0xFFD9B25A),
      topLit: Color(0xFFF8E0A0),
      numeral: AppColors.canvas,
      numeralLit: AppColors.canvas,
      beam: Color(0x5CE3B341),
    ),
    PodiumStepTones(
      face: (Color(0xFF22252A), Color(0xFF0D0E10)),
      faceLit: (Color(0xFF626A77), Color(0xFF3A404A)),
      top: Color(0xFF3A3A41),
      topLit: Color(0xFF8E97A4),
      numeral: Color(0xFFB8C0CC),
      numeralLit: AppColors.onSurface,
      beam: Color(0x33B8C0CC),
    ),
    PodiumStepTones(
      face: (Color(0xFF281E17), Color(0xFF0F0C0A)),
      faceLit: (Color(0xFF84552B), Color(0xFF4C3019)),
      top: Color(0xFF3A3A41),
      topLit: Color(0xFFB57C49),
      numeral: Color(0xFFCE8946),
      numeralLit: AppColors.onSurface,
      beam: Color(0x38CE8946),
    ),
  ];

  static const _light = [
    PodiumStepTones(
      face: (Color(0xFFE2B548), Color(0xFFBF902E)),
      faceLit: (Color(0xFFF3C858), Color(0xFFD5A135)),
      top: Color(0xFFEBCB7C),
      topLit: Color(0xFFFAE3A6),
      numeral: AppColors.canvas,
      numeralLit: AppColors.canvas,
      beam: Color(0x59E9BE55),
    ),
    PodiumStepTones(
      face: (Color(0xFFD6DCE4), Color(0xFFBCC4CF)),
      faceLit: (Color(0xFF7C8695), Color(0xFF596270)),
      top: Color(0xFFE6EAEF),
      topLit: Color(0xFFAEB7C4),
      numeral: Color(0xFF667180),
      numeralLit: AppColors.white,
      beam: Color(0x33A9BAD2),
    ),
    PodiumStepTones(
      face: (Color(0xFFECD4BD), Color(0xFFDAB694)),
      faceLit: (Color(0xFFAF703A), Color(0xFF824E23)),
      top: Color(0xFFF5E6D7),
      topLit: Color(0xFFD6A373),
      numeral: Color(0xFF9A5A24),
      numeralLit: AppColors.white,
      beam: Color(0x40D79A62),
    ),
  ];

  bool get _isDark => _colors.isDark;

  static int _index(int place) => place.clamp(1, 3) - 1;

  /// Cor da medalha para texto e detalhe sobre as superfícies do tema.
  Color medal(int place) =>
      (_isDark ? _metals : _metalTextLight)[_index(place)];

  /// Tinta legível sobre um fundo cheio de [medal].
  Color onMedal(int place) => _isDark ? AppColors.canvas : AppColors.white;

  /// O metal cru, igual nos dois temas: anel dos avatares, nunca texto.
  Color metal(int place) => _metals[_index(place)];

  /// Tom médio e chapado do degrau aceso (ouro cheio no 1º), para o painel
  /// repetir a cor do palco na fase decisiva da campanha.
  Color litFill(int place) => _litFills[_index(place)];

  /// Tinta legível sobre [litFill].
  Color onLitFill(int place) =>
      place == 1 ? AppColors.canvas : AppColors.onSurface;

  PodiumStepTones step(int place) => (_isDark ? _dark : _light)[_index(place)];

  /// Fundo da tela, e o recorte que aponta para o painel.
  Color get ground => _colors.canvas;
  Color get ink => _colors.onSurface;

  /// Segundas linhas: mais claro que o `onSurfaceMuted` no escuro.
  Color get softInk =>
      _isDark ? const Color(0xFFC2C2CA) : _colors.onSurfaceMuted;

  /// Fio de luz na quina entre o tampo e a face.
  Color get edge => _isDark ? const Color(0x47FFFFFF) : const Color(0x99FFFFFF);

  /// Sombra dos avatares no tampo.
  Color get contactShadow =>
      _isDark ? const Color(0x99020203) : const Color(0x52020203);

  Color get avatarFill => _isDark ? _colors.surfaceSheet : AppColors.white;

  /// Contorno do avatar sem medalha (finalistas e faixa).
  Color get avatarOutline =>
      _isDark ? const Color(0x52FFFFFF) : const Color(0x3D020203);

  /// Selo "Você": o contraste do tema (claro no escuro, escuro no claro).
  Color get viewerPill => _colors.onSurface;
  Color get onViewerPill => _colors.canvas;

  // Final por jogar: um bloco neutro, ainda sem medalha.
  (Color, Color) get slabFace => _isDark
      ? (const Color(0xFF212126), const Color(0xFF0E0E10))
      : (const Color(0xFFE3DFD8), const Color(0xFFD3CEC5));
  Color get slabTop =>
      _isDark ? const Color(0xFF3A3A41) : const Color(0xFFEFECE6);
  Color get slabBeam =>
      _isDark ? const Color(0x33FFFFFF) : const Color(0x33C9BFAE);
  Color get slabSoftInk =>
      _isDark ? const Color(0xFFC2C2CA) : const Color(0xFF55524D);

  // Faixa de quem ficou fora do pódio.
  Color get strip => _colors.surfaceSheet;
  Color get stripSelected =>
      _isDark ? const Color(0xFF3E444E) : const Color(0xFFC9CFD8);

  /// Fora do pódio não há medalha: a fase decisiva da campanha vai num neutro
  /// cheio, par do [litFill] dos degraus.
  Color get outsiderFill =>
      _isDark ? const Color(0xFF3E444E) : const Color(0xFF626A77);
  Color get onOutsiderFill => AppColors.onSurface;

  Color stripSoftInk({required bool selected}) {
    if (_isDark) return selected ? const Color(0xFFE2E2E8) : softInk;
    return const Color(0xFF55524D);
  }
}
