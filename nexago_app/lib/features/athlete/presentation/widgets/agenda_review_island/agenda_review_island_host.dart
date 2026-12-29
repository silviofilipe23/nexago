import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/observability/analytics_log.dart';
import '../../../domain/agenda/agenda_review_island_logic.dart';
import '../../../domain/arena_review_providers.dart';
import '../../../domain/athlete_shell_providers.dart';
import '../arena_review/arena_review_origin.dart';
import '../arena_review/arena_review_route.dart';
import '../arena_review/arena_review_widgets.dart';
import 'agenda_review_island.dart';
import 'agenda_review_island_controller.dart';
import 'agenda_review_look.dart';

/// Liga a ilha à página da Agenda: a reserva que o app tem para avaliar, a ida
/// e a volta da tela "Avaliar a arena" e a gravação do "Agora não".
///
/// Fica na página, e não na ilha, para a dispensa e a confirmação sobreviverem
/// quando a lista recarrega ou cai num erro.
mixin AgendaReviewIslandHost<T extends ConsumerStatefulWidget>
    on ConsumerState<T> {
  late final AgendaReviewIslandController reviewIsland =
      AgendaReviewIslandController(onDismissed: _recordDismissal);
  final GlobalKey reviewCapsuleKey = GlobalKey();

  late ProviderContainer _container;
  late final AppLifecycleListener _background;

  /// A espera de abrir a tela de avaliar, ou de ela terminar de fechar.
  Timer? _passage;
  bool _onTop = true;

  @override
  void initState() {
    super.initState();
    _offerReview();
    reviewIsland.addListener(_rebuild);
    ref.listenManual(pendingReviewProvider, (_, _) => _offerReview());
    ref.listenManual(athleteShellTabIndexProvider, (previous, _) {
      if (previous == athleteShellAgendaTabIndex) reviewIsland.settle();
    });
    _background = AppLifecycleListener(onHide: reviewIsland.settle);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _container = ProviderScope.containerOf(context, listen: false);
    final onTop = ModalRoute.isCurrentOf(context) ?? true;
    if (onTop && !_onTop) _welcomeBack();
    _onTop = onTop;
  }

  @override
  void dispose() {
    _passage?.cancel();
    _background.dispose();
    // Desmontando não se mexe mais em estado: a dispensa em aberto só se grava.
    final open = reviewIsland.takeDismissal();
    if (open != null) {
      _logDismissal();
      unawaited(storeArenaReviewDismissal(_container, open));
    }
    reviewIsland.dispose();
    super.dispose();
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  bool _isSent(String? bookingId) =>
      bookingId != null &&
      ref.read(locallyReviewedBookingsProvider).contains(bookingId);

  /// Acabou de ser avaliada (por aqui ou pelo detalhe da reserva): a ilha ainda
  /// é dela, para confirmar o envio, e a próxima da fila espera.
  void _offerReview() {
    if (!mounted || _isSent(reviewIsland.review?.bookingId)) return;
    reviewIsland.offer(ref.read(pendingReviewProvider).valueOrNull);
  }

  /// Nota dada: um instante para ela ser vista e a tela se abre da ilha.
  void rateFromIsland(int rating) {
    reviewIsland.rate(rating);
    _passage?.cancel();
    _passage = Timer(AgendaReviewLook.hold, () => _openReview(rating));
  }

  void _openReview(int rating) {
    final review = reviewIsland.review;
    if (!mounted || review == null) return;
    // Outra tela entrou na frente nesse meio-tempo: a nota não vale.
    if (!_onTop) {
      reviewIsland.cameBack();
      return;
    }
    openArenaReview(
      context,
      review.bookingId,
      rating: rating,
      origin: _origin(rating),
    );
  }

  ArenaReviewOrigin? _origin(int rating) {
    final review = reviewIsland.review;
    final box = reviewCapsuleKey.currentContext?.findRenderObject();
    if (review == null || box is! RenderBox || !box.hasSize) return null;
    final navigator = Navigator.of(context, rootNavigator: true).context;
    final corner = box.localToGlobal(
      Offset.zero,
      ancestor: navigator.findRenderObject(),
    );
    return ArenaReviewOrigin(
      island: corner & box.size,
      radius: AgendaReviewLook.radius,
      photoWidth: AgendaReviewIslandMetrics.photoWidth,
      screen: MediaQuery.sizeOf(navigator),
      rating: rating,
      review: agendaReviewWithCover(
        review,
        (arenaId) => ref.read(arenaReviewCoverProvider(arenaId)),
      ).review,
    );
  }

  /// De volta à Agenda. A troca espera a tela terminar de se recolher na ilha,
  /// que ainda mostra a nota: só então ela confirma o envio ou volta ao convite.
  void _welcomeBack() {
    _passage?.cancel();
    _passage = Timer(arenaReviewReturn, () {
      if (!mounted) return;
      if (_isSent(reviewIsland.review?.bookingId)) {
        reviewIsland.confirmSent();
      } else {
        reviewIsland.cameBack();
        _offerReview();
      }
    });
  }

  void _recordDismissal(String bookingId) {
    _logDismissal();
    unawaited(dismissArenaReviewPrompt(_container, bookingId));
  }

  void _logDismissal() =>
      logAnalyticsIn(_container, (a) => a.logArenaReviewPromptDismissed());
}
