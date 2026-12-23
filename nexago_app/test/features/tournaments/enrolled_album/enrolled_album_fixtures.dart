import 'package:nexago_app/core/profiles/app_user_profile.dart';
import 'package:nexago_app/core/time/nexago_event_timezone.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile.dart';
import 'package:nexago_app/features/tournaments/data/tournament_inscriptions_repository.dart';
import 'package:nexago_app/features/tournaments/domain/enrolled_album/enrolled_album_logic.dart';
import 'package:nexago_app/features/tournaments/domain/enrolled_album/enrolled_album_view.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_detail_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_enrolled_athletes_logic.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_poster_models.dart';

/// "Open de Verão Areia Viva": 46 inscrições em 6 categorias, como entrada REAL
/// da lógica (documentos de inscrição e perfis). Todos os nomes são inventados.

/// 23/12/2026, 10h em São Paulo.
final albumNow = nexagoEventDateTime(year: 2026, month: 12, day: 23, hour: 10);

/// As inscrições fecham em 10/01/2027, às 23:59.
final albumClosesAt = nexagoEventDateTime(
  year: 2027,
  month: 1,
  day: 10,
  hour: 23,
  minute: 59,
);

enum AlbumFixtureViewer {
  /// Bia Rocha, inscrita no Feminino Iniciante com Lu Prado.
  bia,

  /// Enzo Vidal, Intermediário, não inscrito.
  enzo,
  signedOut,
}

/// Uid de um atleta da fixture: "Bia Rocha" → "uid-Bia Rocha".
String albumUid(String name) => 'uid-$name';

String albumViewerUid(AlbumFixtureViewer viewer) => switch (viewer) {
  AlbumFixtureViewer.bia => albumUid('Bia Rocha'),
  AlbumFixtureViewer.enzo => albumUid('Enzo Vidal'),
  AlbumFixtureViewer.signedOut => '',
};

AthleteProfile? albumViewerProfile(AlbumFixtureViewer viewer) =>
    switch (viewer) {
      AlbumFixtureViewer.bia => _viewerProfile(
        'Bia Rocha',
        gender: 'Feminino',
        level: 'iniciante_1',
      ),
      AlbumFixtureViewer.enzo => _viewerProfile(
        'Enzo Vidal',
        gender: 'Masculino',
        level: 'intermediario_1',
      ),
      AlbumFixtureViewer.signedOut => null,
    };

AthleteProfile _viewerProfile(
  String name, {
  required String gender,
  required String level,
}) => AthleteProfile(
  id: albumUid(name),
  name: name,
  sport: 'Vôlei de praia',
  level: level,
  city: 'Goiânia',
  gender: gender,
);

// ── Torneio ─────────────────────────────────────────────────────────────────

const albumOffers = <TournamentCategoryOffer>[
  TournamentCategoryOffer(
    id: 'fem-ini',
    name: 'Feminino Iniciante',
    entryFee: 120,
    maxTeams: 12,
    level: 'Iniciante 2',
    genderType: 'female',
  ),
  TournamentCategoryOffer(
    id: 'masc-int',
    name: 'Masculino Intermediário',
    entryFee: 120,
    maxTeams: 16,
    level: 'Intermediário 2',
    genderType: 'male',
  ),
  TournamentCategoryOffer(
    id: 'misto',
    name: 'Misto Livre',
    entryFee: 120,
    maxTeams: 12,
    level: 'Livre',
    genderType: 'mixed',
  ),
  TournamentCategoryOffer(
    id: 'quarteto',
    name: 'Quarteto Misto 4x4',
    entryFee: 240,
    maxTeams: 8,
    genderType: 'mixed',
    teamSize: 4,
    genderCompositionMen: 2,
    genderCompositionWomen: 2,
  ),
  TournamentCategoryOffer(
    id: 'rainha',
    name: 'Rainha da Praia',
    entryFee: 80,
    maxTeams: 8,
    genderType: 'female',
    bracketFormat: 'king_of_beach',
    teamSize: 1,
    waitlistEnabled: false,
  ),
  TournamentCategoryOffer(
    id: 'masc-ini',
    name: 'Masculino Iniciante',
    entryFee: 120,
    maxTeams: 12,
    level: 'Iniciante 2',
    genderType: 'male',
  ),
];

