import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nexago_app/core/theme/app_colors.dart';
import 'package:nexago_app/core/theme/app_spacing.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/core/theme/app_typography.dart';
import 'package:nexago_app/core/ui/nexa_card.dart';
import 'package:nexago_app/core/ui/nexa_skeleton.dart';
import 'package:nexago_app/features/athlete/domain/achievements/achievement_catalog.dart';
import 'package:nexago_app/features/athlete/domain/achievements/achievement_status.dart';
import 'package:nexago_app/features/athlete/domain/gamification_models.dart';
import 'package:nexago_app/features/ranking/domain/ranking_display_helpers.dart';
import 'package:nexago_app/features/ranking/domain/ranking_providers.dart';
import 'package:nexago_app/features/tournaments/domain/compete_hub_models.dart';

const double _tileMinHeight = 148;
const double _medalSize = 34;
const double _medalOverlap = 8;
const int _maxMedals = 4;
const String _noRank = '—';

/// Dois blocos lado a lado: RANKING (esq.) e CONQUISTAS (dir.).
///
/// O ranking é só do dono: com [readOnly] ele some (e nem é consultado), e o
/// bloco de conquistas ocupa a largura toda.
class AthleteProfileHighlightTiles extends ConsumerWidget {
  const AthleteProfileHighlightTiles({
    super.key,
    required this.achievementsState,
    required this.badges,
    required this.readOnly,
    required this.onOpenAchievements,
    this.onOpenRanking,
  });

  final AchievementsScreenState? achievementsState;
  final List<UserBadgeProgress> badges;
  final bool readOnly;
  final VoidCallback onOpenAchievements;
  final VoidCallback? onOpenRanking;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!readOnly) ...[
            Expanded(
              child: _RankingTile(
                ranking: ref.watch(competeHubUserRankingProvider),
                onTap: onOpenRanking,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
          ],
          Expanded(
            child: _AchievementsTile(
              unlockedCount: achievementsState?.unlockedCount ?? badges.length,
              totalCount:
                  achievementsState?.totalCount ??
                  AchievementCatalog.totalCount,
              medals: _medalsFrom(achievementsState, badges),
              readOnly: readOnly,
              onTap: onOpenAchievements,
            ),
          ),
        ],
      ),
    );
  }
}

/// Cartão comum: conteúdo em cima, [footer] colado no pé.
class _TileShell extends StatelessWidget {
  const _TileShell({
    super.key,
    required this.label,
    required this.children,
    this.footer,
    this.onTap,
  });

  final String label;
  final List<Widget> children;
  final Widget? footer;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final foot = footer;
    return MergeSemantics(
      child: Semantics(
        button: onTap != null,
        child: NexaCard(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: _tileMinHeight - 2 * AppSpacing.lg,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Encolhe em vez de cortar: o fim do rótulo é o ano.
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        label,
                        maxLines: 1,
                        style: AppTypography.soraRegular(
                          fontSize: 10,
                          color: context.themeColors.onSurfaceMuted,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    ...children,
                  ],
                ),
                if (foot != null)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.sm),
                    child: foot,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RankingTile extends StatelessWidget {
  const _RankingTile({required this.ranking, this.onTap});

  static const _tileKey = Key('profile-ranking-tile');

  final AsyncValue<CompeteHubUserRanking?> ranking;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return ranking.when(
      loading: () => _TileShell(
        key: _tileKey,
        label: 'RANKING',
        onTap: onTap,
        footer: const Align(
          alignment: Alignment.centerLeft,
          child: NexaSkeleton(width: 96, height: 10),
        ),
        children: [
          Semantics(
            label: 'Carregando',
            child: const Align(
              alignment: Alignment.centerLeft,
              child: NexaSkeleton(width: 72, height: 40),
            ),
          ),
          const SizedBox(height: 6),
          const NexaSkeleton(height: 12),
        ],
      ),
      error: (_, __) => _message('Não foi possível carregar seu ranking.'),
      data: (value) {
        if (value == null) {
          return _message('Jogue um torneio pra entrar no ranking');
        }
        // Sem posição e sem pontos, "0 pts · 0 torneios" não diz nada: o
        // subtítulo do modelo explica o porquê.
        if (value.isUnranked && value.points == 0) {
          return _message(value.subtitle, label: _rankingLabel(value));
        }
        return _ranked(context, value);
      },
    );
  }

  Widget _message(String text, {String label = 'RANKING'}) => _TileShell(
    key: _tileKey,
    label: label,
    onTap: onTap,
    footer: _FooterText(text),
    children: const [_BigNumber(_noRank, muted: true)],
  );

  Widget _ranked(BuildContext context, CompeteHubUserRanking value) {
    final remaining = value.canPromote ? value.promotionPointsRemaining : null;
    return _TileShell(
      key: _tileKey,
      label: _rankingLabel(value),
      onTap: onTap,
      footer: remaining == null ? null : _FooterText(_promotionText(remaining)),
      children: [
        _BigNumber(value.rankLabel, muted: value.isUnranked),
        const SizedBox(height: 6),
        Text(
          '${formatRankingPoints(value.points)} '
          '${value.points == 1 ? 'pt' : 'pts'} · ${value.tournamentsCount} '
          '${value.tournamentsCount == 1 ? 'torneio' : 'torneios'}',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.soraRegular(
            fontSize: 12,
            fontWeight: FontWeight.w400,
            height: 16 / 12,
            color: context.themeColors.onSurface.withValues(alpha: 0.8),
          ),
        ),
      ],
    );
  }
}

/// "TEMPORADA 2026" vira "RANKING 2026"; "RANKING GERAL" fica como está.
String _rankingLabel(CompeteHubUserRanking ranking) =>
    ranking.seasonLabel.replaceFirst('TEMPORADA', 'RANKING');

String _promotionText(int points) => points == 1
    ? 'Falta 1 pt pra subir'
    : 'Faltam ${formatRankingPoints(points)} pts pra subir';

class _BigNumber extends StatelessWidget {
  const _BigNumber(this.text, {this.muted = false});

