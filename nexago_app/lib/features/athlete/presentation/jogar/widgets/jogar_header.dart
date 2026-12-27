import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../../../core/theme/system_ui_overlay_style.dart';
import 'jogar_glass.dart';
import 'jogar_look.dart';
import 'jogar_scroll_motion.dart';

const _invite = 'ESCOLHA COMO VOCÊ QUER JOGAR';

/// Cabeçalho da aba Jogar: aberto sobre a foto (cidade, "Jogar" grande, busca)
/// e, ao rolar, uma cápsula de vidro no topo.
///
/// Mora por cima da rolagem, nunca dentro dela, pelo motivo do
/// `NexaPageHeader`: um cabeçalho em sliver fica sem toque enquanto a lista
/// desliza. Só ele reconstrói ao rolar; a página, não.
class JogarHeader extends StatelessWidget {
  const JogarHeader({
    super.key,
    required this.motion,
    required this.metrics,
    required this.city,
    required this.wide,
    required this.margins,
    required this.onSearch,
  });

  final JogarScrollMotion motion;
  final JogarHeaderMetrics metrics;

  /// Vazia quando o perfil não tem cidade: entra o convite no lugar.
  final String city;

  /// Tablet: o convite em cima do título e a cidade numa pílula ao lado da
  /// busca.
  final bool wide;
  final EdgeInsets margins;
  final VoidCallback onSearch;

  static const double _capsuleMargin = AppSpacing.md;

  /// Recuo do título dentro da cápsula, além do que ele já tem.
  static const double _titleShift = 14;
  static const double _titleShrink = 0.5;