TournamentDetail albumTournament({
  List<TournamentCategoryOffer> offers = albumOffers,
  TournamentListingStatus status = TournamentListingStatus.open,
  String raw = 'open',
  DateTime? opensAt,
  DateTime? closesAt,
  bool hasDeadline = true,
  bool enrolledTeamsVisible = true,
}) => TournamentDetail(
  id: 't1',
  name: 'Open de Verão Areia Viva',
  location: 'Arena Areia Viva',
  city: 'Goiânia',
  dateLabel: '',
  startDate: DateTime(2027, 1, 16),
  endDate: DateTime(2027, 1, 17, 23, 59),
  categories: const [],
  format: TournamentFormat.dupla,
  priceLabel: '',
  priceValue: 120,
  spotsLeft: 0,
  spotsTotal: 0,
  status: status,
  featured: false,
  enrolledCount: 0,
  liveMatchesNow: 0,
  categoryOffers: offers,
  listingStatusRaw: raw,
  registrationOpensAt: opensAt,
  registrationClosesAt: hasDeadline ? closesAt ?? albumClosesAt : null,
  sport: 'beachVolleyball',
  enrolledTeamsVisible: enrolledTeamsVisible,
);

// ── Inscrições ──────────────────────────────────────────────────────────────

/// Um documento de inscrição, por padrão confirmada.
OrganizerInscriptionWithTeam albumRow({
  required String id,
  required String categoryId,
  required List<String> athletes,
  String teamName = '',
  bool isPaid = true,
  bool partnerPending = false,
  bool waitlist = false,
  bool hasTeamDoc = true,
}) => (
  registrationId: id,
  inscription: {
    'categoryId': categoryId,
    'isPaid': isPaid,
    'partnerPending': partnerPending,
    'waitlist': waitlist,
    'participantUids': [for (final name in athletes) albumUid(name)],
    if (hasTeamDoc) 'teamId': 'team-$id',
  },
  team: hasTeamDoc && teamName.isNotEmpty ? {'teamName': teamName} : null,
);

/// `count` inscrições que ocupam vaga sem estarem pagas.
List<OrganizerInscriptionWithTeam> albumUnpaidRows(
  String categoryId,
  int count,
) => [
  for (var i = 0; i < count; i++)
    albumRow(
      id: '$categoryId-unpaid-$i',
      categoryId: categoryId,
      athletes: ['Reserva $categoryId $i'],
      isPaid: false,
      partnerPending: true,
    ),
];

final List<OrganizerInscriptionWithTeam> albumRows = [
  for (final MapEntry(key: categoryId, value: teams) in _teams.entries)
    for (final (i, (name, athletes)) in teams.indexed)
      albumRow(
        id: '$categoryId-${i + 1}',
        categoryId: categoryId,
        teamName: name,
        athletes: athletes,
      ),
];