  final String text;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text(
        text,
        style: _bigNumberStyle(
          muted ? colors.onSurfaceMuted : colors.brandText,
        ),
      ),
    );
  }
}

TextStyle _bigNumberStyle(Color color) => AppTypography.mono(
  fontSize: 36,
  height: 40 / 36,
  letterSpacing: -1,
  color: color,
);

class _FooterText extends StatelessWidget {
  const _FooterText(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      maxLines: 4,
      overflow: TextOverflow.ellipsis,
      style: AppTypography.soraRegular(
        fontSize: 11,
        fontWeight: FontWeight.w400,
        height: 15 / 11,
        color: context.themeColors.onSurfaceMuted,
      ),
    );
  }
}

class _Medal {
  const _Medal({
    required this.title,
    required this.icon,
    required this.unlocked,
  });

  final String title;
  final IconData icon;
  final bool unlocked;
}

/// Desbloqueadas primeiro, depois em progresso, depois a ordem do catálogo.
/// Sem o estado das conquistas, cai para os [badges] já ganhos.
List<_Medal> _medalsFrom(
  AchievementsScreenState? state,
  List<UserBadgeProgress> badges,
) {
  if (state != null && state.items.isNotEmpty) {
    final sorted = [...state.items]
      ..sort((a, b) {
        if (a.isUnlocked != b.isUnlocked) return a.isUnlocked ? -1 : 1;
        if (a.isInProgress != b.isInProgress) return a.isInProgress ? -1 : 1;
        return a.definition.sortOrder.compareTo(b.definition.sortOrder);
      });
    return [
      for (final item in sorted.take(_maxMedals))
        _Medal(
          title: item.definition.title,
          icon: item.definition.icon,
          unlocked: item.isUnlocked,
        ),
    ];
  }
  return [
    for (final badge in badges.take(_maxMedals))
      _Medal(
        title: badge.title,
        icon: Icons.military_tech_outlined,
        unlocked: true,
      ),
  ];
}

class _AchievementsTile extends StatelessWidget {
  const _AchievementsTile({
    required this.unlockedCount,
    required this.totalCount,
    required this.medals,
    required this.readOnly,
    required this.onTap,
  });

  final int unlockedCount;
  final int totalCount;
  final List<_Medal> medals;
  final bool readOnly;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final hasAny = unlockedCount > 0 || medals.any((m) => m.unlocked);
    return _TileShell(
      key: const Key('profile-achievements-tile'),
      label: 'CONQUISTAS',
      onTap: onTap,
      footer: hasAny
          ? _MedalRow(medals: medals)
          : _FooterText(
              readOnly
                  ? 'Nenhuma conquista ainda'
                  : 'Jogue pra desbloquear a primeira',
            ),
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text.rich(
            TextSpan(
              text: '$unlockedCount',
              style: _bigNumberStyle(colors.onSurface),
              children: [
                TextSpan(
                  text: ' de $totalCount',
                  style: AppTypography.mono(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0,
                    color: colors.onSurfaceMuted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _MedalRow extends StatelessWidget {
  const _MedalRow({required this.medals});

  final List<_Medal> medals;

  @override
  Widget build(BuildContext context) {
    // Em 320 pt as quatro medalhas não cabem no bloco: encolhem juntas.
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (index, medal) in medals.indexed)
            Align(
              alignment: Alignment.centerLeft,
              widthFactor: index == medals.length - 1
                  ? 1
                  : (_medalSize - _medalOverlap) / _medalSize,
              child: _MedalDot(medal: medal),
            ),
        ],
      ),
    );
  }
}

class _MedalDot extends StatelessWidget {
  const _MedalDot({required this.medal});

  final _Medal medal;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    // Fundo opaco: a medalha cobre a anterior, então a tinta não pode ser
    // translúcida.
    final background = medal.unlocked
        ? Color.alphaBlend(
            AppColors.brand.withValues(alpha: 0.15),
            colors.surfaceCard,
          )
        : colors.surfaceRaised;
    return Semantics(
      label: medal.unlocked ? medal.title : '${medal.title} (bloqueada)',
      child: Container(
        width: _medalSize,
        height: _medalSize,
        decoration: BoxDecoration(
          color: background,
          shape: BoxShape.circle,
          border: Border.all(color: colors.surfaceCard, width: 2),
        ),
        child: Icon(
          medal.icon,
          size: 16,
          color: medal.unlocked ? colors.brandText : colors.onSurfaceMuted,
        ),
      ),
    );
  }
}
