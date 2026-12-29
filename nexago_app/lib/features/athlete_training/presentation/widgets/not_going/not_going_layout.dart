import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../athlete/presentation/widgets/class_ticket/class_ticket_look.dart';
import '../../../domain/not_going_note.dart';
import 'not_going_actions.dart';
import 'not_going_composer.dart';
import 'not_going_credit_strip.dart';
import 'not_going_header.dart';
import 'not_going_look.dart';
import 'not_going_motion.dart';
import 'not_going_note_card.dart';
import 'not_going_reasons.dart';

/// A folha montada: cabeçalho e pé fixos, o recado rola no meio. Com o
/// teclado aberto, o pé sobe com ele.
class NotGoingLayout extends StatefulWidget {
  const NotGoingLayout({
    super.key,
    required this.note,
    required this.teacherName,
    required this.reason,
    required this.onReason,
    required this.message,
    required this.messageFocus,
    required this.sending,
    required this.error,
    required this.onAction,
    required this.onClose,
  });

  final NotGoingNote note;
  final String teacherName;
  final String reason;
  final ValueChanged<String> onReason;
  final TextEditingController message;
  final FocusNode messageFocus;

  /// A resposta a caminho; com ela, tudo trava, inclusive fechar.
  final NotGoingActionKind? sending;
  final String? error;
  final ValueChanged<NotGoingActionKind> onAction;
  final VoidCallback onClose;

  @override
  State<NotGoingLayout> createState() => _NotGoingLayoutState();
}

class _NotGoingLayoutState extends State<NotGoingLayout> {
  /// Com menos altura que isto (tela baixa e teclado aberto), o cabeçalho
  /// rola junto para sobrar recado à vista.
  static const double _roomForHeader = 360;

  /// Com menos altura que isto, os motivos ficariam abaixo da dobra: saem do
  /// trecho que rola e ficam fixos junto do pé.
  static const double _roomForReasons = 560;

  /// Com a letra grande do sistema, abaixo disto nem o pé cabe parado: a
  /// folha inteira rola.
  static const double _roomForLargeText = 600;

  final _scroll = ScrollController();
  final _card = GlobalKey();

  /// Global: o pé muda de lugar ao abrir o teclado e não pode perder o foco.
  final _footKey = GlobalKey();

  bool get _isLocked => widget.sending != null;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Enquanto escreve, o fim do recado fica à vista; enviado, volta ao topo.
  bool _follow(ScrollMetricsNotification notification) {
    if (!mounted || !_scroll.hasClients) return false;
    final target = widget.note.isSent
        ? 0.0
        : widget.messageFocus.hasFocus
        ? _endOfCard()
        : null;
    if (target != null && target != _scroll.offset) _scroll.jumpTo(target);
    return false;
  }

  double? _endOfCard() {
    final card = _card.currentContext?.findRenderObject();
    final foot = _footKey.currentContext?.findRenderObject();
    if (card == null) return null;
    // Com o pé dentro da rolagem, o próprio campo se põe à vista.
    if (RenderAbstractViewport.maybeOf(foot) != null) return null;
    final end = RenderAbstractViewport.of(card).getOffsetToReveal(card, 1);
    final position = _scroll.position;
    return math.min(
      math.max(end.offset + NotGoingLook.gap, 0),
      position.maxScrollExtent,
    );
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Não vou à aula',
    container: true,
    explicitChildNodes: true,
    child: GestureDetector(
      // O arrasto que fecharia a folha para aqui durante o envio.
      onVerticalDragUpdate: _isLocked ? (_) {} : null,
      excludeFromSemantics: true,
      child: _surface(
        LayoutBuilder(
          builder: (context, constraints) => _pieces(constraints.maxHeight),
        ),
      ),
    ),
  );