const _teams = <String, List<(String, List<String>)>>{
  'fem-ini': [
    ('', ['Bia Rocha', 'Lu Prado']),
    ('', ['Carol Nunes', 'Dani Farias']),
    ('', ['Tati Melo', 'Nina Costa']),
    ('As Sacadoras', ['Mari Lopes', 'Fê Barros']),
    ('', ['Lara Pires', 'Clara Duarte']),
    ('', ['Sofia Reis', 'Isa Moraes']),
    ('', ['Rebeca Lins', 'Paula Teles']),
    ('', ['Aline Souto', 'Bruna Xavier']),
    ('', ['Maria Eduarda', 'Ana Carolina']),
  ],
  'masc-int': [
    ('', ['Léo Antunes', 'Caio Braga']),
    ('', ['Davi Reis', 'Igor Sales']),
    ('', ['André Pacheco', 'Bruno Leal']),
    ('', ['Diego Matos', 'Edu Peixoto']),
    ('Bloqueio Duplo', ['Fábio Couto', 'Gui Seixas']),
    ('', ['Hugo Tavares', 'João Pedro']),
    ('', ['Kaique Ramos', 'Lucas Bento']),
    ('', ['Marcelo Viana', 'Nando Queiroz']),
    ('', ['Otávio Freire', 'Pedro Guedes']),
    ('', ['Renan Sodré', 'Samuel Paiva']),
    ('', ['Thiago Borges', 'Ulisses Prata']),
    ('', ['Maximiliano Albuquerque', 'Wellington Nascimento']),
    ('', ['Victor Hugo', 'Wesley Dantas']),
    ('', ['Yuri Falcão', 'Alan Miranda']),
  ],
  'misto': [
    ('', ['Rafa Lima', 'Ju Paes']),
    ('', ['Gabi Torres', 'Vini Moura']),
    ('', ['Léo Antunes', 'Dani Farias']),
    ('', ['Caio Braga', 'Camila Faria']),
    ('', ['Débora Luz', 'Breno Cardoso']),
    ('', ['Érica Vaz', 'Cadu Meireles']),
    ('Rede Furada', ['Helena Brito', 'Danilo Rezende']),
    ('', ['Jéssica Maia', 'Diego Matos']),
    ('', ['Karina Sá', 'Hugo Tavares']),
    ('', ['Letícia Dias', 'Samuel Paiva']),
    ('', ['Manu Castro', 'Thiago Borges']),
    ('', ['Natália Rios', 'Yuri Falcão']),
  ],
  'quarteto': [
    (
      'Sacadas do Cerrado',
      ['Rafa Lima', 'Ju Paes', 'Davi Reis', 'Carol Nunes'],
    ),
    (
      'Areia Movediça',
      ['Léo Antunes', 'Dani Farias', 'Igor Sales', 'Nina Costa'],
    ),
    (
      'Bloqueio Duplo',
      ['Fábio Couto', 'Tati Melo', 'Gabi Torres', 'Vini Moura'],
    ),
    (
      'Saque Viagem',
      ['Débora Luz', 'Breno Cardoso', 'Olívia Campos', 'Otávio Freire'],
    ),
    (
      'Os Sem Recepção',
      ['Cadu Meireles', 'Érica Vaz', 'Priscila Neves', 'Alan Miranda'],
    ),
  ],
  'rainha': [
    ('', ['Nina Costa']),
    ('', ['Tati Melo']),
    ('', ['Lu Prado']),
    ('', ['Camila Faria']),
    ('', ['Karina Sá']),
    ('', ['Raquel Assis']),
  ],
};

// ── Perfis ──────────────────────────────────────────────────────────────────

const _advanced = {
  'Gui Seixas', 'Marcelo Viana', 'Yuri Falcão', 'Rafa Lima', 'Débora Luz', //
  'Breno Cardoso', 'Natália Rios',
};
const _beginners = {
  'Bia Rocha', 'Lu Prado', 'Carol Nunes', 'Dani Farias', 'Tati Melo', //
  'Nina Costa', 'Mari Lopes', 'Fê Barros', 'Lara Pires', 'Clara Duarte',
  'Sofia Reis', 'Isa Moraes', 'Rebeca Lins', 'Paula Teles', 'Aline Souto',
  'Bruna Xavier', 'Maria Eduarda', 'Ana Carolina', 'Helena Brito',
  'Letícia Dias', 'Priscila Neves', 'Raquel Assis',
};

