import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../../tournaments/presentation/widgets/tournament_cover_image.dart';
import '../../../domain/athlete_home_competitions_logic.dart';
import 'athlete_home_surface.dart';

/// Largura do card de torneio/liga na faixa da Início.
const double kAthleteHomeCompetitionCardWidth = 220;
const double _coverHeight = 140;

/// Altura da faixa: capa + nome em até duas linhas + cidade + preço e vagas.
const double kAthleteHomeCompetitionRailHeight = 262;

/// Selo da data sobre a capa: fica sempre escuro, a capa é que muda.
const Color _badgeFill = Color(0xC7050505);
const Color _badgeInk = Color(0xFFF5F5F7);
const Color _badgeMonth = Color(0xFFFF8A4A);

/// Card de torneio ou liga da Início: capa com a data, nome, cidade e
/// esporte e, no torneio aberto, o preço e o selo de vagas.
class AthleteHomeCompetitionCard extends StatelessWidget {
  const AthleteHomeCompetitionCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.date,
    required this.imageUrl,
    required this.sport,
    required this.onTap,
    this.priceLabel,
    this.priceUnit = '',
    this.spotsBadge,
  });

  /// "R\$ 120"; `null` = sem a linha de preço e vagas.
  final String? priceLabel;
  final String priceUnit;
  final AthleteHomeSpotsBadge? spotsBadge;

  final String title;
  final String subtitle;
  final DateTime date;
  final String? imageUrl;

  /// Esporte, pra capa padrão quando não há imagem. Vazio cai no gradiente.
  final String sport;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return SizedBox(
      width: kAthleteHomeCompetitionCardWidth,
      child: Material(
        color: colors.surfaceRaised,
        borderRadius: BorderRadius.circular(kAthleteHomeCardRadius),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: _coverHeight,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    TournamentCoverImage(
                      coverUrl: imageUrl,
                      sport: sport,
                      placeholder: (_) => const _CoverPlaceholder(),
                      memCacheWidth:
                          (kAthleteHomeCompetitionCardWidth * dpr).round(),
                      memCacheHeight: (_coverHeight * dpr).round(),
                    ),
                    Positioned(top: 10, left: 10, child: _DateBadge(date)),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.ui(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        height: 1.33,
                        color: colors.onSurface,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.ui(
                        fontSize: 13,
                        color: colors.onSurfaceMuted,
                      ),
                    ),
                    if (priceLabel != null) ...[
                      const SizedBox(height: 10),
                      _PriceRow(
                        price: priceLabel!,
                        unit: priceUnit,
                        spots: spotsBadge,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PriceRow extends StatelessWidget {
  const _PriceRow({required this.price, required this.unit, this.spots});

  final String price;
  final String unit;
  final AthleteHomeSpotsBadge? spots;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final badge = spots;
    final tone = badge == null
        ? null
        : badge.scarce
            ? colors.pending
            : colors.readableTone(AppColors.win);
    return Row(
      children: [
        Expanded(
          child: Text.rich(
            TextSpan(
              text: price,
              children: [
                if (unit.isNotEmpty)
                  TextSpan(
                    text: ' $unit',
                    style: AppTypography.ui(
                      fontSize: 13,
                      fontWeight: FontWeight.w400,
                      color: colors.onSurfaceMuted,
                    ),
                  ),
              ],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.ui(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: colors.onSurface,
            ),
          ),
        ),
        if (badge != null && tone != null)
          Container(
            height: 22,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: tone.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Text(
              badge.label,
              style: AppTypography.ui(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: tone,
                height: 1,
              ),
            ),
          ),
      ],
    );
  }
}

/// Lugar do card enquanto torneios e ligas carregam.
class AthleteHomeCompetitionCardSkeleton extends StatelessWidget {
  const AthleteHomeCompetitionCardSkeleton({super.key, this.pulse = 0});

  /// 0 a 1: quanto o bloco clareia no pulso.
  final double pulse;

  @override
  Widget build(BuildContext context) {
    final muted = context.themeColors.onSurfaceMuted;
    final color = Color.lerp(
          muted.withValues(alpha: 0.12),
          muted.withValues(alpha: 0.22),
          pulse,
        ) ??
        muted.withValues(alpha: 0.12);
    Widget bar(double width, double height) => Container(
          width: width,
          height: height,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(4),
          ),
        );
    return Container(
      width: kAthleteHomeCompetitionCardWidth,
      decoration: BoxDecoration(
        color: context.themeColors.surfaceRaised,
        borderRadius: BorderRadius.circular(kAthleteHomeCardRadius),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(height: _coverHeight, color: color),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [bar(150, 14), const SizedBox(height: 8), bar(90, 11)],
            ),
          ),
        ],
      ),
    );
  }
}

class _DateBadge extends StatelessWidget {
  const _DateBadge(this.date);

  final DateTime date;

  @override
  Widget build(BuildContext context) {
    final month = DateFormat('MMM', 'pt_BR')
        .format(date)
        .replaceAll('.', '')
        .toUpperCase();
    return Container(
      width: 44,
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        color: _badgeFill,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '${date.day}',
            style: AppTypography.soraRegular(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              height: 1.05,
              color: _badgeInk,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            month,
            style: AppTypography.ui(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: _badgeMonth,
            ),
          ),
        ],
      ),
    );
  }
}

class _CoverPlaceholder extends StatelessWidget {
  const _CoverPlaceholder();

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [colors.surfaceCard, colors.surfaceRaised],
        ),
      ),
      child: Center(
        child: Icon(
          Icons.emoji_events_outlined,
          size: 40,
          color: colors.onSurfaceMuted.withValues(alpha: 0.45),
        ),
      ),
    );
  }
}
