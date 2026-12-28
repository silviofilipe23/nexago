import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../../../../core/layout/nexa_content_width.dart';
import 'agenda_sheet_tone.dart';

const _cornerRadius = 28.0;
const _flingVelocity = 700.0;

/// Os dois pontos de parada da folha, em fração da altura disponível.
@immutable
class AgendaSheetExtents {
  const AgendaSheetExtents({required this.min, required this.max});

  /// O máximo nunca passa da área (teclado aberto) nem encosta no mínimo.
  factory AgendaSheetExtents.fromPixels({
    required double peek,
    required double max,
    required double available,
  }) {
    if (!available.isFinite || available <= 0) {
      return const AgendaSheetExtents(min: 0.2, max: 1);
    }
    final top = (max / available).clamp(_minMax, 1.0);
    return AgendaSheetExtents(
      min: (peek / available).clamp(0.0, top - 0.01),
      max: top,
    );
  }

  static const _minMax = 0.02;

  final double min;
  final double max;

  /// 0 fechada, 1 aberta.
  double progressOf(double size) {
    final progress = (size - min) / (max - min);
    if (progress < 0.001) return 0;
    if (progress > 0.999) return 1;
    return progress;
  }

  @override
  bool operator ==(Object other) =>
      other is AgendaSheetExtents && other.min == min && other.max == max;

  @override
  int get hashCode => Object.hash(min, max);
}

/// Onde começa o bloco [section] na rolagem, com a lista já desenhada.
double? agendaSheetSectionOffset(GlobalKey section) {
  final render = section.currentContext?.findRenderObject();
  return render is RenderSliver
      ? render.constraints.precedingScrollExtent
      : null;
}

/// O corpo da folha: cantos, alça, a troca entre a espiada e a agenda inteira
/// conforme ela sobe, e a parte de baixo que dissolve antes da barra de abas.
class AgendaSheetFrame extends StatelessWidget {
  const AgendaSheetFrame({
    super.key,
    required this.controller,
    required this.extents,
    required this.availableHeight,
    required this.bottomInset,
    required this.onOpen,
    required this.onSettle,
    required this.peekLabel,
    required this.peek,
    required this.header,
    required this.list,
  });

  final DraggableScrollableController controller;
  final AgendaSheetExtents extents;
  final double availableHeight;
  final double bottomInset;
  final VoidCallback onOpen;

  /// Soltou o arrasto: a folha vai até este ponto de parada.
  final ValueChanged<double> onSettle;
  final String peekLabel;
  final Widget peek;
  final Widget header;
  final Widget list;

  double get _progress =>
      controller.isAttached ? extents.progressOf(controller.size) : 0;

  void _onDragUpdate(DragUpdateDetails details) {
    if (!controller.isAttached || availableHeight <= 0) return;
    controller.jumpTo(
      (controller.size - details.delta.dy / availableHeight).clamp(
        extents.min,
        extents.max,
      ),
    );
  }

  void _onDragEnd(DragEndDetails details) {
    if (!controller.isAttached) return;
    final velocity = details.velocity.pixelsPerSecond.dy;
    final goesUp = velocity.abs() > _flingVelocity
        ? velocity < 0
        : _progress >= 0.5;
    onSettle(goesUp ? extents.max : extents.min);
  }

