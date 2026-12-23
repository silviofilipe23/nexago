import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/profiles/app_user_profile.dart';
import 'package:nexago_app/core/time/nexago_event_timezone.dart';
import 'package:nexago_app/features/tournaments/domain/enrolled_album/enrolled_album_logic.dart';
import 'package:nexago_app/features/tournaments/domain/enrolled_album/enrolled_album_view.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_enrolled_athletes_logic.dart';

import 'enrolled_album_fixtures.dart';

const _bia = AlbumFixtureViewer.bia;
const _enzo = AlbumFixtureViewer.enzo;
const _signedOut = AlbumFixtureViewer.signedOut;

final _afterDeadline = albumClosesAt.add(const Duration(minutes: 1));

/// Uma dupla sem teto de nível nem gênero, para isolar uma regra por vez.
TournamentCategoryOffer _offer({
  String id = 'livre',
  String name = 'Dupla Livre',
  int max = 12,
  int? teamSize,
  String gender = '',
  bool waitlist = true,
  bool closed = false,
  String minLevel = '',
  String ageMode = '',
  int? ageMax,
}) => TournamentCategoryOffer(
  id: id,
  name: name,
  entryFee: 100,
  maxTeams: max,
  teamSize: teamSize,
  genderType: gender,
  waitlistEnabled: waitlist,
  registrationClosed: closed,
  minLevel: minLevel,
  ageRestrictionMode: ageMode,
  ageMaxYears: ageMax,
);

EnrolledAlbumCategory _single(
  TournamentCategoryOffer offer, {
  int confirmed = 0,
  int unpaid = 0,
  AlbumFixtureViewer viewer = _enzo,
  bool isMine = false,
  Set<String> spotPasses = const {},
  bool countsResolved = true,
}) {
  final size = offer.teamSize ?? 2;
  return buildEnrolledAlbumView(
    albumFixtureInput(
      viewer: viewer,
      tournament: albumTournament(offers: [offer]),
      spotPasses: spotPasses,
      countsResolved: countsResolved,
      rows: [
        for (var i = 0; i < confirmed; i++)
          albumRow(
            id: 'r$i',
            categoryId: offer.id,
            athletes: [
              for (var p = 0; p < size; p++)
                isMine && i == 0 && p == 0 ? 'Enzo Vidal' : 'Atl$i Sobre$p',
            ],
          ),
        ...albumUnpaidRows(offer.id, unpaid),
      ],
    ),
  ).categories.single;
}

EnrolledAlbumCategory _of(
  String id, {
  AlbumFixtureViewer viewer = _bia,
  DateTime? now,
  bool registrationResolved = true,
}) => buildEnrolledAlbumView(
  albumFixtureInput(
    viewer: viewer,
    now: now,
    registrationResolved: registrationResolved,
  ),
).categoryById(id)!;

List<EnrolledAlbumSlotTap> _taps(EnrolledAlbumCategory category) => [
  for (final slot in category.slots) slot.tap,
];