  @override
  Widget build(BuildContext context) {
    final showCityPill = wide && city.isNotEmpty;
    final eyebrow = wide || city.isEmpty ? _invite : city.toUpperCase();

    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: JogarHeaderMetrics.maxTextScale,
      child: AnimatedBuilder(
        animation: motion,
        builder: (context, _) {
          final colors = context.themeColors;
          final t = motion.condensed;
          // No claro, a cápsula acompanha o que passa por baixo: vidro escuro
          // sobre a foto, claro sobre a superfície. O texto troca de uma vez
          // no meio, onde os dois contrastes se encontram.
          final light = colors.isDark
              ? 0.0
              : motion.surfaceOver(
                  from: metrics.capsuleCenter + _capsuleMargin,
                  to: metrics.capsuleCenter - _capsuleMargin,
                );
          final onLight = light > 0.5;
          final ink = onLight ? colors.onSurface : JogarLook.onPhoto;

          return Stack(
            children: [
              _TopScrim(motion: motion, metrics: metrics),
              Positioned(
                left: margins.left + _capsuleMargin,
                right: margins.right + _capsuleMargin,
                top: metrics.capsuleTop,
                height: JogarHeaderMetrics.capsuleHeight,
                // Fechada, segura o toque: o que passa por baixo do vidro não
                // pode abrir sem querer.
                child: AbsorbPointer(
                  absorbing: t > 0.5,
                  child: IgnorePointer(
                    ignoring: t <= 0.5,
                    child: JogarGlass(
                      key: const Key('jogar-capsule'),
                      radius: AppRadii.pill,
                      strength: t,
                      light: light,
                      child: const SizedBox.expand(),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: margins.left + AppSpacing.screenH,
                right: margins.right +
                    _Actions.widthFor(context, city: showCityPill ? city : ''),
                top: metrics.cityTop,
                child: IgnorePointer(
                  child: Opacity(
                    opacity: (1 - t * 2).clamp(0, 1),
                    child: Text(
                      eyebrow,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.eyebrow.copyWith(
                        fontSize: JogarHeaderMetrics.citySize,
                        height: JogarHeaderMetrics.cityHeight,
                        color: AppColors.brandHover,
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: margins.left + AppSpacing.screenH,
                top: metrics.titleTop,
                child: IgnorePointer(
                  child: Transform.translate(
                    offset: Offset(_titleShift * t, metrics.titleTravel * t),
                    child: Transform.scale(
                      scale: 1 - _titleShrink * t,
                      alignment: Alignment.centerLeft,
                      child: Semantics(
                        header: true,
                        child: Text(
                          'Jogar',
                          style: AppTypography.displayL.copyWith(
                            fontSize: JogarHeaderMetrics.titleSize,
                            height: JogarHeaderMetrics.titleHeight,
                            letterSpacing: -1.5,
                            color: ink,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                right: margins.right + _Actions.edge,
                top: metrics.capsuleTop,
                height: JogarHeaderMetrics.capsuleHeight,
                child: _Actions(
                  city: showCityPill ? city : '',
                  condensed: t,
                  onLight: onLight,
                  onSearch: onSearch,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// O véu que separa a barra de status da superfície rolando por baixo, e a cor
/// dos ícones do sistema: claros enquanto há foto atrás deles.
class _TopScrim extends StatelessWidget {
  const _TopScrim({required this.motion, required this.metrics});

  final JogarScrollMotion motion;
  final JogarHeaderMetrics metrics;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final over = motion.surfaceOver(from: metrics.safeTop / 2, to: 0);
    final veil = JogarLook.surfaceTop(colors);
    // Os ícones trocam assim que a superfície chega à linha deles.
    final onLight = !colors.isDark && over > 0.1;

    return Positioned(
      left: 0,
      right: 0,
      top: 0,
      height: metrics.scrimHeight,
      child: IgnorePointer(
        // Só a faixa da barra de status: a barra de navegação do Android segue
        // o tema.
        child: AnnotatedRegion<SystemUiOverlayStyle>(
          value: systemUiOverlayForBrightness(
            onLight ? Brightness.light : Brightness.dark,
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                // Fechado até a cápsula: atrás do relógio e da bateria não
                // pode sobrar resto de texto. Daí para baixo, some aos poucos.
                colors: [
                  veil.withValues(alpha: over),
                  veil.withValues(alpha: over),
                  veil.withValues(alpha: 0),
                ],
                stops: [0, metrics.capsuleTop / metrics.scrimHeight, 1],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Actions extends StatelessWidget {
  const _Actions({
    required this.city,
    required this.condensed,
    required this.onLight,
    required this.onSearch,
  });

  /// Vazia no celular, onde a cidade fica em cima do título.
  final String city;
  final double condensed;
  final bool onLight;
  final VoidCallback onSearch;

  /// Alvo de toque; o vidro da busca é menor e fica no meio dele.
  static const double _target = 48;
  static const double _glass = 44;
  static const double _maxCityWidth = 220;

  /// Da borda da coluna até o alvo: o vidro fica a 16.
  static const double edge = 14;

  /// Espaço que as ações tomam da linha da cidade.
  static double widthFor(BuildContext context, {required String city}) =>
      edge +
      _target +
      AppSpacing.sm +
      (city.isEmpty ? 0 : _maxCityWidth + AppSpacing.sm);

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final ink = onLight ? colors.onSurface : JogarLook.onPhoto;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (city.isNotEmpty) ...[
          IgnorePointer(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: _maxCityWidth),
              child: _CityPill(city: city, onLight: onLight),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
        ],
        SizedBox.square(
          dimension: _target,
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Dentro da cápsula já há vidro: a busca fica só com o disco.
              if (condensed < 0.5)
                const JogarGlass(
                  radius: AppRadii.pill,
                  child: SizedBox.square(dimension: _glass),
                )
              else
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: ink.withValues(alpha: onLight ? 0.08 : 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: const SizedBox.square(dimension: _glass),
                ),
              IconButton(
                key: const Key('jogar-search'),
                tooltip: 'Buscar quadra',
                onPressed: onSearch,
                style: IconButton.styleFrom(
                  foregroundColor: ink,
                  fixedSize: const Size.square(_target),
                  padding: EdgeInsets.zero,
                ),
                icon: const Icon(Icons.search_rounded, size: 23),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CityPill extends StatelessWidget {
  const _CityPill({required this.city, required this.onLight});

  final String city;
  final bool onLight;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final ink = onLight ? colors.onSurface : JogarLook.onPhoto;
    return Container(
      key: const Key('jogar-city'),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: ink.withValues(alpha: onLight ? 0.08 : 0.12),
        borderRadius: AppRadii.pillAll,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.location_on_rounded,
            size: 16,
            color: onLight ? colors.brandText : AppColors.brandHover,
          ),
          const SizedBox(width: AppSpacing.xs),
          Flexible(
            child: Text(
              city,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.labelS.copyWith(
                fontSize: 12,
                color: ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
