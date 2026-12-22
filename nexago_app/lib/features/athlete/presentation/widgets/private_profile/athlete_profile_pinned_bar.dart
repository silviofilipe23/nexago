import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nexago_app/core/theme/app_borders.dart';
import 'package:nexago_app/core/theme/app_spacing.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/core/theme/app_typography.dart';
import 'package:nexago_app/core/theme/system_ui_overlay_style.dart';
import 'package:nexago_app/features/athlete/domain/athlete_display_name.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile.dart';

import 'athlete_profile_hero_cover.dart';

/// Põe a [AthleteProfilePinnedBar] por cima da rolagem do perfil ([child]).
///
/// Ouve as notificações da rolagem em vez de ter um `ScrollController`: assim
/// ela segue no `PrimaryScrollController`, e o toque na barra de status do iOS
/// continua levando ao topo.
class AthleteProfilePinnedBarHost extends StatefulWidget {
  const AthleteProfilePinnedBarHost({
    super.key,
    required this.profile,
    required this.child,
    this.onBack,
  });

  final AthleteProfile profile;
  final Widget child;

  /// Nulo quando a tela não tem para onde voltar (aba).
  final VoidCallback? onBack;

  @override
  State<AthleteProfilePinnedBarHost> createState() =>
      _AthleteProfilePinnedBarHostState();
}

class _AthleteProfilePinnedBarHostState
    extends State<AthleteProfilePinnedBarHost> {
  final _scrollOffset = ValueNotifier<double>(0);

  @override
  void dispose() {
    _scrollOffset.dispose();
    super.dispose();
  }

  /// `depth` 0 é a rolagem da tela; a faixa de parceiros vem com 1. As
  /// métricas cobrem o que muda sem gesto: conteúdo que encolhe, por exemplo.
  bool _onNotification(Notification notification) {
    final metrics = switch (notification) {
      ScrollUpdateNotification(depth: 0, :final metrics) => metrics,
      ScrollMetricsNotification(depth: 0, :final metrics) => metrics,
      _ => null,
    };
    if (metrics != null) _scrollOffset.value = metrics.pixels;
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        NotificationListener<Notification>(
          onNotification: _onNotification,
          child: widget.child,
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: AthleteProfilePinnedBar(
            profile: widget.profile,
            scrollOffset: _scrollOffset,
            onBack: widget.onBack,
          ),
        ),
      ],
    );
  }
}

/// Barra que aparece quando a capa sai por baixo da barra de status.
class AthleteProfilePinnedBar extends StatelessWidget {
  const AthleteProfilePinnedBar({
    super.key,
    required this.profile,
    required this.scrollOffset,
    this.onBack,
  });

  static const _contentHeight = 52.0;
  static const _contentMaxWidth = 420.0;
  static const _fadeDistance = 48.0;

  /// Daqui para cima a barra recebe toque, entra na semântica e manda na cor
  /// dos ícones do sistema.
  static const _activeOpacity = 0.5;

  final AthleteProfile profile;
  final ValueListenable<double> scrollOffset;
  final VoidCallback? onBack;

  /// 1 quando o pé da capa cruza o pé da barra; o fade ocupa os
  /// [_fadeDistance] pontos de rolagem antes disso.
  static double _opacityFor({
    required double offset,
    required double coverHeight,
    required double barHeight,
  }) {
    final fadeStart = math.max(0, coverHeight - barHeight - _fadeDistance);
    return ((offset - fadeStart) / _fadeDistance).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final barHeight = MediaQuery.paddingOf(context).top + _contentHeight;
    return LayoutBuilder(
      builder: (context, constraints) {
        final coverHeight = AthleteProfileHeroCover.heightFor(
          constraints.maxWidth,
        );
        return ValueListenableBuilder<double>(
          valueListenable: scrollOffset,
          child: _BarContent(name: athleteDisplayName(profile), onBack: onBack),
          builder: (context, offset, content) {
            final opacity = _opacityFor(
              offset: offset,
              coverHeight: coverHeight,
              barHeight: barHeight,
            );
            // Fora da árvore no topo: sem desfoque à toa nem dois "Voltar".
            if (opacity == 0) return const SizedBox.shrink();
            return _bar(context, opacity, barHeight, content);
          },
        );
      },
    );
  }

  Widget _bar(
    BuildContext context,
    double opacity,
    double barHeight,
    Widget? content,
  ) {
    final active = opacity >= _activeOpacity;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      // Até ficar ativa, ainda é a capa (escura) que está sob o relógio.
      value: systemUiOverlayForBrightness(
        active && !context.themeColors.isDark
            ? Brightness.light
            : Brightness.dark,
      ),
      child: IgnorePointer(
        ignoring: !active,
        child: ExcludeSemantics(
          excluding: !active,
          child: _GlassSurface(
            opacity: opacity,
            height: barHeight,
            child: Align(
              alignment: Alignment.bottomCenter,
              child: SizedBox(
                height: _contentHeight,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.screenH,
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: _contentMaxWidth,
                    ),
                    child: Opacity(opacity: opacity, child: content),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Fundo de vidro. A opacidade entra no desfoque e nas cores, e não num
/// `Opacity` por fora: dentro dele o `BackdropFilter` não enxerga a tela.
class _GlassSurface extends StatelessWidget {
  const _GlassSurface({
    required this.opacity,
    required this.height,
    required this.child,
  });

  static const _blurSigma = 18.0;
  static const _fillAlpha = 0.86;

  final double opacity;
  final double height;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final line = AppBorders.baseSide(colors);
    final sigma = _blurSigma * opacity;
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: colors.canvas.withValues(alpha: _fillAlpha * opacity),
            border: Border(
              bottom: line.copyWith(
                color: line.color.withValues(alpha: line.color.a * opacity),
              ),
            ),
          ),
          child: SizedBox(height: height, child: child),
        ),
      ),
    );
  }
}

class _BarContent extends StatelessWidget {
  const _BarContent({required this.name, required this.onBack});

  static const _buttonSize = 44.0;

  final String name;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final back = onBack;
    return Material(
      type: MaterialType.transparency,
      child: Row(
        spacing: AppSpacing.sm,
        children: [
          if (back != null)
            IconButton(
              onPressed: back,
              tooltip: 'Voltar',
              icon: const Icon(Icons.arrow_back_rounded),
              iconSize: 20,
              color: colors.onSurface,
              // 44 exatos, sem a folga que levaria o botão a 48: o ícone fica
              // na mesma vertical do botão de vidro da capa.
              style: IconButton.styleFrom(
                padding: EdgeInsets.zero,
                fixedSize: const Size.square(_buttonSize),
                minimumSize: const Size.square(_buttonSize),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                visualDensity: VisualDensity.standard,
              ),
            ),
          Expanded(
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: AppTypography.titleM.copyWith(color: colors.onSurface),
            ),
          ),
          // Contrapeso do botão: mantém o nome no centro da tela.
          if (back != null) const SizedBox(width: _buttonSize),
        ],
      ),
    );
  }
}
