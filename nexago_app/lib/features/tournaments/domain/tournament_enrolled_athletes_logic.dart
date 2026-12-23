import '../../../core/location/br_locations_data.dart';
import '../../../core/profiles/app_user_profile.dart';
import '../../../core/text/safe_display_text.dart';
import '../../athlete/domain/athlete_profile_options.dart';
import '../data/tournament_inscriptions_repository.dart';
import 'category_level_eligibility.dart';
import 'tournament_discovery_models.dart';

/// Nome de quem ainda não tem perfil carregado (ou não tem nome no perfil).
const String kUnnamedEnrolledAthlete = 'Atleta';

/// Inscrição confirmada pro roster público: paga, fora da fila e com elenco
/// fechado. É a mesma regra que o painel usa pra “confirmada” e que a chave
/// exige pra gerar jogo — reserva solo ou waitlist não entra na lista.
bool isConfirmedTournamentInscription(Map<String, dynamic> inscription) {
  return inscription['isPaid'] == true &&
      inscription['waitlist'] != true &&
      inscription['partnerPending'] != true;
}

/// Uids do elenco da inscrição, em ordem estável.
///
/// União dos mesmos lugares que [athleteIsInscriptionMember] consulta:
/// `participantUids` (equipe), slots `player1Id`/`player2Id` do time e o
/// `player1Id` legado da inscrição. Sem isso trio+ sumiria do roster.
List<String> inscriptionMemberUids({
  required Map<String, dynamic> inscription,
  Map<String, dynamic>? team,
}) {
  final ordered = <String>[];
  final seen = <String>{};

  void add(String? raw) {
    final id = raw?.trim() ?? '';
    if (id.isEmpty || !seen.add(id)) return;
    ordered.add(id);
  }

  void addAll(dynamic raw) {
    if (raw is! List) return;
    for (final item in raw) {
      add(item?.toString());
    }
  }

  addAll(inscription['participantUids']);
  if (team != null) {
    add(team['player1Id'] as String?);
    add(team['player2Id'] as String?);
    addAll(team['memberUids']);
  }
  add(inscription['player1Id'] as String?);
  return ordered;
}

/// Membro visível de uma equipe inscrita.
class TournamentEnrolledTeamMember {
  const TournamentEnrolledTeamMember({
    required this.uid,
    required this.name,
    required this.initials,
    this.photoUrl,
    this.fullName,
    this.levelLabel,
    this.city,
  });

  final String uid;

  /// Até duas palavras ([enrolledAthleteDisplayName]).
  final String name;
  final String initials;
  final String? photoUrl;

  /// O nome sem corte; nulo sem perfil carregado ou sem nome no perfil.
  final String? fullName;

  /// Nível no esporte do torneio ("Intermediário 1"); nulo sem nível declarado
  /// e, como [city], em perfil privado.
  final String? levelLabel;
  final String? city;
}

/// Equipe (dupla/trio/…) com inscrição confirmada em uma categoria.
class TournamentEnrolledTeam {
  const TournamentEnrolledTeam({
    required this.registrationId,
    required this.teamId,
    required this.displayName,
    required this.members,
    required this.categoryId,
    required this.categoryName,
    this.ownName,
  });

  final String registrationId;
  final String teamId;
  final String displayName;
  final List<TournamentEnrolledTeamMember> members;
  final String categoryId;
  final String categoryName;

  /// O nome que a equipe se deu; nulo quando [displayName] é só a junção dos
  /// atletas.
  final String? ownName;
}

TournamentEnrolledTeamMember _memberFromProfile(
  String uid,
  AppUserProfile? profile, {
  required String sport,
}) {
  if (profile == null) {
    return TournamentEnrolledTeamMember(
      uid: uid,
      name: kUnnamedEnrolledAthlete,
      initials: '?',
    );
  }
  final label = appUserDisplayName(profile).trim();
  return TournamentEnrolledTeamMember(
    uid: uid,
    name: label.isEmpty
        ? kUnnamedEnrolledAthlete
        : enrolledAthleteDisplayName(label),
    initials: appUserInitials(profile),
    photoUrl: appUserProfilePhotoUrl(profile),
    fullName: _fullNameOf(profile),
    levelLabel: profile.isProfilePrivate
        ? null
        : enrolledAthleteLevelLabel(profile, sport: sport),
    city: profile.isProfilePrivate ? null : _cityOf(profile),
  );
}

/// Apelido, senão o nome, como no resto do app. O e-mail, último recurso de
/// [appUserDisplayName], fica de fora: nesta lista ele seria público.
String? _fullNameOf(AppUserProfile profile) {
  final name =
      readableNicknameCandidate(profile.nickname) ??
      readableNameCandidate(profile.fullName);
  return name == null ? null : sanitizeUtf16(name);
}

/// Só a cidade: perfil antigo guarda "Goiânia · GO" ou "Goiânia - GO" num
/// campo só.
String? _cityOf(AppUserProfile profile) {
  final city = BrLocationsData.parseLegacyLocation(
    profile.city ?? '',
  ).city.replaceFirst(RegExp(r'[\s,/-]+$'), '');
  return city.isEmpty ? null : city;
}

