import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/auth_providers.dart';
import '../../../core/firebase/firebase_providers.dart';
import '../../../core/links/open_external_url.dart';
import '../domain/ladder.dart';
import '../domain/ladder_group.dart';
import '../domain/ladder_ranking.dart';
import '../domain/ladder_repository.dart';
import '../infrastructure/callable_ladder_service.dart';
import '../infrastructure/firestore_ladder_repository.dart';
import 'ladder_actions.dart';

final ladderRepositoryProvider = Provider<LadderRepository>(
  (ref) => FirestoreLadderRepository(ref.watch(firestoreProvider)),
);

final ladderServiceProvider = Provider<LadderService>(
  (ref) => CallableLadderService(),
);

final ladderActionsProvider = Provider<LadderActions>(
  (ref) => LadderActions(ref.watch(ladderServiceProvider)),
);

/// "Chamar no WhatsApp": o abridor de link externo (trocado nos testes).
final ladderLinkOpenerProvider = Provider<Future<bool> Function(String)>(
  (ref) => openExternalUrl,
);

/// Relógio das telas (prazos), trocado nos testes.
final ladderClockProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);

/// Uid da sessão; vazio deslogado.
final ladderUidProvider = Provider.autoDispose<String>(
  (ref) => ref.watch(authProvider).valueOrNull?.uid.trim() ?? '',
);

typedef LadderDivisionKey = ({String ladderId, String divisionId});
typedef LadderRoundKey = ({String ladderId, int round});
typedef LadderGroupKey = ({String ladderId, String groupId});

/// Rankings em rascunho ou rodando. Deslogado não lê nada (o card do Hub não
/// pode tocar o Firestore antes da sessão).
final activeLaddersProvider = StreamProvider.autoDispose<List<Ladder>>((ref) {
  if (ref.watch(ladderUidProvider).isEmpty) {
    return Stream.value(const <Ladder>[]);
  }
  return ref.watch(ladderRepositoryProvider).watchActiveLadders();
});

final ladderProvider = StreamProvider.autoDispose.family<Ladder?, String>(
  (ref, ladderId) => ref.watch(ladderRepositoryProvider).watchLadder(ladderId),
);

/// A ficha do atleta logado no ranking; `null` = não está nele.
final myLadderEntryProvider =
    StreamProvider.autoDispose.family<LadderEntry?, String>((ref, ladderId) {
  final uid = ref.watch(ladderUidProvider);
  if (uid.isEmpty) return Stream.value(null);
  return ref
      .watch(ladderRepositoryProvider)
      .watchEntry(ladderId: ladderId, uid: uid);
});

/// Os rankings em que o atleta está (ativo ou convidado), rodando primeiro.
/// Carregando, a lista fica vazia: o card do Hub só aparece com certeza.
final myLaddersProvider = Provider.autoDispose<AsyncValue<List<MyLadder>>>(
  (ref) {
    return ref.watch(activeLaddersProvider).whenData((ladders) {
      final mine = <MyLadder>[];
      for (final ladder in ladders) {
        final entry = ref.watch(myLadderEntryProvider(ladder.id)).valueOrNull;
        if (entry != null && isListed(entry)) {
          mine.add(MyLadder(ladder: ladder, entry: entry));
        }
      }
      return sortMyLadders(mine);
    });
  },
);

final ladderDivisionEntriesProvider =
    StreamProvider.autoDispose.family<List<LadderEntry>, LadderDivisionKey>(
  (ref, key) => ref.watch(ladderRepositoryProvider).watchDivisionEntries(
        ladderId: key.ladderId,
        divisionId: key.divisionId,
      ),
);

final ladderRoundGroupsProvider = StreamProvider.autoDispose
    .family<List<LadderGroup>, LadderRoundKey>((ref, key) {
  if (key.round <= 0) return Stream.value(const <LadderGroup>[]);
  return ref
      .watch(ladderRepositoryProvider)
      .watchRoundGroups(ladderId: key.ladderId, round: key.round);
});

/// Os grupos do atleta logado no ranking, da rodada mais recente à primeira.
final myLadderGroupsProvider =
    StreamProvider.autoDispose.family<List<LadderGroup>, String>(
  (ref, ladderId) {
    final uid = ref.watch(ladderUidProvider);
    if (uid.isEmpty) return Stream.value(const <LadderGroup>[]);
    return ref
        .watch(ladderRepositoryProvider)
        .watchAthleteGroups(ladderId: ladderId, uid: uid);
  },
);

final ladderGroupProvider =
    StreamProvider.autoDispose.family<LadderGroup?, LadderGroupKey>(
  (ref, key) => ref
      .watch(ladderRepositoryProvider)
      .watchGroup(ladderId: key.ladderId, groupId: key.groupId),
);

final ladderRoundProvider =
    StreamProvider.autoDispose.family<LadderRound?, LadderRoundKey>((ref, key) {
  if (key.round <= 0) return Stream.value(null);
  return ref
      .watch(ladderRepositoryProvider)
      .watchRound(ladderId: key.ladderId, round: key.round);
});
