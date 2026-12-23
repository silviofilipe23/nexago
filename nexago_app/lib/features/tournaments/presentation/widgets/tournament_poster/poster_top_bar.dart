import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../../core/layout/nexa_breakpoints.dart';
import '../../../../../core/layout/nexa_content_width.dart';
import '../../../../../core/theme/app_borders.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_theme.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../../../core/theme/system_ui_overlay_style.dart';
import '../../../domain/discovery_spotlight_models.dart';
import '../../../domain/tournament_poster_models.dart';
import '../discovery_spotlight/spotlight_tone.dart';
import '../tournament_match_live_badge.dart';
import 'poster_cover.dart';

/// Põe a barra (voltar, nome, compartilhar) por cima da rolagem ([child]).
///
/// Ouve as notificações da rolagem em vez de ter um `ScrollController`: assim
/// ela segue no `PrimaryScrollController`, e o toque na barra de status do iOS
/// continua levando ao topo. A barra fica fora do `Scrollable`: os botões
/// respondem mesmo com a lista deslizando.
class PosterTopBarHost extends StatefulWidget {
  const PosterTopBarHost({
    super.key,
    required this.header,
    required this.coverHeight,
    required this.child,
    required this.onBack,
    required this.onShare,
    this.titleAlwaysVisible = false,
  });

  final PosterHeader header;

  /// Altura da parte com foto: é ela que decide quando a barra fecha.
  final double coverHeight;
  final Widget child;
  final VoidCallback onBack;
  final VoidCallback onShare;

  /// Nome e situação já no topo, sobre a foto (dia do jogo).
  final bool titleAlwaysVisible;

  @override
  State<PosterTopBarHost> createState() => _PosterTopBarHostState();
}

class _PosterTopBarHostState extends State<PosterTopBarHost> {
  final _scrollOffset = ValueNotifier<double>(0);

  @override
  void dispose() {
    _scrollOffset.dispose();
    super.dispose();
  }

  /// `depth` 0 é a rolagem da tela; os carrosséis vêm com 1. As métricas
  /// cobrem o que muda sem gesto (conteúdo que encolhe).
  bool _onNotification(Notification notification) {
    final metrics = switch (notification) {
      ScrollUpdateNotification(depth: 0, :final metrics) => metrics,
      ScrollMetricsNotification(depth: 0, :final metrics) => metrics,
      _ => null,
    };
    if (metrics != null && metrics.axis == Axis.vertical) {
      _scrollOffset.value = metrics.pixels;
    }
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
          child: _PosterTopBar(host: widget, scrollOffset: _scrollOffset),
        ),
      ],
    );
  }
}

/// Quanto do fundo e do nome já apareceu (0 a 1 cada).
typedef _BarProgress = ({double fill, double title});

class _PosterTopBar extends StatelessWidget {
  const _PosterTopBar({required this.host, required this.scrollOffset});

  static const double _contentHeight = 60;
  static const double _fillFade = 32;
  static const double _titleFade = 48;

  final PosterTopBarHost host;
  final ValueListenable<double> scrollOffset;

  /// O fundo fecha antes de o texto da capa ([coverText] de altura) chegar à
  /// barra: nada passa por trás dela pela metade.
  _BarProgress _progressFor(
    double offset, {
    required double barHeight,
    required double coverText,
  }) {
    if (host.titleAlwaysVisible) {
      return (fill: (offset / _titleFade).clamp(0.0, 1.0), title: 1);
    }
    final coverEnd = host.coverHeight - barHeight;
    double ramp(double end, double length) {
      final start = (end - length).clamp(0.0, double.infinity);
      return ((offset - start) / length).clamp(0.0, 1.0);
    }

    return (
      fill: ramp(coverEnd - coverText, _fillFade),
      title: ramp(coverEnd, _titleFade),
    );
  }

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.viewPaddingOf(context).top;
    final barHeight = topInset + _contentHeight;
    final coverText = PosterCover.textHeightFor(context, host.header);
    return ValueListenableBuilder<double>(
      valueListenable: scrollOffset,
      builder: (context, offset, _) {
        final progress = _progressFor(
          offset,
          barHeight: barHeight,
          coverText: coverText,
        );
        return _BarSurface(
          fill: progress.fill,
          height: barHeight,
          child: Padding(
            padding: EdgeInsets.only(top: topInset),
            child: NexaContentWidth(
              child: _BarContent(host: host, progress: progress),
            ),
          ),
        );
      },
    );
  }
}

/// Fundo da barra e cor dos ícones do sistema. Enquanto transparente deixa o
/// toque passar para a capa.
class _BarSurface extends StatelessWidget {
  const _BarSurface({
    required this.fill,
    required this.height,
    required this.child,
  });

