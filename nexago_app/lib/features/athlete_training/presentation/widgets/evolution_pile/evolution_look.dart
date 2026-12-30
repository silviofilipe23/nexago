import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../athlete/presentation/widgets/class_ticket/class_ticket_look.dart';
import '../../../domain/evolution_pile.dart';
import '../not_going/not_going_look.dart';

/// Medidas, cores e movimento do desenho "Treino do mês" (Minha evolução) que
/// não têm token.
abstract final class EvolutionLook {
  EvolutionLook._();

  static const double margin = 16;
  static const double inset = 20;
  static const double radius = 24;
  static const double minTarget = ClassTicketLook.minTarget;

  /// A avaliação do mês: o que aparece e o que segue por baixo da pilha.
  static const double band = 60;
  static const double bandTuck = 26;

  static const Duration fly = Duration(milliseconds: 170);
  static const Duration land = Duration(milliseconds: 190);
  static const Duration bring = Duration(milliseconds: 310);
  static const Duration settle = Duration(milliseconds: 300);
  static const Duration deal = Duration(milliseconds: 220);
  static const Duration dealStep = Duration(milliseconds: 16);
  static const Duration sheet = Duration(milliseconds: 280);

  static const Curve curve = ClassTicketLook.curve;
  static const Curve spring = Cubic(0.3, 1.25, 0.5, 1);

  /// Texto escuro sobre laranja, verde e papel claro.
  static const Color ink = ClassTicketLook.onTone;

  /// Na cor do fundo: não faz degrau com o cabeçalho, que fica de fora.
  static Color veil(AppThemeColors c) => c.canvas.withValues(alpha: 0.72);

  /// A maior ampliação do texto dentro das cartas (30% sobre a do app): daí em
  /// diante os números não cabem mais lado a lado. O comentário e a
  /// frequência crescem sem limite.
  static const double maxCardText = 1.17;

  static List<Color> panel(AppThemeColors c) => c.isDark
      ? const [Color(0xFF26262B), Color(0xFF1A1A1E)]
      : [c.surfaceCard, c.surfaceCard];

  static Color pill(AppThemeColors c) =>
      c.isDark ? const Color(0xFF1B1B1F) : c.surfaceCard;
  static Color rim(AppThemeColors c) => c.onSurface.withValues(alpha: 0.12);
  static Color wash(AppThemeColors c) =>
      c.onSurface.withValues(alpha: c.isDark ? 0.1 : 0.06);
  static Color support(AppThemeColors c) => ClassTicketLook.support(c);

  /// A cor de quanto a nota geral mudou.
  static Color change(AppThemeColors c, double? delta) =>
      switch ((delta ?? 0).sign) {
        1 => c.win,
        -1 => NotGoingLook.error(c),
        _ => support(c),
      };

  static BoxDecoration surface(AppThemeColors c, {double radius = radius}) =>
      BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: panel(c),
        ),
        border: Border.all(color: rim(c)),
      );

  /// Número em corpo de cartaz: já é enorme e não cresce com a fonte do
  /// sistema. Usar com [TextScaler.noScaling].
  static TextStyle poster(double px, Color color) => ClassTicketText.sora(
    px,
    weight: FontWeight.w800,
    color: color,
    spacing: -px * 0.06,
    line: px * posterLine,
  ).copyWith(fontSize: px);
  static const double posterLine = 0.8;

  static Duration motion(BuildContext context, Duration d) =>
      ClassTicketLook.motion(context, d);
}

/// O material de uma carta, igual nos dois temas: papel claro é foco; no resto
/// a cor diz se a nota subiu, ficou igual ou caiu.
@immutable
class EvolutionMaterial {
  const EvolutionMaterial._({
    required this.fill,
    required this.edge,
    required this.disc,
    required this.step,
    required this.line,
    required this.full,
    this.ink = AppColors.onSurface,
    required this.soft,
    this.up = const Color(0xFF4FE09A),
    this.down = const Color(0xFFFF9A9D),
    this.button = const Color(0x1FFFFFFF),
    this.rim = const Color(0x29FFFFFF),
    this.downPill = const Color(0x33FF7A7E),
  });

  factory EvolutionMaterial.of(EvolutionTone tone) => switch (tone) {
    EvolutionTone.focus => _focus,
    EvolutionTone.rise => _rise,
    EvolutionTone.same => _same,
    EvolutionTone.fall => _fall,
  };

  /// O corpo da carta e a borda dela na pilha.
  final List<Color> fill;
  final List<Color> edge;
  final Color disc;

  /// A escada: os degraus, a linha e o mês escolhido.
  final Color step;
  final Color line;
  final Color full;
  final Color ink;
  final Color soft;
  final Color up;
  final Color down;
  final Color button;
  final Color rim;
  final Color downPill;

  Color change(double? delta) => switch ((delta ?? 0).sign) {
    1 => up,
    -1 => down,
    _ => soft,
  };

  static const _focus = EvolutionMaterial._(
    fill: [Color(0xFFFFF6EC), Color(0xFFF1E2D4)],
    edge: [Color(0xFFF3E5D8), Color(0xFFFBEEE2)],
    disc: Color(0x42FF7A2B),
    step: Color(0x2BFF6A1A),
    line: AppColors.brand,
    full: AppColors.brand,
    ink: EvolutionLook.ink,
    soft: Color(0xFF574D45),
    up: Color(0xFF08633A),
    down: Color(0xFFA81E27),
    button: Color(0x140A0A0A),
    rim: Color(0xB3FFFFFF),
    downPill: Color(0x1FA81E27),
  );
  static const _rise = EvolutionMaterial._(
    fill: [Color(0xFF1A4634), Color(0xFF10291F)],
    edge: [Color(0xFF10291F), Color(0xFF18402F)],
    disc: Color(0x262BD17E),
    step: Color(0x242BD17E),
    line: AppColors.win,
    full: AppColors.win,
    soft: Color(0xFFBCD3C7),
  );
  static const _same = EvolutionMaterial._(
    fill: [Color(0xFF3A3B45), Color(0xFF22232A)],
    edge: [Color(0xFF22232A), Color(0xFF353640)],
    disc: Color(0x12FFFFFF),
    step: Color(0x14FFFFFF),
    line: Color(0xFFB8B8C0),
    full: Color(0xFFE4E4EA),
    soft: Color(0xFFC4C4CE),
  );
  static const _fall = EvolutionMaterial._(
    fill: [Color(0xFF55292A), Color(0xFF321A1B)],
    edge: [Color(0xFF321A1B), Color(0xFF4D2627)],
    disc: Color(0x24FF7A7E),
    step: Color(0x24FF7A7E),
    line: Color(0xFFFF7A7E),
    full: Color(0xFFFF8E91),
    soft: Color(0xFFDDC2C2),
  );
}
