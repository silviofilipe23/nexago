import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/registration_credential/credential_actions.dart';
import 'package:nexago_app/features/tournaments/domain/registration_credential/credential_calendar.dart';
import 'package:nexago_app/features/tournaments/domain/registration_credential/credential_format.dart';
import 'package:nexago_app/features/tournaments/domain/registration_credential/credential_models.dart';
import 'package:nexago_app/features/tournaments/domain/registration_credential/credential_scene.dart';
import 'package:nexago_app/features/tournaments/domain/registration_credential/credential_stage.dart';

import 'credential_samples.dart';

void main() {
  CredentialScene at(RegistrationCredential c, [DateTime? now]) =>
      CredentialScene.of(c, now ?? credentialNow);
  List<CredentialAction> exits(CredentialScene s) => [
    for (final e in s.back.exits) e.action,
  ];

  group('estágio', () {
    test('confirmada conta os dias', () {
      final s = at(sampleCredential());
      expect(s.stage, CredentialStage.confirmed);
      expect(s.hero.big, '17');
      expect(s.hero.semantics, startsWith('Faltam 17 dias. Sáb 16 Jan'));
      expect(s.lanyard, 'CONFIRMADA');
      expect(s.dock.main, isNull);
    });

    test('véspera fica no singular', () {
      final s = at(sampleCredential(), DateTime(2027, 1, 15, 23));
      expect((s.hero.over, s.hero.big, s.hero.suffix), ('Falta', '1', 'dia'));
    });

    test('sem data não conta dias', () {
      final s = at(sampleCredential(hasDates: false));
      expect(s.hero.big, 'Vaga\ngarantida');
      expect(credentialCalendarUri(s.credential), isNull);
    });

    test('ninguém pagou: relógio, e depois prazo vencido', () {
      final c = sampleCredential(
        people: [mari(paid: false), bia(paid: false)],
        isPaid: false,
        holdExpiresAt: credentialNow.add(
          const Duration(minutes: 27, seconds: 42),
        ),
      );
      final s = at(c);
      expect(s.stage, CredentialStage.unpaid);
      expect(s.hero.big, '27:42');
      expect(s.isCounting, isTrue);
      expect(s.isLaminated, isFalse);
      expect(s.dock.main!.action, CredentialAction.pay);
      expect(s.hero.semantics, contains('28 minutos'));
      final late = at(c, credentialNow.add(const Duration(hours: 1)));
      expect(late.hero.big, '00:00');
      expect(late.hero.over, 'O prazo acabou');
    });

    test('sem prazo mostra o valor, nunca um relógio', () {
      final s = at(
        sampleCredential(
          people: [mari(paid: false), bia(paid: false)],
          isPaid: false,
        ),
      );
      expect((s.hero.prefix, s.hero.big, s.hero.suffix), (r'R$', '90', ',00'));
      expect(s.isCounting, isFalse);
    });

    test('paguei e falta a Bia', () {
      final s = at(
        sampleCredential(people: [mari(), bia(paid: false)], isPaid: false),
      );
      expect(s.stage, CredentialStage.othersShare);
      expect(s.badge.text, 'Ainda não confirmada');
      expect(s.dock.main!.label, 'Chamar Bia para pagar');
      expect(s.back.balance, 'R\$\u00A090,00 pagos');
      expect(s.strip.detail, 'R\$\u00A090,00 de R\$\u00A0180,00');
    });

    test('a Bia pagou e falta a minha parte', () {
      final s = at(
        sampleCredential(people: [mari(paid: false), bia()], isPaid: false),
      );
      expect(s.stage, CredentialStage.myShare);
      expect(s.dock.main!.label, 'Pagar R\$\u00A090,00');
    });

    test('paguei a dupla inteira e falta alguém', () {
      final s = at(sampleCredential(people: [mari()], isPartnerPending: true));
      expect(s.stage, CredentialStage.openSeat);
      expect(s.hero.support, 'Quem entrar não paga.');
      expect(s.dock.main!.action, CredentialAction.invite);
      expect(s.back.parts.last.status, 'Não paga');
    });

    test('paguei só a minha parte: quem entrar paga a dele', () {
      final s = at(
        sampleCredential(
          people: [mari()],
          isPaid: false,
          isPartnerPending: true,
        ),
      );
      expect(s.hero.line, 'Sua parte já está paga');
      expect(s.hero.support, 'Quem entrar paga R\$\u00A090,00.');
    });

    test('convite enviado leva ao convite', () {
      final s = at(
        sampleCredential(
          people: [mari()],
          isPartnerPending: true,
          invite: const CredentialInvite(id: 'i1', name: 'Carla'),
        ),
      );
      expect(s.dock.main!.action, CredentialAction.followInvite);
      expect(s.hero.support, 'Convite enviado a Carla. Falta a resposta.');
    });

    test('sem dupla e sem nada pago, corre o prazo', () {
      final s = at(
        sampleCredential(
          people: [mari(paid: false)],
          isPaid: false,
          isPartnerPending: true,
          holdExpiresAt: credentialNow.add(const Duration(minutes: 5)),
        ),
      );
      // Sem a dupla não dá para pagar: o botão convida, o relógio continua.
      expect(s.stage, CredentialStage.openSeat);
      expect(s.hero.big, '05:00');
      expect(s.isCounting, isTrue);
      expect(s.dock.main!.action, CredentialAction.invite);
    });

    test('parte declarada não garante a vaga: o prazo segue na tela', () {
      final s = at(
        sampleCredential(
          people: [mari(), bia(paid: false)],
          isPaid: false,
          holdExpiresAt: credentialNow.add(const Duration(minutes: 5)),
        ),
      );
      expect(s.stage, CredentialStage.othersShare);
      expect((s.hero.over, s.hero.big), ('Falta Bia pagar', '05:00'));
      expect(s.isCounting, isTrue);
      expect(s.isLaminated, isFalse);
      expect(s.back.notes.single.text, 'Até lá, a vaga ainda pode vencer.');
    });

    test('na fila com tudo pago ainda não há vaga', () {
      final s = at(sampleCredential(isWaitlist: true));
      expect(s.stage, CredentialStage.waitlist);
      expect(s.lanyard, 'NA ESPERA');
      expect(s.hero.line, 'R\$\u00A0180,00 pagos');
      expect(s.dock.main, isNull);
    });

    test('categoria grátis confirma, não paga', () {
      final mine = at(
        sampleCredential(
          entryFee: 0,
          isPaid: false,
          people: [mari(), bia(paid: false)],
        ),
      );
      expect(mine.hero.big, 'Falta\nBia\nconfirmar');
      expect(mine.dock.main!.label, 'Chamar Bia para confirmar');
      expect(mine.back.balance, 'Falta confirmar');
      expect(mine.cancel.hasRefund, isFalse);
      final other = at(
        sampleCredential(
          entryFee: 0,
          isPaid: false,
          people: [mari(paid: false), bia()],
        ),
      );
      expect(other.hero.big, 'Falta\nconfirmar');
      expect(other.dock.main!.label, 'Confirmar a inscrição');
      expect(other.badge.text, 'Falta confirmar');
    });

    test('equipe incompleta nunca vira dupla', () {
      final s = at(
        sampleCredential(size: 4, entryFee: 360, isPartnerPending: true),
      );
      expect(s.hero.big, 'Faltam\n2 atletas\nna equipe');
      expect(s.badge.text, 'Falta gente');
      expect(s.dock.main!.label, 'Completar a equipe');
    });

    test('individual fica no singular e sem partes', () {
      final s = at(sampleCredential(people: [mari()], size: 1, entryFee: 90));
      expect(s.back.title, 'Sua inscrição');
      expect(s.back.parts, isEmpty);
    });

    test('fila não confirma nem cobra', () {
      final s = at(
        sampleCredential(
          people: [mari(paid: false), bia(paid: false)],
          isPaid: false,
          isWaitlist: true,
        ),
      );
      expect(s.badge.text, 'Sem vaga garantida');
      expect(s.uniform, isNull);
      expect(s.back.balance, 'Nada foi pago');
      expect(s.dock.main!.action, CredentialAction.resume);
      expect(s.cancel.button, 'Sair da lista');
    });

    test('dentro do evento não encerra; no dia seguinte ao último, sim', () {
      final c = sampleCredential();
      expect(at(c, DateTime(2027, 1, 17, 22)).stage, CredentialStage.today);
      final over = at(c, DateTime(2027, 1, 18));
      expect(over.stage, CredentialStage.over);
      expect((over.hero.big, over.hero.suffix), ('16–17', 'Jan'));
      expect(exits(over), [CredentialAction.contactOrganizer]);
    });

    test('torneio cancelado diz quanto foi pago e com quem falar', () {
      final s = at(sampleCredential(isTournamentCancelled: true));
      expect(s.hero.line, 'R\$\u00A0180,00 pagos');
      expect(s.dock.main!.action, CredentialAction.contactOrganizer);
      expect(exits(s), [CredentialAction.contactOrganizer]);
    });
  });

  group('jogo', () {
    final chave = sampleCredential(
      isBracketPublished: true,
      match: sampleMatch(),
    );

    test('com a chave, mostra a hora do jogo', () {
      final s = at(chave, DateTime(2027, 1, 14, 9));
      expect(s.hero.over, '1º jogo em 2 dias');
      expect(s.hero.big, '08:40');
      expect(s.hero.line, 'Sáb 16 Jan · Quadra 2');
    });

    test('chave sem horário volta a contar os dias', () {
      final s = at(
        sampleCredential(
          isBracketPublished: true,
          match: sampleMatch(hasTime: false),
        ),
      );
      expect(s.hero.big, '17');
    });

    test('perto da hora, conta os minutos', () {
      final s = at(chave, DateTime(2027, 1, 16, 7, 50));
      expect((s.hero.over, s.hero.big), ('1º jogo hoje, em', '50'));
      expect(s.dock.main!.action, CredentialAction.focus);
    });

    test('horário que passou não vira contagem negativa', () {
      final s = at(chave, DateTime(2027, 1, 16, 9));
      expect(s.hero.big, '08:40');
      expect(s.hero.over, '1º jogo hoje, às');
    });

    test('chamado e em quadra', () {
      final now = DateTime(2027, 1, 16, 8, 30);
      RegistrationCredential c(CredentialMatch m) =>
          sampleCredential(isBracketPublished: true, match: m);
      expect(
        at(c(sampleMatch(isCalled: true)), now).hero.big,
        'Chamaram\no seu jogo',
      );
      expect(
        at(c(sampleMatch(isLive: true)), now).hero.big,
        'Jogo em\nandamento',
      );
      expect(
        at(c(sampleMatch(isFirst: false)), now).hero.over,
        'Próximo jogo hoje, em',
      );
    });

    test('o calendário leva a hora do jogo em UTC, ou os dias inteiros', () {
      expect(
        credentialCalendarUri(chave)!.queryParameters['dates'],
        '20270116T114000Z/20270116T124000Z',
      );
      expect(
        credentialCalendarUri(sampleCredential())!.queryParameters['dates'],
        '20270116/20270118',
      );
    });
  });

  group('uniforme', () {
    test('dá para trocar até sete dias antes, inclusive', () {
      final c = sampleCredential();
      expect(at(c, DateTime(2027, 1, 9, 23)).uniform!.isOpen, isTrue);
      final late = at(c, DateTime(2027, 1, 10));
      expect(late.uniform!.isOpen, isFalse);
      expect(late.back.uniformButton, isNull);
      expect(late.strip.detail, 'Camisa M e short P');
    });

    test('quem não escolheu ainda escolhe depois do prazo', () {
      final s = at(
        sampleCredential(people: [mari(uniform: false), bia()]),
        DateTime(2027, 1, 12),
      );
      expect(s.uniform!.isOpen, isTrue);
      expect(s.strip.detail, 'Escolha no verso');
      expect(s.dock.main!.action, CredentialAction.chooseUniform);
    });
  });

  group('verso', () {
    test('com pagamento, cancelar é um pedido', () {
      final s = at(sampleCredential());
      expect(s.cancel.isRequest, isTrue);
      expect(exits(s), [
        CredentialAction.swapAthlete,
        CredentialAction.cancel,
        CredentialAction.contactOrganizer,
      ]);
    });

    test('pedido pendente esconde o cancelar e avisa na frente', () {
      final s = at(
        sampleCredential(request: const CredentialRequest(isPending: true)),
      );
      expect(exits(s), isNot(contains(CredentialAction.cancel)));
      expect(s.strip.title, 'Cancelamento pedido');
      expect(s.stage, CredentialStage.confirmed);
    });

    test('pedido recusado mostra a resposta, ou diz que não houve', () {
      String text(String answer) => at(
        sampleCredential(
          request: CredentialRequest(isPending: false, answer: answer),
        ),
      ).back.notes.single.text;
      expect(text('Já produzimos.'), 'Organizador: “Já produzimos.”');
      expect(text(''), startsWith('O organizador não deixou resposta.'));
    });

    test('troca pendente segue com quem já estava', () {
      final s = at(
        sampleCredential(
          swap: const CredentialSwap(
            inviteId: 's1',
            inName: 'Carla Nunes',
            outName: 'Bia Martins',
          ),
        ),
      );
      expect(s.strip.title, 'Falta Carla aceitar a troca');
      expect(s.strip.detail, 'Até lá, seguem Mari e Bia');
      expect(s.back.notes.single.title, 'Bia por Carla Nunes');
      expect(exits(s), isNot(contains(CredentialAction.swapAthlete)));
    });

    test('troca feita fica no histórico, da mais nova para a mais velha', () {
      final s = at(
        sampleCredential(
          history: [
            const CredentialPastSwap(inName: 'Ana', outName: 'Lu'),
            CredentialPastSwap(
              inName: 'Bia',
              outName: 'Ana',
              at: DateTime(2026, 12, 28),
            ),
          ],
        ),
      );
      final note = s.back.notes.single;
      expect(note.title, 'Bia entrou no lugar de Ana');
      expect(
        note.text,
        'Troca feita em 28 Dez\nAntes, Ana entrou no lugar de Lu',
      );
    });

    test('integrante sai da equipe em vez de cancelar', () {
      final s = at(
        sampleCredential(size: 4, canCancel: false, canLeaveTeam: true),
      );
      expect(exits(s), contains(CredentialAction.leaveTeam));
      expect(exits(s), isNot(contains(CredentialAction.cancel)));
    });

    test('inscrição grátis não fala em dinheiro pago', () {
      final s = at(sampleCredential(entryFee: 0));
      expect(s.back.total, 'Grátis');
      expect(s.back.balance, 'Confirmada');
      expect(s.back.parts, isEmpty);
    });
  });

  test('datas que viram o mês levam os dois meses', () {
    expect(credentialRange(DateTime(2027, 1, 30), DateTime(2027, 2, 1)), (
      '30 Jan – 1 Fev',
      '',
    ));
  });
}