/// Quem não está aqui é de Goiânia.
const _cities = <String, Set<String>>{
  'Anápolis': {
    'Lara Pires', 'Clara Duarte', 'Diego Matos', 'Edu Peixoto', //
    'Wesley Dantas', 'Jéssica Maia',
  },
  'Aparecida de Goiânia': {
    'Nina Costa', 'Bruna Xavier', 'Bruno Leal', 'Samuel Paiva', //
    'Wellington Nascimento', 'Letícia Dias',
  },
  'Brasília': {
    'Maria Eduarda', 'Ana Carolina', 'Otávio Freire', 'Pedro Guedes', //
    'Débora Luz', 'Breno Cardoso', 'Olívia Campos',
  },
  'Trindade': {'Rebeca Lins', 'Kaique Ramos', 'Raquel Assis'},
};

AppUserProfile albumProfile(String name, {bool isPrivate = false}) =>
    AppUserProfile(
      isProfilePrivate: isPrivate,
      uid: albumUid(name),
      fullName: name,
      city:
          _cities.entries
              .where((entry) => entry.value.contains(name))
              .firstOrNull
              ?.key ??
          'Goiânia',
      state: 'GO',
      levelsBySportFirestore: {
        'VOLEI_PRAIA': _advanced.contains(name)
            ? 'avancado_1'
            : _beginners.contains(name)
            ? 'iniciante_1'
            : 'intermediario_1',
      },
    );

/// Perfis de quem está em [rows], menos os de [missing]; os de [private] são
/// privados.
Map<String, AppUserProfile> albumProfiles(
  List<OrganizerInscriptionWithTeam> rows, {
  Set<String> missing = const {},
  Set<String> private = const {},
}) => {
  for (final row in rows)
    for (final uid in inscriptionMemberUids(
      inscription: row.inscription,
      team: row.team,
    ))
      if (uid.replaceFirst('uid-', '') case final name
          when !missing.contains(name))
        uid: albumProfile(name, isPrivate: private.contains(name)),
};

// ── Entrada e tela prontas ──────────────────────────────────────────────────

EnrolledAlbumInput albumFixtureInput({
  AlbumFixtureViewer viewer = AlbumFixtureViewer.bia,
  TournamentDetail? tournament,
  List<OrganizerInscriptionWithTeam>? rows,
  DateTime? now,
  bool countsResolved = true,
  bool registrationResolved = true,
  bool profileResolved = true,
  Set<String> spotPasses = const {},
  Set<String> missingProfiles = const {},
  Set<String> privateProfiles = const {},
}) {
  final detail = tournament ?? albumTournament();
  final inscriptions = rows ?? albumRows;
  final uid = albumViewerUid(viewer);
  return EnrolledAlbumInput(
    viewerUid: uid,
    teams: buildTournamentEnrolledTeams(
      rows: inscriptions,
      profiles: albumProfiles(
        inscriptions,
        missing: missingProfiles,
        private: privateProfiles,
      ),
      categories: detail.categoryOffers,
      sport: detail.sport,
    ),
    poster: TournamentPosterInput(
      tournament: detail,
      now: now ?? albumNow,
      enrollmentByCategoryId: countsResolved
          ? countInscriptionsByCategoryData(
              inscriptions.map((row) => row.inscription),
            )
          : const {},
      enrollmentCountsResolved: countsResolved,
      registrationsByCategoryId: registrationResolved
          ? userRegistrationsByCategoryData(inscriptions, uid)
          : const {},
      waitlistByCategoryId: registrationResolved
          ? userWaitlistByCategoryData(inscriptions, uid)
          : const {},
      registrationResolved: registrationResolved,
      spotPassCategoryIds: spotPasses,
      profile: profileResolved ? albumViewerProfile(viewer) : null,
      profileResolved: profileResolved,
    ),
  );
}

/// A tela do torneio de exemplo, para quem monta a página ou um widget.
EnrolledAlbumView albumFixtureView({
  AlbumFixtureViewer viewer = AlbumFixtureViewer.bia,
}) => buildEnrolledAlbumView(albumFixtureInput(viewer: viewer));
