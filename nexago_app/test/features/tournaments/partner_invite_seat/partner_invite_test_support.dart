import 'package:nexago_app/features/tournaments/domain/tournament_detail_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_partner_invite.dart';

/// O exemplo do desenho aprovado: a Bia convidou, a Mari está com o aparelho.

final inviteNow = DateTime(2026, 12, 30, 15, 12);

/// Enviado 6 h 12 min antes de [inviteNow]: restam 42 horas.
final inviteSentAt = DateTime(2026, 12, 30, 9);

TournamentPartnerInvite sampleInvite({
  String status = 'pending',
  bool isTeamInvite = false,
  String? teamName,
  bool isSubstitutionInvite = false,
  String? replacedName,
  String inviterName = 'Bia Martins',
  DateTime? sentAt,
}) {
  final createdAt = sentAt ?? inviteSentAt;
  return TournamentPartnerInvite(
    id: 'i1',
    tournamentId: 't1',
    categoryId: 'c1',
    inviterUid: 'bia',
    inviterName: inviterName,
    inviteeUid: 'mari',
    inviteeName: 'Mari Costa',
    status: status,
    registrationId: status == 'accepted' ? 'reg' : null,
    createdAt: createdAt,
    expiresAt: createdAt.add(const Duration(hours: 48)),
    isTeamInvite: isTeamInvite,
    teamName: teamName,
    isSubstitutionInvite: isSubstitutionInvite,
    replacedName: replacedName,
  );
}

TournamentCategoryOffer inviteCategory({
  double entryFee = 180,
  double prize = 3000,
  int teamSize = 2,
  bool hasUniform = false,
}) => TournamentCategoryOffer(
  id: 'c1',
  name: 'Feminino Intermediário',
  level: 'Intermediário',
  genderType: 'female',
  entryFee: entryFee,
  maxTeams: 16,
  spotsTotal: 16,
  spotsLeft: 5,
  teamSize: teamSize,
  uniformType: hasUniform ? 'top_only' : null,
  prizes: [
    if (prize > 0) TournamentCategoryPrize(position: '1º', value: prize),
  ],
);

TournamentDetail inviteTournament({
  TournamentCategoryOffer? category,
  int holdMinutes = 30,
  bool holdEnabled = true,
  String name = 'Open de Verão Areia Viva',
  String location = 'Arena Areia Viva',
  String? coverUrl,
}) => TournamentDetail(
  id: 't1',
  name: name,
  location: location,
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
  categoryOffers: [category ?? inviteCategory()],
  sport: 'beachVolleyball',
  imageUrl: coverUrl,
  registrationHoldMinutes: holdMinutes,
  registrationHoldEnabled: holdEnabled,
);
