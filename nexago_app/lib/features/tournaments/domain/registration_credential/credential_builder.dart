import '../../../../core/profiles/app_user_profile.dart';
import '../../../../core/time/nexago_event_timezone.dart';
import '../../data/tournament_registration_service.dart';
import '../tournament_discovery_models.dart';
import '../tournament_listing_status.dart';
import '../tournament_match.dart';
import '../tournament_match_card_view_model.dart';
import '../tournament_match_display.dart';
import '../tournament_partner_invite.dart';
import '../tournament_substitution_logic.dart';
import '../tournament_team_roster_logic.dart';
import '../tournament_uniform_selection.dart';
import 'credential_models.dart';

/// Tudo o que se leu de uma inscrição, antes de virar credencial.
class CredentialSources {
  const CredentialSources({
    required this.registration,
    required this.snapshot,
    required this.uid,
    this.profiles = const {},
    this.invites = const [],
    this.venue = '',
    this.city = '',
    this.match,
  });

  final MyTournamentRegistration registration;
  final TournamentRegistrationSnapshot snapshot;

  /// Quem está com o aparelho.
  final String uid;
  final Map<String, AppUserProfile> profiles;

  /// Os convites que saíram deste aparelho.
  final List<TournamentPartnerInvite> invites;
  final String venue;
  final String city;
  final CredentialMatch? match;
}

RegistrationCredential buildRegistrationCredential(CredentialSources from) {
  final reg = from.registration;
  final snap = from.snapshot;
  final category = reg.category;
  final uids = _roster(from);
  final size = _size(reg, snap, uids.length);
  final live = [
    for (final invite in from.invites)
      if (invite.isPending && !invite.isExpired) invite,
  ];
  final invite = snap.partnerPending ? _seatInvite(live, reg) : null;
  final hold = snap.holdExpiresAt;
  final isMember = size >= 3 && _captain(snap, uids) != from.uid;
  final hasPayment = snap.isPaid || snap.sharePaidUids.isNotEmpty;
  return RegistrationCredential(
    registrationId: reg.registrationId,
    tournamentId: reg.tournamentId,
    tournamentName: reg.tournamentName,
    categoryId: reg.categoryId,
    categoryName: category?.name ?? 'Categoria',
    size: size,
    entryFee: category?.entryFee ?? 0,
    people: [for (final uid in uids) _person(from, uid)],
    dateLabel: reg.dateLabel,
    start: _day(reg.startDate),
    end: _day(reg.endDate),
    venue: from.venue,
    city: from.city,
    teamName: (snap.teamName ?? reg.teamName ?? '').trim(),
    isPaid: snap.isPaid,
    isPartnerPending: snap.partnerPending,
    isWaitlist: reg.isWaitlist,
    isTournamentCancelled: reg.tournamentIsCancelled,
    isTournamentOver: _isOver(reg.listingStatusRaw),
    isBracketPublished: category?.bracketPublished ?? false,
    awaitsOrganizerCheck:
        snap.isPaid &&
        snap.declaredPaidAt != null &&
        !snap.paymentVerifiedByOrganizer,
    // Com convite no ar, a vaga não cai por tempo.
    holdExpiresAt:
        hold == null || invite != null || snap.isPaid || reg.isWaitlist
        ? null
        : toNexagoEventLocal(hold),
    canExpire: hold != null && !snap.isPaid && !reg.isWaitlist,
    request: _request(snap.cancellationRequest),
    swap: _swap(live, from),
    canSwap: substitutionReplaceableUids(
      participantUids: uids,
      uid: from.uid,
      teamSize: size,
      captainUid: snap.captainUid ?? reg.captainUid,
      partnerPending: snap.partnerPending,
      bracketPublished: category?.bracketPublished ?? false,
    ).isNotEmpty,
    // Sem pagamento, só quem criou a equipe cancela por ela.
    canCancel: hasPayment || !isMember,
    canLeaveTeam: canLeaveTeamRegistration(
      teamSize: size,
      captainUid: _captain(snap, uids),
      myUid: from.uid,
      isPaid: snap.isPaid,
      sharePaidUids: snap.sharePaidUids,
    ),
    history: [
      for (final entry in reg.substitutionHistory)
        CredentialPastSwap(
          inName: entry.inName,
          outName: entry.outName,
          at: entry.at == null ? null : toNexagoEventLocal(entry.at!),
        ),
    ],
    invite: invite == null
        ? null
        : CredentialInvite(id: invite.id, name: invite.inviteeName.trim()),
    uniformRules: category == null ? null : _rules(category),
    match: from.match,
  );
}

/// O jogo com o outro lado nomeado; [card] traz os nomes já resolvidos.
CredentialMatch credentialMatchFrom(
  TournamentMatch match, {
  required String teamId,
  required bool isFirst,
  TournamentMatchCardViewModel? card,
}) {
  final at = match.scheduleTime;
  final court = matchCourtLabelForCard(match).trim();
  final side = match.sideOfTeam(teamId);
  final rival = side == null
      ? null
      : side == 'A'
      ? card?.teamB
      : card?.teamA;
  return CredentialMatch(
    id: match.id,
    at: at == null ? null : toNexagoEventLocal(at),
    court: court.isEmpty ? null : court,
    phase: _sentence(matchPhaseDisplayLabel(match)),
    opponents: rival == null || match.opponentTeamIdFor(teamId) == null
        ? const []
        : _opponents(rival),
    isFirst: isFirst,
    isLive: match.isInProgress,
    isCalled: match.isOnCourt && !match.isInProgress,
  );
}

