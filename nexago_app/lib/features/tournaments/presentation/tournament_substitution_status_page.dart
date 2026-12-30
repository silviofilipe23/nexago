import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/routes.dart';
import '../domain/tournament_partner_invite_providers.dart';
import 'widgets/partner_swap/follow/partner_swap_follow_data.dart';
import 'widgets/partner_swap/follow/partner_swap_follow_view.dart';

/// Acompanhamento da troca (`AppRoutes.tournamentSubstitutionStatus`): a
/// espera pela resposta, e o desfecho na mesma tela.
class TournamentSubstitutionStatusPage extends ConsumerWidget {
  const TournamentSubstitutionStatusPage({
    super.key,
    required this.tournamentId,
    required this.inviteId,
  });

  final String tournamentId;
  final String inviteId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Observado, e não lido na hora: o convite mandado de novo tem outro id, e
    // a inscrição segue a mesma.
    final registrationId = ref.watch(
      tournamentPartnerInviteProvider(inviteId).select(
        (invite) => switch (invite.valueOrNull) {
          final invite? => PartnerSwapFollowData.registrationIdOf(invite),
          null => '',
        },
      ),
    );
    return PartnerSwapFollowView(
      tournamentId: tournamentId,
      inviteId: inviteId,
      onBack: () => _leave(context),
      onChooseAgain: (start) => registrationId.isEmpty
          ? _leave(context)
          : context.pushReplacementNamed(
              AppRouteNames.tournamentSubstitutionWizard,
              pathParameters: {
                'tournamentId': tournamentId,
                'registrationId': registrationId,
              },
              extra: start,
            ),
    );
  }

  /// Pela notificação a tela abre sem nada embaixo.
  void _leave(BuildContext context) => context.canPop()
      ? context.pop()
      : context.goNamed(AppRouteNames.discover);
}
