import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/auth/auth_providers.dart';
import '../../../../core/errors/friendly_error_message.dart';
import '../../../../core/observability/flow_error_log.dart';
import '../../../tournaments/data/tournament_partner_invite_service.dart';
import '../../../tournaments/domain/tournament_discovery_providers.dart';
import '../../data/athlete_notifications_repository.dart';
import '../athlete_inbox_notification.dart';
import '../athlete_notifications_providers.dart';
import 'notification_triage.dart';
import 'notification_triage_logic.dart';
import 'notification_triage_rules.dart';
import 'notification_triage_session.dart';

/// Quanto tempo o "Desfazer" fica de pé antes de gravar a dispensa.
const Duration kTriageUndoWindow = Duration(seconds: 5);

/// Quanto tempo o desfecho da recusa fica no cartão antes de ele sair.
const Duration kTriageOutcomeHold = Duration(milliseconds: 2400);

typedef TriageTimerFactory =
    Timer Function(Duration duration, void Function() callback);

/// Relógio da tela. Os testes trocam.
final notificationTriageClockProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);

/// Temporizador da tela (desfazer, desfecho, virada do minuto). Os testes
/// trocam.
final notificationTriageTimerProvider = Provider<TriageTimerFactory>(
  (ref) => Timer.new,
);

/// A tela de notificações: o único valor que a página assiste.
///
/// Carregando ou com erro enquanto o inbox não chega. As intenções ficam em
/// [notificationTriageControllerProvider].
final notificationTriageProvider =
    Provider.autoDispose<AsyncValue<NotificationTriage>>((ref) {
      final session = ref.watch(notificationTriageControllerProvider);
      final now = ref.watch(_minuteProvider);
      // Sem conta resolvida o inbox responde vazio, que não quer dizer nada.
      if (ref.watch(_uidProvider).isEmpty) return const AsyncLoading();
      final inbox = ref.watch(athleteNotificationsProvider);
      final items = inbox.valueOrNull;
      // Recarga ou erro depois do primeiro valor não apaga o que já se via.
      if (items == null) {
        // Tentando de novo depois de um erro, é carregando outra vez.
        return inbox.hasError && !inbox.isLoading
            ? AsyncError(inbox.error!, inbox.stackTrace ?? StackTrace.empty)
            : const AsyncLoading();
      }
      return AsyncData(
        buildNotificationTriage(
          items: items,
          now: now,
          session: session,
          tournamentName: (id) => ref.watch(_tournamentNameProvider(id)),
        ),
      );
    });

final notificationTriageControllerProvider =
    NotifierProvider.autoDispose<
      NotificationTriageController,
      NotificationTriageSession
    >(NotificationTriageController.new);

final _uidProvider = Provider.autoDispose<String>(
  (ref) => ref.watch(authProvider).valueOrNull?.uid.trim() ?? '',
);

/// Um documento por torneio empilhado, do mesmo provider (com cache) do
/// detalhe do torneio.
final _tournamentNameProvider = Provider.autoDispose.family<String?, String>(
  (ref, id) => ref.watch(
    tournamentDetailProvider(id).select((detail) => detail.valueOrNull?.name),
  ),
);

/// A ordem do baralho enquanto o app estiver aberto; zera na troca de conta.
final _deckOrderProvider = StateProvider<TriageDeckOrder>((ref) {
  ref.watch(authProvider.select((user) => user.valueOrNull?.uid));
  return const TriageDeckOrder();
});

/// A hora, virando junto com o minuto: a contagem anda e o lembrete sai
/// sozinho.
final _minuteProvider = NotifierProvider.autoDispose<_Minute, DateTime>(
  _Minute.new,
);

class _Minute extends AutoDisposeNotifier<DateTime> {
  Timer? _timer;

  @override
  DateTime build() {
    ref.onDispose(() => _timer?.cancel());
    return _tick();
  }

  DateTime _tick() {
    final now = ref.read(notificationTriageClockProvider)();
    _timer = ref.read(notificationTriageTimerProvider)(
      Duration(seconds: 60 - now.second),
      () => state = _tick(),
    );
    return now;
  }
}

