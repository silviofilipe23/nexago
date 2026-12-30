import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/auth/auth_providers.dart';
import '../../../core/router/routes.dart';
import '../data/my_tournament_registrations_repository.dart';
import '../domain/partner_swap/partner_swap_roster.dart';
import '../domain/tournament_discovery_models.dart';
import '../domain/tournament_discovery_providers.dart';
import '../domain/tournament_registration_providers.dart';
import 'widgets/partner_swap/choose/partner_swap_blocked_view.dart';
import 'widgets/partner_swap/choose/partner_swap_choose_view.dart';
import 'widgets/partner_swap/partner_swap_message.dart';
import 'widgets/partner_swap/partner_swap_shell.dart';
import 'widgets/registration_spot/spot_photo.dart';

/// Trocar alguém da inscrição (`AppRoutes.tournamentSubstitutionWizard`): quem
/// sai, quem entra e o convite, numa tela só.
class TournamentSubstitutionWizardPage extends ConsumerWidget {
  const TournamentSubstitutionWizardPage({
    super.key,
    required this.tournamentId,
    required this.registrationId,
    this.start = const PartnerSwapStart(),
  });

  final String tournamentId;
  final String registrationId;

  /// O que já vem escolhido de outra tela.
  final PartnerSwapStart start;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void back() => _leave(context);
    final registrations = ref.watch(myTournamentRegistrationsProvider);
    final myUid = ref.watch(authProvider).valueOrNull?.uid ?? '';
    final all = registrations.valueOrNull;
    if (myUid.isEmpty || (all == null && !registrations.hasError)) {
      return PartnerSwapLoading(onBack: back);
    }
    if (all == null) {
      return PartnerSwapMessage(
        title: const ['A inscrição', 'não abriu'],
        note: 'Confira a internet e tente de novo.',
        actionLabel: 'Tentar de novo',
        onAction: () => ref.invalidate(myTournamentRegistrationsProvider),
        onBack: back,
      );
    }
    final registration = all
        .where((item) => item.registrationId == registrationId)
        .firstOrNull;
    if (registration == null) {
      return PartnerSwapMessage(
        title: const ['Inscrição não', 'encontrada'],
        note: 'Ela pode ter sido cancelada, ou o link está desatualizado.',
        actionLabel: 'Voltar',
        onAction: back,
        onBack: back,
      );
    }
    return _swap(context, ref, registration, myUid);
  }

  Widget _swap(
    BuildContext context,
    WidgetRef ref,
    MyTournamentRegistration registration,
    String myUid,
  ) {
    final roll = registrationRosterProfilesProvider(
      rosterProfilesKey(registration.participantUids),
    );
    final profiles = ref.watch(roll);
    // Sem os nomes a tela diria "Atleta", e o convite também.
    if (profiles.isLoading && !profiles.hasValue) {
      return PartnerSwapLoading(onBack: () => _leave(context));
    }
    final byUid = profiles.valueOrNull ?? const {};
    // Nenhum perfil é falha de leitura: o convite sairia com nome genérico.
    if (byUid.isEmpty && registration.participantUids.isNotEmpty) {
      return PartnerSwapMessage(
        title: const ['A inscrição', 'não abriu'],
        note: 'Confira a internet e tente de novo.',
        actionLabel: 'Tentar de novo',
        onAction: () => ref.invalidate(roll),
        onBack: () => _leave(context),
      );
    }
    // A capa e o esporte podem faltar: a troca segue sem eles.
    final tournament = ref
        .watch(tournamentDetailProvider(tournamentId))
        .valueOrNull;
    final cover = SpotCover(
      url: tournament?.imageUrl,
      sport: tournament?.sport ?? '',
    );
    final roster = PartnerSwapRoster.of(
      registration,
      profiles: byUid,
      myUid: myUid,
      tournamentSport: cover.sport,
    );
    if (roster.block case final block?) {
      return PartnerSwapBlockedView(
        tournamentId: tournamentId,
        roster: roster,
        block: block,
        header: PartnerSwapHeader(
          title: 'Trocar na ${roster.unit}',
          tournament: registration.tournamentName,
          category: registration.category?.name ?? '',
          cover: cover,
          onBack: () => _leave(context),
        ),
      );
    }
    return PartnerSwapChooseView(
      registration: registration,
      roster: roster,
      profiles: byUid,
      cover: cover,
      start: start,
      onBack: () => _leave(context),
      onSent: (inviteId) => context.pushReplacementNamed(
        AppRouteNames.tournamentSubstitutionStatus,
        pathParameters: {'tournamentId': tournamentId, 'inviteId': inviteId},
      ),
    );
  }

  void _leave(BuildContext context) => context.canPop()
      ? context.pop()
      : context.goNamed(AppRouteNames.discover);
}
