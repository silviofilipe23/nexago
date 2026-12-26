import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../../core/router/routes.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../../arenas/domain/booking_result_record.dart';
import '../../../../arenas/domain/pelada.dart';
import '../../../../arenas/presentation/peladas_list.dart';
import '../../../../tournaments/presentation/widgets/tournament_poster/poster_atoms.dart';
import 'public_profile_number.dart';
import 'public_profile_palette.dart';
import 'public_profile_section_parts.dart';

/// 00d · Aba Peladas do perfil público: os números do ano e as últimas três
/// peladas confirmadas de [userId].
class PublicProfilePeladasTab extends StatelessWidget {
  const PublicProfilePeladasTab({
    super.key,
    required this.userId,
    required this.peladas,
  });

  final String userId;

  /// Só confirmadas (a rule não entrega o resto a terceiros).
  final List<SavedBookingResult> peladas;

  @override
  Widget build(BuildContext context) {
    final palette = PublicProfilePalette.of(context);
    final mine = peladasOf(
      [
        for (final s in peladas)
          if (s.isConfirmed) s,
      ],
      userId,
    );
    final latest = [
      for (final s in mine.take(3))
        if (peladaMineOf(s, userId) case final own?) (saved: s, mine: own),
    ];
    final summary = peladasSummary(mine, userId, year: DateTime.now().year);
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PublicProfileSectionTitle('Peladas ${summary.year}'),
          const SizedBox(height: 6),
          _Summary(summary: summary),
          const SizedBox(height: 34),
          const PublicProfileSectionTitle('Últimas'),
          const SizedBox(height: 10),
          Container(
            margin: const EdgeInsets.symmetric(
              horizontal: kPublicProfileCardMargin,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
            decoration: BoxDecoration(
              color: palette.tile,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(
              children: [
                for (final (i, entry) in latest.indexed)
                  DecoratedBox(
                    decoration: BoxDecoration(
                      border: i == 0
                          ? null
                          : Border(top: BorderSide(color: palette.divider)),
                    ),
                    child: _PeladaRow(
                      key: Key('pelada-row-${entry.saved.bookingId}'),
                      saved: entry.saved,
                      mine: entry.mine,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          _SeeAll(
            onTap: () => context.push(
              Uri(
                path: AppRoutes.athletePeladas,
                queryParameters: {'userId': userId},
              ).toString(),
            ),
          ),
        ],
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.summary});

  final PeladasSummary summary;

  @override
  Widget build(BuildContext context) {
    final palette = PublicProfilePalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Flexible(
            child: _Stat(
              label: 'Horários',
              lift: 0,
              child: Text(
                '${summary.sessions}',
                maxLines: 1,
                style: _figure(104, palette.ink),
              ),
            ),
          ),
          _Stat(
            label: 'Vitórias',
            child: PublicProfilePercent(
              (summary.winRate * 100).round(),
              style: _figure(36, palette.ink),
              signStyle: TextStyle(
                fontSize: 22,
                letterSpacing: 0,
                color: palette.muted,
              ),
            ),
          ),
          _Stat(
            label: 'Vezes 1º',
            child: Text(
              '${summary.firstPlaces}',
              // Zero não se veste de ouro.
              style: _figure(
                36,
                summary.firstPlaces == 0 ? palette.muted : palette.place(1).ink,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static TextStyle _figure(double size, Color color) => AppTypography.mono(
        fontSize: size,
        fontWeight: FontWeight.w800,
        letterSpacing: -size * 0.075,
        height: size > 60 ? 100 / 104 : 46 / 36,
        color: color,
      );
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.child, this.lift = 5});

  final String label;
  final Widget child;

  /// Afasta o número pequeno do rótulo, na linha do pé do grande.
  final double lift;

  @override
  Widget build(BuildContext context) => MergeSemantics(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.bottomLeft,
              child: child,
            ),
            SizedBox(height: lift),
            PublicProfileSupportText(label),
          ],
        ),
      );
}

class _PeladaRow extends StatelessWidget {
  const _PeladaRow({super.key, required this.saved, required this.mine});

  final SavedBookingResult saved;
  final PeladaMine mine;

  @override
  Widget build(BuildContext context) {
    final palette = PublicProfilePalette.of(context);
    final date = DateFormat('d MMM', 'pt_BR')
        .format(peladaWallDate(saved)!)
        .replaceAll('.', '');
    final detail = AppTypography.soraRegular(
      fontSize: 12.5,
      fontWeight: FontWeight.w600,
      height: 14 / 12.5,
      color: palette.tileMuted,
    );
    return PosterPressable(
      semanticLabel: 'Pelada na ${saved.arenaName}, $date. '
          '${mine.position}º de ${mine.teamsCount} times',
      onTap: () => openPeladaDetail(context, saved.bookingId),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 76),
        child: Row(
          children: [
            SizedBox(
              width: 48,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  '${mine.position}º',
                  maxLines: 1,
                  style: AppTypography.mono(
                    fontSize: 34,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -2,
                    color: _tone(palette),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Expanded(
                        child: Text(
                          saved.arenaName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.soraRegular(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.4,
                            color: palette.ink,
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Text(date, style: detail),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(child: _Pips(mine: mine, on: _tone(palette))),
                      Text('${mine.position}º de ${mine.teamsCount}', style: detail),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _tone(PublicProfilePalette palette) =>
      mine.position <= 3 ? palette.place(mine.position).ink : palette.ink;
}

/// Um ponto por time, com o do atleta alongado.
class _Pips extends StatelessWidget {
  const _Pips({required this.mine, required this.on});

  static const int _max = 12;

  final PeladaMine mine;
  final Color on;

  @override
  Widget build(BuildContext context) {
    final off = PublicProfilePalette.of(context).off;
    final count = math.min(mine.teamsCount, _max);
    return Row(
      children: [
        for (var place = 1; place <= count; place++)
          Container(
            width: place == math.min(mine.position, count) ? 18 : 6,
            height: 6,
            margin: const EdgeInsets.only(right: 4),
            decoration: ShapeDecoration(
              color: place == math.min(mine.position, count) ? on : off,
              shape: const StadiumBorder(),
            ),
          ),
      ],
    );
  }
}

class _SeeAll extends StatelessWidget {
  const _SeeAll({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = PublicProfilePalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: kPublicProfileCardMargin),
      child: PosterPressable(
        key: const Key('public-profile-peladas-all'),
        semanticLabel: 'Ver todas as peladas',
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.symmetric(horizontal: 18),
          decoration: BoxDecoration(
            color: palette.tile,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Ver todas as peladas',
                  style: AppTypography.soraRegular(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.4,
                    color: palette.ink,
                  ),
                ),
              ),
              const PublicProfileChevron(),
            ],
          ),
        ),
      ),
    );
  }
}