/// O que o atleta faz na tela de notificações. Abrir o destino é da página.
///
/// Nenhuma gravação precisa ser esperada antes de navegar: sem internet o
/// Firestore só confirma quando a conexão volta.
class NotificationTriageController
    extends AutoDisposeNotifier<NotificationTriageSession> {
  /// Muda a cada conta e ao fechar a tela: resposta que chega depois não mexe
  /// num estado que já não é dela.
  Object? _visit;
  Timer? _undoTimer;
  Set<String> _pendingDismissal = const {};
  Map<String, Timer> _outcomeTimers = const {};
  late String _uid;
  late AthleteNotificationsRepository _repository;

  @override
  NotificationTriageSession build() {
    _uid = ref.watch(_uidProvider);
    _repository = ref.watch(athleteNotificationsRepositoryProvider);
    _visit = Object();
    ref.onDispose(_leave);
    return NotificationTriageSession(order: ref.read(_deckOrderProvider));
  }

  /// Fechou a tela (ou trocou de conta): grava a dispensa em aberto.
  void _leave() {
    _visit = null;
    for (final timer in _outcomeTimers.values) {
      timer.cancel();
    }
    _outcomeTimers = const {};
    _writePendingDismissal();
  }

  // ── Baralho ──

  /// "Depois": o cartão vai para o fim.
  void defer(String id) => _setOrder(state.defer(id));

  /// Traz o cartão para a frente.
  void bringToFront(String id) => _setOrder(state.bringToFront(id));

  void _setOrder(NotificationTriageSession next) {
    state = next;
    ref.read(_deckOrderProvider.notifier).state = next.order;
  }

  // ── Leitura ──

  void toggleUnreadOnly() =>
      state = state.copyWith(unreadOnly: !state.unreadOnly);

  void togglePile(String tournamentId) =>
      state = state.togglePile(tournamentId);

  /// Marca uma como lida; já lida, não grava.
  Future<void> markRead(String id) async {
    if (!(_notification(id)?.isUnread ?? false)) return;
    try {
      await _repository.markRead(_uid, id);
    } catch (error, stack) {
      recordFlowError('notification_triage:mark_read', error, stack);
    }
  }

  /// "Marcar lidas" da pilha. Devolve a mensagem de erro, ou `null`.
  Future<String?> markPileRead(String tournamentId) => _markAllRead([
    for (final item in _pileItems(tournamentId))
      if (item.isUnread) item.notification,
  ], action: 'Não foi possível marcar a pilha como lida');

  /// "Ler tudo": novidades e relógio; o que espera resposta fica. Desliga o
  /// "Só não lidas". Devolve a mensagem de erro, ou `null`.
  Future<String?> readAll() {
    final targets = _triage.readAllTargets;
    state = state.copyWith(unreadOnly: false);
    return _markAllRead(
      targets,
      action: 'Não foi possível marcar tudo como lido',
    );
  }

  Future<String?> _markAllRead(
    List<AthleteInboxNotification> items, {
    required String action,
  }) async {
    if (items.isEmpty) return null;
    try {
      await _repository.markAllRead(_uid, items);
      return null;
    } catch (error) {
      return friendlyErrorMessage(
        error,
        action: action,
        logReason: 'notification_triage:mark_all_read',
      );
    }
  }

  // ── Dispensar ──

  /// Dispensa uma, do baralho ou de Novidades.
  void dismiss(String id) =>
      _dismiss({if (_notification(id) != null) id}, TriageDismissalKind.single);

  /// "Limpar pilha".
  void dismissPile(String tournamentId) => _dismiss({
    for (final item in _pileItems(tournamentId)) item.id,
  }, TriageDismissalKind.pile);

  /// "Limpar novidades": as que estão à vista; não toca no baralho.
  void clearNews() => _dismiss({
    for (final entry in _triage.news)
      ...switch (entry) {
        TriageNewsRow(:final item) => [item.id],
        TriageNewsPile(:final items) => [for (final item in items) item.id],
      },
  }, TriageDismissalKind.news);

  void _dismiss(Set<String> ids, TriageDismissalKind kind) {
    if (ids.isEmpty) return;
    // Um aviso por vez: a dispensa anterior perde o "Desfazer" e grava já.
    _writePendingDismissal();
    _pendingDismissal = ids;
    state = state.dismiss(ids, kind);
    _undoTimer = ref.read(notificationTriageTimerProvider)(
      kTriageUndoWindow,
      commitDismissal,
    );
  }

  /// "Desfazer": nada foi gravado, tudo volta ao lugar.
  void undoDismissal() {
    _undoTimer?.cancel();
    _pendingDismissal = const {};
    state = state.undoDismissal();
  }

  /// Grava a dispensa em aberto sem esperar o prazo. A página chama quando o
  /// app vai para segundo plano; fechar a tela já faz isto sozinho.
  void commitDismissal() {
    if (_pendingDismissal.isEmpty) return;
    _writePendingDismissal();
    state = state.closeUndo();
  }

  void _writePendingDismissal() {
    _undoTimer?.cancel();
    final ids = _pendingDismissal;
    _pendingDismissal = const {};
    for (final id in ids) {
      unawaited(_writeDismissal(id));
    }
  }

  Future<void> _writeDismissal(String id) async {
    final visit = _visit;
    try {
      await _repository.dismiss(_uid, id);
    } catch (error, stack) {
      recordFlowError('notification_triage:dismiss', error, stack);
      if (_isCurrent(visit)) state = state.restore(id);
    }
  }

  // ── Convite de dupla ──

  /// Recusa no próprio cartão ([TriageItem.declinesInPlace]). Deu certo: o
  /// desfecho fica [kTriageOutcomeHold] no cartão e ele desce para Novidades.
  /// Devolve a mensagem de erro, ou `null`.
  Future<String?> declineInvite(String id) async {
    const action = 'Não foi possível recusar o convite';
    final notification = _notification(id);
    if (notification == null || !canDeclineInPlace(notification)) {
      return '$action.';
    }
    if (state.declines.containsKey(id)) return null;

    final visit = _visit;
    final uid = _uid;
    final inviteId = notification.data['inviteId']!;
    state = state.withDecline(id, TriageDeclineStage.sending);
    try {
      await ref
          .read(tournamentPartnerInviteServiceProvider)
          .cancelInvite(inviteId, asDecline: true);
    } catch (error) {
      if (_isCurrent(visit)) state = state.withDecline(id, null);
      return friendlyErrorMessage(
        error,
        action: action,
        logReason: 'notification_triage:decline_invite',
      );
    }
    unawaited(_recordDecline(uid, inviteId));
    if (_isCurrent(visit)) _showOutcome(id);
    return null;
  }

  void _showOutcome(String id) {
    state = state.withDecline(id, TriageDeclineStage.declined);
    _outcomeTimers = {
      ..._outcomeTimers,
      id: ref.read(notificationTriageTimerProvider)(
        kTriageOutcomeHold,
        () => state = state.withDecline(id, TriageDeclineStage.settled),
      ),
    };
  }

  /// O convite já foi recusado: falhar aqui só deixa o inbox desatualizado.
  Future<void> _recordDecline(String uid, String inviteId) async {
    try {
      await _repository.recordPartnerInviteResponse(
        uid: uid,
        inviteId: inviteId,
        inviteResponse: 'declined',
      );
    } catch (error, stack) {
      recordFlowError('notification_triage:record_decline', error, stack);
    }
  }

  // ── Leitura do estado atual ──

  bool _isCurrent(Object? visit) => visit != null && identical(visit, _visit);

  List<AthleteInboxNotification> get _inbox =>
      ref.read(athleteNotificationsProvider).valueOrNull ?? const [];

  AthleteInboxNotification? _notification(String id) =>
      _inbox.where((n) => n.id == id).firstOrNull;

  /// Remontada aqui porque [notificationTriageProvider] depende deste
  /// controlador e não pode ser lido por ele.
  NotificationTriage get _triage => buildNotificationTriage(
    items: _inbox,
    now: ref.read(notificationTriageClockProvider)(),
    session: state,
  );

  List<TriageItem> _pileItems(String tournamentId) => [
    for (final entry in _triage.news)
      if (entry is TriageNewsPile && entry.tournamentId == tournamentId)
        ...entry.items,
  ];
}
