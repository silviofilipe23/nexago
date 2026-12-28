import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/theme/app_theme_colors.dart';
import 'agenda_pendency_cards.dart';
import 'agenda_pendency_pill.dart';
import 'agenda_pendency_stack_data.dart';

/// Abre o leque de pendências por cima da tela, com o cabeçalho exatamente
/// sobre a pilha ([context] é o dela). O cartão tocado fecha o leque e só
/// então navega, a partir da Agenda: voltar cai na tela, não no leque.
Future<void> showAgendaPendencyFan(BuildContext context) async {
  final navigator = Navigator.of(context, rootNavigator: true);
  final box = context.findRenderObject();
  if (box is! RenderBox || !box.hasSize) return;
  final origin = box.localToGlobal(
    Offset.zero,
    ancestor: navigator.context.findRenderObject(),
  );
  final action = await navigator.push(
    _FanRoute(
      anchor: origin & Size(box.size.width, kAgendaPendencyPillHeight),
      screen: MediaQuery.sizeOf(navigator.context),
      // A página pode ter escala de texto própria, que a rota não herda.
      textScaler: MediaQuery.textScalerOf(context),
      themes: InheritedTheme.capture(from: context, to: navigator.context),
      reduceMotion: MediaQuery.disableAnimationsOf(context),
    ),
  );
  if (context.mounted) action?.call(context);
}

/// É uma [PopupRoute] para o voltar do Android fechar e para a barra de abas
/// nativa do iOS sair da frente, como em toda folha do app.
class _FanRoute extends PopupRoute<AgendaPendencyAction> {
  _FanRoute({
    required this.anchor,
    required this.screen,
    required this.textScaler,
    required this.themes,
    required this.reduceMotion,
  });

  /// Onde a pílula fechada está na tela.
  final Rect anchor;
  final Size screen;
  final TextScaler textScaler;
  final CapturedThemes themes;
  final bool reduceMotion;

  @override
  Color? get barrierColor => null;

  @override
  bool get barrierDismissible => true;

  @override
  String get barrierLabel => 'Fechar pendências';

  @override
  Duration get transitionDuration =>
      reduceMotion ? Duration.zero : const Duration(milliseconds: 420);

  @override
  Duration get reverseTransitionDuration =>
      reduceMotion ? Duration.zero : const Duration(milliseconds: 200);

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => themes.wrap(
    MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: textScaler),
      child: _Fan(route: this, animation: animation),
    ),
  );
}

class _Fan extends ConsumerWidget {
  const _Fan({required this.route, required this.animation});

  final _FanRoute route;
  final Animation<double> animation;

  void _close(BuildContext context, [AgendaPendencyAction? then]) {
    // Só a rota do topo se fecha: um segundo toque durante a saída não pode
    // desempilhar a Agenda.
    if (route.isCurrent) Navigator.of(context).pop(then);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Resolveu a última coisa com o leque aberto: ele se recolhe sozinho.
    ref.listen(agendaPendencyStackProvider, (_, next) {
      if (next.isEmpty) _close(context);
    });
    final data = ref.watch(agendaPendencyStackProvider);
    final cards = buildAgendaPendencyCards(
      ref,
      data,
      onOpen: (action) => _close(context, action),
    );
    final insets = _insets(context);

    return Material(
      type: MaterialType.transparency,
      child: GestureDetector(
        key: const Key('agenda-pendency-fan'),
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: () => _close(context),
        child: Stack(
          fit: StackFit.expand,
          children: [
            _Veil(animation: animation),
            Padding(
              padding: insets,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!data.isEmpty)
                    FadeTransition(
                      opacity: animation,
                      child: AgendaPendencyPill(
                        key: const Key('agenda-pendency-fan-header'),
                        data: data,
                        open: true,
                        onTap: () => _close(context),
                      ),
                    ),
                  Expanded(
                    child: _CardList(animation: animation, cards: cards),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Margens que põem o cabeçalho sobre a pílula. Girou ou redimensionou a
  /// janela: a posição antiga não vale mais, o leque vai para o meio.
  EdgeInsets _insets(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final safeTop = MediaQuery.viewPaddingOf(context).top;
    final anchor = route.anchor;
    if (size == route.screen) {
      return EdgeInsets.fromLTRB(
        math.max(0, anchor.left),
        math.max(safeTop, anchor.top),
        math.max(0, size.width - anchor.right),
        0,
      );
    }
    final side = math.max(16.0, (size.width - anchor.width) / 2);
    return EdgeInsets.fromLTRB(side, safeTop + 16, side, 0);
  }
}

/// Fundo desfocado e coberto pela cor do tema.
class _Veil extends StatelessWidget {
  const _Veil({required this.animation});

  final Animation<double> animation;

  static const _blur = 14.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final cover = colors.isDark ? 0.80 : 0.86;
    return AnimatedBuilder(
      animation: animation,
      builder: (context, _) {
        final strength = Curves.easeOut.transform(animation.value);
        return BackdropFilter(
          enabled: strength > 0,
          filter: ui.ImageFilter.blur(
            sigmaX: _blur * strength,
            sigmaY: _blur * strength,
          ),
          child: ColoredBox(
            color: colors.canvas.withValues(alpha: cover * strength),
          ),
        );
      },
    );
  }
}

class _CardList extends StatelessWidget {
  const _CardList({required this.animation, required this.cards});

  final Animation<double> animation;
  final List<Widget> cards;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewPaddingOf(context).bottom;
    return SingleChildScrollView(
      padding: EdgeInsets.only(top: 10, bottom: bottom + 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (index, card) in cards.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _FanEntry(index: index, animation: animation, child: card),
            ),
        ],
      ),
    );
  }
}

/// O cartão sai de trás do cabeçalho e desce até o lugar, um depois do outro.
class _FanEntry extends StatelessWidget {
  const _FanEntry({
    required this.index,
    required this.animation,
    required this.child,
  });

  final int index;
  final Animation<double> animation;
  final Widget child;

  static const _step = 0.1;

  /// Do quinto cartão em diante entram juntos: a fila longa não se arrasta.
  static const _lastStep = 4;

  @override
  Widget build(BuildContext context) {
    final order = math.min(index, _lastStep);
    final curve = Interval(
      order * _step,
      0.6 + order * _step,
      curve: Curves.easeOutCubic,
    );
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, child) {
        final t = curve.transform(animation.value);
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, -(24.0 + 14 * order) * (1 - t)),
            child: child,
          ),
        );
      },
    );
  }
}
