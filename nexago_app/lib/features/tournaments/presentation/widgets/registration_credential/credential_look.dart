import 'package:flutter/material.dart';

import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../athlete/presentation/widgets/class_ticket/class_ticket_look.dart';
import '../../../domain/registration_credential/credential_front.dart';

/// Medidas, cores e tempos da credencial. As medidas são as da largura 390: a
/// tela inteira é desenhada nela e ampliada para caber no aparelho.
abstract final class CredentialLook {
  CredentialLook._();

  static const double width = 390;

  // A frente.
  static const Size front = Size(300, 578);
  static const double frontRadius = 30;
  static const double rim = 6;
  static const double frontInset = 24;

  // O verso: mais largo, e mais baixo quando não há uniforme.
  static const double backWidth = 358;
  static const double backHeight = 690;
  static const double backShortHeight = 540;
  static const double backRadius = 32;
  static const double backInset = 20;

  static const double minTarget = 44;

  static const Curve curve = Cubic(0.2, 0.8, 0.2, 1);
  static const Duration enter = Duration(milliseconds: 300);
  static const Duration tint = Duration(milliseconds: 320);

  /// Dinheiro e relógio não dançam quando um algarismo muda.
  static const List<FontFeature> figures = [FontFeature.tabularFigures()];

  // A credencial é um objeto: as cores não mudam com o tema.
  static const Color text = Color(0xFFF5F5F7);
  static const Color textSoft = Color(0xFFD6D6DC);
  static const Color support = Color(0xFFB8B8C0);
  static const Color slot = Color(0xFF020203);

  static const Color green = Color(0xFF2BD17E);
  static const Color amber = Color(0xFFF4C543);
  static const Color red = Color(0xFFFF7A7E);
  static const Color silver = Color(0xFFB9B9C2);

  static const List<Color> cta = [Color(0xFFFF7E36), Color(0xFFFF6A1A)];
  static const List<double> ctaStops = [0, 0.6];
  static const Color onCta = Color(0xFF0A0A0A);

  // Tinta sobre o verso claro.
  static const List<Color> paper = [
    Color(0xFFFBFBFD),
    Color(0xFFE9E9EE),
    Color(0xFFDADAE1),
  ];
  static const Color ink = Color(0xFF131316);
  static const Color inkSupport = Color(0xFF4A4A54);
  static const Color inkFaint = Color(0xFF62626C);
  static const Color inkGood = Color(0xFF0A6B3B);
  static const Color inkWarning = Color(0xFF7A4F00);
  static const Color goodFill = Color(0xFFCDEEDB);
  static const Color warningFill = Color(0xFFF8E3A0);
  static const Color dangerFill = Color(0xFFF6D3D3);
  static const Color neutralFill = Color(0x14131316);
  static const Color hairline = Color(0x33131316);
  static const Color danger = Color(0xFFB3262B);

  /// Disco claro com as iniciais escuras.
  static const List<Color> disc = [Color(0xFFFFFFFF), Color(0xFFCFCFD6)];

  static Color tone(CredentialTone tone) => switch (tone) {
    CredentialTone.good => green,
    CredentialTone.warning => amber,
    CredentialTone.danger => red,
    CredentialTone.neutral => silver,
  };

  /// A mesma cor, em tinta sobre o verso.
  static Color inkTone(CredentialTone tone) => switch (tone) {
    CredentialTone.good => inkGood,
    CredentialTone.warning => inkWarning,
    CredentialTone.danger => danger,
    CredentialTone.neutral => inkSupport,
  };

  static bool reducesMotion(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context);

  static Duration motion(BuildContext context, Duration d) =>
      reducesMotion(context) ? Duration.zero : d;

  static TextStyle sora(
    double px, {
    FontWeight weight = FontWeight.w700,
    required Color color,
    double spacing = -0.2,
    required double line,
    bool hasFigures = false,
  }) => ClassTicketText.sora(
    px,
    weight: weight,
    color: color,
    spacing: spacing,
    line: line,
  ).copyWith(fontFeatures: hasFigures ? figures : null);
}

/// O que está em volta da credencial, em cada tema.
@immutable
class CredentialRoom {
  const CredentialRoom._({
    required this.canvas,
    required this.glow,
    required this.text,
    required this.glass,
    required this.glassEdge,
    required this.knob,
    required this.knobEdge,
    required this.shadow,
  });

  factory CredentialRoom.of(BuildContext context) =>
      context.themeColors.isDark ? _dark : _light;

  final List<Color> canvas;

  /// Quanto a luz do estado aparece no fundo.
  final double glow;
  final Color text;
  final Color glass;
  final Color glassEdge;
  final List<Color> knob;
  final Color knobEdge;
  final Color shadow;

  static const _dark = CredentialRoom._(
    canvas: [Color(0xFF0D0C0E), Color(0xFF060607), Color(0xFF020203)],
    glow: 1,
    text: CredentialLook.text,
    glass: Color(0x17FFFFFF),
    glassEdge: Color(0x24FFFFFF),
    knob: [Color(0xFF2A2A2E), Color(0xFF19191C)],
    knobEdge: Color(0x1FFFFFFF),
    shadow: Color(0xA6000000),
  );

  static const _light = CredentialRoom._(
    canvas: [Color(0xFFF6F0E7), Color(0xFFF0E8DC), Color(0xFFEBE2D5)],
    glow: 1.5,
    text: Color(0xFF1C1C1E),
    glass: Color(0xCCFFFFFF),
    glassEdge: Color(0x1F1C1C1E),
    knob: [Color(0xFFFFFFFF), Color(0xFFF7F3EC)],
    knobEdge: Color(0x1F1C1C1E),
    shadow: Color(0x4D3A2A18),
  );
}
