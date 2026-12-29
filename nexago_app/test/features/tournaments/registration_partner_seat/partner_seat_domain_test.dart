import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/profiles/app_user_profile.dart';
import 'package:nexago_app/features/tournaments/domain/registration_partner_seat/partner_seat_copy.dart';
import 'package:nexago_app/features/tournaments/domain/registration_partner_seat/partner_seat_person.dart';
import 'package:nexago_app/features/tournaments/domain/registration_partner_seat/partner_seat_spot.dart';
import 'package:nexago_app/features/tournaments/domain/registration_spot/registration_spot_athlete.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_team_roster_logic.dart';

import 'partner_seat_test_support.dart';

const _bia = RegistrationSpotAthlete(name: 'Bia', initials: 'BM');

PartnerSeatPerson _person(AppUserProfile profile, {String? gender}) =>
    PartnerSeatPerson.of(
      profile,
      tournamentSport: 'beachVolleyball',
      requiredGender: gender,
    );

void main() {
  group('PartnerSeatPerson', () {
    test('mostra apelido, nome completo e cidade, nunca o e-mail', () {
      final mari = _person(seatMari);

      expect(mari.name, 'Mari Costa');
      expect(mari.firstName, 'Mari');
      expect(mari.initials, 'MC');
      expect(mari.levelLabel, 'Intermediário 1');
      expect(mari.details, 'Marina Costa Ribeiro · Florianópolis, SC');
      expect(mari.details, isNot(contains('@')));
    });

    test('nome igual ao apelido não repete na segunda linha', () {
      expect(_person(seatLuana).details, isNull);
    });

    test('avisa a falta de gênero só quando a categoria pede um', () {
      final maria = seatProfile('m', 'Maria', 'Maria Nunes', gender: null);

      expect(
        _person(maria, gender: 'FEMININO').pendencyLabel,
        'Sem gênero no perfil',
      );
      expect(_person(maria).pendencyLabel, isNull);
      expect(_person(seatMari, gender: 'FEMININO').pendencyLabel, isNull);
    });

    test('perfil fechado não mostra cidade nem nível', () {
      final closed = _person(
        const AppUserProfile(
          uid: 'x',
          nickname: 'Tati',
          fullName: 'Tatiana Alves',
          city: 'Itajaí',
          state: 'SC',
          level: 'Intermediário 1',
          isProfilePrivate: true,
        ),
      );

      expect(closed.details, 'Tatiana Alves');
      expect(closed.levelLabel, isNull);
    });
  });

  group('PartnerSeatSpot da dupla', () {
    final spot = PartnerSeatSpot.pair(category: seatPair, athlete: _bia);

    test('tem a atleta e um lugar aberto, com a parte de cada uma', () {
      expect(spot.seats().map((seat) => seat.kind), [
        PartnerSeatKind.taken,
        PartnerSeatKind.open,
      ]);
      expect(spot.shareLabel, 'R\$\u00A090,00');
      expect(spot.totalLabel, 'R\$\u00A0180,00');
    });

    test('a escolhida senta no lugar aberto', () {
      final seats = spot.seats(chosen: _person(seatMari));

      expect(seats, hasLength(2));
      expect(seats.last.kind, PartnerSeatKind.chosen);
      expect(seats.last.name, 'Mari Costa');
      expect(seats.last.note, isNull);
    });

    test('com o convite enviado a nota diz que ele está a caminho', () {
      final seats = spot.seats(chosen: _person(seatMari), isSent: true);

      expect(seats.last.kind, PartnerSeatKind.sent);
      expect(seats.last.note, 'Convite a caminho');
    });

    test('categoria gratuita não tem valor nenhum', () {
      final free = PartnerSeatSpot.pair(
        category: const TournamentCategoryOffer(
          id: 'c',
          name: 'Dupla',
          entryFee: 0,
        ),
        athlete: _bia,
      );

      expect(free.shareLabel, isNull);
      expect(free.totalLabel, isNull);
    });

    test('vaga paga por inteiro não cobra parte de ninguém', () {
      final paid = PartnerSeatSpot.pair(
        category: seatPair,
        athlete: _bia,
        isPaid: true,
      );

      expect(paid.shareLabel, isNull);
    });
  });

  group('PartnerSeatSpot da equipe', () {
    PartnerSeatSpot team({Map<String, String?> genders = const {}}) =>
        PartnerSeatSpot.team(
          category: seatTeam,
          teamName: 'Areia Braba',
          athlete: _bia,
          members: const [
            TournamentRosterMember(
              uid: 'bia',
              name: 'Bia Martins',
              isCaptain: true,
              isMe: true,
            ),
            TournamentRosterMember(
              uid: 'carol',
              name: 'Carol Duarte',
              isCaptain: false,
              isMe: false,
            ),
          ],
          genderByUid: genders,
          pendingNames: const ['Ju Tavares'],
          openCount: 1,
        );

    test('mostra elenco, pendentes e lugares, nessa ordem', () {
      expect(
        [for (final seat in team().seats()) (seat.name, seat.note)],
        [
          ('Bia', 'Capitão'),
          ('Carol', 'No elenco'),
          ('Ju', 'Pendente'),
          ('Aberto', '1 vaga'),
        ],
      );
      expect(team().rosterLabel, 'Elenco 2/4');
      expect(team().shareLabel, 'R\$\u00A080,00');
    });

    test('a capitã concorda com o gênero do perfil', () {
      final seats = team(genders: {'bia': 'Feminino'}).seats();

      expect(seats.first.note, 'Capitã');
      expect(captainLabel('Masculino'), 'Capitão');
      expect(captainLabel(null), 'Capitão');
    });

    test('a escolhida ocupa o primeiro lugar aberto', () {
      final spot = team();
      final seats = spot.seats(chosen: _person(seatMari));

      expect(seats, hasLength(4));
      expect(seats[spot.targetIndex].name, 'Mari');
    });
  });

  group('PartnerSeatCopy', () {
    PartnerSeatCopy copy({
      bool isTeam = false,
      PartnerSeatReservation reservation = PartnerSeatReservation.none,
      bool hasFee = true,
      bool hasPendingInvite = false,
      int size = 2,
    }) => PartnerSeatCopy(
      isTeam: isTeam,
      reservation: reservation,
      hasFee: hasFee,
      hasPendingInvite: hasPendingInvite,
      size: size,
    );

    test('o botão convida pelo primeiro nome e muda depois de falhar', () {
      expect(copy().inviteLabel('Mari'), 'Convidar Mari');
      expect(
        copy().inviteLabel('Mari', hasFailed: true),
        'Convidar Mari de novo',
      );
      expect(copy(isTeam: true).inviteLabel('Mari'), 'Convidar para a equipe');
    });

    test('a linha do botão diz o que falta para a vaga existir', () {
      expect(copy().inviteNote('Mari'), 'Vaga e pagamento só depois do aceite');
      expect(copy(hasFee: false).inviteNote('Mari'), 'A vaga nasce no aceite');
      expect(
        copy(reservation: PartnerSeatReservation.held).inviteNote('Mari'),
        'Mari entra na vaga que você guardou',
      );
      expect(
        copy(isTeam: true).inviteNote('Mari'),
        'Mari entra no elenco ao aceitar',
      );
    });

    test('sem taxa não existe o passo do pagamento', () {
      expect(copy().steps.map((step) => step.title), [
        'Convite',
        'Aceite',
        'Pagamento',
      ]);
      expect(copy(hasFee: false).steps, hasLength(2));
      expect(copy(isTeam: true, size: 4).steps.last.note, 'em 4 partes');
    });

    test('a nota verde só existe com a vaga guardada', () {
      expect(copy().reservationNote, isNull);
      expect(
        copy(reservation: PartnerSeatReservation.held).reservationNote?.title,
        'Vaga reservada!',
      );
      expect(
        copy(reservation: PartnerSeatReservation.paid).reservationNote?.title,
        'Vaga garantida!',
      );
      expect(
        copy(
          reservation: PartnerSeatReservation.held,
          hasPendingInvite: true,
        ).reservationNote?.title,
        'Convite enviado!',
      );
    });

    test('cadastro incompleto pede leitura antes de seguir', () {
      final ready = copy().sent('Mari');
      final incomplete = copy().sent('Mari', missingSteps: 'WhatsApp');
      final unknown = copy().sent('Mari', missingSteps: ' ');

      expect(ready.title, 'Convite enviado para Mari.');
      expect(ready.needsReading, isFalse);
      expect(incomplete.needsReading, isTrue);
      expect(
        incomplete.body,
        'Avise Mari: falta completar WhatsApp no perfil para poder aceitar.',
      );
      expect(unknown.body, contains('falta completar o cadastro no perfil'));
    });

    test('na equipe ninguém lê "dupla" nem "parceiro"', () {
      final team = copy(isTeam: true, size: 4);
      final sent = team.sent('Mari');
      final texts = [
        team.step,
        team.title,
        team.inviteLabel('Mari'),
        team.inviteNote('Mari'),
        for (final step in team.steps) ...[step.title, step.note],
        sent.title,
        sent.body,
      ];

      for (final text in texts) {
        expect(text.toLowerCase(), isNot(contains('dupla')));
        expect(text.toLowerCase(), isNot(contains('parceir')));
      }
    });
  });

  test('conta quantas letras faltam, sem contar acento nem espaço', () {
    String? missing(String text) =>
        partnerSearchMissingLetters(text, minimum: 3);

    expect(missing(''), isNull);
    expect(missing('m'), 'faltam 2 letras');
    expect(missing('má '), 'falta 1 letra');
    expect(missing('mar'), isNull);
  });
}
