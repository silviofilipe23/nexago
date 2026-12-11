import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/auth_providers.dart';
import '../data/friendly_match_repository.dart';
import 'friendly_match_logic.dart';
import 'friendly_match_models.dart';

export '../data/friendly_match_repository.dart'
    show friendlyMatchRepositoryProvider;
export '../data/friendly_match_service.dart'
    show friendlyMatchServiceProvider, FriendlyMatchActionException;

/// Uid autenticado (vazio deixa os streams vazios sem quebrar as rules).
String _uidOf(Ref ref) => ref.watch(authProvider).value?.uid.trim() ?? '';

Stream<List<FriendlyMatch>> _emptyWhenLoggedOut(
  String uid,
  Stream<List<FriendlyMatch>> Function(String uid) source,
) {
  if (uid.isEmpty) return Stream.value(const []);
  return source(uid);
}

/// Config do recurso (kill-switch `enabled` + janelas).
final friendlyMatchConfigProvider = StreamProvider<FriendlyMatchConfig>((ref) {
  return ref.watch(friendlyMatchRepositoryProvider).watchConfig();
});

/// Jogos em que tenho vaga pendente (convites recebidos, inclusive os que
/// eu contrapropus). Traz também convites já encerrados — filtrar por status.
final friendlyMatchInvitedProvider = StreamProvider<List<FriendlyMatch>>((ref) {
  final repo = ref.watch(friendlyMatchRepositoryProvider);
  final uid = _uidOf(ref);
  return _emptyWhenLoggedOut(uid, repo.invitedMatches);
});

/// Jogos ainda montando o grupo que organizo ou em que já aceitei a vaga.
final friendlyMatchFillingProvider = StreamProvider<List<FriendlyMatch>>((ref) {
  final repo = ref.watch(friendlyMatchRepositoryProvider);
  final uid = _uidOf(ref);
  return _emptyWhenLoggedOut(uid, repo.fillingMatches);
});

/// Jogos vivos (confirmados + aguardando avaliação).
final friendlyMatchActiveProvider = StreamProvider<List<FriendlyMatch>>((ref) {
  final repo = ref.watch(friendlyMatchRepositoryProvider);
  final uid = _uidOf(ref);
  return _emptyWhenLoggedOut(uid, repo.activeMatches);
});

final _participantHistoryProvider = StreamProvider<List<FriendlyMatch>>((ref) {
  final repo = ref.watch(friendlyMatchRepositoryProvider);
  final uid = _uidOf(ref);
  return _emptyWhenLoggedOut(uid, repo.historyMatches);
});

/// Detalhe reativo de um jogo.
final friendlyMatchProvider =
    StreamProvider.family<FriendlyMatch?, String>((ref, matchId) {
  return ref.watch(friendlyMatchRepositoryProvider).watchMatch(matchId);
});

/// Avaliações enviadas nesta sessão, por jogo (`matchId` → avaliados). O app
/// não lê as notas privadas, então sem isto o botão "Avaliar" voltaria até o
/// reveal do par.
final friendlyMatchSubmittedReviewsProvider =
    StateProvider<Map<String, Set<String>>>((ref) => const {});

/// Junta listas de várias consultas: erro de uma derruba a lista, loading
/// espera todas, duplicatas (mesmo jogo em duas consultas) viram uma.
AsyncValue<List<FriendlyMatch>> _mergeMatches(
  List<AsyncValue<List<FriendlyMatch>>> sources,
  bool Function(FriendlyMatch match) keep,
) {
  for (final source in sources) {
    if (source.hasError) {
      return AsyncValue.error(
          source.error!, source.stackTrace ?? StackTrace.current);
    }
  }
  if (sources.any((s) => s.isLoading && !s.hasValue)) {
    return const AsyncValue.loading();
  }
  final byId = <String, FriendlyMatch>{};
  for (final source in sources) {
    for (final match in source.value ?? const <FriendlyMatch>[]) {
      if (keep(match)) byId[match.id] = match;
    }
  }
  return AsyncValue.data(byId.values.toList());
}