void main() {
  group('Bia, inscrita no Feminino Iniciante', () {
    final view = albumFixtureView();

    test('ordem: a dela, as com vaga, a lotada, as que só acompanha', () {
      expect(view.initialCategoryId, 'fem-ini');
      expect(view.categories.map((c) => c.id), [
        'fem-ini', 'quarteto', 'rainha', 'misto', 'masc-int', 'masc-ini', //
      ]);
    });

    test('folha em três grupos', () {
      expect(
        {for (final g in view.groups) g.title: g.categoryIds},
        {
          'Você está dentro': ['fem-ini'],
          'Você pode jogar': ['quarteto', 'rainha', 'misto'],
          'Para acompanhar': ['masc-int', 'masc-ini'],
        },
      );
    });

    test('topo: torneio e prazo', () {
      expect(view.tournamentName, 'Open de Verão Areia Viva');
      expect(view.deadlineLine, 'Inscrições até 10 jan');
      expect(view.isRosterHidden, isFalse);
    });

    test('a categoria dela', () {
      final fem = view.categoryById('fem-ini')!;

      expect(fem.countLine, '9 de 12 duplas');
      expect(fem.sheetCounter, '9 de 12');
      expect(fem.spotsLine, '3 vagas livres');
      expect(fem.spotsTone, EnrolledAlbumTone.muted);
      expect(fem.railStatus, 'Sua dupla');
      expect(fem.group, EnrolledAlbumGroup.mine);
      expect(fem.unitLabel, 'Duplas');
      expect(fem.canEnter, isFalse);
      expect(fem.hasModes, isTrue);
      expect(fem.action!.kind, EnrolledAlbumActionKind.myRegistration);
      expect(fem.action!.label, 'Ver minha inscrição');
      expect(fem.action!.categoryId, 'fem-ini');
      expect(fem.blockedLine, isNull);
    });

    test('a dupla dela vem primeiro, em destaque', () {
      final mine = view.categoryById('fem-ini')!.tiles.first;

      expect(mine.isMine, isTrue);
      expect(mine.mineLabel, 'Sua dupla');
      expect(mine.openTitle, 'Sua dupla');
      expect(mine.titleLines, ['Bia Rocha', 'Lu Prado']);
      expect(mine.members.map((m) => m.name), ['Você', 'Lu Prado']);
      expect(mine.members.first.fullName, 'Bia Rocha');
      expect(mine.semanticLabel, 'Sua dupla: Bia Rocha e Lu Prado');
    });

    test('convite só na primeira vaga', () {
      final fem = view.categoryById('fem-ini')!;

      expect(fem.slots.map((s) => s.kind), [
        for (var i = 0; i < 3; i++) EnrolledAlbumSlotKind.free,
      ]);
      expect(_taps(fem), [
        EnrolledAlbumSlotTap.invite,
        EnrolledAlbumSlotTap.none,
        EnrolledAlbumSlotTap.none,
      ]);
      expect(fem.slots.map((s) => s.hint), ['Chamar uma dupla', null, null]);
      expect(fem.slots.map((s) => s.semanticLabel), [
        'Vaga livre, chamar uma dupla',
        'Vaga livre',
        'Vaga livre',
      ]);
      expect(fem.inviteMessage, contains('Feminino Iniciante'));
      expect(fem.inviteMessage, contains('Open de Verão Areia Viva'));
      expect(
        fem.inviteMessage,
        endsWith('https://atleta.nexago.com.br/torneios/t1'),
      );
    });

    test('masculinas: só acompanha, com o motivo', () {
      for (final id in ['masc-int', 'masc-ini']) {
        final category = view.categoryById(id)!;
        expect(category.group, EnrolledAlbumGroup.watching);
        expect(category.railStatus, 'Só masculina');
        expect(category.railTone, EnrolledAlbumTone.muted);
        expect(category.action, isNull);
        expect(category.blockedLine, 'Aqui só entram duplas masculinas');
        expect(category.inviteMessage, isNull);
        expect(_taps(category), everyElement(EnrolledAlbumSlotTap.none));
        expect(category.slots.map((s) => s.tap), isNotEmpty);
      }
    });

    test('quarteto e individual: palavras do tamanho da equipe', () {
      final four = view.categoryById('quarteto')!;
      final queen = view.categoryById('rainha')!;

      expect(four.countLine, '5 de 8 equipes');
      expect(four.unitLabel, 'Equipes');
      expect(four.action!.label, 'Inscrever minha equipe');
      expect(four.canEnter, isTrue);
      expect(queen.countLine, '6 de 8 atletas');
      expect(queen.unitLabel, 'Atletas');
      expect(queen.action!.label, 'Fazer minha inscrição');
      expect(queen.spotsLine, '2 vagas livres');
      expect(queen.spotsTone, EnrolledAlbumTone.warning);
      expect(queen.railTone, EnrolledAlbumTone.warning);
      expect(queen.hasModes, isFalse);
      expect(queen.people, isEmpty);
    });

    test('lotada com fila', () {
      final mixed = view.categoryById('misto')!;

      expect(mixed.countLine, '12 de 12 duplas');
      expect(mixed.spotsLine, 'Lotada, com fila');
      expect(mixed.spotsTone, EnrolledAlbumTone.warning);
      expect(mixed.railStatus, 'Lotada, com fila');
      expect(mixed.slots, isEmpty);
      expect(mixed.action!.kind, EnrolledAlbumActionKind.waitlist);
      expect(mixed.action!.label, 'Entrar na fila de espera');
      expect(mixed.canEnter, isFalse);
    });
  });

  group('Enzo, não inscrito', () {
    final view = albumFixtureView(viewer: _enzo);

    test('ordem e grupos', () {
      expect(view.initialCategoryId, 'masc-int');
      expect(
        {for (final g in view.groups) g.title: g.categoryIds},
        {
          'Você pode jogar': ['masc-int', 'quarteto', 'misto'],
          'Para acompanhar': ['fem-ini', 'rainha', 'masc-ini'],
        },
      );
    });

    test('a que ele pode entrar: ação, vagas com toque, amarelo', () {
      final men = view.categoryById('masc-int')!;

      expect(men.countLine, '14 de 16 duplas');
      expect(men.railStatus, '2 vagas livres');
      expect(men.spotsTone, EnrolledAlbumTone.warning);
      expect(men.canEnter, isTrue);
      expect(men.action!.kind, EnrolledAlbumActionKind.register);
      expect(men.action!.label, 'Inscrever minha dupla');
      expect(_taps(men), [
        EnrolledAlbumSlotTap.action,
        EnrolledAlbumSlotTap.action,
      ]);
      expect(men.slots.first.hint, 'Entrar nesta vaga');
      expect(men.slots.first.semanticLabel, 'Vaga livre, entrar nesta vaga');
      expect(men.inviteMessage, isNull);
      expect(men.tiles.any((t) => t.isMine), isFalse);
    });

    test('as que não pode, cada uma com o motivo', () {
      String statusOf(String id) => view.categoryById(id)!.railStatus;
      String? lineOf(String id) => view.categoryById(id)!.blockedLine;

      expect(statusOf('fem-ini'), 'Só feminina');
      expect(lineOf('fem-ini'), 'Aqui só entram duplas femininas');
      expect(statusOf('rainha'), 'Só feminina');
      expect(lineOf('rainha'), 'Aqui só entram mulheres');
      expect(statusOf('masc-ini'), 'Fora do seu nível');
      expect(lineOf('masc-ini'), 'Seu nível passa do teto desta categoria');
    });

    test('ninguém inscrito: um bloco alto', () {
      final empty = view.categoryById('masc-ini')!;

      expect(empty.countLine, '0 de 12 duplas');
      expect(empty.tiles, isEmpty);
      expect(empty.hasModes, isFalse);
      expect(empty.slots.single.kind, EnrolledAlbumSlotKind.empty);
      expect(empty.slots.single.title, 'Nenhuma dupla confirmada ainda');
      expect(empty.slots.single.hint, 'As 12 vagas estão livres');
      expect(empty.slots.single.tap, EnrolledAlbumSlotTap.none);
    });
  });

  group('blocos', () {
    test('equipe com nome: o nome em cima, o elenco numa frase', () {
      final tile = _of(
        'quarteto',
      ).tiles.firstWhere((t) => t.openTitle == 'Sacadas do Cerrado');

      expect(tile.titleLines, ['Sacadas do Cerrado']);
      expect(tile.rosterLines, ['Rafa Lima, Ju Paes, Davi Reis e Carol Nunes']);
      expect(
        tile.semanticLabel,
        'Sacadas do Cerrado: Rafa Lima, Ju Paes, Davi Reis e Carol Nunes',
      );
      expect(tile.profileLabel, 'Ver perfil da equipe');
      expect(tile.isExpandable, isTrue);
      expect(tile.mineLabel, isNull);
      expect(
        tile.members.first.semanticLabel,
        'Perfil de Rafa Lima, Avançado 1, Goiânia',
      );
    });

    test('dupla com nome: um atleta por linha', () {
      final tile = _of(
        'fem-ini',
      ).tiles.firstWhere((t) => t.openTitle == 'As Sacadoras');

      expect(tile.titleLines, ['As Sacadoras']);
      expect(tile.rosterLines, ['Mari Lopes', 'Fê Barros']);
    });

    test('dupla sem nome: os dois nomes; aberta, os primeiros', () {
      final tile = _of(
        'fem-ini',
      ).tiles.firstWhere((t) => t.titleLines.first == 'Carol Nunes');

      expect(tile.titleLines, ['Carol Nunes', 'Dani Farias']);
      expect(tile.rosterLines, isEmpty);
      expect(tile.openTitle, 'Carol e Dani');
      expect(tile.semanticLabel, 'Carol Nunes e Dani Farias');
      expect(tile.profileLabel, 'Ver perfil da dupla');
    });

    test('individual não abre: nível e cidade no próprio bloco', () {
      final tile = _of(
        'rainha',
      ).tiles.firstWhere((t) => t.titleLines.first == 'Nina Costa');

      expect(tile.rosterLines, ['Iniciante 1', 'Aparecida de Goiânia']);
      expect(tile.isExpandable, isFalse);
      expect(tile.profileLabel, isNull);
      expect(
        tile.semanticLabel,
        'Perfil de Nina Costa, Iniciante 1, Aparecida de Goiânia',
      );
    });

    EnrolledAlbumTile tileOf(
      List<String> athletes, {
      int teamSize = 4,
      String teamName = '',
      bool hasTeamDoc = true,
      Set<String> missing = const {},
      AlbumFixtureViewer viewer = _signedOut,
    }) => buildEnrolledAlbumView(
      albumFixtureInput(
        viewer: viewer,
        missingProfiles: missing,
        tournament: albumTournament(offers: [_offer(teamSize: teamSize)]),
        rows: [
          albumRow(
            id: 'r',
            categoryId: 'livre',
            athletes: athletes,
            teamName: teamName,
            hasTeamDoc: hasTeamDoc,
          ),
        ],
      ),
    ).categories.single.tiles.single;

    test('equipe sem nome: primeiros nomes numa frase', () {
      final tile = tileOf(['Ana Sá', 'Bel Luz', 'Cris Reis']);

      expect(tile.titleLines, ['Ana, Bel e Cris']);
      expect(tile.rosterLines, isEmpty);
      expect(tile.openTitle, 'Ana, Bel e Cris');
    });

    test('nome padrão do servidor não é nome próprio', () {
      final tile = tileOf([
        'Ana Sá',
        'Bel Luz',
        'Cris Reis',
      ], teamName: 'Ana / Bel / Cris');

      expect(tile.titleLines, ['Ana, Bel e Cris']);
      expect(tile.rosterLines, isEmpty);
    });

    test('sem equipe gravada não há perfil para abrir', () {
      final tile = tileOf(
        ['Ana Sá', 'Bel Luz'],
        teamSize: 2,
        hasTeamDoc: false,
      );

      expect(tile.teamId, isEmpty);
      expect(tile.profileLabel, isNull);
    });

    test('a equipe de quem olha mantém o nome e ganha o selo', () {
      final tile = tileOf(
        ['Enzo Vidal', 'Bel Luz', 'Cris Reis'],
        teamName: 'Os Três',
        viewer: _enzo,
      );

      expect(tile.openTitle, 'Os Três');
      expect(tile.mineLabel, 'Sua equipe');
    });

    test('atleta sem perfil carregado', () {
      final tile = tileOf(
        ['Ana Sá', 'Bel Luz'],
        teamSize: 2,
        missing: {'Bel Luz'},
      );

      expect(tile.titleLines, ['Ana Sá', 'Atleta']);
      expect(tile.members.last.levelLabel, isNull);
      expect(tile.members.last.city, isNull);
      expect(tile.members.last.semanticLabel, 'Perfil de atleta');
    });

    test('ninguém com perfil: o título não vira "Atleta e Atleta"', () {
      final tile = tileOf(
        ['Ana Sá', 'Bel Luz'],
        teamSize: 2,
        missing: {'Ana Sá', 'Bel Luz'},
      );

      expect(tile.openTitle, 'Dupla');
    });
  });

  group('perfil do atleta inscrito', () {
    TournamentEnrolledTeamMember memberOf(AppUserProfile profile) =>
        buildTournamentEnrolledTeams(
          rows: [
            (
              registrationId: 'r',
              inscription: {
                'isPaid': true,
                'categoryId': 'c',
                'participantUids': ['u'],
              },
              team: null,
            ),
          ],
          profiles: {'u': profile},
          categories: const [],
          sport: 'beachVolleyball',
        ).single.members.single;

    test('nome inteiro, nível do esporte do torneio e só a cidade', () {
      final member = memberOf(
        const AppUserProfile(
          uid: 'u',
          fullName: 'Ana Paula de Souza Lima',
          city: 'Goiânia · GO',
          level: 'open',
          levelsBySportFirestore: {
            'VOLEI_PRAIA': 'intermediario_2',
            'BEACH_TENNIS': 'iniciante_1',
          },
        ),
      );

      expect(member.name, 'Ana Paula');
      expect(member.fullName, 'Ana Paula de Souza Lima');
      expect(member.levelLabel, 'Intermediário 2');
      expect(member.city, 'Goiânia');
    });

    test('sem nível no esporte vale o global; sem nenhum, nada', () {
      expect(
        memberOf(const AppUserProfile(uid: 'u', level: 'Open')).levelLabel,
        'Open',
      );
      expect(memberOf(const AppUserProfile(uid: 'u')).levelLabel, isNull);
    });

    test('cidade com UF colada por hífen', () {
      expect(
        memberOf(const AppUserProfile(uid: 'u', city: 'Goiânia - GO')).city,
        'Goiânia',
      );
      expect(
        memberOf(const AppUserProfile(uid: 'u', city: 'Ji-Paraná')).city,
        'Ji-Paraná',
      );
    });

    test('perfil só com e-mail não expõe o e-mail', () {
      expect(
        memberOf(const AppUserProfile(uid: 'u', email: 'a@b.co')).fullName,
        isNull,
      );
    });
  });

  group('perfil privado', () {
    final view = buildEnrolledAlbumView(
      albumFixtureInput(privateProfiles: {'Nina Costa'}),
    );

    test('nível e cidade somem do elenco, das pessoas e da leitura', () {
      final people = [
        ...view.everyone,
        for (final category in view.categories) ...[
          ...category.people,
          for (final tile in category.tiles) ...tile.members,
        ],
      ].where((p) => p.uid == albumUid('Nina Costa')).toList();

      expect(people, hasLength(6));
      for (final person in people) {
        expect(person.levelLabel, isNull);
        expect(person.city, isNull);
        expect(person.name, 'Nina Costa');
        expect(person.initials, 'NC');
        expect(
          person.semanticLabel,
          ['Perfil de Nina Costa', ?person.whereLine].join(', '),
        );
      }
    });

    test('no individual o bloco fica só com o nome', () {
      final tile = view
          .categoryById('rainha')!
          .tiles
          .firstWhere((t) => t.titleLines.first == 'Nina Costa');

      expect(tile.rosterLines, isEmpty);
      expect(tile.semanticLabel, 'Perfil de Nina Costa');
    });

    test('quem é público ao lado continua com nível e cidade', () {
      final person = view.everyone.firstWhere(
        (p) => p.fullName == 'Clara Duarte',
      );

      expect(person.levelLabel, 'Iniciante 1');
      expect(person.city, 'Anápolis');
    });
  });

  group('hora de se refazer', () {
    final opensAt = albumNow.add(const Duration(days: 2));

    DateTime? refreshAt({
      DateTime? now,
      bool hasDeadline = true,
      bool enrolledTeamsVisible = true,
    }) => buildEnrolledAlbumView(
      albumFixtureInput(
        now: now,
        tournament: albumTournament(
          opensAt: opensAt,
          hasDeadline: hasDeadline,
          enrolledTeamsVisible: enrolledTeamsVisible,
        ),
      ),
    ).refreshAt;

    test('a abertura, depois o prazo, depois nada', () {
      expect(refreshAt(), opensAt);
      expect(refreshAt(now: opensAt), albumClosesAt);
      expect(refreshAt(now: _afterDeadline), isNull);
    });

    test('sem prazo declarado, nada depois da abertura', () {
      expect(refreshAt(now: opensAt, hasDeadline: false), isNull);
    });

    test('lista escondida não se refaz', () {
      expect(refreshAt(enrolledTeamsVisible: false), isNull);
    });
  });

  group('visão Atletas e todo mundo', () {
    test('quem olha primeiro, depois por nome sem acento', () {
      final people = _of('fem-ini').people;

      expect(people, hasLength(18));
      expect(people.first.name, 'Você');
      expect(people.first.isViewer, isTrue);
      expect(people.skip(1).take(4).map((p) => p.name), [
        'Aline Souto',
        'Ana Carolina',
        'Bruna Xavier',
        'Carol Nunes',
      ]);
      expect(people.every((p) => p.whereLine == null), isTrue);
    });

    test('cada um uma vez, com onde joga', () {
      final everyone = albumFixtureView().everyone;
      final names = [for (final p in everyone) p.fullName];

      expect(names.toSet(), hasLength(names.length));
      expect(everyone.first.fullName, 'Bia Rocha');
      expect(everyone.first.whereLine, 'Feminino Iniciante');
      expect(
        everyone.firstWhere((p) => p.fullName == 'Nina Costa').whereLine,
        'Em 3 categorias',
      );
      expect(
        names.indexOf('Érica Vaz'),
        inInclusiveRange(
          names.indexOf('Edu Peixoto') + 1,
          names.indexOf('Fábio Couto') - 1,
        ),
      );
    });
  });

  group('vagas', () {
    test('em confirmação não é vaga livre', () {
      final category = _single(_offer(max: 12), confirmed: 9, unpaid: 2);

      expect(category.countLine, '9 de 12 duplas');
      expect(category.spotsLine, '1 vaga livre');
      expect(category.slots.map((s) => s.kind), [
        EnrolledAlbumSlotKind.free,
        EnrolledAlbumSlotKind.reserved,
      ]);
      expect(category.slots.last.title, '2 vagas em confirmação');
      expect(category.slots.last.hint, 'Aguardando pagamento ou parceiro');
      expect(category.slots.last.tap, EnrolledAlbumSlotTap.none);
    });

    test('uma só em confirmação, e ela lota a categoria', () {
      final category = _single(_offer(max: 3), confirmed: 2, unpaid: 1);

      expect(category.spotsLine, 'Lotada, com fila');
      expect(category.slots.single.title, '1 vaga em confirmação');
    });

    test('mais de quatro viram um bloco só', () {
      final category = _single(_offer(max: 8), confirmed: 1);

      expect(category.slots.single.kind, EnrolledAlbumSlotKind.freeBundle);
      expect(category.slots.single.title, '7 vagas livres');
      expect(category.slots.single.tap, EnrolledAlbumSlotTap.action);
    });

    test('exatamente quatro continuam separadas', () {
      expect(_single(_offer(max: 5), confirmed: 1).slots, hasLength(4));
    });

    test('ninguém confirmado, mas com vaga reservada', () {
      final category = _single(_offer(max: 12), unpaid: 2);

      expect(category.slots.map((s) => s.kind), [
        EnrolledAlbumSlotKind.empty,
        EnrolledAlbumSlotKind.reserved,
      ]);
      expect(category.slots.first.hint, '10 vagas livres');
      expect(category.slots.first.tap, EnrolledAlbumSlotTap.action);
    });

    test('capacidade indefinida: sem linha e sem blocos de vaga', () {
      final category = _single(_offer(max: 0), confirmed: 9);

      expect(category.countLine, '9 duplas');
      expect(category.sheetCounter, '9');
      expect(category.spotsLine, isNull);
      expect(category.slots, isEmpty);
      expect(category.railStatus, '9 duplas');
      expect(category.action!.kind, EnrolledAlbumActionKind.register);
    });

    test('sem capacidade e sem ninguém ainda há o que mostrar', () {
      final slot = _single(_offer(max: 0)).slots.single;

      expect(slot.kind, EnrolledAlbumSlotKind.empty);
      expect(slot.hint, isNull);
    });

    test('sem a contagem viva não se afirma vaga', () {
      final category = _single(
        _offer(max: 12),
        confirmed: 9,
        countsResolved: false,
      );

      expect(category.countLine, '9 de 12 duplas');
      expect(category.spotsLine, isNull);
      expect(category.slots, isEmpty);
    });

    test('lotada sem fila', () {
      final category = _single(_offer(max: 2, waitlist: false), confirmed: 2);

      expect(category.spotsLine, 'Lotada');
      expect(category.group, EnrolledAlbumGroup.watching);
      expect(category.action, isNull);
      expect(category.blockedLine, 'Lotada, sem fila de espera');
    });

    test('organizador passou do limite: nada de vaga negativa', () {
      final category = _single(_offer(max: 2), confirmed: 3);

      expect(category.countLine, '3 de 2 duplas');
      expect(category.spotsLine, 'Lotada, com fila');
      expect(category.slots, isEmpty);
    });

    test('convite por tamanho e gênero', () {
      String? hintOf(int? teamSize, String gender) => _single(
        _offer(max: 2, teamSize: teamSize, gender: gender),
        confirmed: 1,
        isMine: true,
      ).slots.first.hint;

      expect(hintOf(null, ''), 'Chamar uma dupla');
      expect(hintOf(4, 'mixed'), 'Chamar uma equipe');
      expect(hintOf(1, 'male'), 'Chamar um atleta');
      expect(hintOf(1, 'female'), 'Chamar uma atleta');
      expect(hintOf(1, 'mixed'), 'Chamar alguém');
    });

    test('vaga liberada pelo organizador fura a lotação', () {
      final category = _single(
        _offer(max: 2, waitlist: false),
        confirmed: 2,
        spotPasses: {'livre'},
      );

      expect(category.action!.kind, EnrolledAlbumActionKind.register);
      expect(category.railStatus, 'Vaga liberada para você');
      expect(category.canEnter, isTrue);
    });
  });

  group('situação de quem olha', () {
    EnrolledAlbumView viewWith({
      bool isPaid = true,
      bool partnerPending = false,
      bool waitlist = false,
      DateTime? now,
      bool registrationResolved = true,
    }) => buildEnrolledAlbumView(
      albumFixtureInput(
        viewer: _enzo,
        now: now,
        registrationResolved: registrationResolved,
        rows: [
          ...albumRows,
          albumRow(
            id: 'mine',
            categoryId: 'masc-int',
            athletes: ['Enzo Vidal'],
            isPaid: isPaid,
            partnerPending: partnerPending,
            waitlist: waitlist,
          ),
        ],
      ),
    );

    test('inscrição incompleta: continuar, sem convite', () {
      for (final view in [
        viewWith(partnerPending: true),
        viewWith(isPaid: false),
      ]) {
        final men = view.categoryById('masc-int')!;
        expect(men.group, EnrolledAlbumGroup.mine);
        expect(men.railStatus, 'Inscrição incompleta');
        expect(men.railTone, EnrolledAlbumTone.warning);
        expect(men.action!.kind, EnrolledAlbumActionKind.continueRegistration);
        expect(men.action!.label, 'Continuar inscrição');
        expect(men.tiles.any((t) => t.isMine), isFalse);
        expect(_taps(men), everyElement(EnrolledAlbumSlotTap.none));
        expect(men.inviteMessage, isNull);
      }
    });

    test('incompleta vence o prazo, como no detalhe do torneio', () {
      final men = viewWith(
        isPaid: false,
        now: _afterDeadline,
      ).categoryById('masc-int')!;

      expect(men.action!.kind, EnrolledAlbumActionKind.continueRegistration);
    });

    test('na fila de espera', () {
      final men = viewWith(
        isPaid: false,
        waitlist: true,
      ).categoryById('masc-int')!;

      expect(men.group, EnrolledAlbumGroup.mine);
      expect(men.railStatus, 'Na fila de espera');
      expect(men.action!.kind, EnrolledAlbumActionKind.myRegistration);
    });

    test('nada é oferecido enquanto a inscrição não resolve', () {
      final men = _of('masc-int', viewer: _enzo, registrationResolved: false);

      expect(men.action, isNull);
      expect(men.blockedLine, isNull);
      expect(men.canEnter, isFalse);
      expect(_taps(men), everyElement(EnrolledAlbumSlotTap.none));
    });

    test('mas a dupla confirmada já é reconhecida pelo elenco', () {
      final fem = _of('fem-ini', registrationResolved: false);

      expect(fem.tiles.first.isMine, isTrue);
      expect(fem.action!.kind, EnrolledAlbumActionKind.myRegistration);
    });

    test('deslogado: ninguém bloqueado por perfil, ninguém é "Você"', () {
      final view = albumFixtureView(viewer: _signedOut);

      expect(view.categories.map((c) => c.id), [
        'fem-ini', 'masc-int', 'quarteto', 'rainha', 'masc-ini', 'misto', //
      ]);
      expect(view.groups.map((g) => g.title), ['Você pode jogar']);
      expect(view.everyone.any((p) => p.isViewer), isFalse);
      expect(
        view.categories.expand((c) => c.tiles).any((t) => t.isMine),
        isFalse,
      );
      expect(view.categories.any((c) => c.canEnter), isFalse);
      expect(view.categories.first.action!.label, 'Inscrever minha dupla');
    });

    test('perfil carregando não bloqueia', () {
      final view = buildEnrolledAlbumView(
        albumFixtureInput(viewer: _enzo, profileResolved: false),
      );

      expect(view.categoryById('fem-ini')!.railStatus, '3 vagas livres');
    });

    test('nível mínimo e idade', () {
      final level = _single(_offer(minLevel: 'Avançado 1'));
      final age = _single(_offer(ageMode: 'max', ageMax: 18));

      expect(level.railStatus, 'Pede nível mínimo');
      expect(level.blockedLine, 'O nível mínimo desta categoria passa do seu');
      expect(age.railStatus, 'Falta seu nascimento');
      expect(age.blockedLine, 'Informe seu nascimento no perfil');
    });
  });

  group('fora do prazo', () {
    test('prazo vencido: sem ação e sem blocos de vaga', () {
      final view = buildEnrolledAlbumView(
        albumFixtureInput(viewer: _enzo, now: _afterDeadline),
      );
      final men = view.categoryById('masc-int')!;

      expect(view.deadlineLine, 'Inscrições encerradas');
      expect(view.categories.first.id, 'fem-ini');
      expect(men.action, isNull);
      expect(men.blockedLine, 'Inscrições encerradas');
      expect(men.group, EnrolledAlbumGroup.watching);
      expect(men.countLine, '14 de 16 duplas');
      for (final category in view.categories) {
        expect(category.spotsLine, isNull);
        expect(
          category.slots.where((s) => s.kind != EnrolledAlbumSlotKind.empty),
          isEmpty,
        );
      }
      final empty = view.categoryById('masc-ini')!.slots.single;
      expect(empty.title, 'Nenhuma dupla confirmada');
      expect(empty.hint, isNull);
    });

    test('quem já está dentro não convida depois do prazo', () {
      final fem = _of('fem-ini', now: _afterDeadline);

      expect(fem.slots, isEmpty);
      expect(fem.spotsLine, isNull);
      expect(fem.countLine, '9 de 12 duplas');
      expect(fem.inviteMessage, isNull);
      expect(fem.action!.kind, EnrolledAlbumActionKind.myRegistration);
    });

    test('sem prazo, sem linha', () {
      final view = buildEnrolledAlbumView(
        albumFixtureInput(tournament: albumTournament(hasDeadline: false)),
      );

      expect(view.deadlineLine, isNull);
    });

    test('o dia do prazo é o de São Paulo', () {
      final view = buildEnrolledAlbumView(
        albumFixtureInput(
          tournament: albumTournament(
            closesAt: DateTime.utc(2027, 3, 6, 2, 59),
          ),
        ),
      );

      expect(view.deadlineLine, 'Inscrições até 5 mar');
    });

    test('só a categoria fechada', () {
      final category = _single(_offer(closed: true), confirmed: 1, unpaid: 2);

      expect(category.countLine, '1 de 12 duplas');
      expect(category.spotsLine, isNull);
      expect(category.slots, isEmpty);

      expect(category.railStatus, 'Encerrada');
      expect(category.blockedLine, 'Inscrições encerradas');
    });

    final eventDay = nexagoEventDateTime(
      year: 2027,
      month: 1,
      day: 16,
      hour: 9,
    );

    EnrolledAlbumView viewIn(
      TournamentListingStatus status,
      String raw, {
      AlbumFixtureViewer viewer = _enzo,
      DateTime? now,
      DateTime? opensAt,
      DateTime? closesAt,
    }) => buildEnrolledAlbumView(
      albumFixtureInput(
        viewer: viewer,
        now: now,
        tournament: albumTournament(
          status: status,
          raw: raw,
          opensAt: opensAt,
          closesAt: closesAt,
        ),
      ),
    );

    test('torneio encerrado, cancelado ou em andamento', () {
      for (final (status, raw, line) in [
        (TournamentListingStatus.completed, 'completed', 'Torneio encerrado'),
        (TournamentListingStatus.ended, 'cancelled', 'Torneio cancelado'),
        (TournamentListingStatus.live, 'live', 'O torneio já começou'),
      ]) {
        final view = viewIn(status, raw);
        final men = view.categoryById('masc-int')!;
        expect(view.deadlineLine, 'Inscrições encerradas');
        expect(men.action, isNull);
        expect(men.blockedLine, line);
        expect(men.countLine, '14 de 16 duplas');
        expect(men.spotsLine, isNull);
        expect(men.slots, isEmpty);
      }
    });

    test('no dia do evento, "programado" é torneio que já começou', () {
      final men = viewIn(
        TournamentListingStatus.scheduled,
        'scheduled',
        now: eventDay,
        closesAt: eventDay.add(const Duration(hours: 5)),
      ).categoryById('masc-int')!;

      expect(men.blockedLine, 'O torneio já começou');
      expect(men.slots, isEmpty);
    });

    test('durante o evento com inscrição aberta oferece a ação, como o '
        'Pôster', () {
      EnrolledAlbumView during(AlbumFixtureViewer viewer) => viewIn(
        TournamentListingStatus.open,
        'open',
        viewer: viewer,
        now: eventDay,
        closesAt: eventDay.add(const Duration(hours: 5)),
      );
      final view = during(_enzo);
      final men = view.categoryById('masc-int')!;
      final fem = during(_bia).categoryById('fem-ini')!;

      expect(view.deadlineLine, 'Inscrições até 16 jan');
      expect(men.action!.kind, EnrolledAlbumActionKind.register);
      expect(men.blockedLine, isNull);
      expect(men.spotsLine, '2 vagas livres');
      expect(_taps(men), everyElement(EnrolledAlbumSlotTap.action));
      expect(fem.slots.first.tap, EnrolledAlbumSlotTap.invite);
    });

    test('durante o evento com o prazo vencido', () {
      final men = viewIn(
        TournamentListingStatus.open,
        'open',
        now: eventDay,
      ).categoryById('masc-int')!;

      expect(men.action, isNull);
      expect(men.blockedLine, 'Inscrições encerradas');
      expect(men.slots, isEmpty);
    });

    test('inscrições ainda por abrir: as vagas aparecem, sem toque', () {
      final men = viewIn(
        TournamentListingStatus.open,
        'open',
        opensAt: DateTime(2027, 1, 5, 12),
      ).categoryById('masc-int')!;

      expect(men.action, isNull);
      expect(men.blockedLine, 'Inscrições abrem em 05/01 às 12:00');
      expect(men.railStatus, 'Em breve');
      expect(men.spotsLine, '2 vagas livres');
      expect(_taps(men), [
        EnrolledAlbumSlotTap.none,
        EnrolledAlbumSlotTap.none,
      ]);
    });
  });

  group('categoria que não casa por id', () {
    test('legado: a inscrição guarda o nome da categoria', () {
      final view = buildEnrolledAlbumView(
        albumFixtureInput(
          rows: [
            albumRow(
              id: 'a',
              categoryId: 'Feminino Iniciante',
              athletes: ['Bia Rocha', 'Lu Prado'],
            ),
            albumRow(
              id: 'b',
              categoryId: 'feminino iniciante',
              athletes: ['Ana Sá', 'Bel Luz'],
            ),
          ],
        ),
      );

      expect(view.categories, hasLength(albumOffers.length));
      expect(view.initialCategoryId, 'fem-ini');
      expect(view.categoryById('fem-ini')!.tiles, hasLength(2));
      expect(view.everyone.first.whereLine, 'Feminino Iniciante');
    });

    test('legado: parte pelo id e parte pelo nome lota a categoria', () {
      final offer = _offer(max: 4);
      final category = buildEnrolledAlbumView(
        albumFixtureInput(
          viewer: _enzo,
          tournament: albumTournament(offers: [offer]),
          rows: [
            albumRow(id: 'a', categoryId: offer.id, athletes: ['Ana', 'Bel']),
            albumRow(id: 'b', categoryId: offer.name, athletes: ['Cris', 'Du']),
            ...albumUnpaidRows(offer.name, 2),
          ],
        ),
      ).categories.single;

      expect(category.countLine, '2 de 4 duplas');
      expect(category.spotsLine, 'Lotada, com fila');
      expect(category.slots.single.title, '2 vagas em confirmação');
    });

    test('ofertas com o mesmo id: ids únicos na tela, o real na ação', () {
      final view = buildEnrolledAlbumView(
        albumFixtureInput(
          viewer: _enzo,
          tournament: albumTournament(
            offers: [
              _offer(id: 'Categoria', name: 'Categoria', max: 4),
              _offer(id: 'Categoria', name: 'Categoria', max: 8),
              _offer(id: 'Categoria', name: 'Categoria', gender: 'female'),
              _offer(id: 'Categoria#2', name: 'Outra'),
            ],
          ),
          rows: [
            albumRow(
              id: 'a',
              categoryId: 'Categoria',
              athletes: ['Ana Sá', 'Bel Luz'],
            ),
          ],
        ),
      );
      final first = view.categoryById('Categoria')!;
      final second = view.categoryById('Categoria#3')!;
      final third = view.categoryById('Categoria#4')!;

      expect(view.categories.map((c) => c.id).toSet(), hasLength(4));
      expect(view.categoryById('Categoria#2')!.name, 'Outra');
      expect(
        view.groups.expand((g) => g.categoryIds).toSet(),
        view.categories.map((c) => c.id).toSet(),
      );
      expect(first.tiles, hasLength(1));
      expect(first.countLine, '1 de 4 duplas');
      expect(first.spotsLine, '3 vagas livres');
      // De quem é cada inscrição não dá para saber: a repetida não afirma vaga.
      expect(second.countLine, '0 de 8 duplas');
      expect(second.spotsLine, isNull);
      expect(second.slots.single.kind, EnrolledAlbumSlotKind.empty);
      expect(second.action!.categoryId, 'Categoria');
      // Cada uma com a própria regra, e não a da xará.
      expect(third.railStatus, 'Só feminina');
      expect(third.action, isNull);
    });

    test('órfã: só leitura, no fim, com o nome que veio', () {
      final view = buildEnrolledAlbumView(
        albumFixtureInput(
          viewer: _enzo,
          rows: [
            ...albumRows,
            albumRow(
              id: 'x',
              categoryId: 'Trio Antigo',
              athletes: ['Ana Sá', 'Bel Luz', 'Cris Reis'],
            ),
          ],
        ),
      );
      final orphan = view.categories.last;

      expect(orphan.name, 'Trio Antigo');
      expect(orphan.teamSize, 3);
      expect(orphan.countLine, '1 equipe');
      expect(orphan.group, EnrolledAlbumGroup.watching);
      expect(orphan.action, isNull);
      expect(orphan.slots, isEmpty);
      expect(orphan.spotsLine, isNull);
    });

    test('torneio sem categorias cadastradas mostra quem está inscrito', () {
      final view = buildEnrolledAlbumView(
        albumFixtureInput(tournament: albumTournament(offers: const [])),
      );

      expect(view.categories, hasLength(5));
      expect(view.initialCategoryId, 'fem-ini');
      expect(view.categories.first.railStatus, 'Sua dupla');
      expect(
        view.categories.first.action!.kind,
        EnrolledAlbumActionKind.myRegistration,
      );
    });

    test('torneio sem categoria e sem ninguém', () {
      final view = buildEnrolledAlbumView(
        albumFixtureInput(
          tournament: albumTournament(offers: const []),
          rows: const [],
        ),
      );

      expect(view.categories, isEmpty);
      expect(view.initialCategoryId, isEmpty);
    });
  });

  test('lista escondida pelo organizador: nenhum nome sai daqui', () {
    final view = buildEnrolledAlbumView(
      albumFixtureInput(
        tournament: albumTournament(enrolledTeamsVisible: false),
      ),
    );

    expect(view.isRosterHidden, isTrue);
    expect(view.categories, isEmpty);
    expect(view.everyone, isEmpty);
    expect(view.groups, isEmpty);
    expect(view.deadlineLine, 'Inscrições até 10 jan');
  });
}
