import 'package:nexago_app/features/tournaments/domain/registration_credential/credential_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_uniform_selection.dart';

/// O exemplo do desenho aprovado: Mari está com o aparelho.
final credentialNow = DateTime(2026, 12, 30, 11, 40);

const sampleRules = CredentialUniformRules(
  hasShorts: true,
  hasNumber: true,
  hasName: true,
  shirtSizes: kDefaultUniformSizeOptionsTop,
  shortsSizes: kDefaultUniformSizeOptionsShorts,
);

CredentialPerson mari({bool paid = true, bool uniform = true}) =>
    CredentialPerson(
      uid: 'mari',
      name: 'Mari Costa',
      initials: 'MC',
      isMe: true,
      hasPaid: paid,
      hasUniform: uniform,
      uniform: uniform
          ? const TournamentUniformSelection(
              sizeTop: 'M',
              sizeShorts: 'P',
              jerseyNumber: 10,
              jerseyName: 'MARI',
            )
          : const TournamentUniformSelection(),
    );

CredentialPerson bia({bool paid = true, String? photoUrl}) => CredentialPerson(
  uid: 'bia',
  name: 'Bia Martins',
  initials: 'BM',
  photoUrl: photoUrl,
  hasPaid: paid,
  hasUniform: true,
  uniform: const TournamentUniformSelection(
    sizeTop: 'P',
    sizeShorts: 'P',
    jerseyNumber: 7,
    jerseyName: 'BIA',
  ),
);

CredentialMatch sampleMatch({
  DateTime? at,
  bool hasTime = true,
  bool isFirst = true,
  bool isLive = false,
  bool isCalled = false,
}) => CredentialMatch(
  id: 'm1',
  at: hasTime ? at ?? DateTime(2027, 1, 16, 8, 40) : null,
  court: 'Quadra 2',
  phase: 'Grupo B',
  isFirst: isFirst,
  isLive: isLive,
  isCalled: isCalled,
  opponents: const [
    CredentialPerson(uid: 'lia', name: 'Lia Rocha', initials: 'LR'),
    CredentialPerson(uid: 'duda', name: 'Duda Nunes', initials: 'DN'),
  ],
);

RegistrationCredential sampleCredential({
  List<CredentialPerson>? people,
  int size = 2,
  double entryFee = 180,
  String id = 'r1',
  String tournamentName = 'Open de Verão Areia Viva',
  String categoryName = 'Feminino Intermediário',
  String teamName = '',
  bool isPaid = true,
  bool isPartnerPending = false,
  bool isWaitlist = false,
  bool isTournamentCancelled = false,
  bool isTournamentOver = false,
  bool hasLeft = false,
  bool isBracketPublished = false,
  bool awaitsOrganizerCheck = false,
  bool hasDates = true,
  DateTime? holdExpiresAt,
  bool? canExpire,
  CredentialRequest? request,
  CredentialSwap? swap,
  bool canSwap = true,
  bool canCancel = true,
  bool canLeaveTeam = false,
  List<CredentialPastSwap> history = const [],
  CredentialInvite? invite,
  bool hasUniform = true,
  CredentialMatch? match,
}) => RegistrationCredential(
  registrationId: id,
  tournamentId: 't1',
  tournamentName: tournamentName,
  categoryId: 'c1',
  categoryName: categoryName,
  size: size,
  entryFee: entryFee,
  people: people ?? [mari(), bia()],
  dateLabel: '16–17 Jan',
  start: hasDates ? DateTime(2027, 1, 16) : null,
  end: hasDates ? DateTime(2027, 1, 17) : null,
  venue: 'Arena Areia Viva',
  city: 'Florianópolis',
  teamName: teamName,
  isPaid: isPaid,
  isPartnerPending: isPartnerPending,
  isWaitlist: isWaitlist,
  isTournamentCancelled: isTournamentCancelled,
  isTournamentOver: isTournamentOver,
  hasLeft: hasLeft,
  isBracketPublished: isBracketPublished,
  awaitsOrganizerCheck: awaitsOrganizerCheck,
  holdExpiresAt: holdExpiresAt,
  canExpire: canExpire ?? holdExpiresAt != null,
  request: request,
  swap: swap,
  canSwap: canSwap,
  canCancel: canCancel,
  canLeaveTeam: canLeaveTeam,
  history: history,
  invite: invite,
  uniformRules: hasUniform ? sampleRules : null,
  match: match,
);