List<CredentialPerson> _opponents(TournamentMatchCardTeamViewModel team) {
  final named = [
    for (final (i, player) in team.players.indexed)
      if (player.name.trim().isNotEmpty)
        CredentialPerson(
          uid: i < team.rosterUids.length ? team.rosterUids[i] : '',
          name: player.name.trim(),
          initials: player.initials,
          photoUrl: player.avatarUrl,
        ),
  ];
  if (named.isNotEmpty) return named;
  final name = team.displayName.trim();
  if (name.isEmpty || name == 'TBD') return const [];
  return [
    CredentialPerson(
      uid: '',
      name: name,
      initials: initialsFromDisplayName(name),
    ),
  ];
}

/// "FASE DE GRUPOS · GRUPO B" → "Fase de grupos · Grupo B".
String? _sentence(String label) {
  String piece(String text) {
    final words = text.trim().split(' ');
    return [
      for (final (i, word) in words.indexed)
        if (word.length < 2)
          // A letra do grupo fecha o pedaço; no meio é artigo.
          i == words.length - 1 ? word : word.toLowerCase()
        else
          i == 0
              ? word[0] + word.substring(1).toLowerCase()
              : word.toLowerCase(),
    ].join(' ');
  }

  final text = label.split('·').map(piece).join(' · ').trim();
  return text.isEmpty ? null : text;
}

/// Inscrição antiga guarda só quem criou; ainda assim eu apareço nela.
List<String> _roster(CredentialSources from) {
  final snap = from.snapshot;
  final listed = snap.participantUids.isNotEmpty
      ? snap.participantUids
      : from.registration.participantUids;
  return {
    if (listed.isEmpty) ?snap.player1Id,
    ...listed,
    if (from.uid.isNotEmpty) from.uid,
  }.toList();
}

int _size(
  MyTournamentRegistration reg,
  TournamentRegistrationSnapshot snap,
  int people,
) {
  final known = snap.teamSize ?? reg.teamSize ?? reg.category?.teamSize;
  if (known != null) return known < people ? people : known;
  return people > 2 ? people : 2;
}

String? _captain(TournamentRegistrationSnapshot snap, List<String> uids) =>
    snap.captainUid ?? snap.player1Id ?? uids.firstOrNull;

CredentialPerson _person(CredentialSources from, String uid) {
  final snap = from.snapshot;
  final category = from.registration.category;
  final profile = from.profiles[uid];
  final name = profile == null ? '' : appUserDisplayName(profile).trim();
  final uniform = snap.uniformFor(uid);
  return CredentialPerson(
    uid: uid,
    name: name,
    initials: name.isEmpty ? '' : initialsFromDisplayName(name),
    photoUrl: appUserProfilePhotoUrl(profile),
    isMe: uid == from.uid,
    hasPaid: snap.isPaid || snap.sharePaidUids.contains(uid),
    uniform: uniform,
    hasUniform:
        category != null &&
        categoryRequiresUniform(category) &&
        isUniformSelectionComplete(category: category, selection: uniform),
  );
}

CredentialUniformRules? _rules(TournamentCategoryOffer category) =>
    !categoryRequiresUniform(category)
    ? null
    : CredentialUniformRules(
        hasShorts: categoryRequiresShorts(category),
        hasNumber: category.uniformNumberOnShirt,
        hasName: category.uniformNameOnShirt,
        shirtSizes: uniformSizeOptionsTopForCategory(category),
        shortsSizes: uniformSizeOptionsShortsForCategory(category),
      );

TournamentPartnerInvite? _seatInvite(
  List<TournamentPartnerInvite> live,
  MyTournamentRegistration reg,
) {
  for (final invite in live) {
    if (invite.isSubstitutionInvite) continue;
    final attached = invite.attachRegistrationId ?? invite.registrationId;
    final isMine = attached != null && attached.isNotEmpty
        ? attached == reg.registrationId
        : invite.tournamentId == reg.tournamentId &&
              invite.categoryId == reg.categoryId;
    if (isMine) return invite;
  }
  return null;
}

CredentialSwap? _swap(
  List<TournamentPartnerInvite> live,
  CredentialSources from,
) {
  for (final invite in live) {
    if (!invite.isSubstitutionInvite ||
        invite.attachRegistrationId != from.registration.registrationId) {
      continue;
    }
    final profile = from.profiles[invite.replacedUid];
    return CredentialSwap(
      inviteId: invite.id,
      inName: invite.inviteeName.trim(),
      outName:
          (invite.replacedName ??
                  (profile == null ? '' : appUserDisplayName(profile)))
              .trim(),
    );
  }
  return null;
}

CredentialRequest? _request(RegistrationCancellationRequest? request) =>
    request == null
    ? null
    : CredentialRequest(
        isPending: request.isPending,
        answer: request.responseNote.trim(),
      );

/// O dia do evento, no fuso dele. Meia-noite em UTC já é o próprio dia.
DateTime? _day(DateTime? date) {
  if (date == null) return null;
  final utc = date.toUtc();
  final isCivil = utc.hour == 0 && utc.minute == 0 && utc.second == 0;
  final local = isCivil ? utc : toNexagoEventLocal(date);
  return DateTime(local.year, local.month, local.day);
}

bool _isOver(String? raw) {
  final status = listingStatusFromRaw(raw);
  return status != null && isTournamentTerminal(status);
}
