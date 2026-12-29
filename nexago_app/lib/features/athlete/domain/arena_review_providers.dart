import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/auth/auth_providers.dart';
import '../../../core/formatting/app_date_format.dart';
import 'package:nexago_app/core/firebase/firebase_providers.dart';
import '../../arenas/domain/my_booking_item.dart';
import '../../arenas/domain/my_bookings_providers.dart';
import '../data/arena_review_prompt_store.dart';
import '../data/arena_review_service.dart';
import 'arena_reputation.dart';
import 'arena_review.dart';
import 'arena_review_eligibility.dart';
import 'arena_review_form_logic.dart';

String _readString(Map<String, dynamic> data, List<String> keys) {
  for (final key in keys) {
    final raw = data[key];
    if (raw is String && raw.trim().isNotEmpty) return raw.trim();
  }
  return '';
}

bool _isPlaceholderLabel(String value, List<String> placeholders) {
  final v = value.trim().toLowerCase();
  if (v.isEmpty) return true;
  return placeholders.any((p) => p.toLowerCase() == v);
}

final arenaReviewServiceProvider = Provider<ArenaReviewService>((ref) {
  return ArenaReviewService(ref.watch(firestoreProvider));
});

/// Reservas cujo convite o atleta dispensou ("Agora não") nesta sessão: some na hora,
/// sem esperar o aparelho gravar. O que vale entre aberturas do app é
/// [persistedDismissedArenaReviewsProvider].
final dismissedArenaReviewsProvider = StateProvider<Set<String>>((ref) => const {});

final arenaReviewPromptStoreProvider = Provider<ArenaReviewPromptStore>(
  (ref) => SharedPrefsArenaReviewPromptStore(),
);

/// Dispensas gravadas no aparelho para a conta atual: reabrir o app não traz de volta
/// o convite de uma reserva que o atleta já dispensou.
final persistedDismissedArenaReviewsProvider =
    FutureProvider.autoDispose<Set<String>>((ref) async {
  final userId = ref.watch(authProvider).valueOrNull?.uid ?? '';
  if (userId.isEmpty) return const {};
  return ref.watch(arenaReviewPromptStoreProvider).dismissed(userId);
});

/// "Agora não": esconde já e grava no aparelho. Chamar só quando a dispensa vale (o
/// "Desfazer" da Agenda já passou): não há como desgravar.
Future<void> dismissArenaReviewPrompt(
  ProviderContainer container,
  String bookingId,
) {
  container
      .read(dismissedArenaReviewsProvider.notifier)
      .update((ids) => {...ids, bookingId});
  return storeArenaReviewDismissal(container, bookingId);
}

/// Só grava no aparelho. Para quem está se desmontando, quando mexer em
/// [dismissedArenaReviewsProvider] já não é permitido.
Future<void> storeArenaReviewDismissal(
  ProviderContainer container,
  String bookingId,
) async {
  final userId = container.read(authProvider).valueOrNull?.uid ?? '';
  if (userId.isEmpty) return;
  final store = container.read(arenaReviewPromptStoreProvider);
  try {
    await store.dismiss(userId, bookingId);
  } on Exception {
    // Falhou gravar no aparelho: nesta sessão o convite já sumiu; volta só ao reabrir.
  }
}

/// Reservas avaliadas nesta sessão: o cartão e o botão somem na hora, sem esperar a
/// consulta ao servidor.
final locallyReviewedBookingsProvider =
    StateProvider<Set<String>>((ref) => const {});

/// Ids das reservas, entre [bookingIds], que o atleta já avaliou (lotes de 10 do `in`).
Future<Set<String>> _reviewedBookingIds(
  FirebaseFirestore firestore,
  String userId,
  List<String> bookingIds,
) async {
  final reviewed = <String>{};
  for (var i = 0; i < bookingIds.length; i += 10) {
    final chunk = bookingIds.sublist(
      i,
      i + 10 > bookingIds.length ? bookingIds.length : i + 10,
    );
    final reviews = await firestore
        .collection('arena_reviews')
        .where('userId', isEqualTo: userId)
        .where('bookingId', whereIn: chunk)
        .get();
    for (final doc in reviews.docs) {
      final bid = (doc.data()['bookingId'] as String?)?.trim();
      if (bid != null && bid.isNotEmpty) reviewed.add(bid);
    }
  }
  return reviewed;
}

