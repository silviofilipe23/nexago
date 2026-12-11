import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/auth/auth_providers.dart';
import 'package:nexago_app/features/friendly_match/data/friendly_match_repository.dart';
import 'package:nexago_app/features/friendly_match/domain/friendly_match_models.dart';
import 'package:nexago_app/features/friendly_match/domain/friendly_match_providers.dart';

import 'friendly_match_fixtures.dart';

/// Repositório em memória: cada consulta devolve o que as rules deixariam
/// o uid ler pelo campo que a consulta real usa.
class _FakeRepository implements FriendlyMatchRepository {
  _FakeRepository(this.matches);

  final List<FriendlyMatch> matches;

  Stream<List<FriendlyMatch>> _where(bool Function(FriendlyMatch m) keep) =>
      Stream.value(matches.where(keep).toList());

  @override
  Stream<List<FriendlyMatch>> invitedMatches(String uid) =>
      _where((m) => m.pendingSlotUids.contains(uid));

  @override
  Stream<List<FriendlyMatch>> fillingMatches(String uid) => _where(
        (m) =>
            m.participantUids.contains(uid) &&
            m.status == FriendlyMatchStatus.filling,
      );

  @override
  Stream<List<FriendlyMatch>> activeMatches(String uid) => _where(
        (m) =>
            m.participantUids.contains(uid) &&
            FriendlyMatchRepository.activeStatuses
                .contains(m.status.firestoreValue),
      );

  @override
  Stream<List<FriendlyMatch>> historyMatches(String uid) => _where(
        (m) =>
            m.participantUids.contains(uid) &&
            FriendlyMatchRepository.historyStatuses
                .contains(m.status.firestoreValue),
      );

  @override
  Stream<FriendlyMatch?> watchMatch(String matchId) =>
      Stream.value(matches.where((m) => m.id == matchId).firstOrNull);

  @override
  Stream<FriendlyMatchConfig> watchConfig() =>
      Stream.value(const FriendlyMatchConfig(enabled: true));
}

void main() {
  final future = DateTime.now().add(const Duration(days: 2));
  final valid = DateTime.now().add(const Duration(hours: 12));

  /// `a` organiza; `b` já aceitou; `c` convidado; `d` recusou (vaga aberta).
  final group = testMatch(
    id: 'grupo',
    scheduledAt: future,
    createdAt: DateTime.utc(2026, 7, 2),
    slots: [
      testSlot('b', 'Bia', status: FriendlySlotStatus.accepted),
      testSlot('c', 'Cris', index: 1, expiresAt: valid),
      testSlot('d', 'Duda', index: 2, status: FriendlySlotStatus.declined),
    ],
  );

  /// `e` convida `a` (1:1, aguardando `a`).
  final invite = FriendlyMatch(
    id: 'convite',
    organizerUid: 'e',
    organizerName: 'Edu',
    slots: [testSlot('a', 'Ana', expiresAt: valid)],
    participantUids: const ['e'],
    pendingSlotUids: const ['a'],
    sport: 'VOLEI_PRAIA',
    objective: FriendlyMatchObjective.friendly,
    status: FriendlyMatchStatus.filling,
    scheduledAt: future,
    location: const FriendlyMatchLocation(freeText: 'Praia'),
    createdAt: DateTime.utc(2026, 7, 1),
  );

  /// Convite de `e` para `a` retirado antes da resposta.
  final withdrawn = FriendlyMatch(
    id: 'retirado',
    organizerUid: 'e',
    organizerName: 'Edu',
    slots: [testSlot('a', 'Ana', expiresAt: valid)],
    participantUids: const ['e'],
    pendingSlotUids: const ['a'],
    sport: 'VOLEI_PRAIA',
    objective: FriendlyMatchObjective.friendly,
    status: FriendlyMatchStatus.cancelled,
    scheduledAt: future,
    location: const FriendlyMatchLocation(freeText: 'Praia'),
  );

  final completed = testMatch(
    id: 'realizado',
    status: FriendlyMatchStatus.completed,
    participantUids: const ['a', 'b'],
    slots: [testSlot('b', 'Bia', status: FriendlySlotStatus.accepted)],
  );

  ProviderContainer containerFor(String uid) {
    final container = ProviderContainer(
      overrides: [
        authProvider.overrideWith(
          (ref) => Stream.value(MockUser(uid: uid)),
        ),
        friendlyMatchRepositoryProvider.overrideWithValue(
          _FakeRepository([group, invite, withdrawn, completed]),
        ),
      ],
    );
    addTearDown(container.dispose);
    // O badge lê também os jogos ativos: mantém o stream vivo.
    container.listen(friendlyMatchActiveProvider, (_, __) {});
    return container;
  }

  Future<List<String>> idsOf(
    ProviderContainer container,
    ProviderListenable<AsyncValue<List<FriendlyMatch>>> provider,
  ) async {
    container.listen(provider, (_, __) {});
    await container.read(authProvider.future);
    for (var i = 0; i < 5; i++) {
      await Future<void>.delayed(Duration.zero);
    }
    return container.read(provider).requireValue.map((m) => m.id).toList();
  }

  test('organizador: convite recebido no inbox, jogo com vaga no outbox',
      () async {
    final container = containerFor('a');
    expect(await idsOf(container, friendlyMatchInboxProvider), ['convite']);
    expect(await idsOf(container, friendlyMatchOutboxProvider), ['grupo']);
    expect(
      await idsOf(container, friendlyMatchHistoryProvider),
      ['retirado'],
    );
    // Responder o convite + repor a vaga aberta + avaliar o jogo realizado.
    expect(container.read(friendlyMatchPendingCountProvider), 3);
  });

  test('convidado pendente vê o jogo no inbox', () async {
    final container = containerFor('c');
    expect(await idsOf(container, friendlyMatchInboxProvider), ['grupo']);
    expect(await idsOf(container, friendlyMatchOutboxProvider), isEmpty);
    expect(container.read(friendlyMatchPendingCountProvider), 1);
  });

  test('quem já aceitou vê o jogo aguardando no outbox, sem badge', () async {
    final container = containerFor('b');
    expect(await idsOf(container, friendlyMatchInboxProvider), isEmpty);
    expect(await idsOf(container, friendlyMatchOutboxProvider), ['grupo']);
    // Só a avaliação do jogo realizado com `a`.
    expect(container.read(friendlyMatchPendingCountProvider), 1);
  });

  test('avaliação enviada na sessão sai do badge', () async {
    final container = containerFor('b');
    await idsOf(container, friendlyMatchInboxProvider);
    expect(container.read(friendlyMatchPendingCountProvider), 1);
    container.read(friendlyMatchSubmittedReviewsProvider.notifier).state = {
      'realizado': {'a'},
    };
    expect(container.read(friendlyMatchPendingCountProvider), 0);
  });
}
