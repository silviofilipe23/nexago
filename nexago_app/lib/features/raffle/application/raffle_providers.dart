import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/auth_providers.dart';
import '../../../core/firebase/firebase_providers.dart';
import '../../../core/links/open_external_url.dart';
import '../domain/raffle.dart';
import '../domain/raffle_entry.dart';
import '../domain/raffle_logic.dart';
import '../domain/raffle_repository.dart';
import '../infrastructure/callable_raffle_service.dart';
import '../infrastructure/firestore_raffle_repository.dart';
import 'raffle_actions.dart';

final raffleRepositoryProvider = Provider<RaffleRepository>(
  (ref) => FirestoreRaffleRepository(ref.watch(firestoreProvider)),
);

final raffleServiceProvider = Provider<RaffleService>(
  (ref) => CallableRaffleService(),
);

final raffleActionsProvider = Provider<RaffleActions>(
  (ref) => RaffleActions(ref.watch(raffleServiceProvider)),
);

/// "Abrir Instagram": o abridor de link externo do app (trocado nos testes).
final raffleLinkOpenerProvider = Provider<Future<bool> Function(String)>(
  (ref) => openExternalUrl,
);

/// Relógio das telas (prazo e contagem regressiva), trocado nos testes.
final raffleClockProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);

/// Uid da sessão; vazio deslogado.
final raffleUidProvider = Provider.autoDispose<String>(
  (ref) => ref.watch(authProvider).valueOrNull?.uid.trim() ?? '',
);

/// Sorteios visíveis, na ordem da lista. Deslogado não lê nada (o app só
/// mostra sorteios com sessão; e o card do Hub não pode tocar o Firestore
/// antes dela).
final rafflesProvider = StreamProvider.autoDispose<List<Raffle>>((ref) {
  if (ref.watch(raffleUidProvider).isEmpty) {
    return Stream.value(const <Raffle>[]);
  }
  return ref
      .watch(raffleRepositoryProvider)
      .watchRaffles()
      .map(sortRafflesForList);
});

/// Sorteios abertos a inscrição agora (card de entrada do Hub).
final openRafflesProvider = Provider.autoDispose<List<Raffle>>((ref) {
  final raffles = ref.watch(rafflesProvider).valueOrNull ?? const <Raffle>[];
  final now = ref.watch(raffleClockProvider)();
  return List.unmodifiable(raffles.where((r) => raffleAcceptsEntries(r, now)));
});

/// Doc público do sorteio, ao vivo. `null` = não existe.
final raffleProvider = StreamProvider.autoDispose.family<Raffle?, String>(
  (ref, raffleId) => ref.watch(raffleRepositoryProvider).watchRaffle(raffleId),
);

/// Entrada do atleta logado, ao vivo (chances sobem quando amigos entram).
final raffleEntryProvider = StreamProvider.autoDispose
    .family<RaffleEntry?, String>((ref, raffleId) {
      final uid = ref.watch(raffleUidProvider);
      if (uid.isEmpty) return Stream.value(null);
      return ref
          .watch(raffleRepositoryProvider)
          .watchEntry(raffleId: raffleId, uid: uid);
    });

/// Requisitos conferidos pelo servidor. `null` deslogado.
final raffleEligibilityProvider = FutureProvider.autoDispose
    .family<RaffleEligibility?, String>((ref, raffleId) async {
      final uid = ref.watch(raffleUidProvider);
      if (uid.isEmpty) return null;
      return ref
          .watch(raffleServiceProvider)
          .eligibility(raffleId: raffleId, uid: uid);
    });

/// @ do Instagram já salvo no perfil (`users/{uid}.instagramHandle`).
final raffleSavedInstagramHandleProvider = FutureProvider.autoDispose<String?>((
  ref,
) async {
  final uid = ref.watch(raffleUidProvider);
  if (uid.isEmpty) return null;
  return ref.watch(raffleRepositoryProvider).fetchSavedInstagramHandle(uid);
});
