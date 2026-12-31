import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/deep_link/app_domains.dart';
import '../../../../core/errors/friendly_error_message.dart';
import '../../../../core/router/routes.dart';
import '../../../../core/ui/app_snackbar.dart';
import '../../../../core/ui/nexa_share.dart';
import '../../../arenas/domain/arena_booking_success_actions.dart';
import '../../../athlete/domain/athlete_home_registration_progress_providers.dart';
import '../../data/my_tournament_registrations_repository.dart';
import '../../data/tournament_partner_invite_service.dart';
import '../../domain/registration_credential/credential_actions.dart';
import '../../domain/registration_credential/credential_calendar.dart';
import '../../domain/registration_credential/credential_format.dart';
import '../../domain/registration_credential/credential_models.dart';
import '../../domain/registration_credential/credential_scene.dart';
import '../../domain/tournament_registration_navigation.dart';
import '../../domain/tournament_registration_providers.dart';
import '../../domain/tournament_registration_success_args.dart';
import '../../domain/tournament_uniform_selection.dart';
import '../registration_wallet/registration_exits.dart';

/// Para onde cada toque da credencial leva.
mixin RegistrationCredentialActions<T extends ConsumerStatefulWidget>
    on ConsumerState<T>, RegistrationExits<T> {
  /// Segura esta inscrição na tela: ela some do servidor antes da resposta.
  void hold(RegistrationCredential credential);

  /// Volta a mostrar o que está no servidor.
  void letGo(RegistrationCredential credential);

  void run(CredentialScene scene, CredentialAction action) {
    final c = scene.credential;
    switch (action) {
      case CredentialAction.pay ||
          CredentialAction.followInvite ||
          CredentialAction.resume:
        _push(
          AppRouteNames.tournamentRegistration,
          c,
          query: tournamentRegistrationResumeParams(
            categoryId: c.categoryId,
            registrationId: c.registrationId,
          ),
        );
      case CredentialAction.invite:
        _push(
          AppRouteNames.tournamentRegistrationPartner,
          c,
          query: {
            'categoryId': c.categoryId,
            'registrationId': c.registrationId,
          },
        );
      case CredentialAction.callToPay:
        _callToPay(c);
      case CredentialAction.focus:
        _push(AppRouteNames.tournamentFocus, c);
      case CredentialAction.bracket:
        _push(AppRouteNames.tournamentBracket, c);
      case CredentialAction.tournament:
        _push(AppRouteNames.tournamentDetail, c);
      case CredentialAction.share:
        _share(c);
      case CredentialAction.directions:
        unawaited(_openMap(c));
      case CredentialAction.calendar:
        unawaited(_openCalendar(c));
      case CredentialAction.contactOrganizer:
        unawaited(
          contactOrganizer(
            c.tournamentName,
            message:
                'Olá! Tenho uma inscrição no ${c.tournamentName} '
                '(${c.categoryName}) e preciso de ajuda.',
          ),
        );
      case CredentialAction.swapAthlete:
        _push(
          AppRouteNames.tournamentSubstitutionWizard,
          c,
          path: {'registrationId': c.registrationId},
        );
      case CredentialAction.followSwap:
        final swap = c.swap;
        if (swap == null) return;
        _push(
          AppRouteNames.tournamentSubstitutionStatus,
          c,
          path: {'inviteId': swap.inviteId},
        );
      case CredentialAction.leaveTeam:
        unawaited(_leaveTeam(c));
      // Estes dois se resolvem dentro da própria credencial.
      case CredentialAction.chooseUniform || CredentialAction.cancel:
        break;
    }
  }

  void openPerson(String uid) {
    if (uid.isEmpty) return;
    unawaited(
      context.pushNamed(
        AppRouteNames.athleteProfile,
        queryParameters: {'userId': uid},
      ),
    );
  }

  Future<bool> saveUniform(
    RegistrationCredential c,
    TournamentUniformSelection uniform,
  ) => _attempt(
    () => ref
        .read(tournamentPartnerInviteServiceProvider)
        .setRegistrationUniform(
          registrationId: c.registrationId,
          uniform: uniform,
        ),
    action: 'salvar o uniforme',
    done: 'Uniforme salvo.',
  );

  /// Com pagamento, só pede; sem pagamento, cancela na hora.
  Future<bool> cancelRegistration(CredentialScene scene, String reason) async {
    final c = scene.credential;
    final service = ref.read(tournamentPartnerInviteServiceProvider);
    if (scene.cancel.isRequest) {
      return _attempt(
        () => service.requestRegistrationCancellation(
          registrationId: c.registrationId,
          reason: reason,
        ),
        action: 'enviar o pedido',
        done: 'Pedido enviado. O organizador foi avisado.',
      );
    }
    hold(c);
    final isDone = await _attempt(
      () => service.cancelRegistration(c.registrationId),
      action: 'cancelar a inscrição',
    );
    if (!mounted) return isDone;
    if (!isDone) {
      letGo(c);
    } else {
      hold(c.asLeft());
      ref.invalidate(myTournamentRegistrationsProvider);
      ref.invalidate(athleteHomeInProgressRegistrationsProvider);
    }
    return isDone;
  }

  Future<bool> _attempt(
    Future<void> Function() call, {
    required String action,
    String? done,
  }) async {
    try {
      await call();
      if (mounted && done != null) showAppSnackBar(context, done);
      return true;
    } on TournamentPartnerInviteException catch (e) {
      if (mounted) showAppSnackBar(context, e.message, isError: true);
    } on Exception catch (e) {
      if (!mounted) return false;
      showAppSnackBar(
        context,
        friendlyErrorMessage(e, action: action, logReason: action),
        isError: true,
      );
    }
    return false;
  }

  Future<void> _leaveTeam(RegistrationCredential c) async {
    final snapshot = ref
        .read(tournamentRegistrationSnapshotProvider(c.registrationId))
        .valueOrNull;
    if (snapshot == null) return;
    hold(c);
    await leaveTeam(snapshot);
    // Se saiu, a tela já está fechando: não mostra o vazio no caminho.
    if (mounted && (ModalRoute.of(context)?.isCurrent ?? true)) letGo(c);
  }

  void _push(
    String route,
    RegistrationCredential c, {
    Map<String, String> path = const {},
    Map<String, String> query = const {},
  }) => unawaited(
    context.pushNamed(
      route,
      pathParameters: {'tournamentId': c.tournamentId, ...path},
      queryParameters: query,
    ),
  );

  void _share(RegistrationCredential c) => unawaited(
    context.pushNamed(
      AppRouteNames.tournamentRegistrationSuccess,
      pathParameters: {'tournamentId': c.tournamentId},
      extra: TournamentRegistrationSuccessArgs(
        tournamentId: c.tournamentId,
        registrationId: c.registrationId,
        tournamentName: c.tournamentName,
        categoryName: c.categoryName,
      ),
      queryParameters: {
        'registrationId': c.registrationId,
        'tournamentName': c.tournamentName,
        'categoryName': c.categoryName,
      },
    ),
  );

  void _callToPay(RegistrationCredential c) => unawaited(
    nexaShareText(
      context,
      '${c.isFree ? 'Já confirmei a nossa inscrição no ${c.tournamentName}. '
                'Falta você confirmar.' : 'Minha parte na inscrição do ${c.tournamentName} já está paga. '
                'Falta a sua: ${credentialMoney(c.share)}.'}\n'
      '${c.categoryName}\n\n'
      '${c.isFree ? 'Confirme' : 'Pague'} pelo app:\n'
      '${AppShareLinks.tournamentRegistration(c.tournamentId)}',
    ),
  );

  Future<void> _openMap(RegistrationCredential c) => _launch(
    Uri.tryParse(
      ArenaBookingSuccessActions.buildMapsSearchUrl(
        [c.venue, c.city].where((t) => t.trim().isNotEmpty).join(', '),
      ),
    ),
    failure: 'Não foi possível abrir o mapa.',
  );

  Future<void> _openCalendar(RegistrationCredential c) => _launch(
    credentialCalendarUri(c),
    failure: 'Não foi possível abrir o calendário.',
  );

  Future<void> _launch(Uri? uri, {required String failure}) async {
    var isOpen = false;
    try {
      isOpen =
          uri != null &&
          await launchUrl(uri, mode: LaunchMode.externalApplication);
    } on Exception {
      isOpen = false;
    }
    if (!isOpen && mounted) showAppSnackBar(context, failure, isError: true);
  }
}
