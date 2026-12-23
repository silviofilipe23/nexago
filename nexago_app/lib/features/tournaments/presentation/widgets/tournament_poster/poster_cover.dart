import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../../core/layout/nexa_breakpoints.dart';
import '../../../../../core/layout/nexa_content_width.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../../../core/theme/system_ui_overlay_style.dart';
import '../../../domain/discovery_spotlight_models.dart';
import '../../../domain/tournament_poster_models.dart';
import '../discovery_spotlight/spotlight_list_cover.dart';
import '../discovery_spotlight/spotlight_list_status_pill.dart';
import '../discovery_spotlight/spotlight_tone.dart';

/// Capa do torneio: a arte sangra por baixo da barra de status e, no pé dela,
/// o selo, o esporte e o nome grande.
///
/// O texto fica sempre sobre a foto escurecida, nos dois temas. A capa cresce
/// se o texto grande do aparelho pedir mais que [heightFor].
class PosterCover extends StatelessWidget {
  const PosterCover({super.key, required this.header});

  static const double _minHeight = 380;
  static const double _maxHeight = 520;
  static const double _screenShare = 0.55;

  /// Espaço dos botões da barra do topo, abaixo da barra de status.
  static const double _topBarRoom = 68;

  /// Do nome ao fim da capa. No claro sobra mais: é nessa faixa que a foto
  /// vira o fundo claro, e o nome branco precisa ficar acima dela.
  static const double _footDark = 8;
  static const double _footLight = 40;

  static const double _statusHeight = 24;
  static const double _statusGap = 12;
  static const int _titleMaxLines = 3;
  static final TextStyle _titleStyle = AppTypography.soraRegular(
    fontSize: 40,
    fontWeight: FontWeight.w800,
    color: AppColors.white,
    letterSpacing: -1.4,
    height: 44 / 40,
  );

  final PosterHeader header;

  static double heightFor(BuildContext context) =>
      (MediaQuery.sizeOf(context).height * _screenShare)
          .clamp(_minHeight, _maxHeight)
          .roundToDouble();

