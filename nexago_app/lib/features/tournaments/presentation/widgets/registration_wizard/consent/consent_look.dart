import 'package:flutter/material.dart';

import '../../../../../../core/theme/app_colors.dart';
import '../../../../../../core/theme/app_theme_colors.dart';
import '../../../../../athlete/presentation/jogar/widgets/jogar_look.dart';
import '../../../../../athlete/presentation/jogar/widgets/jogar_scroll_motion.dart'
    show JogarHeaderMetrics;

/// Medidas, cores e movimento do desenho "Imersiva" do consentimento que não
/// têm token. O que é igual à aba Jogar vem do [JogarLook].
abstract final class ConsentLook {
  ConsentLook._();

  /// Margem dos cartões; o texto solto entra 4 a mais.
  static const double gutter = 16;
  static const double looseInset = 4;

  static const double cardRadius = JogarLook.cardRadius;

  /// Quinas em que os dois aceites se encostam.
  static const double seamRadius = 10;
  static const double dockRadius = 24;
  static const double minTarget = 48;

  /// Coluna da marca, à direita dos aceites.
  static const double markWidth = 82;
  static const double markSize = 52;

  /// O que tem altura contada (barra do topo, doca) para de crescer aqui.
  static const double maxFixedTextScale = JogarHeaderMetrics.maxTextScale;

  static const Curve curve = Cubic(0.2, 0.8, 0.2, 1);
  static const Duration swap = Duration(milliseconds: 220);
  static const Duration light = Duration(milliseconds: 420);

  /// Por quanto tempo o que falta fica aceso.
  static const Duration call = Duration(milliseconds: 3200);

  /// [d], ou nada quando o atleta pediu menos movimento.
  static Duration motion(BuildContext context, Duration d) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : d;

  // Sobre a capa: iguais nos dois temas, porque ela é sempre escurecida.
  static const Color onStage = AppColors.onSurface;
  static const Color onStageMeta = Color(0xFFF5F0ED);
  static const Color onStageSoft = Color(0xFFC4C0BE);
  static const Color onStageBrand = Color(0xFFFF8A4D);
  static const Color stageLine = Color(0x29FFFFFF);

  /// Texto e ícone sobre o laranja cheio.
  static const Color onBrand = Color(0xFF0A0A0A);

  static Color quiet(AppThemeColors c) =>
      c.isDark ? const Color(0xFFB8B8C0) : c.onSurfaceMuted;
  static Color line(AppThemeColors c) =>
      c.onSurface.withValues(alpha: c.isDark ? 0.09 : 0.12);
  static Color glyph(AppThemeColors c) =>
      c.isDark ? const Color(0xFFDCD6D2) : c.onSurfaceMuted;

  /// Barra que se forma no topo.
  static List<Color> bar(AppThemeColors c) => c.isDark
      ? const [Color(0xFF1B130F), Color(0xFF150F0D)]
      : [c.canvas, c.canvas];
  static Color barSoft(AppThemeColors c) =>
      c.isDark ? const Color(0xFFDCD6D2) : c.onSurfaceMuted;
}

/// As cores de um aceite, apagado e aceso.
@immutable
class ConsentTileTone {
  const ConsentTileTone._({
    required this.fill,
    required this.edgeTop,
    required this.edge,
    required this.lit,
    required this.glow,
    required this.litEdgeTop,
    required this.litEdge,
    required this.flash,
    required this.body,
    required this.litBody,
    required this.badge,
    required this.litBadge,
    required this.ring,
    required this.call,
  });

  factory ConsentTileTone.of(AppThemeColors c) => c.isDark
      ? ConsentTileTone._(
          fill: const [Color(0xFF33271F), Color(0xFF1D1613)],
          edgeTop: const Color(0x47FFDCC8),
          edge: const Color(0x14FFDCC8),
          lit: const [Color(0xFF5C290F), Color(0xFF34180B)],
          glow: const [Color(0x75FF7A33), Color(0x1FFF6A1A), Color(0x00FF6A1A)],
          litEdgeTop: const Color(0xFFFFB48C),
          litEdge: const Color(0x9EFF7A33),
          flash: const Color(0xFFFFB48C),
          body: const Color(0xFFC9C4C1),
          litBody: const Color(0xFFF6E3D8),
          badge: c.pending,
          litBadge: const Color(0xFFFFE9DC),
          ring: const Color(0xFFFF7B33),
          call: AppColors.pending,
        )
      : ConsentTileTone._(
          fill: [c.surfaceCard, c.surfaceCard],
          edgeTop: c.onSurface.withValues(alpha: 0.10),
          edge: c.onSurface.withValues(alpha: 0.16),
          lit: const [Color(0xFFFFE6D8), Color(0xFFFFDCC9)],
          glow: const [Color(0x47FF8A4A), Color(0x14FF8A4A), Color(0x00FF8A4A)],
          litEdgeTop: AppColors.brandHover,
          litEdge: const Color(0xCCFF6A1A),
          flash: AppColors.white,
          body: c.onSurfaceMuted,
          litBody: const Color(0xFF5A4238),
          badge: c.pending,
          litBadge: const Color(0xFF7D2A06),
          ring: AppColors.brand,
          call: c.pending,
        );

  /// Fundo apagado, do canto de cima ao de baixo.
  final List<Color> fill;
  final Color edgeTop;
  final Color edge;

  /// Fundo aceso e o clarão que sai da marca.
  final List<Color> lit;
  final List<Color> glow;
  final Color litEdgeTop;
  final Color litEdge;

  /// Lampejo no instante do aceite.
  final Color flash;
  final Color body;
  final Color litBody;

  /// "OBRIGATÓRIO" e "AUTORIZADO".
  final Color badge;
  final Color litBadge;
  final Color ring;

  /// Contorno de quem falta quando a doca chama.
  final Color call;
}

/// As cores da doca enquanto falta autorizar. Pronta, ela é laranja nos dois
/// temas.
@immutable
class ConsentDockTone {
  const ConsentDockTone._({
    required this.fill,
    required this.edgeTop,
    required this.edge,
    required this.progress,
    required this.progressTip,
    required this.subtitle,
    required this.track,
    required this.shadow,
  });

  factory ConsentDockTone.of(AppThemeColors c) => c.isDark
      ? const ConsentDockTone._(
          fill: [Color(0xFF454242), Color(0xFF282526)],
          edgeTop: Color(0x70FFFFFF),
          edge: Color(0x1FFFFFFF),
          progress: [Color(0x4DFF6A1A), Color(0x7AFF6A1A)],
          progressTip: Color(0xFFFFB48C),
          subtitle: Color(0xFFE9E2DE),
          track: Color(0x4DFFFFFF),
          shadow: Color(0x8C000000),
        )
      : ConsentDockTone._(
          fill: [c.surfaceCard, c.surfaceCard],
          edgeTop: c.onSurface.withValues(alpha: 0.10),
          edge: c.onSurface.withValues(alpha: 0.18),
          progress: const [Color(0x33FF6A1A), Color(0x4DFF6A1A)],
          progressTip: AppColors.brandHover,
          subtitle: const Color(0xFF5E5650),
          track: c.onSurface.withValues(alpha: 0.20),
          shadow: const Color(0x2E000000),
        );

  final List<Color> fill;
  final Color edgeTop;
  final Color edge;

  /// O quanto já foi autorizado, com a ponta acesa.
  final List<Color> progress;
  final Color progressTip;
  final Color subtitle;

  /// O anel da seta.
  final Color track;
  final Color shadow;

  static const List<Color> ready = [Color(0xFFFF7D35), AppColors.brand];
}