/// Convite "Como foi o jogo?" de Minhas reservas: a reserva concluída mais recente
/// (até 30 dias), ainda sem avaliação e não dispensada.
final pendingReviewProvider =
    FutureProvider.autoDispose<PendingArenaReview?>((ref) async {
  final userId = ref.watch(authProvider).valueOrNull?.uid;
  if (userId == null || userId.isEmpty) return null;
  final bookings = await ref.watch(myBookingsStreamProvider.future);
  final dismissed = ref.watch(dismissedArenaReviewsProvider);
  final persisted =
      await ref.watch(persistedDismissedArenaReviewsProvider.future);
  final local = ref.watch(locallyReviewedBookingsProvider);
  final now = DateTime.now();
  final windowStart = now.subtract(arenaReviewPromptWindow);

  final candidates = bookings.where((b) {
    if (!canOfferArenaReview(b, now)) return false;
    final endsAt = arenaReviewEndsAt(
      dateRaw: b.dateRaw,
      startTime: b.startTime,
      endTime: b.endTime,
    );
    return endsAt != null && !endsAt.isBefore(windowStart);
  }).toList(growable: false);
  if (candidates.isEmpty) return null;

  final firestore = ref.watch(firestoreProvider);
  final reviewed = await _reviewedBookingIds(
    firestore,
    userId,
    candidates.map((b) => b.id).toList(growable: false),
  );
  final picked = pickPendingArenaReview(
    candidates,
    excludedBookingIds: {...reviewed, ...dismissed, ...persisted, ...local},
    now: now,
  );
  if (picked == null) return null;
  return _loadReviewTarget(firestore, picked.id, fallback: picked);
});

/// Alvo da tela "Avaliar reserva" (`/booking/:bookingId/review`), aberta pelo cartão,
/// pelo detalhe da reserva ou pelo push `arena_review_request`. Null quando a reserva
/// não existe ou não tem arena.
final arenaReviewTargetProvider = FutureProvider.autoDispose
    .family<PendingArenaReview?, String>((ref, bookingId) async {
  final bid = bookingId.trim();
  if (bid.isEmpty) return null;
  return _loadReviewTarget(
    ref.watch(firestoreProvider),
    bid,
    coverOf: (arenaId) => ref.watch(arenaReviewCoverProvider(arenaId).future),
  );
});

/// Situação da reserva para o botão de avaliar (detalhe e tela de avaliar).
enum ArenaBookingReviewStatus { reviewed, notReviewed }

final arenaBookingReviewStatusProvider = FutureProvider.autoDispose
    .family<ArenaBookingReviewStatus, String>((ref, bookingId) async {
  final bid = bookingId.trim();
  if (ref.watch(locallyReviewedBookingsProvider).contains(bid)) {
    return ArenaBookingReviewStatus.reviewed;
  }
  final userId = ref.watch(authProvider).valueOrNull?.uid ?? '';
  if (bid.isEmpty || userId.isEmpty) return ArenaBookingReviewStatus.notReviewed;
  final reviewed = await _reviewedBookingIds(
    ref.watch(firestoreProvider),
    userId,
    [bid],
  );
  return reviewed.contains(bid)
      ? ArenaBookingReviewStatus.reviewed
      : ArenaBookingReviewStatus.notReviewed;
});

/// A foto não segura a tela: passado isto, ela abre só com as luzes.
const _coverTimeout = Duration(seconds: 2);

/// Capa no cadastro da arena, para a reserva que não a traz (quase todas). A ilha da
/// Agenda e a tela de avaliar leem daqui: com a primeira aberta, a segunda não lê de novo.
final arenaReviewCoverProvider =
    FutureProvider.autoDispose.family<String?, String>(
  (ref, arenaId) => _loadArenaCover(ref.watch(firestoreProvider), arenaId),
);

/// A tela abre sem a capa se a leitura falhar.
Future<String?> _loadArenaCover(
  FirebaseFirestore firestore,
  String arenaId,
) async {
  try {
    final doc = await firestore
        .collection('arenas')
        .doc(arenaId)
        .get()
        .timeout(_coverTimeout);
    return arenaReviewCoverFrom(doc.data());
  } on FirebaseException {
    return null;
  } on TimeoutException {
    return null;
  }
}

