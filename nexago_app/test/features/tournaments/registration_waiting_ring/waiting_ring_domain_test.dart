import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/registration_partner_seat/partner_seat_copy.dart';
import 'package:nexago_app/features/tournaments/domain/registration_waiting_ring/waiting_ring_copy.dart';
import 'package:nexago_app/features/tournaments/domain/registration_waiting_ring/waiting_ring_time.dart';

void main() {
  final sentAt = DateTime(2026, 12, 29, 9);
  const validity = Duration(hours: 48);

  WaitingRingTime left(
    Duration remaining, {
    Duration total = validity,
    bool hasCreatedAt = true,
  }) => WaitingRingTime.of(
    createdAt: sentAt,
    expiresAt: sentAt.add(total),
    now: sentAt.add(total - remaining),
    hasCreatedAt: hasCreatedAt,
  );

  group('gomos e rótulo do que resta', () {
    const cases = <(Duration, int, String)>[
      (Duration(hours: 48), 48, '48 horas'),
      (Duration(hours: 47, minutes: 59), 48, '48 horas'),
      (Duration(hours: 47), 47, '47 horas'),
      (Duration(hours: 24, minutes: 1), 25, '25 horas'),
      (Duration(hours: 6), 6, '6 horas'),
      (Duration(hours: 3), 3, '3 horas'),
      (Duration(hours: 2, minutes: 45), 3, '3 horas'),
      (Duration(hours: 1), 1, '1 hora'),
      (Duration(minutes: 1), 1, '1 hora'),
      (Duration(seconds: 59), 1, 'poucos minutos'),
      (Duration.zero, 1, 'poucos minutos'),
      (Duration(minutes: -30), 1, 'poucos minutos'),
    ];
    for (final (remaining, lit, label) in cases) {
      test('$remaining acende $lit e diz "$label"', () {
        final time = left(remaining);
        expect(time.lit, lit);
        expect(time.label, label);
      });
    }

    test('com outra validade o anel mostra a proporção', () {
      const day = Duration(hours: 24);
      expect(left(day, total: day).lit, 48);
      expect(left(const Duration(hours: 12), total: day).lit, 24);
      expect(left(const Duration(hours: 12), total: day).label, '12 horas');
    });

    test('nunca passa de 48, nem com o relógio do aparelho atrasado', () {
      expect(left(const Duration(hours: 60)).lit, 48);
    });

    test('vencimento antes do envio não quebra a conta', () {
      final time = WaitingRingTime.of(
        createdAt: sentAt,
        expiresAt: sentAt.subtract(const Duration(hours: 1)),
        now: sentAt,
      );
      expect(time.lit, 1);
      expect(time.label, 'poucos minutos');
      expect(time.isLow, isTrue);
    });

    test('sem data de envio conta sobre as 48 horas de sempre', () {
      final time = WaitingRingTime.of(
        createdAt: sentAt,
        expiresAt: sentAt.add(const Duration(hours: 10)),
        now: sentAt,
        hasCreatedAt: false,
      );
      expect(time.lit, 10);
      expect(time.sentLabel, isNull);
    });
  });

  group('pouco tempo', () {
    test('a partir de 6 horas', () {
      expect(left(const Duration(hours: 6, minutes: 1)).isLow, isFalse);
      expect(left(const Duration(hours: 6)).isLow, isTrue);
      expect(left(const Duration(hours: 3)).isLow, isTrue);
      expect(left(const Duration(minutes: -1)).isLow, isTrue);
    });
  });

  group('há quanto tempo saiu', () {
    String? ago(Duration elapsed) => left(validity - elapsed).sentLabel;

    test('agora, minutos e horas, para baixo', () {
      expect(ago(Duration.zero), 'agora');
      expect(ago(const Duration(seconds: 59)), 'agora');
      expect(ago(const Duration(minutes: -5)), 'agora');
      expect(ago(const Duration(minutes: 1)), 'há 1 min');
      expect(ago(const Duration(minutes: 59)), 'há 59 min');
      expect(ago(const Duration(minutes: 134)), 'há 2 h');
      expect(ago(const Duration(hours: 45, minutes: 15)), 'há 45 h');
    });
  });

  WaitingRingCopy copy({
    WaitingRingStage stage = WaitingRingStage.waiting,
    String guestName = 'Mari Costa',
    PartnerSeatReservation reservation = PartnerSeatReservation.none,
    bool requiresFormedPair = false,
    bool requiresUniform = false,
    String? shareLabel = r'R$ 90,00',
    bool isTeam = false,
    Duration remaining = validity,
  }) => WaitingRingCopy(
    stage: stage,
    guestName: guestName,
    reservation: reservation,
    requiresFormedPair: requiresFormedPair,
    requiresUniform: requiresUniform,
    shareLabel: shareLabel,
    isTeam: isTeam,
    time: left(remaining),
  );

  group('textos da espera', () {
    test('diz quem falta e que a vaga só nasce no aceite', () {
      final waiting = copy();
      expect(waiting.title, 'Falta Mari aceitar');
      expect(waiting.badge, isNull);
      expect(waiting.guestCaption, 'Mari Costa');
      expect(waiting.steps, [
        (title: 'Convite', note: 'vale 48 horas'),
        (title: 'Aceite', note: 'a vaga nasce'),
        (title: 'Pagamento', note: r'R$ 90,00 cada'),
      ]);
      expect(
        [for (final notice in waiting.notices) notice.text],
        [
          'Avisamos Mari agora, no app e no celular',
          'Pode sair: o app avisa quando Mari aceitar',
        ],
      );
      expect(waiting.messageLabel, 'Avisar Mari por mensagem');
    });

    test('"poucos minutos" não ganha "vale" na frente', () {
      expect(copy(remaining: Duration.zero).steps.first.note, 'poucos minutos');
    });

    test('dupla obrigatória: a vaga só é confirmada no aceite', () {
      final formed = copy(requiresFormedPair: true);
      expect(
        formed.notices.first.text,
        'A vaga só é confirmada quando Mari aceitar',
      );
      expect(formed.steps[1].note, 'confirma a vaga');
    });

    test('vaga guardada: o aceite fecha a dupla', () {
      final held = copy(
        reservation: PartnerSeatReservation.held,
        requiresFormedPair: true,
      );
      expect(held.badge, 'Vaga guardada');
      expect(held.steps[1].note, 'fecha a dupla');
      expect(held.notices, hasLength(2));
    });

    test('vaga já paga não anuncia cobrança', () {
      final paid = copy(
        reservation: PartnerSeatReservation.paid,
        shareLabel: null,
      );
      expect(paid.badge, 'Vaga paga');
      expect(paid.steps.last, (title: 'Pagamento', note: 'já feito'));
    });

    test('gratuita não fala de pagamento', () {
      final free = copy(shareLabel: null);
      expect(free.steps.last, (title: 'Inscrição', note: 'gratuita'));
    });

    test('sem nome no convite, fala da dupla sem presumir gênero', () {
      final nameless = copy(guestName: '  ');
      expect(nameless.title, 'Falta sua dupla aceitar');
      expect(nameless.guestCaption, 'Sua dupla');
      expect(nameless.guestInitials, '?');
      expect(
        copy(guestName: '', stage: WaitingRingStage.declined).title,
        'Sua dupla não aceitou',
      );
    });
  });

  group('cancelar', () {
    test('sem inscrição, nada é perdido', () {
      expect(copy().cancelQuestion, 'Cancelar o convite para Mari?');
      expect(
        copy().cancelNote,
        'Você volta para a escolha da dupla. A inscrição ainda não foi '
        'criada, então nada é perdido.',
      );
    });

    test('com inscrição, a vaga continua guardada', () {
      for (final reservation in [
        PartnerSeatReservation.held,
        PartnerSeatReservation.paid,
      ]) {
        expect(
          copy(reservation: reservation).cancelNote,
          'Só o convite é cancelado: a vaga continua guardada. Você volta '
          'para a escolha da dupla.',
        );
      }
    });
  });

  group('o aceite', () {
    test('abre o pagamento, ou o uniforme quando a categoria pede', () {
      final accepted = copy(stage: WaitingRingStage.accepted);
      expect(accepted.doneTitle, 'Mari aceitou');
      expect(accepted.doneNote, 'Dupla fechada. O pagamento abre agora.');
      expect(accepted.steps, [
        (title: 'Convite', note: 'aceito'),
        (title: 'Aceite', note: 'a vaga nasceu'),
        (title: 'Pagamento', note: 'abre agora'),
      ]);

      final uniform = copy(
        stage: WaitingRingStage.accepted,
        requiresUniform: true,
      );
      expect(uniform.doneNote, 'Dupla fechada. O uniforme abre agora.');
      expect(uniform.steps.last.title, 'Uniforme');
    });

    test('sem nada a pagar, não promete pagamento', () {
      expect(
        copy(stage: WaitingRingStage.accepted, shareLabel: null).doneNote,
        'Dupla fechada. A inscrição abre agora.',
      );
    });
  });

  group('o convite saiu do ar', () {
    test('cada desfecho tem o seu texto', () {
      String title(WaitingRingStage stage) => copy(stage: stage).title;
      expect(title(WaitingRingStage.declined), 'Mari não aceitou');
      expect(title(WaitingRingStage.expired), 'O convite expirou');
      expect(title(WaitingRingStage.cancelled), 'Convite cancelado');
      expect(title(WaitingRingStage.unavailable), 'Convite indisponível');
    });

    test('nada foi cobrado, ou a vaga continua guardada', () {
      expect(copy(stage: WaitingRingStage.declined).goneNotes, (
        'Nada foi cobrado.',
        'Convide outra pessoa para a dupla.',
      ));
      expect(
        copy(
          stage: WaitingRingStage.declined,
          reservation: PartnerSeatReservation.held,
        ).goneNotes.$1,
        'A vaga continua guardada.',
      );
      expect(copy(stage: WaitingRingStage.expired).goneNotes, (
        'Mari não respondeu a tempo.',
        'Convide de novo, ou outra pessoa.',
      ));
    });

    test('o lugar volta a ficar aberto', () {
      expect(
        copy(stage: WaitingRingStage.declined).guestCaption,
        'Lugar aberto',
      );
    });
  });

  test('na equipe o aceite põe alguém no elenco, não fecha a dupla', () {
    WaitingRingCopy team(WaitingRingStage stage) => copy(
      stage: stage,
      reservation: PartnerSeatReservation.held,
      isTeam: true,
    );
    final waiting = team(WaitingRingStage.waiting);
    expect(waiting.step, 'Aguardando a equipe');
    expect(waiting.steps[1].note, 'entra no elenco');
    expect(waiting.cancelNote, contains('escolha da equipe'));
    expect(
      team(WaitingRingStage.accepted).doneNote,
      'Convite aceito. O pagamento abre agora.',
    );
    expect(
      team(WaitingRingStage.declined).goneNotes.$2,
      'Convide outra pessoa para a equipe.',
    );
    expect(copy().step, 'Aguardando a dupla');
  });

  test('a mensagem leva só o nome do torneio', () {
    expect(
      waitingRingShareMessage('Open de Verão'),
      'Te chamei para jogar o Open de Verão comigo. Abre o nexaGO e aceita o '
      'convite.',
    );
  });
}
