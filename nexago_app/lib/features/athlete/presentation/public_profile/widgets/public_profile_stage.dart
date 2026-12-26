import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/sand_rank/sand_rank_catalog.dart';
import 'public_profile_avatar.dart';
import 'public_profile_cover.dart';
import 'public_profile_glass.dart';
import 'public_profile_identity.dart';
import 'public_profile_metrics.dart';
import 'public_profile_palette.dart';
import 'public_profile_sheet_controller.dart';
import 'public_profile_social_strip.dart';
import 'public_profile_stage_name.dart';

/// A capa com a identidade do atleta. Conforme a folha sobe, avatar, nome e
/// ranking encolhem até a barra do alto e o resto some.
///
/// Nada aqui refaz layout durante o gesto: cada peça só muda de transformação
/// e de opacidade.
class PublicProfileStage extends StatelessWidget {
  const PublicProfileStage({
    super.key,
    required this.identity,
    required this.metrics,
    required this.sheet,
    required this.isRefreshing,
    required this.barReserve,
    required this.onOpenCover,
    required this.onOpenAvatar,
  });

  /// Do alto da barra à esquerda do título recolhido (depois do avatar).
  static const double _barTitleLeft = 106;
  static const double _barAvatarLeft = 63;
  static const double _barAvatar = 32;
  static const double _gutter = 20;
  static const double _nameLeft = 18;

  static const double _rankSize = 68;
  static const double _barRankSize = 14;
  static const double _captionRankSize = 13;
  static const double _maxRankWidth = 150;

  static final _rankStyle = AppTypography.mono(
    fontSize: _rankSize,
    fontWeight: FontWeight.w800,
    letterSpacing: -5,
    height: 1,
  );

  final PublicProfileIdentity identity;
  final PublicProfileMetrics metrics;
  final PublicProfileSheetController sheet;
  final bool isRefreshing;

  /// Largura ocupada pelos botões da direita da barra.
  final double barReserve;

  /// Nulo quando a capa não é foto do atleta.
  final VoidCallback? onOpenCover;
  final VoidCallback onOpenAvatar;

  @override
  Widget build(BuildContext context) {
    final rank = identity.rank;
    final k = metrics.identityScale;
    final rankText = '#$rank';
    final rankWidth = rank == null ? 0.0 : stageTextWidth(rankText, _rankStyle);
    final rankScale = rank == null
        ? 0.0
        : k * math.min(1, _maxRankWidth / rankWidth);
    final column = metrics.width - metrics.inset * 2;
    final name = PublicProfileStageName.fit(
      identity.name,
      width: column -
          _nameLeft -
          _gutter -
          (rank == null ? 0 : rankWidth * rankScale + AppSpacing.md),
      barWidth: metrics.width - _barTitleLeft - barReserve,
      maxScale: k,
    );
    final nameTop = _nameBottom - name.height;

    return Stack(
      children: [
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          child: _CoverTap(
            sheet: sheet,
            onOpen: onOpenCover,
            child: PublicProfileCover(
              photoUrl: identity.coverPhotoUrl,
              sportFirestoreId: identity.profile.primarySportFirestoreId,
              metrics: metrics,
              sheet: sheet,
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          top: metrics.barTop + 8,
          child: _RefreshSpinner(sheet: sheet, isRefreshing: isRefreshing),
        ),
        _avatar(top: nameTop - 79 * k, scale: k),
        if (identity.elo case final elo?)
          Positioned(
            left: metrics.inset + 23 + 89 * k,
            // Com o título em uma linha, a pílula divide a altura com o rótulo
            // do ranking: em tela estreita ela encolhe antes de encostar nele.
            right: rank == null || name.second != null
                ? null
                : metrics.inset +
                    _gutter +
                    _RankLabel.widthOf(_captionRankSize) +
                    AppSpacing.sm,
            top: nameTop - 24 * k - 13,
            child: _Caption(
              sheet: sheet,
              travel: metrics.range,
              child: Align(
                alignment: Alignment.topLeft,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: _EloPill(label: sandRankLabel(elo)),
                ),
              ),
            ),
          ),
        Positioned.fill(
          child: IgnorePointer(
            child: Semantics(
              container: true,
              header: true,
              label: identity.name,
              excludeSemantics: true,
              child: _StageNamePieces(
                name: name,
                title: identity.name,
                sheet: sheet,
                left: metrics.inset + _nameLeft,
                top: nameTop,
                maxWidth: column - _nameLeft - _gutter,
                barLeft: _barTitleLeft,
                // Sem ranking embaixo, o título fica no meio da barra.
                barTop: metrics.barTop + (rank == null ? 14 : 4),
                barWidth: metrics.width - _barTitleLeft - barReserve,
                range: metrics.range,
              ),
            ),
          ),
        ),
        if (rank != null) ...[
          Positioned(
            right: metrics.inset + _gutter,
            top: _nameBottom - 78 * rankScale,
            child: _Caption(
              sheet: sheet,
              travel: metrics.range,
              child: const _RankLabel(
                size: _captionRankSize,
                color: _stageInk,
              ),
            ),
          ),
          _rankNumber(rank, rankText, rankWidth, rankScale),
          Positioned(
            left: _barTitleLeft + rankWidth * _barRankSize / _rankSize + 5,
            top: metrics.barTop + 24,
            child: _FadeIn(
              sheet: sheet,
              from: 0.86,
              child: const _RankLabel(
                size: 12,
                color: PublicProfileStageColors.softInk,
              ),
            ),
          ),
        ],
        Positioned(
          left: metrics.inset + _gutter,
          right: metrics.inset + _gutter,
          bottom: metrics.height - metrics.restTop + PublicProfileMetrics.captionFoot,
          child: _Caption(
            sheet: sheet,
            travel: metrics.range,
            child: _CaptionBlock(identity: identity),
          ),
        ),
      ],
    );
  }

