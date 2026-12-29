import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile.dart';
import 'package:nexago_app/features/tournaments/domain/registration_spot/registration_spot.dart';
import 'package:nexago_app/features/tournaments/domain/registration_spot/registration_spot_athlete.dart';
import 'package:nexago_app/features/tournaments/domain/registration_spot/registration_spot_deadline.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_partner_invite.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_registration_logic.dart';

final _now = DateTime(2026, 12, 29, 11, 40);

TournamentCategoryOffer _category({
  int? teamSize,
  double entryFee = 180,
  String level = '',
  int maxTeams = 16,
  int spotsLeft = 5,
}) => TournamentCategoryOffer(
  id: 'c1',
  name: 'Dupla Feminina Intermediário',
  entryFee: entryFee,
  teamSize: teamSize,
  level: level,
  maxTeams: maxTeams,
  spotsLeft: spotsLeft,
);

TournamentPartnerInvite _invite({
  String name = 'Carol Duarte',
  bool isTeam = false,
  bool hasCreatedAt = true,
}) => TournamentPartnerInvite(
  id: 'i1',
  tournamentId: 't1',
  categoryId: 'c1',
  inviterUid: 'carol',
  inviterName: name,
  inviteeUid: 'bia',
  inviteeName: 'Bia',
  status: 'pending',
  createdAt: DateTime(2026, 12, 29, 9),
  expiresAt: DateTime(2026, 12, 31, 9),
  hasCreatedAt: hasCreatedAt,
  isTeamInvite: isTeam,
);

const _bia = RegistrationSpotAthlete(
  name: 'Bia',
  initials: 'BM',
  levelLabel: 'Intermediário 1',
  fitsCategory: true,
);

RegistrationSpot _spot(
  TournamentCategoryOffer category, {
  TournamentPartnerInvite? invite,
  RegistrationSpotAthlete athlete = _bia,
}) => buildRegistrationSpot(
  category: category,
  athlete: athlete,
  now: _now,
  invite: invite,
);