int _newestFirst(FriendlyMatch a, FriendlyMatch b) =>
    (b.createdAt ?? b.scheduledAt).compareTo(a.createdAt ?? a.scheduledAt);

/// Jogos ainda montando o grupo, de qualquer papel (organizador, convidado
/// pendente ou quem já aceitou), sem repetição.
final _openMatchesProvider = Provider<AsyncValue<List<FriendlyMatch>>>((ref) {
  return _mergeMatches(
    [
      ref.watch(friendlyMatchInvitedProvider),
      ref.watch(friendlyMatchFillingProvider),
    ],
    (match) => match.status == FriendlyMatchStatus.filling,
  );
});

/// "Recebidos" do hub: tudo que espera MINHA resposta — convite numa vaga
/// minha ou, como organizador, a contraproposta do convidado.
final friendlyMatchInboxProvider =
    Provider<AsyncValue<List<FriendlyMatch>>>((ref) {
  final uid = _uidOf(ref);
  final now = DateTime.now();
  return ref.watch(_openMatchesProvider).whenData((matches) => matches
      .where(
          (m) => nextActionFor(uid, m, now) == FriendlyMatchNextAction.respond)
      .toList()
    ..sort(_newestFirst));
});

/// "Enviados": jogos montando o grupo que não esperam resposta minha —
/// organizo (aguardando convidados ou com vaga a repor) ou já aceitei.
final friendlyMatchOutboxProvider =
    Provider<AsyncValue<List<FriendlyMatch>>>((ref) {
  final uid = _uidOf(ref);
  final now = DateTime.now();
  const outboxActions = {
    FriendlyMatchNextAction.waitingResponse,
    FriendlyMatchNextAction.fillOpenSlot,
  };
  return ref.watch(_openMatchesProvider).whenData((matches) => matches
      .where((m) => outboxActions.contains(nextActionFor(uid, m, now)))
      .toList()
    ..sort(_newestFirst));
});

/// Histórico (estados terminais), mais recente primeiro. Inclui convites que
/// recebi e foram retirados/não fecharam antes de eu responder.
final friendlyMatchHistoryProvider =
    Provider<AsyncValue<List<FriendlyMatch>>>((ref) {
  return _mergeMatches(
    [
      ref.watch(_participantHistoryProvider),
      ref.watch(friendlyMatchInvitedProvider),
    ],
    (match) => match.status.isTerminal,
  ).whenData((matches) =>
      matches..sort((a, b) => b.scheduledAt.compareTo(a.scheduledAt)));
});

/// Badge: quantos itens aguardam ação minha (responder, repor vaga,
/// check-in, avaliar).
///
/// Erro de leitura conta como nada pendente (`valueOrNull`): quem mostra o
/// selo (a porta Bora Jogar da aba Jogar) não pode quebrar a tela inteira.
final friendlyMatchPendingCountProvider = Provider<int>((ref) {
  final uid = _uidOf(ref);
  if (uid.isEmpty) return 0;
  final inbox = ref.watch(friendlyMatchInboxProvider).valueOrNull ?? const [];
  final outbox = ref.watch(friendlyMatchOutboxProvider).valueOrNull ?? const [];
  final active = ref.watch(friendlyMatchActiveProvider).valueOrNull ?? const [];
  final submitted = ref.watch(friendlyMatchSubmittedReviewsProvider);
  final now = DateTime.now();
  var count = inbox.length;
  for (final match in outbox) {
    if (nextActionFor(uid, match, now) ==
        FriendlyMatchNextAction.fillOpenSlot) {
      count++;
    }
  }
  for (final match in active) {
    final action = nextActionFor(
      uid,
      match,
      now,
      submittedReviewees: submitted[match.id] ?? const {},
    );
    if (action == FriendlyMatchNextAction.review ||
        action == FriendlyMatchNextAction.checkInAvailable) {
      count++;
    }
  }
  return count;
});