  /// Sem nome completo e sem cidade, o título desce para o lugar da linha que falta.
  double get _nameBottom =>
      metrics.nameBottom +
      (identity.caption.isEmpty
          ? 20 * metrics.textScale + PublicProfileMetrics.captionGap
          : 0);

  static const Color _stageInk = PublicProfileStageColors.ink;

  /// Metade do que falta para o avatar recolhido ter 44 de alvo.
  static const double _avatarReach = 13;

  Widget _avatar({required double top, required double scale}) => Positioned(
        left: 0,
        top: 0,
        child: AnimatedBuilder(
          animation: sheet.scroll,
          builder: (_, child) {
            final q = sheet.progress;
            final s = lerpDouble(
              scale,
              _barAvatar / PublicProfileAvatar.size,
              q,
            )!;
            return Transform(
              transform: _place(
                x: lerpDouble(metrics.inset + 23, _barAvatarLeft, q)! -
                    _avatarReach * s,
                y: lerpDouble(top, metrics.barTop + 6, q)! +
                    _give(sheet) -
                    _avatarReach * s,
                scale: s,
              ),
              child: child,
            );
          },
          child: ValueListenableBuilder(
            valueListenable: sheet.raised,
            builder: (_, raised, child) => Semantics(
              button: true,
              label:
                  raised ? 'Voltar ao topo do perfil' : 'Ampliar foto de perfil',
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: raised ? sheet.toggle : onOpenAvatar,
                child: child,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(_avatarReach),
              child: RepaintBoundary(
                child: PublicProfileAvatar(identity: identity),
              ),
            ),
          ),
        ),
      );

  Widget _rankNumber(int rank, String text, double width, double scale) =>
      Positioned(
        left: 0,
        top: 0,
        child: IgnorePointer(
          child: AnimatedBuilder(
            animation: sheet.scroll,
            builder: (_, child) {
              final q = sheet.progress;
              final right = metrics.width - metrics.inset - _gutter;
              return Transform(
                transform: _place(
                  x: lerpDouble(right - width * scale, _barTitleLeft, q)!,
                  y: lerpDouble(
                        _nameBottom - 64 * scale,
                        metrics.barTop + 25,
                        math.pow(q, 1.4).toDouble(),
                      )! +
                      _give(sheet),
                  scale: lerpDouble(scale, _barRankSize / _rankSize, q)!,
                ),
                child: child,
              );
            },
            child: Text(
              text,
              semanticsLabel: 'Ranking BR: $rankº',
              textScaler: TextScaler.noScaling,
              style: _rankStyle.copyWith(
                color: PublicProfileStageColors.rank(rank),
              ),
            ),
          ),
        ),
      );
}