  final double fill;
  final double height;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final line = AppBorders.baseSide(colors).color;
    // No tablet a capa para na coluna de leitura e o relógio fica no fundo.
    final wide =
        MediaQuery.sizeOf(context).width > NexaBreakpoints.readableContentWidth;
    final followsTheme = _isSolid(fill) || wide;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: systemUiOverlayForBrightness(
        followsTheme && !colors.isDark ? Brightness.light : Brightness.dark,
      ),
      child: SizedBox(
        height: height,
        child: Stack(
          fit: StackFit.expand,
          children: [
            IgnorePointer(
              ignoring: !_isSolid(fill),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.canvas.withValues(alpha: fill),
                  border: Border(
                    bottom: BorderSide(
                      color: line.withValues(alpha: line.a * fill),
                    ),
                  ),
                ),
              ),
            ),
            child,
          ],
        ),
      ),
    );
  }
}

/// Daqui para cima vale o tema (botões, texto, ícones do sistema); abaixo, a
/// foto.
bool _isSolid(double fill) => fill >= 0.5;

class _BarContent extends StatelessWidget {
  const _BarContent({required this.host, required this.progress});

  static const double _buttonSize = 44;

  /// A barra tem altura fixa: acima disto as duas linhas não caberiam.
  static const double _maxTextScale = 1.3;

  final PosterTopBarHost host;
  final _BarProgress progress;

  @override
  Widget build(BuildContext context) {
    final onPhoto = !_isSolid(progress.fill);
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: _maxTextScale,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
        child: Row(
          children: [
            SpotlightGlassButton(
              icon: Icons.arrow_back_rounded,
              semanticLabel: 'Voltar',
              onTap: host.onBack,
              onPhoto: onPhoto,
              size: _buttonSize,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _BarTitle(
                header: host.header,
                visibility: progress.title,
                onPhoto: onPhoto,
              ),
            ),
            const SizedBox(width: 8),
            SpotlightGlassButton(
              icon: Icons.ios_share_rounded,
              semanticLabel: 'Compartilhar',
              onTap: host.onShare,
              onPhoto: onPhoto,
              size: _buttonSize,
            ),
          ],
        ),
      ),
    );
  }
}

class _BarTitle extends StatelessWidget {
  const _BarTitle({
    required this.header,
    required this.visibility,
    required this.onPhoto,
  });

  static const double _rise = 8;

  final PosterHeader header;
  final double visibility;
  final bool onPhoto;

  @override
  Widget build(BuildContext context) {
    if (visibility == 0) return const SizedBox.shrink();
    final ink = onPhoto ? AppColors.white : context.themeColors.onSurface;
    final subtitle = header.barSubtitle?.trim() ?? '';
    final dy = MediaQuery.disableAnimationsOf(context)
        ? 0.0
        : (1 - visibility) * _rise;
    return IgnorePointer(
      child: Opacity(
        opacity: visibility,
        child: Transform.translate(
          offset: Offset(0, dy),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                header.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: AppTypography.soraRegular(
                  fontSize: 14,
                  color: ink,
                  height: 20 / 14,
                ),
              ),
              if (subtitle.isNotEmpty)
                _BarSubtitle(header: header, label: subtitle, onPhoto: onPhoto),
            ],
          ),
        ),
      ),
    );
  }
}

class _BarSubtitle extends StatelessWidget {
  const _BarSubtitle({
    required this.header,
    required this.label,
    required this.onPhoto,
  });

  final PosterHeader header;
  final String label;
  final bool onPhoto;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _BarDot(
          tone: header.statusTone,
          pulses: header.statusPulses,
          onPhoto: onPhoto,
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.soraRegular(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: onPhoto ? AppColors.white : colors.onSurface,
              height: 16 / 12,
            ),
          ),
        ),
      ],
    );
  }
}

class _BarDot extends StatelessWidget {
  const _BarDot({
    required this.tone,
    required this.pulses,
    required this.onPhoto,
  });

  static const double _size = 6;

  final SpotlightTone tone;
  final bool pulses;
  final bool onPhoto;

  @override
  Widget build(BuildContext context) {
    final color = onPhoto
        ? spotlightToneOnPhoto(tone)
        : spotlightToneColor(context, tone);
    if (!pulses) {
      return DecoratedBox(
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        child: const SizedBox.square(dimension: _size),
      );
    }
    // O ponto pulsante escurece o tom no tema claro; sobre a foto o fundo é
    // escuro, então ali ele é desenhado com o tema escuro.
    final dot = TournamentMatchCardLiveDot(color: color, size: _size);
    return onPhoto ? Theme(data: AppTheme.dark, child: dot) : dot;
  }
}