/// Lê a reserva e resolve nomes de arena e quadra que vierem vazios. [coverOf]
/// busca a capa da arena quando a reserva não a traz.
Future<PendingArenaReview?> _loadReviewTarget(
  FirebaseFirestore firestore,
  String bookingId, {
  MyBookingItem? fallback,
  Future<String?> Function(String arenaId)? coverOf,
}) async {
  final bookingDoc =
      await firestore.collection('arenaBookings').doc(bookingId).get();
  final data = bookingDoc.data() ?? <String, dynamic>{};
  if (!bookingDoc.exists && fallback == null) return null;

  String pick(List<String> keys, String fallbackValue) {
    final value = _readString(data, keys);
    return value.isNotEmpty ? value : fallbackValue.trim();
  }

  final arenaId = pick(['arenaId', 'arena_id', 'idArena'], fallback?.arenaId ?? '');
  if (arenaId.isEmpty) return null;
  var arenaName = pick(['arenaName', 'arena', 'nomeArena'], fallback?.arenaName ?? '');
  var courtName = pick(['courtName', 'court', 'nomeQuadra'], fallback?.courtName ?? '');
  final courtId = _readString(data, ['courtId', 'court_id', 'idQuadra']);
  final rawDate = data['date'];
  final dateRaw = rawDate is Timestamp
      ? calendarDateKey(rawDate.toDate())
      : pick(['date', 'bookingDate', 'data'], fallback?.dateRaw ?? '');
  final startTime = pick(['startTime', 'start', 'horaInicio'], fallback?.startTime ?? '');
  final endTime = pick(['endTime', 'end', 'horaFim'], fallback?.endTime ?? '');
  final status = pick(['status'], fallback?.rawStatus ?? '');

  var coverUrl = arenaReviewCoverFrom(data) ?? fallback?.coverUrl;
  if (_isPlaceholderLabel(arenaName, ['Arena'])) {
    final arenaDoc = await firestore.collection('arenas').doc(arenaId).get();
    coverUrl ??= arenaReviewCoverFrom(arenaDoc.data());
    final resolved =
        _readString(arenaDoc.data() ?? {}, ['name', 'arenaName', 'title', 'nome']);
    arenaName = resolved.isNotEmpty ? resolved : 'Arena';
  }
  if (_isPlaceholderLabel(courtName, ['Quadra']) && courtId.isNotEmpty) {
    final courtDoc = await firestore
        .collection('arenas')
        .doc(arenaId)
        .collection('courts')
        .doc(courtId)
        .get();
    final resolved =
        _readString(courtDoc.data() ?? {}, ['name', 'courtName', 'title', 'nome']);
    if (resolved.isNotEmpty) courtName = resolved;
  }

  // A reserva quase nunca grava a capa; quem tem é o cadastro da arena.
  if (coverOf != null) coverUrl ??= await coverOf(arenaId);

  return PendingArenaReview(
    bookingId: bookingId,
    arenaId: arenaId,
    arenaName: arenaName,
    courtName: courtName,
    dateRaw: dateRaw,
    startTime: startTime,
    endTime: endTime,
    ownerUid: _readString(data, ['athleteId', 'bookingAthleteId']),
    rawStatus: status,
    courtId: courtId,
    sport: pick(['sport', 'esporte'], fallback?.sport ?? ''),
    coverUrl: coverUrl,
  );
}

