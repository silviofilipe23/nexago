import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/auth_providers.dart';
import '../../../core/firebase/firebase_providers.dart';
import '../../../core/links/open_external_url.dart';
import '../../tournaments/data/tournament_inscriptions_repository.dart';
import '../domain/prize_draw.dart';
import '../domain/prize_draw_entry.dart';
import '../domain/prize_draw_logic.dart';
import '../domain/prize_draw_repository.dart';
import '../infrastructure/callable_prize_draw_service.dart';
import '../infrastructure/firestore_prize_draw_repository.dart';
import 'prize_draw_actions.dart';

final prizeDrawRepositoryProvider = Provider<PrizeDrawRepository>(
  (ref) => FirestorePrizeDrawRepository(ref.watch(firestoreProvider)),
);

final prizeDrawServiceProvider = Provider<PrizeDrawService>(
  (ref) => CallablePrizeDrawService(),
);

/// "Abrir Instagram": o mesmo abridor de link externo do app (trocado nos
/// testes).
final prizeDrawLinkOpenerProvider = Provider<Future<bool> Function(String)>(
  (ref) => openExternalUrl,
);

final prizeDrawActionsProvider = Provider<PrizeDrawActions>(
  (ref) => PrizeDrawActions(ref.watch(prizeDrawServiceProvider)),
);

/// Uid da sessão; vazio deslogado.
final prizeDrawUidProvider = Provider.autoDispose<String>(
  (ref) => ref.watch(authProvider).valueOrNull?.uid.trim() ?? '',
);

/// Doc público do sorteio, ao vivo. `null` = torneio sem sorteio.
final prizeDrawProvider = StreamProvider.autoDispose.family<PrizeDraw?, String>(
  (ref, tournamentId) =>
      ref.watch(prizeDrawRepositoryProvider).watchDraw(tournamentId),
);

/// Entrada do atleta logado, ao vivo. `null` deslogado ou sem entrada.
final prizeDrawEntryProvider = StreamProvider.autoDispose
    .family<PrizeDrawEntry?, String>((ref, tournamentId) {
  final uid = ref.watch(prizeDrawUidProvider);
  if (uid.isEmpty) return Stream.value(null);
  return ref
      .watch(prizeDrawRepositoryProvider)
      .watchEntry(tournamentId: tournamentId, uid: uid);
});

/// Inscrição paga fora da lista de espera — só para travar o brinde antes de
/// tentar; quem decide é o `joinPrizeDraw`.
final prizeDrawIsRegisteredProvider = Provider.autoDispose.family<bool, String>(
  (ref, tournamentId) {
    final registrations = ref
            .watch(tournamentUserRegistrationsByCategoryProvider(tournamentId))
            .valueOrNull ??
        const <String, UserCategoryRegistration>{};
    final waitlist = ref
            .watch(tournamentUserWaitlistByCategoryProvider(tournamentId))
            .valueOrNull ??
        const <String, bool>{};
    return isRegisteredForPrizeDraw(
      paidByCategoryId: {
        for (final e in registrations.entries) e.key: e.value.isPaid,
      },
      waitlistByCategoryId: waitlist,
    );
  },
);

/// @ do Instagram já salvo no perfil (`users/{uid}.instagramHandle`).
final savedInstagramHandleProvider = FutureProvider.autoDispose<String?>((
  ref,
) async {
  final uid = ref.watch(prizeDrawUidProvider);
  if (uid.isEmpty) return null;
  return ref.watch(prizeDrawRepositoryProvider).fetchSavedInstagramHandle(uid);
});