void main() {
  group('lugares', () {
    test('dupla: o atleta sentado e um lugar aberto', () {
      final spot = _spot(_category());

      expect(spot.size, 2);
      expect(spot.seated.name, 'Bia');
      expect(spot.seated.initials, 'BM');
      expect(spot.seated.note, 'Nível Intermediário 1');
      expect(spot.seated.isMatch, isTrue);
      expect(spot.opening?.count, 1);
      expect(spot.opening?.title, 'Lugar aberto');
      expect(spot.opening?.note, 'O nível precisa caber');
      expect(spot.opening?.occupant, isNull);
    });

    test('equipe de 4: três lugares abertos', () {
      final spot = _spot(_category(teamSize: 4, entryFee: 320));

      expect(spot.size, 4);
      expect(spot.opening?.count, 3);
      expect(spot.opening?.title, '3 lugares abertos');
    });

    test('individual: um lugar só, já ocupado', () {
      final spot = _spot(_category(teamSize: 1, entryFee: 90));

      expect(spot.size, 1);
      expect(spot.opening, isNull);
      expect(spot.seated.note, 'Nível Intermediário 1 cabe na categoria');
    });

    test('convite: quem convidou sentado, o lugar do atleta aceso', () {
      final spot = _spot(_category(), invite: _invite());

      expect(spot.seated.name, 'Carol Duarte');
      expect(spot.seated.initials, 'CD');
      expect(spot.seated.note, 'convidou hoje, 09h00');
      expect(spot.seated.isMatch, isFalse);
      expect(spot.opening?.count, 1);
      expect(spot.opening?.title, 'Seu lugar');
      expect(spot.opening?.occupant?.initials, 'BM');
      expect(spot.opening?.note, 'Nível Intermediário 1');
      expect(spot.opening?.isMatch, isTrue);
    });

    test('convite de equipe não abre lugares que ele desconhece', () {
      final spot = _spot(
        _category(teamSize: 4, entryFee: 320),
        invite: _invite(isTeam: true),
      );

      expect(spot.opening?.count, 1);
      expect(spot.opening?.title, 'Seu lugar');
    });

    test('convite sem nome nem data de envio', () {
      final spot = _spot(
        _category(),
        invite: _invite(name: ' ', hasCreatedAt: false),
      );

      expect(spot.seated.name, 'Quem convidou');
      expect(spot.seated.note, 'convidou você');
      expect(spot.price.otherLabel, 'A OUTRA METADE');
    });

    test('nível que não cabe aparece sem a marca de confirmado', () {
      const tooStrong = RegistrationSpotAthlete(
        name: 'Bia',
        initials: 'BM',
        levelLabel: 'Open',
        fitsCategory: false,
      );

      final pair = _spot(_category(), athlete: tooStrong);
      final solo = _spot(_category(teamSize: 1), athlete: tooStrong);

      expect(pair.seated.isMatch, isFalse);
      expect(pair.seated.note, 'Nível Open');
      expect(solo.seated.note, 'Nível Open');
      expect(solo.seated.isMatch, isFalse);
    });

    test('sem perfil a linha do nível some', () {
      final spot = _spot(_category(), athlete: RegistrationSpotAthlete.unknown);

      expect(spot.seated.name, 'Você');
      expect(spot.seated.note, isNull);
      expect(spot.seated.isMatch, isFalse);
    });
  });

  group('dinheiro', () {
    test('dupla: metade para cada lado e o total', () {
      final price = _spot(_category()).price;

      expect(price.share, formatRegistrationMoney(90));
      expect(price.total, formatRegistrationMoney(180));
      expect(price.totalName, 'Inscrição da dupla');
      expect(price.otherLabel, 'A OUTRA METADE');
      expect(price.otherValue, formatRegistrationMoney(90));
      expect(price.isSplit, isTrue);
      expect(price.wholeNote, 'a outra metade\nvocês acertam direto');
    });

    test('equipe: a parte de cada um e o resto do elenco', () {
      final price = _spot(_category(teamSize: 4, entryFee: 320)).price;

      expect(price.share, formatRegistrationMoney(80));
      expect(price.totalName, 'Inscrição da equipe');
      expect(price.otherLabel, 'RESTO DO ELENCO');
      expect(price.otherValue, '3 × ${formatRegistrationMoney(80)}');
      expect(price.wholeNote, 'o restante vocês\nacertam direto');
      expect(price.splitAction, 'Ver dividido');
    });

    test('individual: o preço inteiro, sem divisão', () {
      final price = _spot(_category(teamSize: 1, entryFee: 90)).price;

      expect(price.share, formatRegistrationMoney(90));
      expect(price.isSplit, isFalse);
      expect(price.otherValue, isNull);
    });

    test('convite: o outro lado tem nome', () {
      final price = _spot(_category(), invite: _invite()).price;

      expect(price.otherLabel, 'CAROL PAGA');
    });
  });

  group('vagas', () {
    test('livres e total', () {
      expect(_spot(_category()).spotsLabel, '5 de 16 vagas livres');
    });

    test('categoria sem limite não mostra vagas', () {
      final spot = _spot(_category(maxTeams: 0, spotsLeft: 0));
      expect(spot.spotsLabel, isNull);
    });

    test('categoria cheia', () {
      expect(_spot(_category(spotsLeft: 0)).spotsLabel, 'Sem vagas livres');
    });

    test('a contagem real de inscritos vence o número do documento', () {
      final spot = buildRegistrationSpot(
        category: _category(),
        athlete: _bia,
        now: _now,
        inscriptionCount: 14,
      );
      expect(spot.spotsLabel, '2 de 16 vagas livres');
    });
  });

  group('prazo', () {
    final closesAt = DateTime(2027, 1, 13, 23, 59);

    test('dias de calendário até o fim das inscrições', () {
      final deadline = registrationSpotDeadline(closesAt: closesAt, now: _now);

      expect(deadline?.eyebrow, 'FALTAM');
      expect(deadline?.highlight, '15 dias');
      expect(deadline?.title, 'Inscrições até qua, 13 jan · 23h59');
      expect(deadline?.note, 'Depois desse prazo a chave é sorteada');
    });

    test('véspera: falta 1 dia, mesmo com menos de 24 horas', () {
      final deadline = registrationSpotDeadline(
        closesAt: DateTime(2026, 12, 30, 8),
        now: _now,
      );

      expect(deadline?.eyebrow, 'FALTA');
      expect(deadline?.highlight, '1 dia');
    });

    test('último dia: hoje', () {
      final deadline = registrationSpotDeadline(
        closesAt: DateTime(2026, 12, 29, 23, 59),
        now: _now,
      );

      expect(deadline?.highlight, 'hoje');
    });

    test('prazo vencido: a data fica, a contagem não', () {
      final deadline = registrationSpotDeadline(
        closesAt: DateTime(2026, 12, 29, 11),
        now: _now,
      );

      expect(deadline?.highlight, isNull);
      expect(deadline?.eyebrow, isNull);
      expect(deadline?.title, startsWith('Inscrições até'));
    });

    test('sem prazo não há faixa', () {
      expect(registrationSpotDeadline(closesAt: null, now: _now), isNull);
    });

    test('convite: o destaque é a validade dele', () {
      final deadline = registrationSpotDeadline(
        closesAt: closesAt,
        now: _now,
        inviteExpiresAt: DateTime(2026, 12, 31, 9),
      );

      expect(deadline?.eyebrow, 'CONVITE ATÉ');
      expect(deadline?.highlight, '31 dez');
      expect(deadline?.title, 'Responda até qui, 31 dez · 09h00');
      expect(
        deadline?.note,
        'Inscrições até qua, 13 jan · 23h59. Depois a chave é sorteada',
      );
    });

    test('convite que vence hoje, sem prazo de inscrição', () {
      final deadline = registrationSpotDeadline(
        closesAt: null,
        now: _now,
        inviteExpiresAt: DateTime(2026, 12, 29, 20),
      );

      expect(deadline?.highlight, 'hoje');
      expect(deadline?.note, isNull);
    });
  });

  test('quando o convite foi enviado', () {
    expect(inviteSentLabel(DateTime(2026, 12, 29, 9), _now), 'hoje, 09h00');
    expect(
      inviteSentLabel(DateTime(2026, 12, 28, 21, 5), _now),
      'ontem, 21h05',
    );
    expect(inviteSentLabel(DateTime(2026, 12, 20, 7), _now), '20 dez, 07h00');
  });

  group('quem é o atleta', () {
    AthleteProfile profile({
      String name = 'Bia Martins',
      String? nickname = 'Bia',
      String level = 'Intermediário',
      Map<String, String> levels = const {},
      String? photo,
    }) => AthleteProfile(
      id: 'bia',
      name: name,
      nickname: nickname,
      sport: '',
      level: level,
      city: '',
      levelsBySportFirestore: levels,
      avatarUrl: photo,
    );

    RegistrationSpotAthlete athlete(
      AthleteProfile? of, {
      String level = 'Intermediário',
    }) => RegistrationSpotAthlete.of(
      of,
      category: _category(level: level),
      tournamentSport: 'beachVolleyball',
    );

    test('apelido, iniciais do nome inteiro, nível e foto', () {
      final bia = athlete(profile(photo: 'https://fotos.test/bia.webp'));

      expect(bia.name, 'Bia');
      expect(bia.initials, 'BM');
      expect(bia.levelLabel, 'Intermediário 1');
      expect(bia.fitsCategory, isTrue);
      expect(bia.photoUrl, 'https://fotos.test/bia.webp');
    });

    test('sem apelido: primeiro nome e a inicial do sobrenome', () {
      expect(athlete(profile(nickname: null)).name, 'Bia M.');
    });

    test('nível acima do teto da categoria não cabe', () {
      final bia = athlete(profile(level: 'Open'));

      expect(bia.levelLabel, 'Open');
      expect(bia.fitsCategory, isFalse);
    });

    test('sem nível declarado não há linha de nível', () {
      expect(athlete(profile(level: '')).levelLabel, isNull);
    });

    test('sem perfil: neutro', () {
      final nobody = athlete(null);

      expect(nobody.name, 'Você');
      expect(nobody.initials, 'AT');
      expect(nobody.levelLabel, isNull);
      expect(nobody.photoUrl, isNull);
    });
  });
}
