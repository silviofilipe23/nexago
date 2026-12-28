import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../../core/theme/app_motion.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/system_ui_overlay_style.dart';
import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_look.dart'
    show SumulaType, sumulaTextWidth;
import '../../../../athlete/presentation/jogar/widgets/jogar_glass.dart';
import '../../../../athlete/presentation/jogar/widgets/jogar_look.dart';
import 'class_header_metrics.dart';
import 'class_look.dart';

/// Voltar, título e contagem. O título nasce grande sobre a foto e, ao rolar,
/// sobe para o lado do voltar; a contagem aparece à direita quando a da lista
/// some por baixo da barra.
///
/// Mora por cima da rolagem, como o cabeçalho da aba Jogar: dentro dela o
/// voltar ignoraria o toque enquanto a lista desliza. A barra de vidro que
/// recebe o título é desenhada junto dos filtros (`ClassFilterBar`).
class ClassHeader extends StatelessWidget {
  const ClassHeader({
    super.key,
    required this.controller,
    required this.metrics,
    required this.title,
    required this.subtitle,
    required this.count,
    required this.countFrom,
    required this.onBack,
  });

  final ScrollController controller;
  final ClassHeaderMetrics metrics;
  final String title;
  final String subtitle;

  /// "7 resultados"; `null` enquanto carrega.
  final String? count;

  /// Rolagem em que a contagem da lista some por baixo da barra.
  final double countFrom;
  final VoidCallback onBack;

  static const double _backTarget = 48;
  static const double _condensedLeft = 72;
  static const double _shrink =
      1 - ClassHeaderMetrics.condensedTitleSize / ClassHeaderMetrics.titleSize;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final margins = metrics.margins;

    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: ClassHeaderMetrics.maxTextScale,
      child: Builder(
        builder: (context) {
          TextStyle titleStyle(Color color) => SumulaType.sora(
                ClassHeaderMetrics.titleSize,
                line: 46,
                weight: FontWeight.w800,
                spacing: -1.5,
                color: color,
              );
          final titleWidth = sumulaTextWidth(
            context,
            TextSpan(text: title, style: titleStyle(JogarLook.onPhoto)),
          );
          final countLeft =
              margins.left + _condensedLeft + titleWidth * (1 - _shrink) + 12;

          return AnimatedBuilder(
            animation: controller,
            builder: (context, _) {
              final offset = classScrollOffset(controller);
              final t = metrics.condensed(offset);
              final pull = offset < 0 ? -offset : 0.0;
              // No claro, o texto troca de cor no meio da formação do vidro.
              final light = colors.isDark ? 0.0 : metrics.glass(offset);
              final onLight = light > 0.5;
              final ink = onLight ? colors.onSurface : JogarLook.onPhoto;
              final showCount = count != null && offset >= countFrom;

              return Stack(
                children: [
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 0,
                    height: metrics.safeTop,
                    child: IgnorePointer(
                      child: AnnotatedRegion<SystemUiOverlayStyle>(
                        value: systemUiOverlayForBrightness(
                          onLight ? Brightness.light : Brightness.dark,
                        ),
                        child: const SizedBox.expand(),
                      ),
                    ),
                  ),
                  Positioned(
                    left: margins.left + ClassLook.textInset + 1,
                    right: margins.right + ClassLook.textInset,
                    top: metrics.subtitleTop - offset,
                    child: IgnorePointer(
                      child: Opacity(
                        opacity: (1 - 2 * t).clamp(0, 1),
                        child: Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: SumulaType.mono(
                            ClassHeaderMetrics.subtitleSize,
                            line: 16,
                            spacing: 0.6,
                            color: ClassLook.onPhotoSoft,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: margins.left + ClassLook.textInset,
                    right: margins.right + ClassLook.textInset,
                    top: metrics.titleTop,
                    height: metrics.titleLine,
                    child: IgnorePointer(
                      child: Transform.translate(
                        offset: Offset(
                          (_condensedLeft - ClassLook.textInset) *
                              metrics.aside(offset),
                          pull - metrics.titleTravel * t,
                        ),
                        child: Transform.scale(
                          scale: 1 - _shrink * t,
                          alignment: Alignment.centerLeft,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Semantics(
                              header: true,
                              namesRoute: true,
                              child: Text(
                                title,
                                maxLines: 1,
                                style: titleStyle(ink),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: countLeft,
                    right: margins.right + ClassLook.textInset,
                    top: metrics.backTop,
                    height: ClassHeaderMetrics.backSize,
                    child: IgnorePointer(
                      // A contagem da lista já é lida.
                      child: ExcludeSemantics(
                        child: AnimatedOpacity(
                          key: const Key('class-directory-bar-count'),
                          opacity: showCount ? 1 : 0,
                          duration: MediaQuery.disableAnimationsOf(context)
                              ? Duration.zero
                              : AppMotion.fast,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerRight,
                            child: Text(
                              count ?? '',
                              maxLines: 1,
                              style: SumulaType.mono(
                                12,
                                line: 16,
                                color: colors.isDark
                                    ? const Color(0xFFC9C4C2)
                                    : colors.onSurfaceMuted,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: margins.left +
                        ClassLook.gutter -
                        (_backTarget - ClassHeaderMetrics.backSize) / 2,
                    top: metrics.backTop -
                        (_backTarget - ClassHeaderMetrics.backSize) / 2,
                    child: _Back(ink: ink, light: light, onTap: onBack),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

/// O alvo tem 48; o disco de vidro, 44.
class _Back extends StatelessWidget {
  const _Back({required this.ink, required this.light, required this.onTap});

  final Color ink;
  final double light;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: ClassHeader._backTarget,
        child: Stack(
          alignment: Alignment.center,
          children: [
            JogarGlass(
              radius: AppRadii.pill,
              light: light,
              child: const SizedBox.square(
                dimension: ClassHeaderMetrics.backSize,
              ),
            ),
            IconButton(
              key: const Key('class-directory-back'),
              tooltip: 'Voltar',
              onPressed: onTap,
              style: IconButton.styleFrom(
                foregroundColor: ink,
                fixedSize: const Size.square(ClassHeader._backTarget),
                padding: EdgeInsets.zero,
              ),
              icon: const Icon(Icons.arrow_back_rounded, size: 23),
            ),
          ],
        ),
      );
}
