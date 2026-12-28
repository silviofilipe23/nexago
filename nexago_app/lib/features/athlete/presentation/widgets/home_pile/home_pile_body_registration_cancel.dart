import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/errors/friendly_error_message.dart';
import '../../../../../core/ui/app_snackbar.dart';
import '../../../../tournaments/data/my_tournament_registrations_repository.dart';
import '../../../../tournaments/data/tournament_partner_invite_service.dart';
import '../../../../tournaments/domain/registration_progress_logic.dart';
import '../../../domain/athlete_home_registration_progress_providers.dart';

/// Cancela a inscrição, perguntando antes. [onWaiting] só depois do "sim".
///
/// Só chega aqui inscrição com `canCancel` (nenhum pagamento); o backend
/// revalida e recusa paga ou meio paga.
Future<void> cancelHomePileRegistration(
  BuildContext context,
  RegistrationProgress progress, {
  VoidCallback? onWaiting,
}) async {
  // O cartão pode sair da tela durante a espera: o contêiner continua valendo,
  // o `ref` dele não.
  final container = ProviderScope.containerOf(context, listen: false);
  if (!await _confirmCancel(context, progress)) return;
  onWaiting?.call();
  try {
    await container
        .read(tournamentPartnerInviteServiceProvider)
        .cancelRegistration(progress.registrationId);
    container
      ..invalidate(myTournamentRegistrationsProvider)
      ..invalidate(athleteHomeInProgressRegistrationsProvider);
    if (!context.mounted) return;
    showAppSnackBar(
      context,
      'Inscrição cancelada',
      body: 'Vaga liberada para outro atleta.',
      tone: AppToastTone.success,
    );
  } on TournamentPartnerInviteException catch (error) {
    if (!context.mounted) return;
    showAppSnackBar(
      context,
      'Não deu para cancelar',
      body: error.message,
      tone: AppToastTone.error,
    );
  } on Object catch (error) {
    if (!context.mounted) return;
    showAppSnackBar(
      context,
      friendlyErrorMessage(
        error,
        action: 'Não foi possível cancelar a inscrição',
        logReason: 'home_pile_action',
      ),
      isError: true,
    );
  }
}

Future<bool> _confirmCancel(
  BuildContext context,
  RegistrationProgress progress,
) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Cancelar inscrição?'),
      content: Text(
        'Sua vaga no ${progress.tournamentName} (${progress.categoryName}) '
        'será liberada e outro atleta poderá se inscrever.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Voltar'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Cancelar inscrição'),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}
