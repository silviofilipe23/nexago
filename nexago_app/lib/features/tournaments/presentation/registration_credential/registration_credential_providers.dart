import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/auth/auth_providers.dart';
import '../../../../core/profiles/app_user_profile.dart';
import '../../../../core/time/nexago_event_timezone.dart';
import '../../data/my_tournament_registrations_repository.dart';
import '../../domain/registration_credential/credential_builder.dart';
import '../../domain/registration_credential/credential_models.dart';
import '../../domain/registration_credential/credential_next_match.dart';
import '../../domain/tournament_discovery_models.dart';
import '../../domain/tournament_discovery_providers.dart';
import '../../domain/tournament_partner_invite.dart';
import '../../domain/tournament_partner_invite_providers.dart';
import '../../domain/tournament_registration_providers.dart';

/// O relógio da tela, em horário do evento. Trocável nos testes.
final credentialClockProvider = Provider<DateTime Function()>(
  (_) =>
      () => toNexagoEventLocal(nexagoEventNow()),
);

/// O próximo jogo de uma inscrição. Nulo sem chave publicada ou sem jogo.
final credentialMatchProvider = FutureProvider.autoDispose
    .family<CredentialMatch?, String>((ref, registrationId) async {
      final reg = ref.watch(
        myTournamentRegistrationsProvider.select(
          (all) => _find(all.valueOrNull, registrationId),
        ),
      );
      final teamId = reg?.teamId?.trim() ?? '';
      if (reg == null ||
          teamId.isEmpty ||
          reg.category?.bracketPublished != true) {
        return null;
      }
      final next = credentialNextMatch(
        await ref.watch(tournamentMatchesProvider(reg.tournamentId).future),
        categoryId: reg.categoryId,
        categoryName: reg.category?.name ?? '',
        teamId: teamId,
      );
      if (next == null) return null;
      // Só o meu jogo ganha nomes: ler o elenco do torneio inteiro sai caro.
      final cards = await ref
          .read(tournamentMatchEnrichmentServiceProvider)
          .enrichMatches([next.match]);
      return credentialMatchFrom(
        next.match,
        teamId: teamId,
        isFirst: next.isFirst,
        card: cards.firstOrNull,
      );
    });

/// Uma inscrição pronta para virar credencial. Nulo quando ela não existe.
final registrationCredentialProvider = Provider.autoDispose
    .family<AsyncValue<RegistrationCredential?>, String>((ref, id) {
      final all = ref.watch(myTournamentRegistrationsProvider);
      final reg = _find(all.valueOrNull, id);
      if (reg == null) {
        return all.hasValue
            ? const AsyncData(null)
            : all.hasError
            ? AsyncError(all.error!, all.stackTrace ?? StackTrace.empty)
            : const AsyncLoading();
      }
      final doc = ref.watch(tournamentRegistrationSnapshotProvider(id));
      final snapshot = doc.valueOrNull;
      if (snapshot == null) {
        return doc.whenData((_) => null);
      }
      final uid = ref.watch(authProvider).valueOrNull?.uid ?? '';
      final detail = ref
          .watch(tournamentDetailProvider(reg.tournamentId))
          .valueOrNull;
      final uids = snapshot.participantUids.isNotEmpty
          ? snapshot.participantUids
          : {?snapshot.player1Id, if (uid.isNotEmpty) uid}.toList();
      return AsyncData(
        buildRegistrationCredential(
          CredentialSources(
            registration: reg,
            snapshot: snapshot,
            uid: uid,
            profiles:
                ref
                    .watch(
                      registrationRosterProfilesProvider(
                        rosterProfilesKey(uids),
                      ),
                    )
                    .valueOrNull ??
                const <String, AppUserProfile>{},
            invites:
                ref
                    .watch(inviterTournamentPartnerInvitesProvider)
                    .valueOrNull ??
                const <TournamentPartnerInvite>[],
            venue: detail?.location.trim() ?? '',
            city: detail?.city.trim() ?? '',
            match: ref.watch(credentialMatchProvider(id)).valueOrNull,
          ),
        ),
      );
    });

MyTournamentRegistration? _find(
  List<MyTournamentRegistration>? all,
  String id,
) {
  for (final reg in all ?? const <MyTournamentRegistration>[]) {
    if (reg.registrationId == id) return reg;
  }
  return null;
}
