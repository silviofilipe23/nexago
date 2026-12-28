import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/observability/analytics_service.dart';
import '../../../../../core/ui/app_snackbar.dart';
import '../../../data/friendly_match_service.dart';
import '../../../domain/friendly_match_models.dart';
import '../../../domain/friendly_match_providers.dart';
import '../../../domain/hub/invite_ticket_view.dart';
import '../friendly_match_athlete_picker_sheet.dart';
import '../friendly_match_counter_sheet.dart';
import '../friendly_match_review_sheet.dart';
import 'hub_motion.dart';
import 'hub_ticket_flow.dart';

/// As ações dos bilhetes: chama o servidor, avisa e conduz o bilhete até ele
/// sair da lista. Cada bilhete responde por si, sem travar os outros.
mixin HubTicketActions<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  HubTicketFlow _flow = const HubTicketFlow();
  final _timers = <Timer>{};

  HubTicketFlow get flow => _flow;

  @override
  void dispose() {
    for (final timer in _timers) {
      timer.cancel();
    }
    super.dispose();
  }

  /// O servidor mandou outra lista de Recebidos.
  void pruneFlow(Iterable<FriendlyMatch> received) {
    if (_flow.held.isEmpty) return;
    _setFlow(_flow.prune({for (final match in received) match.id}));
  }

  Future<void> acceptInvite(HubTicketEntry entry, int index) async {
    if (_flow.isBusy(entry.id)) return;
    final service = ref.read(friendlyMatchServiceProvider);
    final analytics = ref.read(analyticsServiceProvider);
    _setFlow(_flow.hold(entry, index));
    final done = await _attempt(() => service.acceptInvite(entry.id));
    if (done) {
      _log(
        analytics.logFriendlyMatchInviteAccepted(
          wasCounter: entry.match.isCountered,
        ),
      );
    }
    if (!mounted) return;
    if (!done) return _setFlow(_flow.release(entry.id));
    _setFlow(_flow.advance(entry.id, HubTicketStage.confirmed));
    _after(
      HubMotion.confirmHold,
      () => _leave(
        entry.id,
        HubTicketStage.leavingAccepted,
        landsIn: entry.view.accepted?.landsIn,
      ),
    );
  }

  Future<void> declineInvite(HubTicketEntry entry, int index) => _dismiss(
        entry,
        index,
        (service) => service.declineInvite(entry.id),
        success: 'Convite recusado.',
      );

  /// "Sugerir 10:00": a folha de contraproposta, já nesse horário.
  Future<void> suggestTime(HubTicketEntry entry, int index) async {
    final alternative = entry.view.alternative;
    if (alternative == null || _flow.isBusy(entry.id)) return;
    final result = await showFriendlyMatchCounterSheet(
      context,
      initialTime: alternative.time,
    );
    if (result == null || !mounted) return;
    await _dismiss(
      entry,
      index,
      (service) => service.counterInvite(
        matchId: entry.id,
        scheduledAt: result.scheduledAt,
        message: result.message,
      ),
      success: 'Contraproposta enviada.',
    );
  }

  /// O botão único do bilhete.
  Future<void> runAction(HubTicketEntry entry) async {
    final action = entry.view.action;
    if (action == null || _flow.isBusy(entry.id)) return;
    switch (action) {
      case InviteTicketAction(kind: InviteTicketActionKind.checkIn):
        await _checkIn(entry.match);
      case InviteTicketAction(:final slotIndex?):
        await _fillSlot(entry.match, slotIndex);
      case InviteTicketAction(:final revieweeUid?):
        await _review(entry.match, revieweeUid);
      default:
        return;
    }
  }

  Future<void> _checkIn(FriendlyMatch match) async {
    final service = ref.read(friendlyMatchServiceProvider);
    final analytics = ref.read(analyticsServiceProvider);
    await _whileBusy(match.id, () async {
      final everyoneIn = await service.checkIn(match.id);
      _log(analytics.logFriendlyMatchCheckedIn());
      if (everyoneIn) _notify('Todo mundo fez check-in!');
    });
  }

  Future<void> _fillSlot(FriendlyMatch match, int slotIndex) async {
    final pick = await showFriendlyMatchAthletePickerSheet(
      context,
      title: 'Convidar para a vaga',
      excludedUids: {
        match.organizerUid,
        for (final slot in match.slots)
          if (slot.index != slotIndex) slot.uid,
      },
    );
    if (pick == null || !mounted) return;
    final service = ref.read(friendlyMatchServiceProvider);
    await _whileBusy(
      match.id,
      () => service.fillOpenSlot(
        matchId: match.id,
        slotIndex: slotIndex,
        toUid: pick.uid,
      ),
      success: 'Convite enviado para ${pick.name}.',
    );
  }

  Future<void> _review(FriendlyMatch match, String revieweeUid) async {
    final result = await showFriendlyMatchReviewSheet(
      context,
      otherName: match.nameOf(revieweeUid),
    );
    if (result == null || !mounted) return;
    final service = ref.read(friendlyMatchServiceProvider);
    final analytics = ref.read(analyticsServiceProvider);
    await _whileBusy(match.id, () async {
      try {
        await service.submitReview(
          matchId: match.id,
          revieweeUid: revieweeUid,
          stars: result.stars,
          tags: result.tags,
          comment: result.comment,
        );
      } on FriendlyMatchActionException catch (e) {
        // Nota já enviada antes (o app não lê as privadas): só some o botão.
        if (e.message.contains('já avaliou')) {
          _markReviewed(match.id, revieweeUid);
        }
        rethrow;
      }
      _markReviewed(match.id, revieweeUid);
      _log(analytics.logFriendlyMatchReviewSubmitted(stars: result.stars));
    }, success: 'Avaliação enviada. Fica oculta até a outra pessoa avaliar.');
  }

  void _markReviewed(String matchId, String revieweeUid) {
    if (!mounted) return;
    final notifier = ref.read(friendlyMatchSubmittedReviewsProvider.notifier);
    final current = notifier.state;
    notifier.state = {
      ...current,
      matchId: {...?current[matchId], revieweeUid},
    };
  }

  /// Resposta que tira o convite da lista sem confirmação no lugar.
  Future<void> _dismiss(
    HubTicketEntry entry,
    int index,
    Future<void> Function(FriendlyMatchService service) send, {
    required String success,
  }) async {
    if (_flow.isBusy(entry.id)) return;
    final service = ref.read(friendlyMatchServiceProvider);
    _setFlow(_flow.hold(entry, index));
    final done = await _attempt(() => send(service), success: success);
    if (!mounted) return;
    if (!done) return _setFlow(_flow.release(entry.id));
    _leave(entry.id, HubTicketStage.leavingDismissed);
  }

  /// Tira o bilhete da lista e, se ele cai em outro grupo, avisa o selo.
  void _leave(String id, HubTicketStage stage, {InviteHubGroup? landsIn}) {
    void finish() {
      final gone = _flow.advance(id, HubTicketStage.gone);
      _setFlow(landsIn == null ? gone : gone.landed(landsIn));
      final received = ref.read(friendlyMatchInboxProvider).valueOrNull;
      if (received != null) pruneFlow(received);
    }

    if (HubMotion.reduced(context)) return finish();
    _setFlow(_flow.advance(id, stage));
    _after(HubMotion.exit, finish);
  }

  Future<void> _whileBusy(
    String id,
    Future<void> Function() action, {
    String? success,
  }) async {
    if (_flow.isBusy(id)) return;
    _setFlow(_flow.withBusy(id, busy: true));
    await _attempt(action, success: success);
    if (mounted) _setFlow(_flow.withBusy(id, busy: false));
  }

  /// Roda [action] e avisa o resultado; devolve se deu certo.
  Future<bool> _attempt(
    Future<void> Function() action, {
    String? success,
  }) async {
    try {
      await action();
      if (success != null) _notify(success);
      return true;
    } on FriendlyMatchActionException catch (e) {
      _notify(e.message, isError: true);
    } catch (_) {
      _notify('Não foi possível concluir a ação.', isError: true);
    }
    return false;
  }

  void _notify(String message, {bool isError = false}) {
    if (mounted) showAppSnackBar(context, message, isError: isError);
  }

  /// A métrica não segura nem derruba a ação que já deu certo.
  void _log(Future<void> event) => event.ignore();

  void _after(Duration delay, VoidCallback action) {
    late final Timer timer;
    timer = Timer(delay, () {
      _timers.remove(timer);
      if (mounted) action();
    });
    _timers.add(timer);
  }

  void _setFlow(HubTicketFlow flow) => setState(() => _flow = flow);
}
