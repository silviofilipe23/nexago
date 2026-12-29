import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/errors/friendly_error_message.dart';
import '../../../../arenas/presentation/arena_booking_navigation.dart';
import '../../../domain/home_pile/home_pile_actions.dart';
import '../../../domain/home_pile/home_pile_card.dart';
import '../../../domain/home_pile/home_pile_providers.dart';
import '../../../domain/home_pile/home_pile_session.dart';
import '../athlete_home/athlete_home_tour.dart';
import 'home_pile_all_clear.dart';
import 'home_pile_card_body.dart';
import 'home_pile_error.dart';
import 'home_pile_geometry.dart';
import 'home_pile_shelf_controller.dart';
import 'home_pile_skeleton.dart';
import 'home_pile_stack.dart';

/// O meio da Início: a pilha, ou o que fica no lugar dela sem cartões.
///
/// A pilha está sempre montada: assim o último cartão termina de sair antes de
/// "Tudo em dia" aparecer, e um que chega desce de cima.
class HomePilePageDeck extends ConsumerWidget {
  const HomePilePageDeck({
    super.key,
    required this.pile,
    required this.stack,
    required this.shelf,
  });

  final HomePile pile;
  final HomePileStackController stack;
  final HomePileShelfController shelf;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasCards = pile.cards.isNotEmpty;
    return Stack(
      clipBehavior: Clip.none,
      fit: StackFit.expand,
      children: [
        if (!hasCards)
          ValueListenableBuilder<bool>(
            valueListenable: stack.isClear,
            builder: (context, isClear, _) =>
                isClear ? _withoutCards(context, ref) : const SizedBox.shrink(),
          ),
        IgnorePointer(
          ignoring: !hasCards,
          child: _BehindShelf(shelf: shelf, child: _cards(ref)),
        ),
      ],
    );
  }

  Widget _withoutCards(BuildContext context, WidgetRef ref) =>
      switch (pile.phase) {
        HomePilePhase.unavailable => HomePileError(
          message: friendlyErrorMessage(
            pile.error ?? StateError('home pile'),
            action: 'Não foi possível carregar a Início',
          ),
          onRetry: () => retryHomePile(ref),
        ),
        HomePilePhase.allClear => HomePileAllClear(
          headline: pile.headline,
          rows: pile.upcoming,
          onRowTap: (_) => openDiscoverAgendaTab(context, ref: ref),
        ),
        HomePilePhase.loading ||
        HomePilePhase.cards ||
        HomePilePhase.firstSteps => const HomePileSkeleton(),
      };

  Widget _cards(WidgetRef ref) {
    final session = ref.read(homePileSessionProvider.notifier);
    return HomePileStack(
      cards: pile.cards,
      controller: stack,
      swipeAcknowledges: (card) => homePileActions(card).acknowledge != null,
      onDefer: pile.canDefer ? session.defer : null,
      onAcknowledge: session.acknowledge,
      onBringToFront: (card) => session.bringToFront(card.id),
      bodyBuilder: (_, card) {
        final body = HomePileCardBody(card: card, canDefer: pile.canDefer);
        final isFocusInFront =
            card is HomePileFocusCard && card.id == pile.front?.id;
        return isFocusInFront ? _FocusTourTarget(child: body) : body;
      },
    );
  }
}

/// A pilha recua e sai do alcance do leitor de tela enquanto a prateleira está
/// aberta por cima dela.
class _BehindShelf extends StatelessWidget {
  const _BehindShelf({required this.shelf, required this.child});

  final HomePileShelfController shelf;
  final Widget child;

  static const double _shrink = 0.06;

  /// Encolhe em direção ao topo: a aba de cima quase não sai do lugar.
  static const Alignment _anchor = Alignment(0, -0.7);

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: shelf.isOpen,
    builder: (_, isOpen, child) => ExcludeSemantics(
      excluding: isOpen,
      child: ExcludeFocus(excluding: isOpen, child: child!),
    ),
    child: ValueListenableBuilder<double>(
      valueListenable: shelf.progress,
      builder: (_, progress, child) => Transform.scale(
        scale: 1 - _shrink * progress,
        alignment: _anchor,
        child: child,
      ),
      child: child,
    ),
  );
}

/// O alvo do tour é o cartão inteiro, e o miolo começa abaixo do cabeçalho.
class _FocusTourTarget extends StatelessWidget {
  const _FocusTourTarget({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    fit: StackFit.expand,
    children: [
      child,
      const Positioned.fill(
        top: -kHomePileHeaderHeight,
        child: IgnorePointer(
          child: AthleteHomeTourAnchor(
            target: AthleteHomeTourTarget.focus,
            child: SizedBox.expand(),
          ),
        ),
      ),
    ],
  );
}
