import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/raffle/domain/raffle.dart';
import 'package:nexago_app/features/raffle/domain/raffle_entry.dart';
import 'package:nexago_app/features/raffle/domain/raffle_labels.dart';
import 'package:nexago_app/features/raffle/presentation/raffle_detail_page.dart';

import '../support/raffle_fixtures.dart';
import '../support/raffle_harness.dart';

final _requirements = [requirementMap('a1', 'profile_complete')];

Raffle _selectedRaffle() => raffleOf(
  entryMode: 'selected',
  requirements: _requirements,
  referral: false,
);

void main() {
  testWidgets('escolhido: número da sorte e aviso da equipe, sem Participar', (
    tester,
  ) async {
    final entry = entryOf(luckyNumber: 12, tickets: 1);
    await pumpRaffleScreen(
      tester,
      page: const RaffleDetailPage(raffleId: testRaffleId),
      repository: FakeRaffleRepository(raffle: _selectedRaffle(), entry: entry),
      service: FakeRaffleService(
        eligibilityResult: RaffleEligibility(
          entryMode: RaffleEntryMode.selected,
          eligible: true,
          participating: true,
          entry: entry,
        ),
      ),
    );

    expect(find.byKey(const Key('raffle-selected-included')), findsOneWidget);
    expect(find.text(raffleSelectedIncludedNotice), findsOneWidget);
    expect(find.byKey(const Key('raffle-lucky-number')), findsOneWidget);
    expect(find.text('0012'), findsOneWidget);
    expect(find.byKey(const Key('raffle-join')), findsNothing);
    expect(find.byKey(const Key('raffle-join-pending')), findsNothing);
  });

  testWidgets(
    'não escolhido: só para convidados, sem checklist nem Participar',
    (tester) async {
      await pumpRaffleScreen(
        tester,
        page: const RaffleDetailPage(raffleId: testRaffleId),
        repository: FakeRaffleRepository(raffle: _selectedRaffle()),
        service: FakeRaffleService(
          eligibilityResult: const RaffleEligibility(
            entryMode: RaffleEntryMode.selected,
            eligible: true,
          ),
        ),
      );

      expect(find.byKey(const Key('raffle-not-selected')), findsOneWidget);
      expect(find.text(raffleSelectedOnlyInvitedMessage), findsOneWidget);
      expect(find.text('Ter cadastro completo no nexaGO'), findsNothing);
      expect(find.byKey(const Key('raffle-join')), findsNothing);
      expect(find.byKey(const Key('raffle-join-pending')), findsNothing);
      expect(find.byKey(const Key('raffle-lucky-number')), findsNothing);
    },
  );
}
