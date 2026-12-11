import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/friendly_match/domain/friendly_match_models.dart';

void main() {
  final scheduled = DateTime.utc(2026, 7, 20, 18, 30);
  final alt1 = DateTime.utc(2026, 7, 21, 9);
  final alt2 = DateTime.utc(2026, 7, 22, 19);

  Timestamp ts(DateTime d) => Timestamp.fromDate(d);

  Map<String, dynamic> minimalDoc() => {
        'status': 'filling',
        'objective': 'friendly',
        'scheduledAt': ts(scheduled),
      };

  group('FriendlyMatch.fromDoc', () {
    test('parseia o doc multi-participante gravado pelo backend', () {
      final invitedAt = scheduled.subtract(const Duration(days: 2));
      final expires = invitedAt.add(const Duration(hours: 24));
      final checkInOpen = scheduled.subtract(const Duration(minutes: 30));
      final checkInClose = scheduled.add(const Duration(hours: 24));
      final completedAt = scheduled.add(const Duration(hours: 2));
      final revealAt = completedAt.add(const Duration(hours: 72));
      final createdAt = scheduled.subtract(const Duration(days: 3));

      final match = FriendlyMatch.fromDoc('fm1', {
        'organizerUid': 'uid_ana',
        'organizerName': 'Ana',
        'organizerPhotoUrl': 'https://cdn/ana.jpg',
        'slotsTotal': 3,
        'slots': [
          {
            'uid': 'uid_bia',
            'name': 'Bia',
            'photoUrl': 'https://cdn/bia.jpg',
            'status': 'accepted',
            'invitedAt': ts(invitedAt),
            'respondedAt': ts(invitedAt),
            'expiresAt': ts(expires),
            'scoreAtSend': 94,
          },
          {
            'uid': 'uid_cris',
            'name': 'Cris',
            'photoUrl': null,
            'status': 'invited',
            'invitedAt': ts(invitedAt),
            'respondedAt': null,
            'expiresAt': ts(expires),
          },
          {
            'uid': 'uid_duda',
            'name': 'Duda',
            'status': 'declined',
            'expiresAt': ts(expires),
          },
        ],
        'participantUids': ['uid_ana', 'uid_bia'],
        'pendingSlotUids': ['uid_cris'],
        'sport': 'BEACH_TENNIS',
        'objective': 'training',
        'status': 'completed',
        'scheduledAt': ts(scheduled),
        'alternativeTimes': [ts(alt1), ts(alt2)],
        'location': {
          'arenaId': 'arena1',
          'arenaName': 'Arena Sol',
          'freeText': 'Quadra 2',
        },
        'message': 'Bora jogar?',
        'confirmedTime': ts(alt1),
        'checkInOpenAt': ts(checkInOpen),
        'checkInCloseAt': ts(checkInClose),
        'checkIns': {'uid_ana': ts(checkInOpen), 'uid_bia': ts(scheduled)},
        'cancelledByUid': 'uid_ana',
        'cancelPenalized': true,
        'noShowUids': ['uid_ana'],
        'completedAt': ts(completedAt),
        'reviewRevealAt': ts(revealAt),
        'reviews': {
          'uid_ana': {
            'uid_bia': {
              'stars': 5,
              'tags': ['pontual', 'fair_play'],
              'comment': 'Ótimo jogo',
            },
          },
          'uid_bia': {
            'uid_ana': {'stars': 4.0},
          },
        },
        'createdAt': ts(createdAt),
      });

      expect(match, isNotNull);
      final m = match!;
      expect(m.id, 'fm1');
      expect(m.organizerUid, 'uid_ana');
      expect(m.organizerName, 'Ana');
      expect(m.organizerPhotoUrl, 'https://cdn/ana.jpg');
      expect(m.slotsTotal, 3);
      expect(m.slots, hasLength(3));
      expect(m.slots[0].uid, 'uid_bia');
      expect(m.slots[0].status, FriendlySlotStatus.accepted);
      expect(m.slots[0].scoreAtSend, 94);
      expect(m.slots[0].photoUrl, 'https://cdn/bia.jpg');
      expect(m.slots[1].status, FriendlySlotStatus.invited);
      expect(m.slots[1].expiresAt!.isAtSameMomentAs(expires), isTrue);
      expect(m.slots[1].respondedAt, isNull);
      expect(m.slots[2].index, 2);
      expect(m.slots[2].status, FriendlySlotStatus.declined);
      expect(m.participantUids, ['uid_ana', 'uid_bia']);
      expect(m.pendingSlotUids, ['uid_cris']);
      expect(m.sport, 'BEACH_TENNIS');
      expect(m.objective, FriendlyMatchObjective.training);
      expect(m.status, FriendlyMatchStatus.completed);
      expect(m.scheduledAt.isAtSameMomentAs(scheduled), isTrue);
      expect(m.alternativeTimes, hasLength(2));
      expect(m.location.displayLabel, 'Arena Sol');
      expect(m.message, 'Bora jogar?');
      expect(m.confirmedTime!.isAtSameMomentAs(alt1), isTrue);
      expect(m.checkInOpenAt!.isAtSameMomentAs(checkInOpen), isTrue);
      expect(m.checkInCloseAt!.isAtSameMomentAs(checkInClose), isTrue);
      expect(m.checkIns.keys, containsAll(['uid_ana', 'uid_bia']));
      expect(m.cancelledByUid, 'uid_ana');
      expect(m.cancelPenalized, isTrue);
      expect(m.noShowUids, ['uid_ana']);
      expect(m.completedAt!.isAtSameMomentAs(completedAt), isTrue);
      expect(m.reviewRevealAt!.isAtSameMomentAs(revealAt), isTrue);
      expect(m.reviews['uid_ana']!['uid_bia']!.stars, 5);
      expect(m.reviews['uid_ana']!['uid_bia']!.tags, ['pontual', 'fair_play']);
      expect(m.reviews['uid_ana']!['uid_bia']!.comment, 'Ótimo jogo');
      expect(m.reviews['uid_bia']!['uid_ana']!.stars, 4);
      expect(m.createdAt!.isAtSameMomentAs(createdAt), isTrue);
    });

    test('contraproposta vem da vaga countered (caso 1:1)', () {
      final m = FriendlyMatch.fromDoc('fm1', {
        ...minimalDoc(),
        'organizerUid': 'uid_ana',
        'slotsTotal': 1,
        'slots': [
          {
            'uid': 'uid_bia',
            'name': 'Bia',
            'status': 'countered',
            'counterProposal': {
              'scheduledAt': ts(alt1),
              'alternativeTimes': [ts(alt2)],
              'location': {'freeText': 'Praia Central'},
              'message': 'Pode ser de manhã?',
              'proposedByUid': 'uid_bia',
            },
          },
        ],
      })!;

      final counter = m.counterProposal!;
      expect(m.isCountered, isTrue);
      expect(counter.scheduledAt.isAtSameMomentAs(alt1), isTrue);
      expect(counter.alternativeTimes, hasLength(1));
      expect(counter.location!.displayLabel, 'Praia Central');
      expect(counter.message, 'Pode ser de manhã?');
      expect(counter.proposedByUid, 'uid_bia');
    });

    test('doc do schema antigo (sent/fromUid/toUid) é descartado', () {
      expect(
        FriendlyMatch.fromDoc('old', {
          'status': 'sent',
          'objective': 'friendly',
          'scheduledAt': ts(scheduled),
          'fromUid': 'uid_ana',
          'toUid': 'uid_bia',
        }),
        isNull,
      );
    });

    test('retorna null sem dados ou sem campos obrigatórios válidos', () {
      expect(FriendlyMatch.fromDoc('fm1', null), isNull);
      expect(
          FriendlyMatch.fromDoc('fm1', minimalDoc()..remove('status')), isNull);
      expect(
        FriendlyMatch.fromDoc('fm1', minimalDoc()..['status'] = 'jogando'),
        isNull,
      );
      expect(
        FriendlyMatch.fromDoc('fm1', minimalDoc()..remove('objective')),
        isNull,
      );
      expect(
        FriendlyMatch.fromDoc('fm1', minimalDoc()..remove('scheduledAt')),
        isNull,
      );
      expect(
        FriendlyMatch.fromDoc(
            'fm1', minimalDoc()..['scheduledAt'] = '2026-07-20'),
        isNull,
      );
    });

    test('defaults seguros quando os campos opcionais estão ausentes', () {
      final m = FriendlyMatch.fromDoc('fm2', minimalDoc())!;
      expect(m.organizerUid, '');
      expect(m.organizerName, 'Atleta');
      expect(m.organizerPhotoUrl, isNull);
      expect(m.slotsTotal, 1);
      expect(m.slots, isEmpty);
      expect(m.participantUids, isEmpty);
      expect(m.pendingSlotUids, isEmpty);
      expect(m.sport, '');
      expect(m.alternativeTimes, isEmpty);
      expect(m.location.displayLabel, 'Local a combinar');
      expect(m.counterProposal, isNull);
      expect(m.checkIns, isEmpty);
      expect(m.cancelPenalized, isFalse);
      expect(m.noShowUids, isEmpty);
      expect(m.reviews, isEmpty);
      expect(m.createdAt, isNull);
    });

    test('entradas malformadas são descartadas sem quebrar o parse', () {
      final m = FriendlyMatch.fromDoc('fm3', {
        ...minimalDoc(),
        'slots': [
          'não é vaga',
          {'uid': '', 'status': 'invited'},
          {'uid': 'uid_bia', 'status': 'sumiu'},
          {'uid': 'uid_cris', 'status': 'invited', 'name': '  '},
        ],
        'alternativeTimes': ['amanhã', ts(alt1), 42],
        'checkIns': {'uid_ana': 'agora', 'uid_bia': ts(alt1)},
        'reviews': {
          'uid_ana': {
            'uid_bia': {
              'tags': ['pontual']
            }
          },
          'uid_bia': 'ótimo',
          'uid_carla': {
            'uid_ana': {
              'stars': 3,
              'tags': ['pontual', 7]
            },
          },
        },
        'participantUids': [1, 'uid_ana', null],
        'cancelPenalized': 'true',
      })!;

      expect(m.slots, hasLength(1));
      expect(m.slots.single.uid, 'uid_cris');
      expect(m.slots.single.index, 3);
      expect(m.slots.single.name, 'Atleta');
      expect(m.alternativeTimes, hasLength(1));
      expect(m.checkIns.keys, ['uid_bia']);
      expect(m.reviews.keys, ['uid_carla']);
      expect(m.reviews['uid_carla']!['uid_ana']!.tags, ['pontual']);
      expect(m.participantUids, ['uid_ana']);
      expect(m.cancelPenalized, isFalse);
    });
  });

  group('helpers de participante', () {
    FriendlyMatch group0({
      FriendlyMatchStatus status = FriendlyMatchStatus.filling,
      List<FriendlySlotStatus> slotStatuses = const [
        FriendlySlotStatus.accepted,
        FriendlySlotStatus.invited,
        FriendlySlotStatus.declined,
      ],
      List<String>? participantUids,
    }) {
      const people = [('b', 'Bia Souza'), ('c', 'Cris Lima'), ('d', 'Duda')];
      final slots = [
        for (var i = 0; i < slotStatuses.length; i++)
          FriendlyMatchSlot(
            index: i,
            uid: people[i].$1,
            name: people[i].$2,
            status: slotStatuses[i],
          ),
      ];
      return FriendlyMatch(
        id: 'fm',
        organizerUid: 'a',
        organizerName: 'Ana Lima',
        slotsTotal: slots.length,
        slots: slots,
        participantUids: participantUids ??
            [
              'a',
              for (final s in slots)
                if (s.status == FriendlySlotStatus.accepted) s.uid,
            ],
        sport: 'VOLEI_PRAIA',
        objective: FriendlyMatchObjective.friendly,
        status: status,
        scheduledAt: scheduled,
        location: const FriendlyMatchLocation(),
      );
    }

    test('involves: organizador, participante e convidado; estranho não', () {
      final m = group0();
      expect(m.involves('a'), isTrue);
      expect(m.involves('b'), isTrue);
      expect(m.involves('c'), isTrue);
      expect(m.involves('z'), isFalse);
      expect(m.involves(''), isFalse);
    });

    test('contagem de vagas: aceitas e faltando', () {
      final m = group0();
      expect(m.acceptedCount, 1);
      expect(m.missingCount, 2);
      expect(m.openSlotsAt(scheduled).map((s) => s.uid), ['d']);
    });

    test('vaga pendente vencida conta como aberta antes do sweeper', () {
      final slot = FriendlyMatchSlot(
        index: 0,
        uid: 'b',
        name: 'Bia',
        status: FriendlySlotStatus.invited,
        expiresAt: scheduled.subtract(const Duration(hours: 1)),
      );
      expect(slot.isClientExpired(scheduled), isTrue);
      expect(slot.isOpenAt(scheduled), isTrue);
      expect(
          slot.isOpenAt(scheduled.subtract(const Duration(hours: 2))), isFalse);
    });

    test('respondingSlotFor: convidado em invited, organizador em countered',
        () {
      final m = group0();
      expect(m.respondingSlotFor('c')?.uid, 'c');
      expect(m.respondingSlotFor('b'), isNull);
      expect(m.respondingSlotFor('a'), isNull);

      final countered =
          group0(slotStatuses: const [FriendlySlotStatus.countered]);
      expect(countered.respondingSlotFor('a')?.uid, 'b');
      expect(countered.respondingSlotFor('b'), isNull);

      final confirmed = group0(status: FriendlyMatchStatus.confirmed);
      expect(confirmed.respondingSlotFor('c'), isNull);
    });

    test('othersLabel resume o grupo do ponto de vista de cada um', () {
      final oneOnOne = group0(slotStatuses: const [FriendlySlotStatus.invited]);
      expect(oneOnOne.othersLabel('a'), 'Bia Souza');
      expect(oneOnOne.othersLabel('b'), 'Ana Lima');

      final m = group0();
      // Vaga recusada (Duda) não entra no grupo.
      expect(m.othersLabel('a'), 'Bia e Cris');
      expect(m.othersLabel('b'), 'Ana e Cris');

      final four = group0(
        status: FriendlyMatchStatus.confirmed,
        slotStatuses: const [
          FriendlySlotStatus.accepted,
          FriendlySlotStatus.accepted,
          FriendlySlotStatus.accepted,
        ],
      );
      expect(four.othersLabel('a'), 'Bia, Cris e mais 1');
      expect(four.primaryOtherUid('a'), 'b');
    });

    test('nameOf/photoUrlOf/scoreFor por papel', () {
      final m = FriendlyMatch(
        id: 'fm',
        organizerUid: 'a',
        organizerName: 'Ana',
        organizerPhotoUrl: 'https://cdn/ana.jpg',
        slots: const [
          FriendlyMatchSlot(
            index: 0,
            uid: 'b',
            name: 'Bia',
            status: FriendlySlotStatus.invited,
            scoreAtSend: 80,
          ),
        ],
        sport: 'VOLEI_PRAIA',
        objective: FriendlyMatchObjective.friendly,
        status: FriendlyMatchStatus.filling,
        scheduledAt: scheduled,
        location: const FriendlyMatchLocation(),
      );
      expect(m.nameOf('a'), 'Ana');
      expect(m.nameOf('b'), 'Bia');
      expect(m.nameOf('z'), 'Atleta');
      expect(m.photoUrlOf('a'), 'https://cdn/ana.jpg');
      expect(m.scoreFor('b'), 80);
      expect(m.scoreFor('a'), 80);
    });

    test('reviews por par: pendentes e recebidas', () {
      final m = FriendlyMatch(
        id: 'fm',
        organizerUid: 'a',
        organizerName: 'Ana',
        participantUids: const ['a', 'b', 'c'],
        sport: 'VOLEI_PRAIA',
        objective: FriendlyMatchObjective.friendly,
        status: FriendlyMatchStatus.completed,
        scheduledAt: scheduled,
        location: const FriendlyMatchLocation(),
        reviews: const {
          'a': {'b': FriendlyMatchReview(stars: 5)},
          'b': {'a': FriendlyMatchReview(stars: 4)},
        },
      );
      expect(m.unrevealedReviewTargetsFor('a'), ['c']);
      expect(m.unrevealedReviewTargetsFor('c'), ['a', 'b']);
      expect(m.reviewsReceivedBy('a').keys, ['b']);
      expect(m.reviewsReceivedBy('a')['b']!.stars, 4);
    });
  });

  group('FriendlyMatchLocation.displayLabel', () {
    test('prioriza arena, cai para texto livre, senão "Local a combinar"', () {
      expect(
        const FriendlyMatchLocation(arenaName: 'Arena Sol', freeText: 'Praia')
            .displayLabel,
        'Arena Sol',
      );
      expect(
          const FriendlyMatchLocation(freeText: 'Praia').displayLabel, 'Praia');
      expect(
        const FriendlyMatchLocation(arenaName: '', freeText: '').displayLabel,
        'Local a combinar',
      );
      expect(
        FriendlyMatchLocation.fromMap('não é mapa').displayLabel,
        'Local a combinar',
      );
    });
  });

  group('FriendlyMatchConfig.fromMap', () {
    test('null usa os defaults do backend (feature desligada)', () {
      final c = FriendlyMatchConfig.fromMap(null);
      expect(c.enabled, isFalse);
      expect(c.inviteExpirationHours, 24);
      expect(c.cancellationPenaltyWindowHours, 6);
      expect(c.reviewRevealHours, 72);
      expect(c.checkInBeforeMinutes, 30);
      expect(c.checkInAfterHours, 24);
    });

    test('campos inválidos caem individualmente no default', () {
      final c = FriendlyMatchConfig.fromMap({
        'enabled': 'sim',
        'inviteExpirationHours': 0,
        'cancellationPenaltyWindowHours': -3,
        'reviewRevealHours': 'muito',
        'checkInWindow': 'não é mapa',
      });
      expect(c.enabled, isFalse);
      expect(c.inviteExpirationHours, 24);
      expect(c.cancellationPenaltyWindowHours, 6);
      expect(c.reviewRevealHours, 72);
      expect(c.checkInBeforeMinutes, 30);
      expect(c.checkInAfterHours, 24);
    });

    test('NaN e infinito não passam pela validação', () {
      final c = FriendlyMatchConfig.fromMap({
        'inviteExpirationHours': double.nan,
        'reviewRevealHours': double.infinity,
      });
      expect(c.inviteExpirationHours, 24);
      expect(c.reviewRevealHours, 72);
    });

    test('overrides válidos são aplicados (double positivo trunca)', () {
      final c = FriendlyMatchConfig.fromMap({
        'enabled': true,
        'inviteExpirationHours': 48,
        'cancellationPenaltyWindowHours': 12,
        'reviewRevealHours': 96.9,
        'checkInWindow': {'beforeMinutes': 60, 'afterHours': 48},
      });
      expect(c.enabled, isTrue);
      expect(c.inviteExpirationHours, 48);
      expect(c.cancellationPenaltyWindowHours, 12);
      expect(c.reviewRevealHours, 96);
      expect(c.checkInBeforeMinutes, 60);
      expect(c.checkInAfterHours, 48);
    });
  });

  group('tryParse dos enums', () {
    test('status aceita só os valores do Firestore', () {
      expect(
          FriendlyMatchStatus.tryParse('filling'), FriendlyMatchStatus.filling);
      expect(
          FriendlyMatchStatus.tryParse('no_show'), FriendlyMatchStatus.noShow);
      expect(FriendlyMatchStatus.tryParse('unfilled'),
          FriendlyMatchStatus.unfilled);
      expect(FriendlyMatchStatus.tryParse('reviewed'),
          FriendlyMatchStatus.reviewed);
      // Estados do schema 1:1 antigo viraram estados de vaga.
      expect(FriendlyMatchStatus.tryParse('sent'), isNull);
      expect(FriendlyMatchStatus.tryParse('declined'), isNull);
      expect(FriendlyMatchStatus.tryParse('noShow'), isNull);
      expect(FriendlyMatchStatus.tryParse(null), isNull);
      expect(FriendlyMatchStatus.tryParse(42), isNull);
    });

    test('estado da vaga aceita só os valores do Firestore', () {
      expect(
          FriendlySlotStatus.tryParse('invited'), FriendlySlotStatus.invited);
      expect(FriendlySlotStatus.tryParse('countered'),
          FriendlySlotStatus.countered);
      expect(
          FriendlySlotStatus.tryParse('accepted'), FriendlySlotStatus.accepted);
      expect(
          FriendlySlotStatus.tryParse('declined'), FriendlySlotStatus.declined);
      expect(
          FriendlySlotStatus.tryParse('expired'), FriendlySlotStatus.expired);
      expect(FriendlySlotStatus.tryParse('sent'), isNull);
      expect(FriendlySlotStatus.invited.isPending, isTrue);
      expect(FriendlySlotStatus.countered.isPending, isTrue);
      expect(FriendlySlotStatus.declined.isOpen, isTrue);
      expect(FriendlySlotStatus.expired.isOpen, isTrue);
      expect(FriendlySlotStatus.accepted.isOpen, isFalse);
    });

    test('objective aceita só os valores do Firestore', () {
      expect(
        FriendlyMatchObjective.tryParse('training'),
        FriendlyMatchObjective.training,
      );
      expect(
        FriendlyMatchObjective.tryParse('friendly'),
        FriendlyMatchObjective.friendly,
      );
      expect(
        FriendlyMatchObjective.tryParse('partner'),
        FriendlyMatchObjective.partner,
      );
      expect(FriendlyMatchObjective.tryParse('ranked'), isNull);
      expect(FriendlyMatchObjective.tryParse(null), isNull);
      expect(FriendlyMatchObjective.tryParse(1), isNull);
    });

    test('isPendingResponse e isTerminal cobrem a máquina de estados', () {
      expect(FriendlyMatchStatus.filling.isPendingResponse, isTrue);
      expect(FriendlyMatchStatus.confirmed.isPendingResponse, isFalse);

      const terminal = {
        FriendlyMatchStatus.cancelled,
        FriendlyMatchStatus.noShow,
        FriendlyMatchStatus.unfilled,
        FriendlyMatchStatus.reviewed,
      };
      for (final status in FriendlyMatchStatus.values) {
        expect(status.isTerminal, terminal.contains(status), reason: '$status');
      }
    });
  });
}