/// Nível no [sport] do torneio, senão o global: a mesma ordem de
/// `CategoryLevelEligibility.declaredAthleteLevelRank`.
String? enrolledAthleteLevelLabel(
  AppUserProfile profile, {
  required String sport,
}) {
  final code = CategoryLevelEligibility.tournamentSportToLevelSportCode(sport);
  final rank =
      AthleteProfileOptions.levelRank(profile.levelsBySportFirestore[code]) ??
      AthleteProfileOptions.levelRank(profile.level);
  return rank == null ? null : AthleteProfileOptions.labelForRank(rank);
}

/// Até duas palavras do nome — "Ana Paula Silva" → "Ana Paula".
///
/// Na lista de equipes o sobrenome completo estoura a linha; duas palavras
/// bastam pra reconhecer o atleta sem truncar no meio da palavra.
String enrolledAthleteDisplayName(String fullName) {
  final parts = fullName
      .trim()
      .split(RegExp(r'\s+'))
      .where((p) => p.isNotEmpty)
      .toList(growable: false);
  if (parts.isEmpty) return 'Atleta';
  if (parts.length == 1) return parts.first;
  return '${parts[0]} ${parts[1]}';
}

String? _storedTeamName({
  required Map<String, dynamic> inscription,
  Map<String, dynamic>? team,
}) {
  for (final key in const ['customTeamName', 'teamName', 'name']) {
    final raw = (inscription[key] as String?)?.trim() ??
        (team?[key] as String?)?.trim();
    if (raw != null && raw.isNotEmpty) return raw;
  }
  return null;
}

/// O nome que a equipe se deu; nulo sem nome.
///
/// Equipe criada pelo organizador sem nome recebe um padrão do servidor
/// (`defaultOrganizerTeamName`: "Ana / Bia / Caio" ou "Equipe"), que não é
/// nome de ninguém.
String? enrolledTeamOwnName({
  required Map<String, dynamic> inscription,
  Map<String, dynamic>? team,
}) {
  final stored = _storedTeamName(inscription: inscription, team: team);
  if (stored == null || stored == 'Equipe' || stored.contains(' / ')) {
    return null;
  }
  return stored;
}

/// Nome da equipe: custom/teamName do doc, senão "Nome1 / Nome2 / …".
String enrolledTeamDisplayName({
  required Map<String, dynamic> inscription,
  Map<String, dynamic>? team,
  required List<TournamentEnrolledTeamMember> members,
}) {
  final stored = _storedTeamName(inscription: inscription, team: team);
  if (stored != null) return stored;
  final names = members
      .map((m) => m.name.trim())
      .where((n) => n.isNotEmpty && n != kUnnamedEnrolledAthlete)
      .toList(growable: false);
  if (names.isEmpty) return 'Equipe';
  return names.join(' / ');
}

/// Monta uma linha por inscrição confirmada (a vaga = a equipe).
List<TournamentEnrolledTeam> buildTournamentEnrolledTeams({
  required List<OrganizerInscriptionWithTeam> rows,
  required Map<String, AppUserProfile> profiles,
  required List<TournamentCategoryOffer> categories,
  String sport = '',
}) {
  final categoryNameById = <String, String>{
    for (final c in categories)
      if (c.id.trim().isNotEmpty)
        c.id.trim(): c.name.trim().isEmpty ? c.id : c.name,
  };

  final teams = <TournamentEnrolledTeam>[];
  for (final row in rows) {
    if (!isConfirmedTournamentInscription(row.inscription)) continue;
    final categoryId =
        (row.inscription['categoryId'] as String?)?.trim() ?? '';
    if (categoryId.isEmpty) continue;

    final memberUids = inscriptionMemberUids(
      inscription: row.inscription,
      team: row.team,
    );
    if (memberUids.isEmpty) continue;

    final members = [
      for (final uid in memberUids)
        _memberFromProfile(uid, profiles[uid], sport: sport),
    ];
    final teamId = (row.inscription['teamId'] as String?)?.trim() ??
        (row.team?['id'] as String?)?.trim() ??
        '';

    teams.add(
      TournamentEnrolledTeam(
        registrationId: row.registrationId,
        teamId: teamId,
        displayName: enrolledTeamDisplayName(
          inscription: row.inscription,
          team: row.team,
          members: members,
        ),
        members: members,
        categoryId: categoryId,
        categoryName: categoryNameById[categoryId] ?? categoryId,
        ownName: enrolledTeamOwnName(
          inscription: row.inscription,
          team: row.team,
        ),
      ),
    );
  }

  teams.sort((a, b) {
    final byCategory =
        a.categoryName.toLowerCase().compareTo(b.categoryName.toLowerCase());
    if (byCategory != 0) return byCategory;
    return a.displayName.toLowerCase().compareTo(b.displayName.toLowerCase());
  });
  return teams;
}
