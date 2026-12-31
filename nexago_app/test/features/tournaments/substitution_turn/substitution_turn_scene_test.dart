import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/formatting/app_currency_format.dart';
import 'package:nexago_app/core/profiles/app_user_profile.dart';
import 'package:nexago_app/features/tournaments/domain/substitution_turn/substitution_turn_copy.dart';
import 'package:nexago_app/features/tournaments/domain/substitution_turn/substitution_turn_facts.dart';
import 'package:nexago_app/features/tournaments/domain/substitution_turn/substitution_turn_scene.dart';

import 'substitution_turn_test_support.dart';

void main() {
  final value = formatBRL(180);
  List<String> texts(SubstitutionTurnScene scene) => [
    for (final row in scene.rows) ...[row.text.title, row.text.note],
  ];

  group('a cena vem do convite', () {
    test('cada status abre a cena dele', () {
      SubstitutionTurnStage stage(String status, {String? why}) => turnScene(
        invite: turnInvite(status: status, staleReason: why),
      ).stage;
      expect(stage('pending'), SubstitutionTurnStage.waiting);
      expect(stage('accepted'), SubstitutionTurnStage.done);
      expect(stage('declined'), SubstitutionTurnStage.declined);
      expect(stage('expired'), SubstitutionTurnStage.expired);
      expect(stage('cancelled'), SubstitutionTurnStage.cancelled);
      expect(
        stage('stale', why: 'bracket_published'),
        SubstitutionTurnStage.bracket,
      );
      expect(stage('stale'), SubstitutionTurnStage.closed);
      expect(stage('stale', why: 'member_left'), SubstitutionTurnStage.closed);
      expect(stage('novidade'), SubstitutionTurnStage.closed);
    });

    test('pendente vencido vira expirado; aceito não expira', () {
      final late = turnSentAt.add(const Duration(hours: 50));
      expect(turnScene(now: late).stage, SubstitutionTurnStage.expired);
      expect(
        turnScene(
          invite: turnInvite(status: 'accepted'),
          now: late,
        ).stage,
        SubstitutionTurnStage.done,
      );
    });

    test('o andamento local não muda a cena', () {
      final scene = turnScene(
        progress: const SubstitutionTurnProgress(
          reminder: SubstitutionReminderStep.sent,
          isAsking: true,
          isCancelling: true,
        ),
      );
      expect(scene.stage, SubstitutionTurnStage.waiting);
    });

    test('a confirmação de cancelar some quando a resposta chega', () {
      const asking = SubstitutionTurnProgress(isAsking: true);
      expect(turnScene(progress: asking).isAsking, isTrue);
      for (final status in ['accepted', 'declined', 'cancelled']) {
        expect(
          turnScene(
            invite: turnInvite(status: status),
            progress: asking,
          ).isAsking,
          isFalse,
          reason: status,
        );
      }
    });
  });

  group('visto', () {
    test('com a hora em que abriu', () {
      expect(turnScene().copy.status, (
        title: 'Mari viu',
        note: 'ontem às 19:45\nsem resposta ainda',
      ));
    });

    test('sem abrir, diz quando saiu', () {
      expect(turnScene(invite: turnInvite(hasSeen: false)).copy.status, (
        title: 'Mari ainda\nnão viu',
        note: 'Enviado ontem às 14:20',
      ));
    });

    test('sem data de envio no convite, não inventa uma', () {
      final invite = turnInvite(hasSeen: false, hasCreatedAt: false);
      expect(turnScene(invite: invite).copy.status.note, 'sem resposta ainda');
    });
  });

  group('lembrar', () {
    SubstitutionTurnScene reminded(Duration ago) =>
        turnScene(invite: turnInvite(lastReminderAt: turnNow.subtract(ago)));

    test('sem lembrete recente, a ação é lembrar', () {
      final scene = turnScene();
      expect(scene.primary, SubstitutionTurnAction.remind);
      expect(scene.primaryLabel, 'Lembrar Mari');
      expect(scene.nextReminder, isNull);
    });

    test('dentro das 6 horas, vira mensagem e diz quando volta', () {
      final scene = reminded(const Duration(hours: 2));
      expect(scene.primary, SubstitutionTurnAction.message);
      expect(scene.primaryLabel, 'Chamar por mensagem');
      expect(scene.nextReminder, 'Próximo hoje às 12:20');
    });

    test('nas 6 horas, volta a lembrar', () {
      expect(
        reminded(const Duration(hours: 6)).primary,
        SubstitutionTurnAction.remind,
      );
    });

    test('não promete um lembrete depois do prazo', () {
      final now = turnSentAt.add(const Duration(hours: 46));
      final scene = turnScene(
        invite: turnInvite(lastReminderAt: now),
        now: now,
      );
      expect(scene.nextReminder, 'O convite vence antes do próximo');
    });

    test('o lembrete recém-mandado vale antes de o convite voltar', () {
      final scene = turnScene(
        progress: SubstitutionTurnProgress(remindedAt: turnNow),
      );
      expect(scene.primary, SubstitutionTurnAction.message);
      expect(scene.nextReminder, 'Próximo hoje às 14:20');
    });

    test('o erro toma o lugar do valor e oferece outra tentativa', () {
      final scene = turnScene(
        progress: const SubstitutionTurnProgress(
          error: (
            message: SubstitutionTurnCopy.remindFailed,
            note: SubstitutionTurnCopy.stillValid,
          ),
        ),
      );
      expect(scene.primaryLabel, 'Tentar de novo');
      expect(scene.rows.last.isError, isTrue);
      expect(texts(scene), contains('Não foi possível enviar o lembrete.'));
      expect(texts(scene).join(), isNot(contains(value)));
    });
  });

  group('quem está olhando', () {
    test('quem convidou lembra e cancela; mais ninguém', () {
      expect(turnScene().canAct, isTrue);
      for (final uid in ['mari', 'ana', '']) {
        final scene = turnScene(viewerUid: uid);
        expect(scene.canAct, isFalse, reason: uid);
        expect(scene.primary, isNot(SubstitutionTurnAction.remind));
        expect(scene.primary, isNot(SubstitutionTurnAction.message));
      }
    });

    test('quem foi chamado vai para o convite', () {
      final scene = turnScene(viewerUid: 'mari');
      expect(scene.primary, SubstitutionTurnAction.invite);
      expect(scene.copy.status.title, 'Você ainda\nnão respondeu');
      expect(texts(scene).first, 'Ana segue na dupla até você aceitar');
    });

    test('só promete avisar depois quando quem olha não é quem sai', () {
      expect(texts(turnScene()).take(2), [
        'Ana segue na dupla até Mari aceitar',
        'A vaga é de vocês. O app só avisa Ana depois.',
      ]);
      final own = turnScene(
        invite: turnInvite(replacedUid: 'bia', replacedName: 'Bia Martins'),
      );
      expect(texts(own).take(2), [
        'Você segue na dupla até Mari aceitar',
        'A vaga é de vocês.',
      ]);
      expect(own.copy.stayingPlate, 'Ana fica');
      expect(own.copy.leavingPlate, 'Você sai');
      expect(own.copy.previewTitle, 'Ana e Mari');
      expect(
        own.copy.cancelNote,
        'O convite de Mari deixa de valer e você segue na dupla.',
      );
    });
  });

  group('depois do aceite', () {
    test('quem fica vê a inscrição e as três consequências', () {
      final scene = turnScene(
        invite: turnInvite(status: 'accepted'),
        registration: turnRegistration(roster: const ['bia', 'mari']),
        progress: const SubstitutionTurnProgress(hasSeenAccept: true),
      );
      expect(scene.primary, SubstitutionTurnAction.registration);
      expect(scene.copy.status, (
        title: 'A troca está valendo',
        note: 'Bia e Mari · Feminino Intermediário',
      ));
      expect(scene.copy.headerNote, '16–17 Jan · Arena Areia Viva');
      expect(texts(scene), [
        'O app avisou Ana agora',
        'Ana já sabe que Mari entrou.',
        'A organização também sabe',
        'Motivo enviado: Lesão',
        'Inscrição mantida, $value pagos',
        'O acerto entre vocês é fora do app.',
      ]);
    });

    test('aberta depois, não diz que avisou agora', () {
      final scene = turnScene(invite: turnInvite(status: 'accepted'));
      expect(texts(scene).first, 'O app avisou Ana');
    });

    test('quem saiu vai para o torneio, não para a inscrição', () {
      final scene = turnScene(
        invite: turnInvite(
          status: 'accepted',
          replacedUid: 'bia',
          replacedName: 'Bia Martins',
        ),
        hasRegistration: false,
        snapshot: turnSnapshot(roster: const ['mari', 'ana']),
      );
      expect(scene.primary, SubstitutionTurnAction.tournament);
      expect(texts(scene).take(2), [
        'Você saiu da dupla',
        'Ana joga com Mari.',
      ]);
      expect(scene.copy.status.note, 'Ana e Mari · Feminino Intermediário');
    });

    test('a inscrição que some da lista não apaga o que se sabia', () {
      final invite = turnInvite();
      final before = SubstitutionTurnFacts.of(
        invite,
        registration: turnRegistration(),
        snapshot: turnSnapshot(isPaid: false, holdExpiresAt: turnNow),
      );
      final after = const SubstitutionTurnFacts().keeping(before);
      expect(after.isMine, isFalse);
      expect(after.roster, ['bia', 'ana']);
      expect(after.tournamentName, 'Open de Verão Areia Viva');
      expect(after.entryFee, 180);
      expect(after.holdExpiresAt, turnNow);
    });

    test('um prazo que acabou de sair do documento não volta', () {
      final before = SubstitutionTurnFacts.of(
        turnInvite(),
        snapshot: turnSnapshot(isPaid: false, holdExpiresAt: turnNow),
      );
      final after = SubstitutionTurnFacts.of(
        turnInvite(),
        snapshot: turnSnapshot(),
      ).keeping(before);
      expect(after.holdExpiresAt, isNull);
    });
  });

  group('sem troca', () {
    test('recusou e cancelou oferecem chamar outra pessoa', () {
      for (final status in ['declined', 'cancelled', 'stale']) {
        final scene = turnScene(invite: turnInvite(status: status));
        expect(scene.primary, SubstitutionTurnAction.another, reason: status);
        expect(scene.secondary, SubstitutionTurnAction.registration);
        expect(scene.isSeatOpen, isTrue);
      }
    });

    test('venceu: convidar de novo, ou chamar outra pessoa', () {
      final scene = turnScene(invite: turnInvite(status: 'expired'));
      expect(scene.primary, SubstitutionTurnAction.inviteAgain);
      expect(scene.primaryLabel, 'Convidar Mari de novo');
      expect(scene.secondary, SubstitutionTurnAction.another);
      expect(scene.isSeatOpen, isTrue);
    });

    test('sem saber quem sai, o vencido não se repete', () {
      final scene = turnScene(
        invite: turnInvite(status: 'expired', replacedUid: null),
      );
      expect(scene.primary, SubstitutionTurnAction.another);
    });

    test('o erro do reenvio só aparece no convite vencido', () {
      const progress = SubstitutionTurnProgress(
        inviteError: (message: 'O convite não saiu.', note: 'Tente de novo.'),
      );
      SubstitutionTurnScene scene(String status) => turnScene(
        invite: turnInvite(status: status),
        progress: progress,
      );
      expect(scene('expired').rows.last.isError, isTrue);
      expect(scene('declined').rows.any((row) => row.isError), isFalse);
    });

    test('com a inscrição encerrada, não diz que ela continua', () {
      for (final status in ['declined', 'expired', 'cancelled', 'stale']) {
        final scene = turnScene(
          invite: turnInvite(status: status),
          hasRegistration: false,
        );
        expect(scene.stage, SubstitutionTurnStage.closed, reason: status);
        expect(scene.copy.safety.title, 'Não encontramos a sua inscrição');
        expect(scene.primary, SubstitutionTurnAction.back);
      }
    });

    test('quem ia sair já saiu: não diz que segue na dupla', () {
      final scene = turnScene(
        invite: turnInvite(status: 'expired'),
        registration: turnRegistration(roster: const ['bia', 'ju']),
      );
      expect(scene.stage, SubstitutionTurnStage.closed);
      expect(scene.primary, SubstitutionTurnAction.another);
      expect(texts(scene).join(' '), isNot(contains('Ana')));
    });

    test('quem foi chamado não vê a mensagem de inscrição perdida', () {
      final scene = turnScene(
        invite: turnInvite(status: 'declined'),
        hasRegistration: false,
        viewerUid: 'mari',
      );
      expect(scene.stage, SubstitutionTurnStage.declined);
    });

    test('sem a inscrição, só voltar', () {
      final noId = turnScene(
        invite: turnInvite(status: 'declined', attachRegistrationId: null),
        hasRegistration: false,
      );
      final notMine = turnScene(
        invite: turnInvite(status: 'declined'),
        hasRegistration: false,
      );
      for (final scene in [noId, notMine]) {
        expect(scene.primary, SubstitutionTurnAction.back);
        expect(scene.secondary, isNull);
        expect(scene.isSeatOpen, isFalse);
      }
    });

    test('chave publicada não oferece nova troca', () {
      final scene = turnScene(
        invite: turnInvite(status: 'stale', staleReason: 'bracket_published'),
      );
      expect(scene.primary, SubstitutionTurnAction.registration);
      expect(scene.secondary, SubstitutionTurnAction.tournament);
      expect(scene.copy.status.title, 'A chave foi\npublicada');
      expect(texts(scene)[1], 'Para trocar agora, fale com a organização.');
    });

    test('recusado com a chave já publicada também não', () {
      final scene = turnScene(
        invite: turnInvite(status: 'declined'),
        registration: turnRegistration(isBracketPublished: true),
      );
      expect(scene.primary, SubstitutionTurnAction.registration);
    });

    test('motivo desconhecido não vira um motivo inventado', () {
      final scene = turnScene(
        invite: turnInvite(status: 'stale', staleReason: 'member_left'),
      );
      expect(scene.copy.status, (
        title: 'O convite não\nvale mais',
        note: 'Esta troca\nnão foi feita',
      ));
      expect(texts(scene).join(' '), isNot(contains('chave')));
      expect(texts(scene).join(' '), isNot(contains('Ana')));
    });

    test('venceu diz se foi aberto', () {
      String note({required bool hasSeen}) => turnScene(
        invite: turnInvite(status: 'expired', hasSeen: hasSeen),
      ).copy.status.note;
      expect(note(hasSeen: false), 'Mari não abriu\no convite');
      expect(note(hasSeen: true), 'Mari não\nrespondeu');
    });
  });

  group('dinheiro', () {
    SubstitutionTurnScene money({
      bool isPaid = false,
      bool isPartial = false,
      double fee = 180,
      bool hasCategory = true,
      List<String> paidUids = const [],
      DateTime? hold,
      bool hasSnapshot = true,
      bool isWaitlist = false,
      String status = 'pending',
    }) => turnScene(
      invite: turnInvite(status: status),
      registration: turnRegistration(
        isPaid: isPaid,
        hasPartialPayment: isPartial,
        entryFee: fee,
        hasCategory: hasCategory,
        isWaitlist: isWaitlist,
      ),
      snapshot: hasSnapshot
          ? turnSnapshot(
              isPaid: isPaid,
              paidUids: paidUids,
              holdExpiresAt: hold,
            )
          : null,
    );

    test('paga mostra o valor e não oferece pagar', () {
      final row = money(isPaid: true).rows.last;
      expect(row.text.title, '$value pagos, nada é cobrado de novo');
      expect(row.canPay, isFalse);
    });

    test('parte paga não é paga', () {
      final row = money(isPartial: true).rows.last;
      expect(row.text.title, 'Falta pagar uma parte');
      expect(row.canPay, isTrue);
    });

    test('quem já pagou a própria parte não vê Pagar', () {
      expect(money(paidUids: const ['ana']).rows.last.canPay, isTrue);
      expect(money(paidUids: const ['bia']).rows.last.canPay, isFalse);
    });

    test('gratuita não fala de pagamento', () {
      final scene = money(fee: 0);
      expect(scene.rows, hasLength(1));
      final done = money(fee: 0, isPaid: true, status: 'accepted');
      expect(texts(done).join(' '), isNot(contains('pag')));
      expect(texts(done).join(' '), isNot(contains(r'R$')));
    });

    test('sem valor conhecido, não mostra valor', () {
      final scene = turnScene(
        registration: turnRegistration(hasCategory: false),
      );
      // A categoria do torneio ainda resolve o valor.
      expect(scene.rows.last.text.title, startsWith(value));
      const facts = SubstitutionTurnFacts(isPaid: true);
      expect(facts.money, SubstitutionTurnMoney.paid);
      expect(facts.entryFee, isNull);
    });

    test('com prazo de vaga correndo, não promete a vaga', () {
      final hold = turnNow.add(const Duration(minutes: 30));
      expect(texts(money(hold: hold)).join(), isNot(contains('A vaga é')));
      expect(
        texts(money(hold: hold, status: 'declined')).first,
        'Vaga guardada até hoje às 08:50',
      );
      expect(
        texts(money(hold: hold, status: 'accepted')).last,
        'Pague até hoje às 08:50.',
      );
    });

    test('enquanto o prazo não é conhecido, também não promete', () {
      expect(
        texts(money(hasSnapshot: false)).join(),
        isNot(contains('A vaga é')),
      );
    });

    test('sem prazo no documento, a vaga não cai', () {
      expect(texts(money())[1], startsWith('A vaga é de vocês.'));
    });

    test('prazo vencido e lista de espera não oferecem pagar', () {
      final over = money(
        hold: turnNow.subtract(const Duration(minutes: 1)),
        status: 'declined',
      );
      expect(texts(over).first, 'O prazo para pagar acabou');
      expect(over.rows.last.canPay, isFalse);
      final waiting = money(isWaitlist: true);
      expect(waiting.rows.last.canPay, isFalse);
      expect(texts(waiting).join(), isNot(contains('A vaga é')));
    });
  });

  group('equipe', () {
    SubstitutionTurnScene team({String status = 'pending', String? name}) =>
        turnScene(
          invite: turnInvite(status: status, teamName: name),
          registration: turnRegistration(
            roster: const ['ju', 'bia', 'ana', 'carol'],
            teamSize: 4,
            teamName: name,
          ),
        );

    test('usa o nome dela em todos os textos', () {
      final scene = team(name: 'Areia Forte');
      expect(scene.copy.band, (name: 'AREIA FORTE', tail: 'AGORA'));
      expect(scene.copy.stayingPlate, 'Ficam 3');
      expect(scene.copy.previewTitle, 'Areia Forte com Mari');
      expect(texts(scene).first, 'Ana segue na equipe até Mari aceitar');
      // Quem convidou vem primeiro.
      expect(scene.cast.staying.map((p) => p.firstName), [
        'Bia',
        'Ju',
        'Carol',
      ]);
      final gone = team(name: 'Areia Forte', status: 'declined');
      expect(gone.copy.status.note, 'Areia Forte segue\ncomo está');
    });

    test('sem nome, diz equipe e nunca dupla', () {
      for (final status in ['pending', 'accepted', 'declined', 'cancelled']) {
        final copy = team(status: status).copy;
        final all = [
          copy.band.name,
          copy.status.note,
          copy.previewTitle,
          copy.cancelNote,
          ...texts(team(status: status)),
        ].join(' ').toLowerCase();
        expect(all, isNot(contains('dupla')), reason: status);
        expect(all, contains('equipe'));
      }
    });
  });

  group('sem nome', () {
    test('nenhum texto inventa um nome', () {
      for (final status in [
        'pending',
        'accepted',
        'declined',
        'expired',
        'cancelled',
        'stale',
      ]) {
        final scene = turnScene(
          // "Atleta" é o que o servidor grava quando não sabe o nome.
          invite: turnInvite(
            status: status,
            inviteeName: 'Atleta',
            replacedName: null,
          ),
          profiles: const <String, AppUserProfile>{},
        );
        final copy = scene.copy;
        final all = [
          copy.status.title,
          copy.status.note,
          copy.stayingPlate,
          copy.leavingPlate,
          copy.incomingPlate,
          copy.previewTitle,
          copy.cancelNote,
          scene.primaryLabel,
          ...texts(scene),
        ].join(' ');
        for (final wrong in ['Atleta', 'null', 'Mari', 'Ana', '  ']) {
          expect(all, isNot(contains(wrong)), reason: '$status: $all');
        }
      }
    });

    test('o perfil dá o nome que faltou no convite', () {
      final scene = turnScene(invite: turnInvite(replacedName: null));
      expect(scene.copy.leavingPlate, 'Ana sai');
    });
  });

  test('nenhum texto tem travessão nem gênero', () {
    final gendered = RegExp(
      r'—|escalad|parceir|convidad|substitut[oa]|jogador|\bel[ea]s?\b',
      caseSensitive: false,
    );
    for (final status in [
      'pending',
      'accepted',
      'declined',
      'expired',
      'cancelled',
      'stale',
    ]) {
      for (final viewer in ['bia', 'mari']) {
        final scene = turnScene(
          invite: turnInvite(status: status),
          viewerUid: viewer,
        );
        final copy = scene.copy;
        final all = [
          copy.headerNote,
          copy.status.title,
          copy.status.note,
          copy.cancelNote,
          ...texts(scene),
        ].join(' ');
        expect(gendered.hasMatch(all), isFalse, reason: all);
      }
    }
  });
}
