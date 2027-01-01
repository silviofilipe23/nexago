import 'package:flutter/material.dart';

import '../../../../../../core/theme/app_colors.dart';
import '../../../../../auth/presentation/widgets/auth_loading_credential/credential_palette.dart';

/// As cores da credencial da abertura do app ([CredentialPalette]) e o que esta
/// tem a mais: face com luz, película no N e o clarão atrás.
@immutable
class OnboardingCredentialTones {
  const OnboardingCredentialTones._({
    required this.palette,
    required this.face,
    required this.rim,
    required this.topLight,
    required this.film,
    required this.filmLine,
    required this.sheen,
    required this.band,
    required this.shadow,
    required this.glow,
    required this.veil,
    required this.accentText,
    required this.hintText,
    required this.control,
    required this.controlIcon,
    required this.disabledText,
    required this.field,
    required this.fieldLine,
    required this.step,
    required this.stepEdge,
    required this.climbed,
    required this.danger,
  });

  factory OnboardingCredentialTones.of(Brightness brightness) =>
      brightness == Brightness.dark ? _dark : _light;

  static final _dark = OnboardingCredentialTones._(
    palette: CredentialPalette.of(Brightness.dark),
    face: const [Color(0xFF2B2B31), Color(0xFF1B1B1F), Color(0xFF121215)],
    rim: const [Color(0x80FFFFFF), Color(0x24FFFFFF), Color(0x12FFFFFF)],
    topLight: const Color(0x80FFFFFF),
    film: const [
      Color(0x04FFFFFF),
      Color(0x05FFFFFF),
      Color(0x21FF9A5C),
      Color(0x05FFFFFF),
      Color(0x04FFFFFF),
    ],
    filmLine: const [
      Color(0x0DFFFFFF),
      Color(0x12FFFFFF),
      Color(0x99FFC7A3),
      Color(0x12FFFFFF),
      Color(0x0DFFFFFF),
    ],
    sheen: const [Color(0x33FFECE0), Color(0x12FFDCC8), Color(0x00FFFFFF)],
    band: const [
      Color(0x00FFFFFF),
      Color(0x16FFFFFF),
      Color(0x08FFFFFF),
      Color(0x00FFFFFF),
    ],
    shadow: const Color(0xBF000000),
    glow: const Color(0xFF9A3F0C),
    veil: AppColors.canvas,
    accentText: AppColors.brandHover,
    hintText: const Color(0xFFA6A6AF),
    control: AppColors.surfaceSheet,
    controlIcon: const Color(0xFFD5D5DA),
    disabledText: const Color(0xFF8E8E98),
    field: const Color(0xFF111114),
    fieldLine: const Color(0x1AFFFFFF),
    step: const Color(0xFF29292F),
    stepEdge: const Color(0xFF55555F),
    climbed: const Color(0xFF55240C),
    danger: AppColors.live,
  );

  static final _light = OnboardingCredentialTones._(
    palette: CredentialPalette.of(Brightness.light),
    face: const [Color(0xFFFFFFFF), Color(0xFFFCFAF7), Color(0xFFF1ECE4)],
    rim: const [Color(0x1F000000), Color(0x29000000), Color(0x33000000)],
    topLight: const Color(0xFFFFFFFF),
    film: const [
      Color(0x05000000),
      Color(0x05000000),
      Color(0x24FF6A1A),
      Color(0x05000000),
      Color(0x05000000),
    ],
    filmLine: const [
      Color(0x12000000),
      Color(0x14000000),
      Color(0x99FF6A1A),
      Color(0x14000000),
      Color(0x12000000),
    ],
    sheen: const [Color(0x1FFF9A5C), Color(0x0FFFB98C), Color(0x00FFFFFF)],
    band: const [
      Color(0x00FFFFFF),
      Color(0x99FFFFFF),
      Color(0x33FFFFFF),
      Color(0x00FFFFFF),
    ],
    shadow: const Color(0x38402A1A),
    glow: const Color(0x66FF8A4A),
    veil: AppColors.canvasLight,
    accentText: AppColors.brandTextLight,
    hintText: AppColors.onSurfaceMutedLight,
    control: const Color(0xFFEBE6DE),
    controlIcon: AppColors.onSurfaceLight,
    disabledText: AppColors.onSurfaceMutedLight,
    field: AppColors.white,
    fieldLine: const Color(0x1F000000),
    step: const Color(0xFFEAE4DA),
    stepEdge: const Color(0xFFA79F92),
    climbed: const Color(0xFFFFD2B5),
    danger: AppColors.liveLight,
  );

  final CredentialPalette palette;

  /// Do canto de cima ao de baixo.
  final List<Color> face;
  final List<Color> rim;
  final Color topLight;

  /// A película que muda de cor no N conforme a peça vira.
  final List<Color> film;
  final List<Color> filmLine;

  /// A mancha de luz e a faixa que cruza a peça.
  final List<Color> sheen;
  final List<Color> band;
  final Color shadow;

  /// O clarão atrás da peça e o véu que o apaga nos passos.
  final Color glow;
  final Color veil;

  final Color accentText;
  final Color hintText;

  /// Botões de ícone e o principal ainda travado.
  final Color control;
  final Color controlIcon;
  final Color disabledText;

  /// Os campos do passo 3 e o fundo da escada do passo 2.
  final Color field;
  final Color fieldLine;

  /// O degrau, a quina dele e o degrau já alcançado.
  final Color step;
  final Color stepEdge;
  final Color climbed;

  final Color danger;
}
