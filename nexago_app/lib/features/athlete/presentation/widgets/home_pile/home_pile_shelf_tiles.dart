import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/router/routes.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../tournaments/presentation/widgets/tournament_cover_image.dart';
import '../../../domain/athlete_home_competitions_logic.dart';
import 'home_pile_shelf_labels.dart';
import 'home_pile_shelf_parts.dart';

/// Cartões de "Torneios" e o "Mais" de cada grupo.

/// Torneio ou liga: a capa inteira e, na base, o estado, o nome, quando e
/// onde.
class HomePileShelfCompetitionTile extends StatelessWidget {
  const HomePileShelfCompetitionTile({super.key, required this.item});

  final AthleteHomeCompetitionItem item;

  void _open(BuildContext context) => switch (item) {
    AthleteHomeTournamentItem(:final tournament) => context.pushNamed(
      AppRouteNames.tournamentDetail,
      pathParameters: {'tournamentId': tournament.id},
    ),
    AthleteHomeLeagueItem(:final league) => context.pushNamed(
      AppRouteNames.leagueDetail,
      pathParameters: {'leagueId': league.id},
    ),
  };

  @override
  Widget build(BuildContext context) {
    final copy = homePileShelfCompetitionCopy(item);
    return HomePileShelfCard(
      semanticsLabel: [
        item.title,
        copy.status,
        copy.when,
        copy.where,
      ].where((part) => part.isNotEmpty).join(', '),
      onTap: () => _open(context),
      background: Stack(
        fit: StackFit.expand,
        children: [_cover(context), const HomePileShelfPhotoVeil()],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Status(label: copy.status, tone: copy.tone),
          const SizedBox(height: 4),
          Flexible(
            child: Text(
              item.title,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: homePileShelfText(
                23,
                weight: FontWeight.w800,
                line: 27,
                tracking: -0.04,
                color: HomePileShelfPhotoInk.strong,
              ),
            ),
          ),
          const SizedBox(height: 3),
          for (final line in [copy.when, copy.where])
            if (line.isNotEmpty) HomePileShelfPhotoLine(line),
        ],
      ),
    );
  }

  Widget _cover(BuildContext context) => ColoredBox(
    color: AppColors.surfaceCard,
    child: LayoutBuilder(
      builder: (context, box) => TournamentCoverImage(
        coverUrl: item.imageUrl,
        sport: item.coverSport,
        // As artes do esporte têm o atleta à direita do centro.
        artAlignment: const Alignment(0.55, 0),
        placeholder: (_) => const _CoverFallback(),
        memCacheHeight: (box.maxHeight * MediaQuery.devicePixelRatioOf(context))
            .round(),
      ),
    ),
  );
}

class _CoverFallback extends StatelessWidget {
  const _CoverFallback();

  @override
  Widget build(BuildContext context) => const Align(
    alignment: Alignment(0, -0.45),
    child: Icon(
      Icons.emoji_events_outlined,
      size: 56,
      color: AppColors.onSurfaceMuted,
    ),
  );
}

class _Status extends StatelessWidget {
  const _Status({required this.label, required this.tone});

  final String label;
  final HomePileShelfTone tone;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      if (tone == HomePileShelfTone.live) ...[
        const HomePileShelfLiveDot(size: 8),
        const SizedBox(width: 6),
      ],
      Flexible(
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: homePileShelfText(
            13,
            weight: FontWeight.w700,
            line: 18,
            color: HomePileShelfPhotoInk.of(tone),
          ),
        ),
      ),
    ],
  );
}

/// Linha de apoio sobre a foto.
class HomePileShelfPhotoLine extends StatelessWidget {
  const HomePileShelfPhotoLine(this.text, {super.key, this.maxLines = 1});

  final String text;
  final int maxLines;

  @override
  Widget build(BuildContext context) => Text(
    text,
    maxLines: maxLines,
    overflow: TextOverflow.ellipsis,
    style: homePileShelfText(
      13,
      weight: FontWeight.w500,
      line: 18,
      color: HomePileShelfPhotoInk.soft,
    ),
  );
}

/// Lugar de um torneio enquanto a lista carrega.
class HomePileShelfLoadingTile extends StatelessWidget {
  const HomePileShelfLoadingTile({super.key});

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Carregando torneios e ligas',
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: HomePileShelfTones.of(context).raised,
        borderRadius: AppRadii.xlAll,
      ),
    ),
  );
}

/// Torneios e ligas falharam: diz e deixa tentar de novo.
class HomePileShelfRetryTile extends StatelessWidget {
  const HomePileShelfRetryTile({super.key, required this.onRetry});

  final VoidCallback onRetry;

  static const String _message = 'Não foi possível carregar torneios e ligas.';

  @override
  Widget build(BuildContext context) {
    final tones = HomePileShelfTones.of(context);
    return HomePileShelfCard(
      semanticsLabel: '$_message Tentar de novo',
      onTap: onRetry,
      background: ColoredBox(color: tones.raised),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.refresh_rounded, size: 28, color: tones.muted),
          const SizedBox(height: 12),
          Text(
            _message,
            style: homePileShelfText(16, line: 22, color: tones.ink),
          ),
          const SizedBox(height: 6),
          Text(
            'Tentar de novo',
            style: homePileShelfText(
              14,
              weight: FontWeight.w700,
              color: tones.colors.brandText,
            ),
          ),
        ],
      ),
    );
  }
}

/// Fim de um grupo: leva à tela com o resto.
class HomePileShelfMoreTile extends StatelessWidget {
  const HomePileShelfMoreTile({
    super.key,
    required this.label,
    required this.onTap,
  });

  /// Em duas linhas ("Mais\ntorneios").
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tones = HomePileShelfTones.of(context);
    return HomePileShelfPressable(
      semanticsLabel: label.replaceAll('\n', ' '),
      onTap: onTap,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: tones.raised,
          borderRadius: AppRadii.xlAll,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: tones.ink.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.arrow_forward_rounded,
                    size: 20,
                    color: tones.ink,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: homePileShelfText(13, line: 17, color: tones.ink),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
