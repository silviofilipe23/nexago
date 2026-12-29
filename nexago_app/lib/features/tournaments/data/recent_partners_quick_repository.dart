import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/auth_providers.dart';
import '../../../core/firebase/firebase_providers.dart';
import '../../../core/profiles/app_user_profile.dart';
import '../../../core/profiles/users_repository.dart';
import '../domain/registration_partner_seat/recent_partners.dart';
import 'nexago_artifacts_paths.dart';

/// Lê até [limit] inscrições em que [uid] está.
typedef RecentInscriptionsReader =
    Future<List<RecentInscription>> Function(String uid, int limit);

typedef ProfilesReader =
    Future<Map<String, AppUserProfile>> Function(Iterable<String> uids);

/// Com quem o atleta já jogou, em duas consultas pequenas: as inscrições dele
/// e os perfis públicos de quem dividiu a inscrição.
///
/// `RecentPartnersRepository` responde o mesmo lendo a coleção inteira de
/// inscrições; esta tela abre a cada inscrição e não pode pagar isso.
class RecentPartnersQuickRepository {
  const RecentPartnersQuickRepository({
    required this.readInscriptions,
    required this.readProfiles,
  });

  final RecentInscriptionsReader readInscriptions;
  final ProfilesReader readProfiles;

  /// Teto de inscrições lidas. Sem índice com data a consulta não ordena: quem
  /// tem mais que isto vê as mais recentes entre as lidas.
  static const int inscriptionsLimit = 20;

  /// Cabe num `whereIn` só, com folga para o filtro de gênero da categoria.
  static const int profilesLimit = 10;

  Future<List<AppUserProfile>> load(String uid) async {
    if (uid.trim().isEmpty) return const [];
    final partners = recentPartnerUids(
      await readInscriptions(uid, inscriptionsLimit),
      uid: uid,
      max: profilesLimit,
    );
    if (partners.isEmpty) return const [];
    final profiles = await readProfiles(partners);
    return [
      for (final partner in partners)
        if (profiles[partner] case final profile?)
          if (isPartnerListableProfile(profile)) profile,
    ];
  }
}

/// A consulta usa o índice automático de `participantUids`, o mesmo de "Meus
/// torneios".
RecentInscriptionsReader firestoreRecentInscriptions(
  FirebaseFirestore firestore,
) => (uid, limit) async {
  final snap = await firestore
      .collection(NexagoArtifactsPaths.inscriptionsCollection())
      .where('participantUids', arrayContains: uid)
      .limit(limit)
      .get();
  return [for (final doc in snap.docs) _inscription(doc.data())];
};

RecentInscription _inscription(Map<String, dynamic> data) {
  final uids = data['participantUids'];
  final createdAt = data['createdAt'];
  return RecentInscription(
    participantUids: uids is List
        ? uids.whereType<String>().toList()
        : const [],
    createdAt: createdAt is Timestamp ? createdAt.toDate() : null,
    isWaitlisted: data['waitlist'] == true,
  );
}

final recentPartnersQuickRepositoryProvider =
    Provider<RecentPartnersQuickRepository>(
      (ref) => RecentPartnersQuickRepository(
        readInscriptions: firestoreRecentInscriptions(
          ref.watch(firestoreProvider),
        ),
        readProfiles: ref.watch(usersRepositoryProvider).getUsersByIds,
      ),
    );

const Duration _patience = Duration(seconds: 6);

/// As parceiras anteriores, uma carga por abertura. É atalho: se falhar ou
/// demorar, a tela segue sem elas.
final recentPartnersQuickProvider =
    FutureProvider.autoDispose<List<AppUserProfile>>((ref) async {
      final uid = ref.watch(
        authProvider.select((user) => user.valueOrNull?.uid ?? ''),
      );
      try {
        return await ref
            .watch(recentPartnersQuickRepositoryProvider)
            .load(uid)
            .timeout(_patience);
      } catch (_) {
        return const [];
      }
    });
