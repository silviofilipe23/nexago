import 'package:nexago_app/core/profiles/app_user_profile.dart';
import 'package:nexago_app/features/tournaments/data/tournament_registration_service.dart';
import 'package:nexago_app/features/tournaments/domain/substitution_turn/substitution_turn_facts.dart';
import 'package:nexago_app/features/tournaments/domain/substitution_turn/substitution_turn_people.dart';
import 'package:nexago_app/features/tournaments/domain/substitution_turn/substitution_turn_scene.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_detail_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_partner_invite.dart';

/// O exemplo do desenho aprovado: a dupla é Bia e Ana, a Ana se machucou e a
/// Bia chamou a Mari. Quem está com o aparelho é a Bia.

const turnCoverUrl = 'https://fotos.test/torneio.webp';
const biaPhotoUrl = 'https://fotos.test/bia.webp';
const mariPhotoUrl = 'https://fotos.test/mari.webp';

/// Terça, 12 de janeiro, 14h20.
final turnSentAt = DateTime(2027, 1, 12, 14, 20);

/// Quarta, 08h20: restam 30 horas.
final turnNow = turnSentAt.add(const Duration(minutes: 1080));

/// Terça, 19h45.
final turnViewedAt = turnSentAt.add(const Duration(minutes: 325));

const turnProfiles = <String, AppUserProfile>{
  'bia': AppUserProfile(
    uid: 'bia',
    fullName: 'Bia Martins',
    profilePhotoUrl: biaPhotoUrl,
  ),
  'ana': AppUserProfile(uid: 'ana', fullName: 'Ana Souza'),
  'mari': AppUserProfile(
    uid: 'mari',
    fullName: 'Mari Costa',
    profilePhotoUrl: mariPhotoUrl,
  ),
  'ju': AppUserProfile(uid: 'ju', fullName: 'Ju Silva'),
  'carol': AppUserProfile(uid: 'carol', fullName: 'Carol Lima'),
};

TournamentPartnerInvite turnInvite({
  String status = 'pending',
  String? staleReason,
  String inviterUid = 'bia',
  String inviteeName = 'Mari Costa',
  String? replacedUid = 'ana',
  String? replacedName = 'Ana Souza',
  String? attachRegistrationId = 'reg',
  String? teamName,
  String? reason = 'lesao',
  bool hasSeen = true,
  bool hasCreatedAt = true,
  DateTime? lastReminderAt,
  Duration validity = const Duration(hours: 48),
}) => TournamentPartnerInvite(
  id: 'i1',
  tournamentId: 't1',
  categoryId: 'c1',
  inviterUid: inviterUid,
  inviterName: 'Bia Martins',
  inviteeUid: 'mari',
  inviteeName: inviteeName,
  status: status,
  attachRegistrationId: attachRegistrationId,
  createdAt: turnSentAt,
  hasCreatedAt: hasCreatedAt,
  expiresAt: turnSentAt.add(validity),
  isSubstitutionInvite: true,
  replacedUid: replacedUid,
  replacedName: replacedName,
  reason: reason,
  teamName: teamName,
  viewedAt: hasSeen ? turnViewedAt : null,
  lastReminderAt: lastReminderAt,
  staleReason: staleReason,
);

MyTournamentRegistration turnRegistration({
  List<String> roster = const ['bia', 'ana'],
  bool isPaid = true,
  bool hasPartialPayment = false,
  double entryFee = 180,
  bool hasCategory = true,
  bool isBracketPublished = false,
  bool isWaitlist = false,
  bool isCancelled = false,
  int? teamSize,
  String? teamName,
  String tournamentName = 'Open de Verão Areia Viva',
  String categoryName = 'Feminino Intermediário',
}) => MyTournamentRegistration(
  registrationId: 'reg',
  tournamentId: 't1',
  tournamentName: tournamentName,
  dateLabel: '16–17 Jan',
  statusLabel: 'Confirmada',
  isPaid: isPaid,
  hasPartialPayment: hasPartialPayment,
  isWaitlist: isWaitlist,
  tournamentIsCancelled: isCancelled,
  categoryId: 'c1',
  participantUids: roster,
  teamSize: teamSize,
  teamName: teamName,
  category: hasCategory
      ? TournamentCategoryOffer(
          id: 'c1',
          name: categoryName,
          entryFee: entryFee,
          bracketPublished: isBracketPublished,
        )
      : null,
);

TournamentRegistrationSnapshot turnSnapshot({
  bool isPaid = true,
  List<String> roster = const ['bia', 'ana'],
  List<String> paidUids = const [],
  DateTime? holdExpiresAt,
}) => TournamentRegistrationSnapshot(
  registrationId: 'reg',
  isPaid: isPaid,
  paidAmount: isPaid ? 180 : 0,
  participantUids: roster,
  sharePaidUids: paidUids,
  holdExpiresAt: holdExpiresAt,
);

TournamentDetail turnTournament({
  String? coverUrl,
  String name = 'Open de Verão Areia Viva',
}) => TournamentDetail(
  id: 't1',
  name: name,
  location: 'Arena Areia Viva',
  city: 'Florianópolis',
  dateLabel: '16–17 Jan',
  startDate: DateTime(2027, 1, 16),
  endDate: DateTime(2027, 1, 17),
  categories: const [],
  format: TournamentFormat.dupla,
  priceLabel: r'R$ 180',
  priceValue: 180,
  spotsLeft: 5,
  spotsTotal: 16,
  status: TournamentListingStatus.open,
  featured: false,
  enrolledCount: 0,
  liveMatchesNow: 0,
  sport: 'beachVolleyball',
  imageUrl: coverUrl,
  categoryOffers: const [
    TournamentCategoryOffer(
      id: 'c1',
      name: 'Feminino Intermediário',
      entryFee: 180,
    ),
  ],
);

/// A cena como a página monta, sem widget nenhum.
SubstitutionTurnScene turnScene({
  TournamentPartnerInvite? invite,
  MyTournamentRegistration? registration,
  bool hasRegistration = true,
  TournamentRegistrationSnapshot? snapshot,
  Map<String, AppUserProfile> profiles = turnProfiles,
  String viewerUid = 'bia',
  DateTime? now,
  SubstitutionTurnProgress progress = const SubstitutionTurnProgress(),
}) {
  final sent = invite ?? turnInvite();
  final facts = SubstitutionTurnFacts.of(
    sent,
    registration: hasRegistration ? registration ?? turnRegistration() : null,
    snapshot: snapshot,
    tournament: turnTournament(),
  );
  return SubstitutionTurnScene.of(
    invite: sent,
    cast: SubstitutionTurnCast.of(
      sent,
      roster: facts.roster,
      profiles: profiles,
      viewerUid: viewerUid,
      teamSize: facts.teamSize,
      teamName: facts.teamName,
    ),
    facts: facts,
    now: now ?? turnNow,
    viewerUid: viewerUid,
    progress: progress,
  );
}
