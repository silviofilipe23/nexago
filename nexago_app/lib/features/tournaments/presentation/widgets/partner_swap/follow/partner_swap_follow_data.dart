import 'package:flutter/foundation.dart';

import '../../../../../../core/profiles/app_user_profile.dart';
import '../../../../domain/partner_swap/partner_swap_copy.dart';
import '../../../../domain/partner_swap/partner_swap_roster.dart';
import '../../../../domain/registration_partner_seat/partner_seat_person.dart';
import '../../../../domain/substitution_journey_logic.dart';
import '../../../../domain/tournament_discovery_models.dart';
import '../../../../domain/tournament_partner_invite.dart';

/// O que a tela desenha depois do convite enviado.
@immutable
class PartnerSwapFollowData {
  const PartnerSwapFollowData({
    required this.invite,
    required this.registration,
    required this.copy,
    required this.entering,
    required this.outcome,
    required this.now,
  });

  factory PartnerSwapFollowData.of({
    required TournamentPartnerInvite invite,
    required MyTournamentRegistration? registration,
    required Map<String, AppUserProfile> profiles,
    required String myUid,
    required String sport,
    required DateTime now,

    /// O cancelamento chega pelo convite antes da resposta: a cena espera até
    /// a tela sair.
    bool isCancelling = false,
  }) {
    PartnerSeatPerson person(String uid, [String? name]) =>
        partnerSwapPerson(uid, profiles[uid], sport: sport, name: name);

    final leavingUid = invite.replacedUid ?? '';
    final entering = person(invite.inviteeUid, invite.inviteeName);
    final uids = {
      // Quem convida está sempre na inscrição, mesmo antes de ela chegar.
      invite.inviterUid,
      ...?registration?.participantUids,
    }.difference({leavingUid, invite.inviteeUid, ''});
    return PartnerSwapFollowData(
      invite: invite,
      registration: registration,
      entering: entering,
      copy: PartnerSwapCopy(
        leaving: person(leavingUid, invite.replacedName),
        entering: entering,
        staying: [
          for (final uid in uids)
            person(uid, uid == invite.inviterUid ? invite.inviterName : null),
        ],
        myUid: myUid,
        isTeam: isTeamSwap(invite, registration),
        teamName: _filled(registration?.teamName) ?? invite.teamName,
        payment: PartnerSwapPayment.of(registration),
        entryFee: registration?.category?.entryFee ?? 0,
        seats: registration?.teamSize ?? 2,
      ),
      outcome: isCancelling && !invite.isAccepted
          ? SubstitutionInviteOutcome.pending
          : substitutionOutcomeOf(invite.status, invite.expiresAt, now),
      now: now,
    );
  }

  final TournamentPartnerInvite invite;

  /// `null` quando ela não está entre as da pessoa: sem ela, a tela não fala
  /// de dinheiro.
  final MyTournamentRegistration? registration;
  final PartnerSwapCopy copy;
  final PartnerSeatPerson entering;
  final SubstitutionInviteOutcome outcome;
  final DateTime now;

  PartnerSeatPerson get leaving => copy.leaving;
  List<PartnerSeatPerson> get staying => copy.staying;

  /// Encerrado sem a troca acontecer.
  bool get isClosed =>
      outcome != SubstitutionInviteOutcome.pending &&
      outcome != SubstitutionInviteOutcome.accepted;

  String get registrationId => registrationIdOf(invite);

  String? get waitingMoney => registration == null ? null : copy.waitingMoney;
  String? get doneMoney => registration == null ? null : copy.doneMoney;

  static String registrationIdOf(TournamentPartnerInvite invite) =>
      _filled(invite.attachRegistrationId) ??
      _filled(invite.registrationId) ??
      '';

  static bool isTeamSwap(
    TournamentPartnerInvite invite,
    MyTournamentRegistration? registration,
  ) => switch (registration?.teamSize) {
    final size? => size >= 3,
    null => invite.isTeamInvite,
  };

  static String? _filled(String? raw) {
    final value = raw?.trim() ?? '';
    return value.isEmpty ? null : value;
  }
}

/// A mensagem para quem entrou: o convite já foi aceito, então nada de link.
String partnerSwapWelcomeMessage({
  required String firstName,
  required String tournamentName,
}) =>
    'Fala, $firstName! A troca foi confirmada: '
    'sua vaga no $tournamentName já está no nexaGO.';