  /// O cabeçalho e a espiada não rolam, então movem a folha por conta própria.
  Widget _draggable(Widget child) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    excludeFromSemantics: true,
    onVerticalDragUpdate: _onDragUpdate,
    onVerticalDragEnd: _onDragEnd,
    child: child,
  );

  @override
  Widget build(BuildContext context) {
    final tones = AgendaSheetTones.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(_cornerRadius),
        ),
        boxShadow: [
          BoxShadow(
            color: tones.colors.black.withValues(
              alpha: tones.colors.isDark ? 0.35 : 0.1,
            ),
            blurRadius: 12,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Material(
        color: tones.background,
        clipBehavior: Clip.antiAlias,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(_cornerRadius),
          ),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            _buildLayers(tones),
            if (bottomInset > 0)
              Align(
                alignment: Alignment.bottomCenter,
                child: _BottomFade(height: bottomInset, tones: tones),
              ),
            const Align(alignment: Alignment.topCenter, child: _Handle()),
          ],
        ),
      ),
    );
  }

  Widget _buildLayers(AgendaSheetTones tones) {
    // A agenda inteira tem sempre a altura da folha aberta: arrastar só a
    // descobre, sem refazer o layout da lista a cada quadro.
    final fullHeight = extents.max * availableHeight;
    final full = OverflowBox(
      alignment: Alignment.topCenter,
      minHeight: fullHeight,
      maxHeight: fullHeight,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _draggable(
            // Celular deitado com o teclado aberto: a folha pode ficar mais
            // baixa que o cabeçalho. Ele é cortado, em vez de estourar.
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: math.max(0, fullHeight - 1),
              ),
              child: SingleChildScrollView(
                primary: false,
                physics: const NeverScrollableScrollPhysics(),
                child: NexaContentWidth(child: header),
              ),
            ),
          ),
          Divider(height: 1, thickness: 1, color: tones.hairline),
          Expanded(
            child: NexaContentWidth(
              child: Material(
                type: MaterialType.transparency,
                clipBehavior: Clip.hardEdge,
                child: list,
              ),
            ),
          ),
        ],
      ),
    );
    final closed = Semantics(
      container: true,
      button: true,
      label: peekLabel,
      onTap: onOpen,
      excludeSemantics: true,
      child: InkWell(
        onTap: onOpen,
        child: _draggable(
          Align(
            alignment: Alignment.topCenter,
            child: NexaContentWidth(child: peek),
          ),
        ),
      ),
    );
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final progress = _progress;
        final showsPeek = progress < 0.14;
        return Stack(
          fit: StackFit.expand,
          children: [
            _Layer(
              opacity: (progress * 4.5 - 0.45).clamp(0.0, 1.0),
              isActive: !showsPeek,
              child: full,
            ),
            _Layer(
              opacity: (1 - progress * 7).clamp(0.0, 1.0),
              isActive: showsPeek,
              child: closed,
            ),
          ],
        );
      },
    );
  }
}

/// Uma das duas caras da folha. A inativa continua montada (o arrasto da
/// lista precisa dela), mas não recebe toque, foco nem leitor de tela.
class _Layer extends StatelessWidget {
  const _Layer({
    required this.opacity,
    required this.isActive,
    required this.child,
  });

  final double opacity;
  final bool isActive;
  final Widget child;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    ignoring: !isActive,
    child: ExcludeFocus(
      excluding: !isActive,
      child: ExcludeSemantics(
        excluding: !isActive,
        // O Material fica dentro do Opacity: a tinta do toque é pintada nele e
        // tem de sumir junto com a camada.
        child: Opacity(
          opacity: opacity,
          child: Material(type: MaterialType.transparency, child: child),
        ),
      ),
    ),
  );
}

class _Handle extends StatelessWidget {
  const _Handle();

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Container(
      margin: const EdgeInsets.only(top: 8),
      width: 36,
      height: 5,
      decoration: BoxDecoration(
        color: AgendaSheetTones.of(context).secondary.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(3),
      ),
    ),
  );
}

/// A folha some no fundo da tela atrás da barra de abas flutuante.
class _BottomFade extends StatelessWidget {
  const _BottomFade({required this.height, required this.tones});

  final double height;
  final AgendaSheetTones tones;

  @override
  Widget build(BuildContext context) {
    final canvas = tones.colors.canvas;
    return IgnorePointer(
      child: Container(
        height: height,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              canvas.withValues(alpha: 0),
              canvas.withValues(alpha: 0.94),
              canvas,
            ],
            stops: const [0, 0.42, 1],
          ),
        ),
      ),
    );
  }
}
