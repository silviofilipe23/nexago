import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../../../core/theme/app_radii.dart';
import '../../../../../../core/theme/app_theme_colors.dart';
import '../../../../../../core/theme/system_ui_overlay_style.dart';
import '../../../../../arenas/presentation/widgets/pelada/sumula/sumula_look.dart'
    show SumulaType;
import '../../../../../athlete/presentation/jogar/widgets/jogar_glass.dart';
import 'consent_glyph.dart';
import 'consent_look.dart';
import 'consent_pressable.dart';

/// 0 = cabeçalho aberto sobre a capa; 1 = barra. Sai do deslocamento, nada
/// anda por tempo. Fecha antes de o título grande chegar ao voltar; tela que
/// rola pouco termina com a barra inteira, e não pela metade.
double _condensed(ScrollController controller) {
  if (!controller.hasClients) return 0;
  final position = controller.position;
  if (!position.hasPixels || !position.hasContentDimensions) return 0;
  final travel = (position.maxScrollExtent - 8).clamp(1.0, 32.0);
  return ((position.pixels - 8) / travel).clamp(0, 1);
}

/// O voltar, sempre à mão, e a barra "Consentimento / nome do torneio" que se
/// forma atrás dele quando a tela rola.
class ConsentTopBar extends StatelessWidget {
  const ConsentTopBar({
    super.key,
    required this.controller,
    required this.inset,
    required this.tournamentName,
    required this.enabled,
    required this.onBack,
  });

  final ScrollController controller;

  /// Folga lateral até a coluna de leitura (tablet).
  final double inset;
  final String tournamentName;
  final bool enabled;
  final VoidCallback onBack;

  static const double rowHeight = 44;
  static const double _foot = 8;

  /// Nome que não cabe numa linha fica menor, em duas.
  static const int _longName = 40;

  /// Onde começa a linha do voltar.
  static double topOf(BuildContext context) =>
      math.max(MediaQuery.viewPaddingOf(context).top, 12);

  /// Quanto a barra cobre do conteúdo.
  static double extentOf(BuildContext context) =>
      topOf(context) + rowHeight + _foot;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final top = topOf(context);
    final left = inset + ConsentLook.gutter;
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: ConsentLook.maxFixedTextScale,
      child: AnimatedBuilder(
        animation: controller,
        child: ExcludeSemantics(child: _title(colors, top, left)),
        builder: (context, title) {
          final t = _condensed(controller);
          final light = colors.isDark ? 0.0 : t;
          return Stack(
            children: [
              // Segura a altura da linha do voltar, para o alvo dele caber.
              SizedBox(width: double.infinity, height: extentOf(context)),
              AnnotatedRegion<SystemUiOverlayStyle>(
                value: systemUiOverlayForBrightness(
                  light > 0.5 ? Brightness.light : Brightness.dark,
                ),
                child: SizedBox(
                  width: double.infinity,
                  height: MediaQuery.viewPaddingOf(context).top,
                ),
              ),
              if (t > 0)
                IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          for (final color in ConsentLook.bar(colors))
                            color.withValues(alpha: color.a * t),
                        ],
                      ),
                      border: Border(
                        bottom: BorderSide(
                          color: colors.onSurface.withValues(alpha: 0.12 * t),
                        ),
                      ),
                    ),
                    child: Opacity(
                      opacity: (2 * t - 1).clamp(0.0, 1.0),
                      child: title,
                    ),
                  ),
                ),
              Positioned(
                left: left - (ConsentLook.minTarget - rowHeight) / 2,
                top: top - (ConsentLook.minTarget - rowHeight) / 2,
                child: _Back(
                  light: light,
                  ink: light > 0.5 ? colors.onSurface : ConsentLook.onStage,
                  enabled: enabled,
                  onTap: onBack,
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _title(AppThemeColors colors, double top, double left) {
    final long = tournamentName.length > _longName;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        left + rowHeight + 12,
        top,
        inset + 20,
        _foot - 1,
      ),
      constraints: BoxConstraints(minHeight: top + rowHeight + _foot - 1),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Consentimento',
            style: SumulaType.sora(
              16,
              line: long ? 18 : 21,
              weight: FontWeight.w700,
              spacing: -0.4,
              color: colors.onSurface,
            ),
          ),
          Text(
            tournamentName,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: SumulaType.sora(
              long ? 11 : 12,
              line: long ? 13 : 16,
              color: ConsentLook.barSoft(colors),
            ),
          ),
        ],
      ),
    );
  }
}

/// O alvo tem 48; o disco de vidro, 44.
class _Back extends StatelessWidget {
  const _Back({
    required this.light,
    required this.ink,
    required this.enabled,
    required this.onTap,
  });

  final double light;
  final Color ink;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ConsentPressable(
    key: const Key('consent-back'),
    label: 'Voltar',
    enabled: enabled,
    radius: AppRadii.pill,
    onTap: onTap,
    child: SizedBox.square(
      dimension: ConsentLook.minTarget,
      child: Center(
        child: JogarGlass(
          radius: AppRadii.pill,
          light: light,
          child: SizedBox.square(
            dimension: ConsentTopBar.rowHeight,
            child: Center(
              child: ConsentIcon(
                ConsentGlyph.back,
                size: 22,
                stroke: 2.2,
                color: ink,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