  Widget _pieces(double height) {
    final header = NotGoingHeader(
      note: widget.note,
      teacherName: widget.teacherName,
      onClose: _isLocked ? null : widget.onClose,
    );
    final foot = KeyedSubtree(key: _footKey, child: _foot());
    final scrollsAll = _scrollsAll(height);
    final fixesHeader = !scrollsAll && height >= _roomForHeader;
    final reasons = widget.note.goesToTeacher ? _reasons() : null;
    final pinsReasons = _pinsReasons(height);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (fixesHeader) header,
        // A chave segura a rolagem quando as peças trocam de lugar.
        Flexible(
          key: const ValueKey('body'),
          child: _body(
            header: fixesHeader ? null : header,
            reasons: pinsReasons ? null : reasons,
            foot: scrollsAll ? foot : null,
          ),
        ),
        if (pinsReasons) ?reasons,
        if (!scrollsAll) foot,
      ],
    );
  }

  bool _scrollsAll(double height) =>
      height < _roomForLargeText && ClassTicketLook.isLargeText(context);

  bool _pinsReasons(double height) =>
      height < _roomForReasons &&
      height >= _roomForHeader &&
      MediaQuery.viewInsetsOf(context).bottom == 0 &&
      MediaQuery.textScalerOf(context).scale(1) <= 1;

  Widget _surface(Widget child) {
    final colors = context.themeColors;
    const corners = BorderRadius.vertical(
      top: Radius.circular(NotGoingLook.sheetRadius),
    );
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final safe = MediaQuery.viewPaddingOf(context).bottom;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: corners,
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: const [0, 0.35, 1],
          colors: NotGoingLook.sheet(colors),
        ),
      ),
      child: CustomPaint(
        painter: NotGoingLook.sheetEdge(colors),
        child: ClipRRect(
          borderRadius: corners,
          child: Padding(
            padding: EdgeInsets.only(
              bottom: keyboard > safe
                  ? keyboard + NotGoingLook.gap
                  : math.max(safe + 4, NotGoingLook.margin),
            ),
            child: child,
          ),
        ),
      ),
    );
  }

  Widget _body({
    required Widget? header,
    required Widget? reasons,
    required Widget? foot,
  }) => NotificationListener<ScrollMetricsNotification>(
    onNotification: _follow,
    child: NotGoingEdgeFade(
      controller: _scroll,
      child: SingleChildScrollView(
        controller: _scroll,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            ?header,
            Padding(
              padding: const EdgeInsets.fromLTRB(
                NotGoingLook.margin,
                NotGoingLook.gap,
                NotGoingLook.margin,
                0,
              ),
              child: NotGoingStripFrame(
                strip: widget.note.strip,
                card: ListenableBuilder(
                  key: _card,
                  listenable: widget.message,
                  builder: (_, _) => NotGoingNoteCard(
                    note: widget.note,
                    reason: widget.reason,
                    message: widget.message.text.trim(),
                  ),
                ),
              ),
            ),
            ?reasons,
            ?foot,
          ],
        ),
      ),
    ),
  );

  Widget _reasons() => NotGoingFold(
    isOpen: !widget.note.isSent,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(
        NotGoingLook.margin,
        16,
        NotGoingLook.margin,
        2,
      ),
      child: AbsorbPointer(
        absorbing: _isLocked,
        child: NotGoingReasons(
          selected: widget.reason,
          onSelect: widget.onReason,
        ),
      ),
    ),
  );

  Widget _foot() {
    final isSent = widget.note.isSent;
    final error = widget.error;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: NotGoingLook.margin),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.note.goesToTeacher)
            NotGoingFold(
              isOpen: !isSent,
              child: Padding(
                padding: const EdgeInsets.only(top: NotGoingLook.gap),
                child: NotGoingComposer(
                  controller: widget.message,
                  focusNode: widget.messageFocus,
                  enabled: !_isLocked && !isSent,
                ),
              ),
            ),
          if (error != null) NotGoingErrorLine(error),
          Padding(
            padding: const EdgeInsets.only(top: NotGoingLook.gap),
            child: NotGoingActions(
              actions: widget.note.actions,
              sending: widget.sending,
              onAction: widget.onAction,
            ),
          ),
        ],
      ),
    );
  }
}
