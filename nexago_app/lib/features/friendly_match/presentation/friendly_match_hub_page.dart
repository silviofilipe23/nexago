import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/auth/auth_providers.dart';
import '../../../core/layout/nexa_content_width.dart';
import '../../../core/router/navigation_helpers.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_theme_colors.dart';
import '../../../core/theme/system_ui_overlay_style.dart';
import '../domain/friendly_match_providers.dart';
import '../domain/hub/invite_hub_clock.dart';
import '../domain/hub/invite_ticket_view.dart';
import 'widgets/hub_ticket/hub_actions.dart';
import 'widgets/hub_ticket/hub_backdrop.dart';
import 'widgets/hub_ticket/hub_group_page.dart';
import 'widgets/hub_ticket/hub_header.dart';
import 'widgets/hub_ticket/hub_metrics.dart';
import 'widgets/hub_ticket/hub_motion.dart';
import 'widgets/hub_ticket/hub_scroll.dart';
import 'widgets/hub_ticket/hub_snapshot.dart';
import 'widgets/hub_ticket/hub_ticket_flow.dart';
import 'widgets/hub_ticket/hub_ticket_slot.dart';
import 'widgets/hub_ticket/ticket_card.dart';
import 'widgets/hub_ticket/ticket_mini.dart';

/// Hub de convites no desenho "Bilhete": Recebidos, Enviados, Jogos e
/// Histórico lado a lado, cada um com a sua rolagem, sob um cabeçalho que
/// condensa.
class FriendlyMatchHubPage extends ConsumerStatefulWidget {
  const FriendlyMatchHubPage({super.key});

  @override
  ConsumerState<FriendlyMatchHubPage> createState() =>
      _FriendlyMatchHubPageState();
}

