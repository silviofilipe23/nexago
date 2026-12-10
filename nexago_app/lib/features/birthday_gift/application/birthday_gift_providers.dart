import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/auth_providers.dart';
import '../../../core/firebase/firebase_providers.dart';
import '../domain/birthday_gift.dart';
import '../infrastructure/firestore_birthday_gift_repository.dart';

final birthdayGiftRepositoryProvider = Provider<BirthdayGiftRepository>(
  (ref) => FirestoreBirthdayGiftRepository(ref.watch(firestoreProvider)),
);

/// Relógio da Início e da tela do presente, trocado nos testes.
final birthdayGiftClockProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);

/// Uid da sessão; vazio deslogado.
final birthdayGiftUidProvider = Provider.autoDispose<String>(
  (ref) => ref.watch(authProvider).valueOrNull?.uid.trim() ?? '',
);

/// O presente de um ano do atleta logado (`null` = não tem).
final birthdayGiftProvider =
    StreamProvider.autoDispose.family<BirthdayGift?, int>((ref, year) {
  final uid = ref.watch(birthdayGiftUidProvider);
  if (uid.isEmpty) return Stream.value(null);
  return ref.watch(birthdayGiftRepositoryProvider).watch(uid, year);
});

/// O presente que a Início mostra: o deste ano ou o do ano passado ainda
/// valendo (aniversário no fim de dezembro, cupom vence em janeiro).
final activeBirthdayGiftProvider = Provider.autoDispose<BirthdayGift?>((ref) {
  final now = ref.watch(birthdayGiftClockProvider)();
  return activeBirthdayGift([
    ref.watch(birthdayGiftProvider(now.year)).valueOrNull,
    ref.watch(birthdayGiftProvider(now.year - 1)).valueOrNull,
  ], now);
});
