import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/team_profile/team_public_profile_models.dart';
import '../../widgets/tournament_poster/poster_atoms.dart';
import 'team_profile_follow_button.dart';
import 'team_profile_metrics.dart';
import 'team_profile_palette.dart';

/// As ações presas na zona do polegar. Quem visita segue; quem é da equipe
/// compartilha.
class TeamProfileDock extends StatelessWidget {
  const TeamProfileDock({
    super.key,
    required this.profile,
    required this.isFollowing,
    required this.onFollowStateChanged,
    required this.onShare,
    required this.metrics,
  });

  static const double _gap = 10;
  static const double _margin = 16;

  final TeamPublicProfile profile;
  final bool isFollowing;
  final VoidCallback onFollowStateChanged;

  /// Nulo quando não há o que compartilhar (dupla à procura de parceiro).
  final VoidCallback? onShare;
  final TeamProfileMetrics metrics;

  @override
  Widget build(BuildContext context) {
    final sheet = TeamProfilePalette.of(context).sheet;
    return SizedBox(
      height: metrics.dockHeight,
      child: Stack(
        children: [
          // O conteúdo some por baixo da doca, e o esmaecido não rouba o toque.
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0, 0.32],
                    colors: [sheet.withValues(alpha: 0), sheet],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: _margin,
            right: _margin,
            bottom: metrics.dockInset,
            height: TeamProfileMetrics.dockButton,
            child: Row(
              children: profile.isCurrentUserTeam ? _owner() : _visitor(),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _visitor() => [
    Expanded(
      child: TeamProfileFollowButton(
        teamId: profile.teamId,
        team: profile.team,
        isFollowing: isFollowing,
        onFollowStateChanged: onFollowStateChanged,
      ),
    ),
    if (onShare case final onShare?) ...[
      const SizedBox(width: _gap),
      _ShareDisc(onTap: onShare),
    ],
  ];

  List<Widget> _owner() => [
    const _OwnTeamPill(),
    if (onShare case final onShare?) ...[
      const SizedBox(width: _gap),
      Expanded(child: _ShareButton(onTap: onShare)),
    ],
  ];
}

const _shareKey = Key('team-profile-share');

class _ShareDisc extends StatelessWidget {
  const _ShareDisc({required this.onTap}) : super(key: _shareKey);

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = TeamProfilePalette.of(context);
    return Tooltip(
      message: 'Compartilhar',
      excludeFromSemantics: true,
      child: PosterPressable(
        semanticLabel: 'Compartilhar',
        onTap: onTap,
        child: Container(
          width: TeamProfileMetrics.dockButton,
          height: TeamProfileMetrics.dockButton,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: palette.quiet,
          ),
          child: Icon(Icons.ios_share_rounded, size: 23, color: palette.ink),
        ),
      ),
    );
  }
}

class _ShareButton extends StatelessWidget {
  const _ShareButton({required this.onTap}) : super(key: _shareKey);

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => PosterPressable(
    semanticLabel: 'Compartilhar',
    onTap: onTap,
    child: Container(
      height: TeamProfileMetrics.dockButton,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      alignment: Alignment.center,
      decoration: const ShapeDecoration(
        color: AppColors.brand,
        shape: StadiumBorder(),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          children: [
            const Icon(
              Icons.ios_share_rounded,
              size: 21,
              color: AppColors.canvas,
            ),
            const SizedBox(width: 8),
            Text(
              'Compartilhar',
              style: AppTypography.soraRegular(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.4,
                color: AppColors.canvas,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Diz por que não há "Seguir". Não é botão.
class _OwnTeamPill extends StatelessWidget {
  const _OwnTeamPill();

  @override
  Widget build(BuildContext context) {
    final palette = TeamProfilePalette.of(context);
    return Container(
      height: TeamProfileMetrics.dockButton,
      padding: const EdgeInsets.only(left: 15, right: 18),
      decoration: ShapeDecoration(
        color: palette.quiet,
        shape: const StadiumBorder(),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.how_to_reg_outlined, size: 21, color: palette.accent),
          const SizedBox(width: 8),
          Text(
            'Sua equipe',
            style: AppTypography.soraRegular(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.3,
              color: palette.ink,
            ),
          ),
        ],
      ),
    );
  }
}
