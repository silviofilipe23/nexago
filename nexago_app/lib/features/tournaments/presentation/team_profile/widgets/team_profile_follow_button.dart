import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/auth/auth_providers.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../../../core/ui/app_snackbar.dart';
import '../../../domain/team_follow_logic.dart';
import '../../../domain/team_follow_providers.dart';
import '../../../domain/tournament_team.dart';
import 'team_profile_metrics.dart';
import 'team_profile_palette.dart';

/// Seguir / Seguindo na doca do perfil da equipe: a ação principal de quem
/// visita.
class TeamProfileFollowButton extends ConsumerStatefulWidget {
  const TeamProfileFollowButton({
    super.key,
    required this.teamId,
    required this.team,
    required this.isFollowing,
    required this.onFollowStateChanged,
  });

  final String teamId;
  final TournamentTeam team;
  final bool isFollowing;
  final VoidCallback onFollowStateChanged;

  @override
  ConsumerState<TeamProfileFollowButton> createState() =>
      _TeamProfileFollowButtonState();
}

class _TeamProfileFollowButtonState
    extends ConsumerState<TeamProfileFollowButton>
    with SingleTickerProviderStateMixin {
  var _loading = false;
  var _pressed = false;
  late final AnimationController _pressController;
  late final Animation<double> _pressScale;
  late bool _following;

  @override
  void initState() {
    super.initState();
    _following = widget.isFollowing;
    _pressController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 120),
    );
    _pressScale = Tween<double>(begin: 1, end: 0.97).animate(
      CurvedAnimation(parent: _pressController, curve: Curves.easeOutCubic),
    );
  }

  @override
  void didUpdateWidget(covariant TeamProfileFollowButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isFollowing != widget.isFollowing && !_loading) {
      _following = widget.isFollowing;
    }
  }

  @override
  void dispose() {
    _pressController.dispose();
    super.dispose();
  }

  bool get _animationsEnabled {
    final media = MediaQuery.maybeOf(context);
    return media == null || !media.disableAnimations;
  }

  void _setPressed(bool value) {
    if (!_animationsEnabled || _loading) return;
    if (_pressed == value) return;
    setState(() => _pressed = value);
    if (value) {
      _pressController.forward();
    } else {
      _pressController.reverse();
    }
  }

  Future<void> _toggle() async {
    if (_loading) return;

    final uid = ref.read(authProvider).valueOrNull?.uid.trim();
    if (uid == null || uid.isEmpty) {
      if (!mounted) return;
      showAppSnackBar(context, 'Faça login para seguir duplas.');
      return;
    }

    final team = widget.team;
    if (!canFollowTeam(team, uid)) return;

    final follow = !_following;
    setState(() {
      _loading = true;
      _following = follow;
    });
    try {
      await ref
          .read(teamFollowServiceProvider)
          .setTeamFollowing(followerId: uid, team: team, follow: follow);
      if (mounted && _animationsEnabled) {
        HapticFeedback.lightImpact();
      }
      widget.onFollowStateChanged();
    } catch (e) {
      if (mounted) {
        setState(() => _following = !follow);
        showAppSnackBar(context, 'Não foi possível atualizar o follow.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = TeamProfilePalette.of(context);
    final duration = _animationsEnabled
        ? const Duration(milliseconds: 220)
        : Duration.zero;

    // O estado muda na hora do toque; se a gravação falhar, volta.
    return Semantics(
      container: true,
      button: true,
      toggled: _following,
      label: _following ? 'Seguindo' : 'Seguir',
      onTap: _toggle,
      excludeSemantics: true,
      child: GestureDetector(
        onTapDown: (_) => _setPressed(true),
        onTapUp: (_) => _setPressed(false),
        onTapCancel: () => _setPressed(false),
        onTap: _toggle,
        child: ScaleTransition(
          scale: _animationsEnabled
              ? _pressScale
              : const AlwaysStoppedAnimation(1),
          child: AnimatedContainer(
            duration: duration,
            curve: Curves.easeOutCubic,
            height: TeamProfileMetrics.dockButton,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: ShapeDecoration(
              color: _following ? palette.quiet : AppColors.brand,
              shape: const StadiumBorder(),
            ),
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_following) ...[
                      _FollowingCheck(
                        color: palette.win,
                        animate: _animationsEnabled,
                      ),
                      const SizedBox(width: 8),
                    ],
                    Text(
                      _following ? 'Seguindo' : 'Seguir',
                      style: AppTypography.soraRegular(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.4,
                        color: _following ? palette.ink : AppColors.canvas,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// O visto que salta ao seguir.
class _FollowingCheck extends StatelessWidget {
  const _FollowingCheck({required this.color, required this.animate});

  final Color color;
  final bool animate;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: animate ? 0.4 : 1, end: 1),
    duration: const Duration(milliseconds: 360),
    curve: const Cubic(0.2, 1.5, 0.4, 1),
    builder: (_, scale, child) => Transform.scale(scale: scale, child: child),
    child: Icon(Icons.check_rounded, size: 22, color: color),
  );
}