class _FriendlyMatchHubPageState extends ConsumerState<FriendlyMatchHubPage>
    with HubTicketActions {
  final _scroll = HubScroll();

  /// Âncoras para o "próximo" achar o bilhete na lista.
  final _anchors = <String, GlobalKey>{};
  late final Timer _clock;
  Timer? _highlightTimer;
  String? _highlighted;
  String? _lastVisited;

  @override
  void initState() {
    super.initState();
    // Os prazos ("restam 2h20") andam mesmo sem nada mudar no servidor.
    _clock = Timer.periodic(HubMotion.clockTick, (_) => setState(() {}));
  }

  @override
  void dispose() {
    _clock.cancel();
    _highlightTimer?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(friendlyMatchInboxProvider, (_, next) {
      final received = next.valueOrNull;
      if (received != null) pruneFlow(received);
    });
    final snapshot = _watchSnapshot();
    final colors = context.themeColors;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: systemUiOverlayForBrightness(
        colors.isDark ? Brightness.dark : Brightness.light,
      ),
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: HubMetrics.maxTextScale,
        child: Scaffold(
          backgroundColor: colors.canvas,
          body: NexaReadableInset(
            builder: (context, inset) => _layers(context, snapshot, inset),
          ),
        ),
      ),
    );
  }

  HubSnapshot _watchSnapshot() => HubSnapshot.build(
        matches: {
          InviteHubGroup.received: ref.watch(friendlyMatchInboxProvider),
          InviteHubGroup.sent: ref.watch(friendlyMatchOutboxProvider),
          InviteHubGroup.games: ref.watch(friendlyMatchActiveProvider),
          InviteHubGroup.history: ref.watch(friendlyMatchHistoryProvider),
        },
        flow: flow,
        uid: ref.watch(authProvider).valueOrNull?.uid ?? '',
        now: ref.watch(inviteHubClockProvider)(),
        submittedReviews: ref.watch(friendlyMatchSubmittedReviewsProvider),
      );

  Widget _layers(BuildContext context, HubSnapshot snapshot, double inset) {
    final top = MediaQuery.paddingOf(context).top;
    final pending = snapshot.pending;
    return Stack(
      children: [
        HubGlow(scroll: _scroll, topInset: top),
        Positioned.fill(child: _pages(snapshot, inset)),
        const HubBottomFade(),
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          child: HubTopVeil(scroll: _scroll, topInset: top),
        ),
        Positioned(
          left: inset,
          right: inset,
          top: top,
          height: HubMetrics.contentTop,
          child: HubHeader(
            scroll: _scroll,
            tabs: snapshot.tabs,
            pendingCount: pending.length,
            // Aberta pelo push, pode ser a única tela da pilha.
            onBack: () => popOrGo(context, AppRoutes.home),
            onNext: () => _goToNext(pending),
            onSelect: _select,
          ),
        ),
      ],
    );
  }

  Widget _pages(HubSnapshot snapshot, double inset) =>
      NotificationListener<ScrollMetricsNotification>(
        onNotification: (_) {
          _scroll.refresh();
          return false;
        },
        child: PageView(
          controller: _scroll.pages,
          physics: const ClampingScrollPhysics(),
          children: [
            for (final group in InviteHubGroup.values)
              HubGroupPage(
                key: Key('hub-page-${group.name}'),
                data: snapshot.of(group),
                controller: _scroll.listOf(group),
                sideInset: inset,
                showHowItWorks:
                    group == InviteHubGroup.received && snapshot.isBlank,
                onFindAthletes: () => context.push(AppRoutes.athleteDiscover),
                ticketBuilder: _slot,
              ),
          ],
        ),
      );

  Widget _slot(HubTicketEntry entry, int index) {
    final group = entry.view.group;
    final path = '${group.name}-${entry.id}';
    return KeyedSubtree(
      key: _anchors.putIfAbsent(path, GlobalKey.new),
      child: HubTicketSlot(
        key: Key('hub-slot-$path'),
        stage: flow.stageOf(entry.id),
        child: group == InviteHubGroup.history
            ? InviteMiniTicket(view: entry.view, onOpen: () => _open(entry))
            : _ticket(entry, index),
      ),
    );
  }

  Widget _ticket(HubTicketEntry entry, int index) {
    final stage = flow.stageOf(entry.id);
    final answered = stage != null && stage != HubTicketStage.sending;
    return InviteTicket(
      view: entry.view,
      onOpen: () => _open(entry),
      onAccept: () => acceptInvite(entry, index),
      onDecline: () => declineInvite(entry, index),
      onAlternative: () => suggestTime(entry, index),
      onAction: () => runAction(entry),
      busy: flow.isBusy(entry.id),
      phase: answered && stage != HubTicketStage.leavingDismissed
          ? InviteTicketPhase.confirmed
          : InviteTicketPhase.idle,
      highlighted: _highlighted == entry.id,
    );
  }

  void _open(HubTicketEntry entry) => context.push(
        AppRoutes.friendlyMatchDetail.replaceFirst(':matchId', entry.id),
      );

  Future<void> _select(InviteHubGroup group) =>
      _scroll.goTo(group, animate: !HubMotion.reduced(context));

  /// Vai ao item seguinte da fila, em ciclo: troca de grupo, rola até o
  /// bilhete e acende o contorno dele.
  Future<void> _goToNext(List<InviteHubPendingItem> queue) async {
    if (queue.isEmpty) return;
    final last = queue.indexWhere((item) => item.matchId == _lastVisited);
    final next = queue[(last + 1) % queue.length];
    _lastVisited = next.matchId;
    await _select(next.group);
    if (!mounted) return;
    // O grupo que acabou de entrar só tem medidas depois de desenhado.
    WidgetsBinding.instance.scheduleFrame();
    await WidgetsBinding.instance.endOfFrame;
    // No meio do caminho o dedo pode ter ido para outro grupo.
    if (!mounted || _scroll.selected != next.group) return;
    _reveal(next);
    _highlight(next.matchId);
  }

  void _reveal(InviteHubPendingItem item) {
    final anchor = _anchors['${item.group.name}-${item.matchId}'];
    final box = anchor?.currentContext?.findRenderObject();
    final list = _scroll.listOf(item.group);
    if (box == null || !box.attached || !list.hasClients) return;
    final viewport = RenderAbstractViewport.of(box);
    final landing = MediaQuery.paddingOf(context).top + HubMetrics.landingTop;
    final wanted = viewport.getOffsetToReveal(box, 0).offset - landing;
    final target = wanted < HubMetrics.minLandingScroll
        ? 0.0
        : wanted.clamp(0.0, list.position.maxScrollExtent);
    if (HubMotion.reduced(context)) return list.jumpTo(target);
    unawaited(
      list.animateTo(
        target,
        duration: HubMotion.reveal,
        curve: HubMotion.ease,
      ),
    );
  }

  void _highlight(String matchId) {
    _highlightTimer?.cancel();
    setState(() => _highlighted = matchId);
    _highlightTimer = Timer(
      HubMotion.highlight,
      () => setState(() => _highlighted = null),
    );
  }
}
