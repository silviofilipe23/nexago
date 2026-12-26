import 'package:flutter/material.dart';

import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/athlete_public_profile_models.dart';
import 'public_profile_number.dart';
import 'public_profile_palette.dart';

/// Seguidores · seguindo · quem joga com o atleta, no pé da capa.
class PublicProfileSocialStrip extends StatelessWidget {
  const PublicProfileSocialStrip({
    super.key,
    required this.followers,
    required this.following,
    this.partners = const [],
  });

  final int followers;
  final int following;
  final List<AthletePublicPartnerEntry> partners;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisAlignment: partners.isEmpty
            ? MainAxisAlignment.start
            : MainAxisAlignment.spaceBetween,
        children: [
          _Count(value: _format(followers), label: 'seguidores'),
          SizedBox(width: partners.isEmpty ? AppSpacing.xxxl : _minGap),
          _Count(value: _format(following), label: 'seguindo'),
          if (partners.isNotEmpty) ...[
            const SizedBox(width: _minGap),
            Row(
              children: [
                ExcludeSemantics(
                  child: _InitialsStack(partners: partners.take(3).toList()),
                ),
                const SizedBox(width: 9),
                _Count(value: '+${partners.length}', label: 'jogam com você'),
              ],
            ),
          ],
        ],
      );

  static const double _minGap = AppSpacing.sm;

  static String _format(int count) =>
      formatSocialCount(count).replaceAll('.', ',');
}

class _Count extends StatelessWidget {
  const _Count({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => MergeSemantics(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            PublicProfileNumber(
              value,
              style: AppTypography.mono(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.8,
                height: 24 / 20,
                color: PublicProfileStageColors.ink,
              ),
            ),
            Text(
              label,
              style: AppTypography.soraRegular(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                height: 17 / 12.5,
                color: PublicProfileStageColors.softInk,
              ),
            ),
          ],
        ),
      );
}

class _InitialsStack extends StatelessWidget {
  const _InitialsStack({required this.partners});

  static const double _size = 32;
  static const double _step = 24;
  static const double _border = 2;

  final List<AthletePublicPartnerEntry> partners;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: _size + (partners.length - 1) * _step,
        height: _size,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            for (final (i, partner) in partners.indexed)
              Positioned(
                left: i * _step - _border,
                top: -_border,
                child: Container(
                  width: _size + _border * 2,
                  height: _size + _border * 2,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: PublicProfileStageColors.initials(i).fill,
                    border: Border.all(
                      color: PublicProfileStageColors.stackBorder,
                      width: _border,
                    ),
                  ),
                  child: Text(
                    partner.initials,
                    textScaler: TextScaler.noScaling,
                    style: AppTypography.soraRegular(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: PublicProfileStageColors.initials(i).ink,
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
}
