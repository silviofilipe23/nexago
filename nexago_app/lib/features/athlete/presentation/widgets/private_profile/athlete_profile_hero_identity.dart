import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:nexago_app/core/text/safe_display_text.dart';
import 'package:nexago_app/core/theme/app_borders.dart';
import 'package:nexago_app/core/theme/app_colors.dart';
import 'package:nexago_app/core/theme/app_radii.dart';
import 'package:nexago_app/core/theme/app_spacing.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/core/theme/app_typography.dart';
import 'package:nexago_app/features/athlete/domain/athlete_display_name.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile.dart';
import 'package:nexago_app/features/athlete/domain/sand_rank/sand_rank_catalog.dart';
import 'package:nexago_app/features/athlete/presentation/public_profile/widgets/profile_photo_viewer.dart';
import 'package:nexago_app/features/athlete/presentation/sand_rank/widgets/sand_rank_avatar_frame.dart';
import 'package:nexago_app/features/athlete/presentation/sand_rank/widgets/sand_rank_emblem.dart';

const _minTapTarget = 44.0;

/// Avatar do topo dentro do anel de XP.
class AthleteProfileHeroAvatar extends StatelessWidget {
  const AthleteProfileHeroAvatar({
    super.key,
    required this.profile,
    required this.progress,
    this.frameId,
  });

  /// Diâmetro do disco que carrega o anel.
  static const size = 132.0;
  static const _photoSize = 108.0;

  final AthleteProfile profile;

  /// 0..1 dentro do degrau do elo; `null` deixa só o trilho.
  final double? progress;

  /// Moldura equipada da trilha de elos.
  final String? frameId;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final photoUrl = profile.avatarUrl?.trim() ?? '';

    final avatar = SizedBox.square(
      dimension: size,
      child: DecoratedBox(
        decoration: BoxDecoration(color: colors.canvas, shape: BoxShape.circle),
        child: CustomPaint(
          painter: _XpRingPainter(
            progress: progress ?? 0,
            track: colors.onSurface.withValues(alpha: 0.12),
          ),
          child: Center(
            child: SandRankAvatarFrame(
              frameId: frameId,
              size: _photoSize,
              child: _HeroPhoto(
                url: photoUrl,
                initials: athleteInitials(profile),
              ),
            ),
          ),
        ),
      ),
    );
    if (photoUrl.isEmpty) return avatar;

    return Semantics(
      button: true,
      label: 'Ampliar foto de perfil',
      child: GestureDetector(
        onTap: () => openProfilePhotoViewer(context, photoUrls: [photoUrl]),
        child: avatar,
      ),
    );
  }
}

/// Foto ou iniciais, sem borda nem sombra: no hero o anel de XP é o anel, e
/// o laranja do `AthleteProfileAvatar` apagava o progresso.
class _HeroPhoto extends StatelessWidget {
  const _HeroPhoto({required this.url, required this.initials});

  final String url;
  final String initials;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return ClipOval(
      child: SizedBox.square(
        dimension: AthleteProfileHeroAvatar._photoSize,
        child: url.isEmpty
            ? _initials(colors)
            : CachedNetworkImage(
                imageUrl: url,
                fit: BoxFit.cover,
                placeholder: (_, __) => ColoredBox(color: colors.surfaceRaised),
                errorWidget: (_, __, ___) => _initials(colors),
              ),
      ),
    );
  }

  Widget _initials(AppThemeColors colors) {
    return ColoredBox(
      color: Color.alphaBlend(
        AppColors.brand.withValues(alpha: colors.isDark ? 0.16 : 0.18),
        colors.surfaceCard,
      ),
      child: Center(
        child: Text(
          sanitizeUtf16(initials),
          // O círculo tem tamanho fixo.
          textScaler: TextScaler.noScaling,
          style: AppTypography.soraRegular(
            fontSize: 34,
            letterSpacing: 0.5,
            color: colors.brandText,
          ),
        ),
      ),
    );
  }
}