  /// Do selo ao fim da capa: a barra do topo fecha antes de esse texto chegar
  /// nela.
  static double textHeightFor(BuildContext context, PosterHeader header) {
    final scaler = MediaQuery.textScalerOf(context);
    final width = math.min(
      MediaQuery.sizeOf(context).width,
      NexaBreakpoints.readableContentWidth,
    );
    final painter = TextPainter(
      text: TextSpan(text: header.title, style: _titleStyle),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
      maxLines: _titleMaxLines,
      ellipsis: '…',
    )..layout(maxWidth: width - AppSpacing.screenH * 2);
    final titleHeight = painter.height;
    painter.dispose();
    final foot = context.themeColors.isDark ? _footDark : _footLight;
    return scaler.scale(_statusHeight) + _statusGap + titleHeight + foot;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.themeColors.isDark;
    return LayoutBuilder(
      builder: (context, constraints) {
        // No tablet a foto para na coluna de leitura; o relógio fica sobre o
        // fundo do tema, e não sobre ela.
        final wide =
            constraints.maxWidth > NexaBreakpoints.readableContentWidth;
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: systemUiOverlayForBrightness(
            wide && !isDark ? Brightness.light : Brightness.dark,
          ),
          child: NexaContentWidth(
            child: Stack(
              children: [
                Positioned.fill(
                  child: ExcludeSemantics(
                    child: _CoverPhoto(header: header, wide: wide),
                  ),
                ),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    minWidth: double.infinity,
                    minHeight: heightFor(context),
                  ),
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      AppSpacing.screenH,
                      MediaQuery.viewPaddingOf(context).top + _topBarRoom,
                      AppSpacing.screenH,
                      isDark ? _footDark : _footLight,
                    ),
                    child: _CoverTitles(header: header),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _CoverPhoto extends StatelessWidget {
  const _CoverPhoto({required this.header, required this.wide});

  /// Nas artes do esporte a pessoa fica à direita do quadro; a foto do
  /// organizador é enquadrada pelo centro.
  static const _artAlignment = Alignment(0.9, 0);

  final PosterHeader header;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final hasPhoto = header.coverUrl?.trim().isNotEmpty ?? false;
    final photo = LayoutBuilder(
      builder: (context, constraints) => SpotlightListCover(
        coverUrl: header.coverUrl,
        sport: header.sport,
        width: constraints.maxWidth,
        height: constraints.maxHeight,
        alignment: hasPhoto ? Alignment.center : _artAlignment,
        dimmed: header.dimmed,
      ),
    );
    final cover = Stack(
      fit: StackFit.expand,
      children: [
        // Um ponto antes do fim: a altura pode ser fracionada, e a borda da
        // foto vazaria como um fio escuro sob o degradê.
        Positioned.fill(bottom: wide ? 0 : 1, child: photo),
        _CoverVeil(dissolves: !wide),
      ],
    );
    if (!wide) return cover;
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(
        bottom: Radius.circular(AppRadii.xl),
      ),
      child: cover,
    );
  }
}

/// Véu do topo (botões e relógio) e do pé (nome). No escuro o pé fecha no
/// fundo da tela; no claro o véu continua escuro atrás do nome e só a faixa
/// final vira o fundo claro. No tablet ([dissolves] falso) a capa é um cartão
/// de borda limpa.
class _CoverVeil extends StatelessWidget {
  const _CoverVeil({required this.dissolves});

  final bool dissolves;

  static const Color _ink = AppColors.canvas;
  static const double _lightFootHeight = 32;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final isDark = colors.isDark;
    return Stack(
      fit: StackFit.expand,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: isDark
                  ? const [0, 0.26, 0.46, 0.76, 1]
                  : const [0, 0.26, 0.42, 0.70, 1],
              colors: [
                _ink.withValues(alpha: 0.36),
                _ink.withValues(alpha: 0.04),
                _ink.withValues(alpha: 0.04),
                _ink.withValues(alpha: 0.76),
                if (isDark && dissolves)
                  colors.canvas
                else
                  _ink.withValues(alpha: 0.84),
              ],
            ),
          ),
        ),
        if (!isDark && dissolves)
          Align(
            alignment: Alignment.bottomCenter,
            child: SizedBox(
              height: _lightFootHeight,
              width: double.infinity,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [colors.canvas.withValues(alpha: 0), colors.canvas],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _CoverTitles extends StatelessWidget {
  const _CoverTitles({required this.header});

  final PosterHeader header;

  @override
  Widget build(BuildContext context) {
    final reviewBadge = header.reviewBadge?.trim() ?? '';
    return Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.end,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (header.statusLabel.isNotEmpty) _CoverStatus(header: header),
            if (header.eyebrow.isNotEmpty)
              Text(
                header.eyebrow,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.mono(
                  fontSize: 11,
                  color: AppColors.brandHover,
                  letterSpacing: 1.2,
                  height: 16 / 11,
                ),
              ),
            if (reviewBadge.isNotEmpty) _CoverReviewBadge(label: reviewBadge),
          ],
        ),
        const SizedBox(height: PosterCover._statusGap),
        Semantics(
          header: true,
          child: Text(
            header.title,
            maxLines: PosterCover._titleMaxLines,
            overflow: TextOverflow.ellipsis,
            style: PosterCover._titleStyle,
          ),
        ),
      ],
    );
  }
}

/// O selo do Palco pulsa sempre que o tom é "ao vivo"; aqui quem manda é
/// [PosterHeader.statusPulses] (um torneio cancelado é vermelho e parado).
class _CoverStatus extends StatelessWidget {
  const _CoverStatus({required this.header});

  final PosterHeader header;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return MediaQuery(
      data: media.copyWith(
        disableAnimations: media.disableAnimations || !header.statusPulses,
      ),
      child: SpotlightListStatusPill(
        label: header.statusLabel,
        tone: header.statusTone,
        onPhoto: true,
      ),
    );
  }
}

/// "★ 4,6 · 23 avaliações", com a estrela em ícone: a Sora não tem o glifo.
class _CoverReviewBadge extends StatelessWidget {
  const _CoverReviewBadge({required this.label});

  static const String _star = '★';

  final String label;

  @override
  Widget build(BuildContext context) {
    final hasStar = label.startsWith(_star);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (hasStar) ...[
          Icon(
            Icons.star_rounded,
            size: 14,
            color: spotlightToneOnPhoto(SpotlightTone.pending),
          ),
          const SizedBox(width: 4),
        ],
        Flexible(
          child: Text(
            hasStar ? label.substring(_star.length).trimLeft() : label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.soraRegular(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.white,
              height: 16 / 12,
            ),
          ),
        ),
      ],
    );
  }
}
