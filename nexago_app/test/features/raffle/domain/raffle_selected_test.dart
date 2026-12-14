import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/raffle/domain/raffle.dart';
import 'package:nexago_app/features/raffle/domain/raffle_entry.dart';
import 'package:nexago_app/features/raffle/domain/raffle_labels.dart';
import 'package:nexago_app/features/raffle/domain/raffle_logic.dart';
import 'package:nexago_app/features/raffle/infrastructure/callable_raffle_service.dart';

import '../support/raffle_fixtures.dart';

/// Modalidade "atletas escolhidos" (`entryMode: 'selected'`): a equipe escolhe
/// quem participa; cada escolhido já tem a sua entrada, ninguém se inscreve.
void main() {
  final now = DateTime.utc(2026, 12, 10, 12);

  group('entryMode no doc', () {
    test('selected é reconhecido (não cai em signup)', () {
      final raffle = raffleOf(entryMode: 'selected');
      expect(raffle.entryMode, RaffleEntryMode.selected);
      expect(raffle.isSelected, isTrue);
      expect(raffle.isEveryone, isFalse);
      expect(raffle.hasSignup, isFalse);
    });

    test('só signup tem inscrição', () {
      expect(raffleOf().hasSignup, isTrue);
      expect(raffleOf(entryMode: 'everyone').hasSignup, isFalse);
    });
  });

  group('RaffleEligibility.fromMap', () {
    test('escolhido: participating e a entrada com número da sorte', () {
      final eligibility = RaffleEligibility.fromMap(testUid, {
        'entryMode': 'selected',
        'checks': const <Object?>[],
        'eligible': true,
        'participating': true,
        'entry': {'uid': testUid, 'luckyNumber': 12, 'tickets': 1},
      });
      expect(eligibility.entryMode, RaffleEntryMode.selected);
      expect(eligibility.participating, isTrue);
      expect(eligibility.entry?.luckyNumber, 12);
    });

    test('não escolhido: sem entrada, não participa', () {
      final eligibility = RaffleEligibility.fromMap(testUid, {
        'entryMode': 'selected',
        'checks': const <Object?>[],
        'eligible': true,
        'participating': false,
        'entry': null,
      });
      expect(eligibility.participating, isFalse);
      expect(eligibility.entry, isNull);
    });
  });

  group('raffleViewState no modo atletas escolhidos', () {
    RaffleViewState stateOf(Raffle raffle, {RaffleEntry? entry}) =>
        raffleViewState(raffle: raffle, entry: entry, uid: testUid, now: now);

    final open = raffleOf(
      entryMode: 'selected',
      closesAt: now.add(const Duration(days: 3)),
    );

    test('escolhido (tem entrada): participando, com número da sorte', () {
      expect(
        stateOf(open, entry: entryOf(tickets: 1)),
        RaffleViewState.participating,
      );
    });

    test('não escolhido: "só para convidados", nunca o "Participar"', () {
      expect(stateOf(open), RaffleViewState.notSelected);
      expect(
        stateOf(raffleOf(entryMode: 'selected', status: 'closed')),
        RaffleViewState.notSelected,
      );
      expect(
        stateOf(
          raffleOf(
            entryMode: 'selected',
            closesAt: now.subtract(const Duration(days: 1)),
          ),
        ),
        RaffleViewState.notSelected,
      );
    });

    test('sorteado e cancelado vencem a modalidade', () {
      expect(
        stateOf(raffleOf(entryMode: 'selected', status: 'drawn')),
        RaffleViewState.drawn,
      );
      expect(
        stateOf(raffleOf(entryMode: 'selected', status: 'cancelled')),
        RaffleViewState.cancelled,
      );
    });

    test('aberto, mas nunca libera o "Participar"', () {
      expect(raffleAcceptsEntries(open, now), isTrue);
      expect(
        canJoinRaffle(
          raffle: open,
          eligibility: const RaffleEligibility(
            entryMode: RaffleEntryMode.selected,
            eligible: true,
          ),
          declared: const {},
          instagramInput: '',
          now: now,
        ),
        isFalse,
      );
    });
  });

  group('textos', () {
    test('rótulo da modalidade', () {
      expect(
        raffleEntryModeLabel(RaffleEntryMode.selected),
        'Atletas escolhidos',
      );
    });

    test('avisos de quem foi e de quem não foi escolhido', () {
      expect(
        raffleSelectedOnlyInvitedMessage,
        'Este sorteio é só para atletas convidados pela equipe nexaGO.',
      );
      expect(
        raffleSelectedIncludedNotice,
        'Você foi incluído neste sorteio pela equipe nexaGO.',
      );
    });

    test('sem rótulo de participação "Vale para todos"', () {
      expect(raffleParticipationLabel(raffleOf(entryMode: 'selected')), isNull);
    });

    test('recusa invite_only vira a frase dos convidados', () {
      final error = raffleJoinExceptionFrom(
        FirebaseFunctionsException(
          message: 'x',
          code: 'failed-precondition',
          details: {'reason': 'invite_only'},
        ),
      );
      expect(error?.reason, RaffleJoinRejection.inviteOnly);
      expect(error?.message, raffleSelectedOnlyInvitedMessage);
    });
  });
}
