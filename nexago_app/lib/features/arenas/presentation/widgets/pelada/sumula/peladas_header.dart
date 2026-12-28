import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../../../../core/theme/app_theme_colors.dart';
import 'sumula_look.dart';
import 'sumula_pressable.dart';

/// Topo da página de Peladas: título grande que, ao rolar, encolhe e sobe para
/// o lado do voltar, com o mês em que a lista está à direita.
///
/// Desenhado pelo Flutter, e não pela `NexaAppBar`: no iOS 26 ela é a barra
/// nativa, que não tem título que condensa nem conteúdo que gruda embaixo. Fica
/// fora da rolagem, senão o voltar ignoraria o toque enquanto a lista desliza;
/// o vidro atrás dele é pintado pela lista, junto do filtro.
class PeladasHeader extends StatelessWidget {
  const PeladasHeader({
    super.key,
    required this.controller,
    required this.title,
    required this.month,
    this.inset = 0,
  });

  final ScrollController controller;
  final String title;
  final ValueListenable<String?> month;

  /// Folga do conteúdo no tablet: o título grande se alinha a ele.
  final double inset;

  /// Altura da barra, abaixo da área segura.
  static const double barHeight = 44;

  /// Onde o conteúdo começa, abaixo da área segura.
  static const double contentTop = 105;

  /// Rolagem em que o vidro começa a acender.
  static const double glassFrom = 32;

  static const double _titleTop = 51;
  static const double _travel = 52;
  static const double _maxTextScale = 1.15;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final top = MediaQuery.paddingOf(context).top;
    final canPop = Navigator.of(context).canPop();
    // O que o título cresceu com a fonte do sistema, para continuar centrado
    // na barra depois de condensar.
    final scale = MediaQuery.textScalerOf(context)
        .clamp(maxScaleFactor: _maxTextScale)
        .scale(38);
    final grown = 46 * (scale / 38 - 1);
    final titleText = Text(
      title,
      maxLines: 1,
      style: SumulaType.sora(
        38,
        line: 46,
        weight: FontWeight.w800,
        spacing: -1.4,
        color: colors.onSurface,
      ),
    );
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: _maxTextScale,
      child: Stack(
        children: [
          Positioned(
            top: top + _titleTop,
            left: SumulaLook.textInset,
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: controller,
                builder: (_, child) {
                  final pixels = controller.hasClients ? controller.offset : 0;
                  final t = (pixels / _travel).clamp(0.0, 1.0);
                  final aside = (pixels / 16).clamp(0.0, 1.0);
                  return Transform.translate(
                    // Puxando além do topo, o título desce com a lista.
                    offset: Offset(
                      inset * (1 - aside) + (canPop ? _travel * aside : 0),
                      pixels < 0
                          ? -pixels.toDouble()
                          : -(_travel + grown / 2) * t,
                    ),
                    child: Transform.scale(
                      scale: 1 - 0.5 * t,
                      alignment: Alignment.centerLeft,
                      child: child,
                    ),
                  );
                },
                child: Semantics(
                  header: true,
                  namesRoute: true,
                  child: titleText,
                ),
              ),
            ),
          ),
          if (canPop)
            Positioned(
              top: top,
              left: SumulaLook.gutter,
              child: SumulaPressable(
                key: const Key('peladas-back'),
                label: MaterialLocalizations.of(context).backButtonTooltip,
                onTap: () => Navigator.maybePop(context),
                child: Container(
                  width: barHeight,
                  height: barHeight,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: colors.surfaceSheet.withValues(alpha: 0.72),
                    border: Border.all(
                      color: colors.onSurface.withValues(alpha: 0.12),
                    ),
                  ),
                  child: Icon(
                    Icons.chevron_left_rounded,
                    size: 24,
                    color: colors.onSurface,
                  ),
                ),
              ),
            ),
          Positioned(
            top: top,
            right: SumulaLook.textInset,
            height: barHeight,
            child: IgnorePointer(
              child: ExcludeSemantics(
                child: ValueListenableBuilder(
                  valueListenable: month,
                  builder: (_, value, _) => AnimatedSwitcher(
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 160),
                    child: Align(
                      key: ValueKey(value),
                      alignment: Alignment.centerRight,
                      widthFactor: 1,
                      child: Text(
                        value ?? '',
                        style: SumulaType.sora(
                          14,
                          line: 20,
                          weight: FontWeight.w600,
                          color: colors.isDark
                              ? const Color(0xFFC4C4CC)
                              : colors.onSurfaceMuted,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