/// Quanto a identidade cede quando a folha é puxada para baixo.
double _give(PublicProfileSheetController sheet) => sheet.pull * 0.55;

Matrix4 _place({required double x, required double y, required double scale}) =>
    Matrix4.translationValues(x, y, 0)..scaleByDouble(scale, scale, 1, 1);

double _smooth(double value, double from, double to) {
  final t = ((value - from) / (to - from)).clamp(0.0, 1.0);
  return t * t * (3 - 2 * t);
}

/// As duas linhas do nome, que viram uma na barra.
class _StageNamePieces extends StatelessWidget {
  const _StageNamePieces({
    required this.name,
    required this.title,
    required this.sheet,
    required this.left,
    required this.top,
    required this.maxWidth,
    required this.barLeft,
    required this.barTop,
    required this.barWidth,
    required this.range,
  });

  final PublicProfileStageName name;
  final String title;
  final PublicProfileSheetController sheet;
  final double left;
  final double top;
  final double maxWidth;
  final double barLeft;
  final double barTop;
  final double barWidth;
  final double range;

  double get _line => PublicProfileStageName.fontSize * name.scale;

  @override
  Widget build(BuildContext context) {
    final second = name.second;
    if (!name.slidesToBar) {
      return Stack(
        children: [
          Positioned(
            left: left,
            top: top,
            child: _Caption(
              sheet: sheet,
              travel: range,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final line in [name.first, ?second])
                    SizedBox(
                      height: _line,
                      child: FittedBox(
                        alignment: Alignment.topLeft,
                        child: _piece(line),
                      ),
                    ),
                ],
              ),
            ),
          ),
          Positioned(
            left: barLeft,
            top: barTop,
            width: math.max(0, barWidth),
            child: _FadeIn(
              sheet: sheet,
              from: 0.6,
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textScaler: TextScaler.noScaling,
                style: PublicProfileStageName.barStyle,
              ),
            ),
          ),
        ],
      );
    }
    return Stack(
      children: [
        _moving(name.first, line: 0, aside: 0),
        if (second != null)
          _moving(
            second,
            line: 1,
            aside: name.firstWidth + PublicProfileStageName.wordGap,
          ),
      ],
    );
  }

  Widget _piece(String text) => ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth / name.scale),
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textScaler: TextScaler.noScaling,
          style: PublicProfileStageName.style,
        ),
      );

  Widget _moving(String text, {required int line, required double aside}) =>
      Positioned(
        left: 0,
        top: 0,
        child: AnimatedBuilder(
          animation: sheet.scroll,
          builder: (_, child) {
            final q = sheet.progress;
            final scale = lerpDouble(name.scale, name.barScale, q)!;
            return Transform(
              transform: _place(
                x: lerpDouble(left, barLeft, _smooth(q, 0, 0.36))! +
                    aside * scale * _smooth(q, 0.12, 0.5),
                y: lerpDouble(top + line * _line, barTop, q)! + _give(sheet),
                scale: scale,
              ),
              child: child,
            );
          },
          child: _piece(text),
        ),
      );
}

/// O que só existe em repouso: some no primeiro quinto do curso.
class _Caption extends StatelessWidget {
  const _Caption({
    required this.sheet,
    required this.travel,
    required this.child,
  });

  static const double _gone = 0.22;

  final PublicProfileSheetController sheet;
  final double travel;
  final Widget child;

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: AnimatedBuilder(
          animation: sheet.scroll,
          builder: (_, child) {
            final q = sheet.progress;
            return Transform.translate(
              offset: Offset(0, _give(sheet) - travel * q * 0.75),
              child: Opacity(
                opacity: 1 - (q / _gone).clamp(0.0, 1.0),
                child: child,
              ),
            );
          },
          child: child,
        ),
      );
}

/// O que só existe na barra: entra no fim do curso.
class _FadeIn extends StatelessWidget {
  const _FadeIn({required this.sheet, required this.from, required this.child});

