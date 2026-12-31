import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/auth/auth_providers.dart';
import '../../../../core/profiles/app_user_profile.dart';
import '../../../../core/router/routes.dart';
import '../../../../core/ui/app_snackbar.dart';
import '../../../arenas/domain/arena_booking_success_actions.dart';
import '../../data/tournament_partner_invite_service.dart';
import '../../data/tournament_registration_service.dart';
import '../../domain/tournament_registration_providers.dart';
import '../../domain/tournament_team_roster_logic.dart';
import '../widgets/tournament_registration/registration_cancellation_flow.dart';

/// O elenco e as saídas de uma inscrição que já existe: cancelar, pedir o
/// cancelamento, falar com o organizador, sair da equipe e convidar a dupla.
///
/// Um lugar só para a carteira e para a tela do pagamento direto ou grátis.
mixin RegistrationExits<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  String get exitTournamentId;
  String get exitRegistrationId;
  String? get exitCategoryId;

  bool isExiting = false;
  bool isContactingOrganizer = false;
  bool isLeavingTeam = false;

  List<TournamentRosterMember> teamRoster(TournamentRegistrationSnapshot snap) {
    final profiles =
        ref
            .watch(
              registrationRosterProfilesProvider(
                rosterProfilesKey(snap.participantUids),
              ),
            )
            .valueOrNull ??
        const <String, AppUserProfile>{};
    return buildTeamRoster(
      participantUids: snap.participantUids,
      captainUid: snap.captainUid,
      myUid: ref.watch(authServiceProvider).currentUser?.uid,
      nameByUid: {
        for (final entry in profiles.entries)
          entry.key: appUserDisplayName(entry.value),
      },
      photoByUid: {
        for (final entry in profiles.entries)
          if (entry.value.profilePhotoUrl?.isNotEmpty ?? false)
            entry.key: entry.value.profilePhotoUrl!,
      },
    );
  }

  Future<void> leaveTeam(TournamentRegistrationSnapshot snap) async {
    if (isLeavingTeam) return;
    final teamName = snap.teamName?.trim();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Sair da equipe?'),
        content: Text(
          'Sua vaga em ${teamName?.isNotEmpty == true ? teamName : 'a equipe'} '
          'será liberada para outro atleta, e o capitão será avisado.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Voltar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Sair da equipe'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => isLeavingTeam = true);
    try {
      await ref
          .read(tournamentPartnerInviteServiceProvider)
          .leaveTeamRegistration(snap.registrationId);
      if (!mounted) return;
      if (context.canPop()) {
        context.pop();
      } else {
        context.goNamed(AppRouteNames.myTournaments);
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) showAppSnackBar(context, 'Você saiu da equipe.');
      });
    } on TournamentPartnerInviteException catch (e) {
      if (!mounted) return;
      showAppSnackBar(context, e.message, isError: true);
    } finally {
      if (mounted) setState(() => isLeavingTeam = false);
    }
  }

  /// Cancela a reserva sem pagamento. `true` só quando ela foi cancelada.
  ///
  /// [isConfirmed]: quem chama já perguntou, no painel dele.
  Future<bool> cancelReservation(
    String tournamentName, {
    bool isConfirmed = false,
  }) async {
    if (isExiting) return false;
    final cancelled = await runRegistrationCancellationFlow(
      context,
      ref,
      registrationId: exitRegistrationId,
      tournamentName: tournamentName,
      canCancelDirectly: true,
      isConfirmed: isConfirmed,
      confirmDialogTitle: 'Cancelar reserva?',
      confirmDialogContent:
          'Sua vaga será liberada e outro atleta poderá '
          'se inscrever nesta categoria.',
      confirmButtonLabel: 'Cancelar reserva',
      onSubmittingChanged: (v) {
        if (mounted) setState(() => isExiting = v);
      },
    );
    return cancelled && mounted;
  }

  Future<void> requestCancellation(String tournamentName) async {
    if (isExiting) return;
    await runRegistrationCancellationFlow(
      context,
      ref,
      registrationId: exitRegistrationId,
      tournamentName: tournamentName,
      canCancelDirectly: false,
      onSubmittingChanged: (v) {
        if (mounted) setState(() => isExiting = v);
      },
    );
  }

  /// [message]: sem ela, o recado fala do pedido de cancelamento.
  Future<void> contactOrganizer(
    String tournamentName, {
    String? message,
  }) async {
    if (isContactingOrganizer) return;
    setState(() => isContactingOrganizer = true);
    try {
      final contact = await ref
          .read(tournamentPartnerInviteServiceProvider)
          .organizerContact(exitTournamentId);
      if (!mounted) return;
      if (!contact.hasWhatsApp) {
        showAppSnackBar(
          context,
          contact.email.isNotEmpty
              ? 'Organizador sem WhatsApp. Fale por e-mail: ${contact.email}'
              : 'Organizador sem WhatsApp cadastrado.',
          isError: true,
        );
        return;
      }
      final url = ArenaBookingSuccessActions.buildWhatsAppUrl(
        phone: contact.whatsappPhone,
        message:
            message ??
            'Olá! Sou atleta inscrito no $tournamentName e pedi o '
                'cancelamento da minha inscrição.',
      );
      final uri = url != null ? Uri.tryParse(url) : null;
      if (uri == null) {
        showAppSnackBar(
          context,
          'Não foi possível abrir o WhatsApp.',
          isError: true,
        );
        return;
      }
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!mounted) return;
      if (!launched) {
        showAppSnackBar(
          context,
          'Não foi possível abrir o WhatsApp.',
          isError: true,
        );
      }
    } on TournamentPartnerInviteException catch (e) {
      if (!mounted) return;
      showAppSnackBar(context, e.message, isError: true);
    } finally {
      if (mounted) setState(() => isContactingOrganizer = false);
    }
  }

  /// Volta para a inscrição, onde o convite ao parceiro é enviado.
  void openPartnerInvite() {
    if (context.canPop()) {
      context.pop();
      return;
    }
    context.goNamed(
      AppRouteNames.tournamentRegistration,
      pathParameters: <String, String>{'tournamentId': exitTournamentId},
      queryParameters: <String, String>{'categoryId': ?exitCategoryId},
    );
  }
}
