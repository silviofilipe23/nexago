import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/data/tournament_document_mapper.dart';
import 'package:nexago_app/features/tournaments/data/tournament_registration_service.dart';
import 'package:nexago_app/features/tournaments/domain/partner_invite_seat/partner_invite_copy.dart';
import 'package:nexago_app/features/tournaments/domain/partner_invite_seat/partner_invite_ending.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_detail_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';

import 'partner_invite_test_support.dart';

void main() {
  PartnerInviteCopy copy({
    bool isTeam = false,
    String? teamName,
    bool isSubstitution = false,
    String? replacedName,
    TournamentDetail? tournament,
    TournamentCategoryOffer? category,
    bool hasTournament = true,
    String inviterName = 'Bia Martins',
  }) {
    final offer = category ?? inviteCategory();
    return PartnerInviteCopy.of(
      sampleInvite(
        isTeamInvite: isTeam,
        teamName: teamName,
        isSubstitutionInvite: isSubstitution,
        replacedName: replacedName,
        inviterName: inviterName,
      ),
      tournament: hasTournament
          ? tournament ?? inviteTournament(category: offer)
          : null,
      category: hasTournament ? offer : null,
    );
  }

  group('convite de dupla', () {
    test('diz quem chamou, a parte e o prazo de pagar', () {
      final it = copy();
      expect(it.header, 'Convite de dupla');
      expect(it.title, 'Bia chamou você');
      expect(it.seatLabel, 'Seu lugar');
      expect(it.dateLabel, '16–17 Jan');
      expect(it.place, 'Arena Areia Viva');
      expect(it.categoryTitle, 'Feminino Intermediário');
      expect(it.categoryNotes.single, contains('em disputa'));
      final money = it.money();
      expect(money.label, 'Sua parte');
      expect(money.value, contains('90,00'));
      expect(
        money.note,
        'Nada é cobrado ao aceitar. Depois, 30 min para pagar e garantir a '
        'vaga.',
      );
      expect(it.acceptLabel, 'Aceitar e formar dupla');
      expect(it.confirmLabel, 'Confirmar e formar dupla');
      expect(it.joiningLabel, 'Formando a dupla');
    });

    test('usa os minutos que o organizador escolheu', () {
      final it = copy(tournament: inviteTournament(holdMinutes: 90));
      expect(it.money().note, contains('1 h 30 min para pagar'));
    });

    test('sem prazo no torneio, não promete minutos', () {
      final it = copy(tournament: inviteTournament(holdEnabled: false));
      expect(
        it.money().note,
        'Nada é cobrado ao aceitar. Depois, você paga sua parte.',
      );
    });

    test('gratuita não fala de cobrança nem de prazo', () {
      final money = copy(category: inviteCategory(entryFee: 0)).money();
      expect(money.value, 'Grátis');
      expect(money.note, 'Ao aceitar, a dupla já fica formada.');
    });

    test('sem o torneio, não inventa valor, categoria nem prêmio', () {
      final it = copy(hasTournament: false);
      expect(it.tournamentName, isNull);
      expect(it.categoryTitle, isNull);
      expect(it.categoryNotes, isEmpty);
      expect(it.money().value, isNull);
      expect(it.money().note, 'Nada é cobrado ao aceitar.');
    });

    test('prêmio zero é "Premiação a confirmar"', () {
      final it = copy(category: inviteCategory(prize: 0));
      expect(it.categoryNotes, ['Premiação a confirmar']);
    });

    test('uniforme muda o botão, a dica e avisa', () {
      final it = copy(category: inviteCategory(hasUniform: true));
      expect(it.acceptLabel, 'Continuar');
      expect(it.dragHint, 'Arraste para continuar');
      expect(it.categoryNotes, contains('Pede uniforme'));
    });

    test('perfil incompleto troca o valor pelo que falta', () {
      final money = copy().money(missing: ['WhatsApp', 'Cidade']);
      expect(money.isMissing, isTrue);
      expect(money.label, 'Falta no seu perfil');
      expect(money.value, 'WhatsApp\nCidade');
      expect(money.note, startsWith('Sua parte é'));
    });

    test('sem nome de quem convidou, a frase ainda fecha', () {
      final it = copy(inviterName: ' ');
      expect(it.title, 'Chegou um convite');
    });
  });

  group('equipe', () {
    test('nunca diz dupla nem promete minutos', () {
      final it = copy(
        isTeam: true,
        teamName: 'Areia Forte',
        category: inviteCategory(teamSize: 4, entryFee: 320),
      );
      expect(it.header, 'Convite de equipe');
      expect(it.categoryTitle, 'Equipe Areia Forte');
      expect(it.categoryNotes.first, 'Feminino Intermediário');
      expect(it.money().value, contains('80,00'));
      expect(
        it.money().note,
        'Nada é cobrado ao aceitar. O prazo para pagar começa com a equipe '
        'completa.',
      );
      final all = [
        it.header,
        it.acceptLabel,
        it.confirmLabel,
        it.joiningLabel,
        it.money().note,
      ].join(' ').toLowerCase();
      expect(all, isNot(contains('dupla')));
    });

    test('não repete "Equipe" no nome que já começa assim', () {
      final it = copy(isTeam: true, teamName: 'Equipe do Sol');
      expect(it.categoryTitle, 'Equipe do Sol');
    });
  });

  group('substituição', () {
    test('diz de quem é o lugar, sem valor nem minutos', () {
      final it = copy(
        isSubstitution: true,
        replacedName: 'Ana Souza',
        teamName: 'Areia Forte',
      );
      expect(it.header, 'Convite de substituição');
      expect(it.seatLabel, 'Lugar de Ana');
      expect(it.categoryTitle, 'Equipe Areia Forte');
      final money = it.money();
      expect(money.label, 'No lugar de');
      expect(money.value, 'Ana Souza');
      expect(money.note, 'A vaga e o pagamento de Ana passam a ser seus.');
      expect(it.acceptLabel, 'Aceitar e entrar na vaga');
    });

    test('sem o nome de quem saiu, a frase não fica com buraco', () {
      final it = copy(isSubstitution: true);
      expect(it.seatLabel, 'Seu lugar');
      expect(it.money().value, isNull);
      expect(it.money().note, startsWith('Você entra no lugar de outra'));
    });
  });

  group('convite que acabou', () {
    test('expirado diz quanto valeu', () {
      final gone = copy().gone(PartnerInviteGone.expired);
      expect(gone.title, 'Convite expirado');
      expect(gone.header, 'Valeu por 48 horas');
      expect(gone.lead, 'Para jogar com Bia, peça um novo convite.');
    });

    test('recusado não promete aviso a ninguém', () {
      final gone = copy().gone(PartnerInviteGone.refused);
      expect(gone.title, 'Convite recusado');
      expect(gone.header, 'Nada foi cobrado');
      expect(gone.note, isNot(contains('notific')));
    });

    test('vence na hora exata, e só se ainda espera resposta', () {
      final pending = sampleInvite();
      expect(isPartnerInviteOver(pending, pending.expiresAt), isTrue);
      expect(
        isPartnerInviteOver(
          pending,
          pending.expiresAt.subtract(const Duration(seconds: 1)),
        ),
        isFalse,
      );
      expect(
        isPartnerInviteOver(
          sampleInvite(status: 'accepted'),
          pending.expiresAt,
        ),
        isFalse,
      );
    });
  });

  group('o fim', () {
    TournamentRegistrationSnapshot registration({
      bool isPaid = false,
      List<String> paid = const [],
      bool partnerPending = false,
      DateTime? hold,
    }) => TournamentRegistrationSnapshot(
      registrationId: 'reg',
      isPaid: isPaid,
      paidAmount: 0,
      sharePaidUids: paid,
      partnerPending: partnerPending,
      holdExpiresAt: hold,
    );
    PartnerInviteEnding ending(
      PartnerInviteCopy it, [
      TournamentRegistrationSnapshot? registration,
    ]) => PartnerInviteEnding.of(
      it,
      inviteeName: 'Mari Costa',
      uid: 'mari',
      registration: registration,
      now: inviteNow,
    );

    test('antes da inscrição chegar, vale o prazo do torneio', () {
      final end = ending(copy());
      expect(end.title, 'Sua dupla está formada');
      expect(end.body, 'Bia e Mari · Feminino Intermediário');
      expect(end.due?.minutes, 30);
      expect(end.due?.time, '30 min');
      expect(end.due?.segments, 30);
      expect(end.due?.note, 'Pague nesse prazo para garantir a vaga.');
      expect(end.actionLabel, 'Ir para o pagamento');
    });

    test('com a inscrição, vale o prazo de verdade', () {
      final end = ending(
        copy(),
        registration(hold: inviteNow.add(const Duration(minutes: 14))),
      );
      expect(end.due?.time, '14 min');
      expect(end.due?.segments, 14);
    });

    test('inscrição sem prazo não mostra minutos', () {
      final end = ending(copy(), registration());
      expect(end.due?.time, isNull);
      expect(end.due?.note, 'Falta só pagar sua parte.');
    });

    test('prazo que acabou leva para a inscrição', () {
      final end = ending(copy(), registration(hold: inviteNow));
      expect(end.due?.time, isNull);
      expect(end.due?.note, startsWith('O prazo para pagar acabou'));
      expect(end.actionLabel, 'Ver inscrição');
    });

    test('parte já paga não cobra', () {
      for (final paid in [
        registration(isPaid: true),
        registration(paid: ['mari']),
      ]) {
        final end = ending(copy(), paid);
        expect(end.due, isNull);
        expect(end.note, 'Sua parte já está paga.');
        expect(end.actionLabel, 'Ver inscrição');
      }
    });

    test('gratuita só diz que a dupla está formada', () {
      final end = ending(copy(category: inviteCategory(entryFee: 0)));
      expect(end.due, isNull);
      expect(end.note, isNull);
      expect(end.actionLabel, 'Ver inscrição');
    });

    test('equipe incompleta espera o elenco', () {
      final end = ending(
        copy(
          isTeam: true,
          teamName: 'Areia Forte',
          category: inviteCategory(teamSize: 4),
        ),
        registration(
          partnerPending: true,
          hold: inviteNow.add(const Duration(hours: 40)),
        ),
      );
      expect(end.title, 'Você está na equipe');
      expect(end.body, 'Bia e Mari · Areia Forte');
      expect(end.due?.time, isNull);
      expect(end.due?.note, contains('equipe completa'));
      expect(end.actionLabel, 'Ver inscrição');
    });

    test('substituição herda a vaga, sem valor', () {
      final end = ending(copy(isSubstitution: true, replacedName: 'Ana Souza'));
      expect(end.title, 'A vaga é sua');
      expect(
        end.body,
        'Você entrou no lugar de Ana Souza. A vaga e o pagamento agora são '
        'seus.',
      );
      expect(end.due, isNull);
      expect(end.actionLabel, 'Ver inscrição');
    });
  });

  group('prazo ligado ou desligado no documento', () {
    TournamentDetail read(Map<String, dynamic> extra) =>
        TournamentDocumentMapper.detailFromMap('t1', {
          'name': 'Open',
          ...extra,
        });

    test('ausente vale ligado', () {
      expect(read({}).registrationHoldEnabled, isTrue);
      expect(read({}).registrationHoldMinutes, 30);
    });
    test('false desliga', () {
      expect(
        read({'registrationHoldEnabled': false}).registrationHoldEnabled,
        isFalse,
      );
    });
  });
}
