import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/auth/auth_providers.dart';
import '../../../../core/deep_link/deep_link_providers.dart';
import '../../../../core/router/routes.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import '../../../organizer/presentation/match_ops/organizer_match_navigation.dart';
import '../../domain/followed_match.dart';
import '../../domain/followed_matches_providers.dart';
import '../../domain/tournament_match.dart';
import '../../domain/tournament_match_status.dart';
import 'tournament_match_live_badge.dart';

/// O que aconteceu ao alternar o "seguir" de uma partida.
enum FollowMatchOutcome {
  followed,
  unfollowed,

  /// Sem sessão: o atleta foi levado ao login e volta para a partida.
  sentToLogin,
  failed,
}

/// Liga ou desliga o "seguir" de [match] para quem está logado.
///
/// Fica fora do botão porque a tela Placar tem os próprios botões de seguir
/// (no palco, no bloco do próximo jogo e nas linhas) e a regra é uma só.
Future<FollowMatchOutcome> toggleFollowMatch(
  BuildContext context,
  WidgetRef ref,
  TournamentMatch match,
) async {
  final uid = ref.read(authProvider).valueOrNull?.uid.trim() ?? '';

  if (uid.isEmpty) {
    // Mesmo mecanismo do toque em push sem sessão: guarda o destino e o
    // router o consome ao sair do login.
    ref.read(pendingDeepLinkPathProvider.notifier).state = publicMatchLivePath(
      match.tournamentId,
      match.id,
    );
    context.go(AppRoutes.login);
    return FollowMatchOutcome.sentToLogin;
  }

  final repository = ref.read(followedMatchesRepositoryProvider);
  final following = ref.read(isFollowingMatchProvider(match.id));

  try {
    if (following) {
      await repository.unfollow(uid: uid, matchId: match.id);
      return FollowMatchOutcome.unfollowed;
    }
    await repository.follow(uid: uid, match: match);
    return FollowMatchOutcome.followed;
  } catch (_) {
    return FollowMatchOutcome.failed;
  }
}

/// O desenho do "seguir" quando a tela tem o próprio botão. [following] é o
/// estado atual e [onToggle] alterna, com o aviso de falha já incluído.
typedef FollowMatchButtonBuilder =
    Widget Function(
      BuildContext context, {
      required bool following,
      required VoidCallback onToggle,
    });

/// "Seguir partida": liga o placar ao vivo na tela bloqueada.
///
/// Some em partida encerrada ou cancelada — seguir jogo que acabou não faz
/// sentido e ainda encheria `followedMatches` de lixo.
///
/// O follow é MANUAL de propósito. Além da escolha de produto, é o que torna a
/// notificação elegível à promoção a Live Update no Android 16: placar
/// esportivo só qualifica quando o usuário optou por monitorar aquele jogo.
/// Ver `docs/superpowers/specs/2026-09-05-seguir-partida-tela-bloqueada-design.md`.
class FollowMatchButton extends ConsumerWidget {
  const FollowMatchButton({
    super.key,
    required this.match,
    this.compact = false,
    this.builder,
  });

  final TournamentMatch match;

  /// Troca só o visual (o Modo Focus tem pílulas próprias). Quais partidas dá
  /// para seguir e o que o toque faz continuam sendo daqui.
  final FollowMatchButtonBuilder? builder;

  /// Só o ícone, para caber no card. `false` mostra ícone + rótulo.
  final bool compact;

  bool get _isFollowable {
    // Rei/Rainha da Praia fica de fora: o placar da tela bloqueada nomeia os
    // lados pela equipe, e aqui cada lado é uma dupla de um jogo só.
    if (match.isKingOfBeach) return false;
    return TournamentMatchStatus.isScheduled(match.status) ||
        TournamentMatchStatus.isInProgress(match.status);
  }

  Future<void> _toggle(BuildContext context, WidgetRef ref) async {
    final outcome = await toggleFollowMatch(context, ref, match);
    if (outcome != FollowMatchOutcome.failed || !context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Não deu pra atualizar. Tente de novo.')),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!_isFollowable) return const SizedBox.shrink();

    final following = ref.watch(isFollowingMatchProvider(match.id));
    if (builder case final builder?) {
      return builder(
        context,
        following: following,
        onToggle: () => _toggle(context, ref),
      );
    }
    final label = following ? 'Seguindo' : 'Seguir';
    if (compact) {
      return IconButton(
        onPressed: () => _toggle(context, ref),
        tooltip: following ? 'Deixar de seguir' : 'Seguir partida',
        icon: following
            ? const TournamentMatchCardLiveDot(size: 10)
            : const Icon(Icons.notifications_none_rounded),
      );
    }

    return TextButton.icon(
      onPressed: () => _toggle(context, ref),
      icon: following
          ? const TournamentMatchCardLiveDot(size: 10)
          : const Icon(Icons.notifications_none_rounded, size: 18),
      label: Text(label),
      style: TextButton.styleFrom(
        foregroundColor: following ? context.themeColors.live : null,
      ),
    );
  }
}

/// Botão a partir de um [FollowedMatch] — usado onde só existe o follow, sem a
/// partida carregada (a seção "Acompanhando").
class UnfollowMatchButton extends ConsumerWidget {
  const UnfollowMatchButton({
    super.key,
    required this.followed,
    this.compact = false,
    this.color,
  });

  final FollowedMatch followed;

  /// Cor do ícone; sem ela, a do tema (cinza no compacto).
  final Color? color;

  /// Ícone menor, sem a folga de 48px: cabe na linha de cima de um card
  /// compacto. O alvo de toque continua com 32px.
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return IconButton(
      tooltip: 'Deixar de seguir',
      iconSize: compact ? 18 : null,
      padding: compact ? EdgeInsets.zero : null,
      constraints: compact
          ? const BoxConstraints.tightFor(width: 32, height: 32)
          : null,
      color: color ?? (compact ? context.themeColors.onSurfaceMuted : null),
      icon: const Icon(Icons.notifications_off_outlined),
      onPressed: () async {
        final uid = ref.read(authProvider).valueOrNull?.uid.trim() ?? '';
        if (uid.isEmpty) return;
        await ref
            .read(followedMatchesRepositoryProvider)
            .unfollow(uid: uid, matchId: followed.matchId);
      },
    );
  }
}