final arenaReviewsStreamProvider = StreamProvider.autoDispose
    .family<List<ArenaReview>, String>((ref, arenaId) {
  final aid = arenaId.trim();
  if (aid.isEmpty) return Stream.value(const []);
  final firestore = ref.watch(firestoreProvider);
  return firestore
      .collection('arena_reviews')
      .where('arenaId', isEqualTo: aid)
      .snapshots()
      .asyncMap((snap) async {
    final items = snap.docs.map(ArenaReview.fromFirestore).toList();
    items.sort((a, b) {
      final aMs = a.createdAt?.millisecondsSinceEpoch ?? 0;
      final bMs = b.createdAt?.millisecondsSinceEpoch ?? 0;
      return bMs.compareTo(aMs);
    });
    final capped = items.length > 50
        ? items.sublist(0, 50)
        : List<ArenaReview>.from(items);

    final userIds = capped
        .map((e) => e.userId.trim())
        .where((e) => e.isNotEmpty)
        .toSet()
        .toList(growable: false);
    final userNames = <String, String>{};
    final userAvatars = <String, String>{};
    for (var i = 0; i < userIds.length; i += 10) {
      final chunk =
          userIds.sublist(i, i + 10 > userIds.length ? userIds.length : i + 10);
      final usersSnap = await firestore
          .collection('public_profiles')
          .where(FieldPath.documentId, whereIn: chunk)
          .get();
      for (final doc in usersSnap.docs) {
        final data = doc.data();
        final name = (data['name'] as String?)?.trim();
        if (name != null && name.isNotEmpty) userNames[doc.id] = name;
        final avatar = ArenaReview.avatarUrlFromUserData(data);
        if (avatar != null) userAvatars[doc.id] = avatar;
      }
    }

    return List.unmodifiable(
      capped.map(
        (r) => r.copyWith(
          athleteName: userNames[r.userId],
          athleteAvatarUrl: userAvatars[r.userId],
        ),
      ),
    );
  });
});

final arenaReviewsProvider = StreamProvider.autoDispose
    .family<List<ArenaReview>, String>((ref, arenaId) {
  return ref.watch(arenaReviewsStreamProvider(arenaId).stream);
});

final arenaReputationProvider =
    StreamProvider.autoDispose.family<ArenaReputation?, String>((ref, arenaId) {
  final aid = arenaId.trim();
  if (aid.isEmpty) return Stream.value(null);
  final firestore = ref.watch(firestoreProvider);
  return firestore
      .collection('arena_reputation')
      .doc(aid)
      .snapshots()
      .map((doc) => doc.exists ? ArenaReputation.fromFirestore(doc) : null);
});

final reviewLikesProvider =
    StreamProvider.autoDispose.family<int, String>((ref, reviewId) {
  final rid = reviewId.trim();
  if (rid.isEmpty) return Stream.value(0);
  return ref
      .watch(firestoreProvider)
      .collection('arena_reviews')
      .doc(rid)
      .snapshots()
      .map((doc) => (doc.data()?['likesCount'] as num?)?.toInt() ?? 0);
});

final reviewLikedByMeProvider =
    StreamProvider.autoDispose.family<bool, String>((ref, reviewId) {
  final rid = reviewId.trim();
  final uid = ref.watch(authProvider).valueOrNull?.uid.trim() ?? '';
  if (rid.isEmpty || uid.isEmpty) return Stream.value(false);
  return ref
      .watch(firestoreProvider)
      .collection('arena_reviews')
      .doc(rid)
      .collection('likes')
      .doc(uid)
      .snapshots()
      .map((doc) => doc.exists);
});

final recentArenaReviewerProvider =
    StreamProvider.autoDispose.family<String?, String>((ref, arenaId) {
  final aid = arenaId.trim();
  if (aid.isEmpty) return Stream.value(null);
  final firestore = ref.watch(firestoreProvider);
  return firestore
      .collection('arena_reviews')
      .where('arenaId', isEqualTo: aid)
      .snapshots()
      .asyncMap((snap) async {
    if (snap.docs.isEmpty) return null;
    final docs = [...snap.docs]..sort((a, b) {
        final aTs = a.data()['createdAt'];
        final bTs = b.data()['createdAt'];
        final aMs = aTs is Timestamp ? aTs.millisecondsSinceEpoch : 0;
        final bMs = bTs is Timestamp ? bTs.millisecondsSinceEpoch : 0;
        return bMs.compareTo(aMs);
      });
    final data = docs.first.data();
    final userId = (data['userId'] as String?)?.trim() ?? '';
    if (userId.isEmpty) return null;
    final userDoc =
        await firestore.collection('public_profiles').doc(userId).get();
    final name = (userDoc.data()?['name'] as String?)?.trim();
    if (name == null || name.isEmpty) return null;
    return 'Avaliado recentemente por $name';
  });
});