class _XpRingPainter extends CustomPainter {
  const _XpRingPainter({required this.progress, required this.track});

  static const _stroke = 5.0;

  /// Filete do disco que sobra por fora do anel e o separa da foto de capa,
  /// sem encostar na moldura do elo por dentro.
  static const _rim = 1.5;

  final double progress;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: size.shortestSide / 2 - _rim - _stroke / 2,
    );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _stroke
      ..strokeCap = StrokeCap.round;

    canvas.drawOval(rect, paint..color = track);
    if (progress <= 0) return;
    canvas.drawArc(
      rect,
      -math.pi / 2,
      2 * math.pi * progress.clamp(0.0, 1.0),
      false,
      paint..color = AppColors.brand,
    );
  }

  @override
  bool shouldRepaint(_XpRingPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.track != track;
}

/// Pílula com o elo atual. Sem [onTap] é só leitura.
class AthleteProfileHeroEloChip extends StatelessWidget {
  const AthleteProfileHeroEloChip({super.key, required this.step, this.onTap});

  static const height = 32.0;

  /// Sobra invisível do alvo de toque acima e abaixo da pílula.
  static const tapSlop = (_minTapTarget - height) / 2;

  final SandRankStep step;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final label = sandRankLabel(step);

    return Semantics(
      container: true,
      button: onTap != null,
      label: 'Elo $label',
      onTap: onTap,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: onTap == null
            ? HitTestBehavior.deferToChild
            : HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: tapSlop),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: AppRadii.pillAll,
              boxShadow: [
                BoxShadow(
                  color: AppColors.black.withValues(
                    alpha: colors.isDark ? 0.6 : 0.14,
                  ),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Material(
              color: colors.surfaceCard,
              shape: StadiumBorder(side: AppBorders.baseSide(colors)),
              clipBehavior: Clip.antiAlias,
              child: InkWell(onTap: onTap, child: _content(colors, label)),
            ),
          ),
        ),
      ),
    );
  }

  Widget _content(AppThemeColors colors, String label) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: height),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(AppSpacing.sm, 0, AppSpacing.md, 0),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // O menor tamanho do emblema é 28; a pílula pede 20.
            SizedBox.square(
              dimension: 20,
              child: FittedBox(
                child: SandRankStepEmblem(
                  step: step,
                  size: SandRankEmblemSize.small,
                ),
              ),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label.toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.soraRegular(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                  color: colors.onSurface,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "820 XP · faltam 180 pra Competidor I".
class AthleteProfileHeroXpLine extends StatelessWidget {
  const AthleteProfileHeroXpLine({
    super.key,
    required this.xp,
    this.progress,
    this.onTap,
  });

  final int xp;

  /// `null` com o elo desligado: só o XP.
  final SandRankProgress? progress;
  final VoidCallback? onTap;

  String get _suffix {
    final progress = this.progress;
    if (progress == null) return '';
    final next = progress.next;
    if (next == null) return ' · Topo da trilha';
    return ' · faltam ${_format(progress.xpToNext)} pra ${sandRankLabel(next)}';
  }

  static String _format(int value) =>
      NumberFormat.decimalPattern('pt_BR').format(value);

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final line = Text.rich(
      TextSpan(
        style: AppTypography.soraRegular(
          fontSize: 12,
          fontWeight: FontWeight.w400,
          color: colors.onSurfaceMuted,
        ),
        children: [
          TextSpan(
            text: '${_format(xp)} XP',
            style: AppTypography.mono(fontSize: 12, color: colors.onSurface),
          ),
          TextSpan(text: _suffix),
        ],
      ),
      textAlign: TextAlign.center,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
    );
    if (onTap == null) {
      return Padding(padding: const EdgeInsets.only(top: 10), child: line);
    }

    return Semantics(
      button: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: AppRadii.smAll,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: _minTapTarget),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
              child: Align(widthFactor: 1, heightFactor: 1, child: line),
            ),
          ),
        ),
      ),
    );
  }
}