  final PublicProfileSheetController sheet;
  final double from;
  final Widget child;

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: ExcludeSemantics(
          child: AnimatedBuilder(
            animation: sheet.scroll,
            builder: (_, child) => Opacity(
              opacity: ((sheet.progress - from) / (1 - from)).clamp(0.0, 1.0),
              child: child,
            ),
            child: child,
          ),
        ),
      );
}

class _CoverTap extends StatelessWidget {
  const _CoverTap({
    required this.sheet,
    required this.onOpen,
    required this.child,
  });

  final PublicProfileSheetController sheet;
  final VoidCallback? onOpen;
  final Widget child;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: sheet.raised,
        builder: (_, raised, child) {
          // Aberta a folha, o leitor de tela volta ao topo pelo avatar.
          final announce = !raised && onOpen != null;
          return Semantics(
            button: announce ? true : null,
            label: announce ? 'Ampliar foto de capa' : null,
            onTap: announce ? onOpen : null,
            // `GestureDetector`, e não `InkWell`: o respingo ficaria escondido
            // atrás da foto e do véu.
            child: GestureDetector(
              excludeFromSemantics: true,
              onTap: raised ? sheet.toggle : onOpen,
              child: child,
            ),
          );
        },
        child: child,
      );
}

class _RefreshSpinner extends StatelessWidget {
  const _RefreshSpinner({required this.sheet, required this.isRefreshing});

  static const double _full = 50;

  final PublicProfileSheetController sheet;
  final bool isRefreshing;

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: Center(
          child: SizedBox.square(
            dimension: 28,
            child: AnimatedBuilder(
              animation: sheet.scroll,
              builder: (_, _) {
                final share = (sheet.pull / _full).clamp(0.0, 1.0);
                if (!isRefreshing && share == 0) return const SizedBox.shrink();
                return Opacity(
                  opacity: isRefreshing ? 1 : share,
                  child: CircularProgressIndicator(
                    value: isRefreshing ? null : share * 0.75,
                    strokeWidth: 3,
                    strokeCap: StrokeCap.round,
                    color: PublicProfileStageColors.ink,
                  ),
                );
              },
            ),
          ),
        ),
      );
}

class _EloPill extends StatelessWidget {
  const _EloPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final style = AppTypography.soraRegular(
      fontSize: 12.5,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.2,
      height: 1.2,
      color: PublicProfileStageColors.ink,
    );
    return ExcludeSemantics(
      child: PublicProfileGlass(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5.5),
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: 'Elo ',
                  style: style.copyWith(
                    color: PublicProfileStageColors.pillLabel,
                  ),
                ),
                TextSpan(text: label),
              ],
            ),
            maxLines: 1,
            style: style,
          ),
        ),
      ),
    );
  }
}

class _RankLabel extends StatelessWidget {
  const _RankLabel({required this.size, required this.color});

  static const String _text = 'Ranking BR';

  final double size;
  final Color color;

  static double widthOf(double size) => stageTextWidth(_text, _style(size));

  static TextStyle _style(double size) => AppTypography.soraRegular(
        fontSize: size,
        fontWeight: FontWeight.w600,
        height: 18 / 13,
      );

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: Text(
          _text,
          maxLines: 1,
          textScaler: TextScaler.noScaling,
          style: _style(size).copyWith(color: color),
        ),
      );
}

class _CaptionBlock extends StatelessWidget {
  const _CaptionBlock({required this.identity});

  final PublicProfileIdentity identity;

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (identity.caption.isNotEmpty)
            Text(
              identity.caption,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.soraRegular(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.2,
                height: 20 / 14,
                color: PublicProfileStageColors.softInk,
              ),
            ),
          const SizedBox(height: PublicProfileMetrics.captionGap),
          LayoutBuilder(
            // Em tela estreita ou com fonte grande a fita encolhe inteira.
            builder: (context, constraints) => FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: ConstrainedBox(
                constraints: BoxConstraints(minWidth: constraints.maxWidth),
                child: PublicProfileSocialStrip(
                  followers: identity.followers,
                  following: identity.following,
                  partners: identity.partners,
                ),
              ),
            ),
          ),
        ],
      );
}
