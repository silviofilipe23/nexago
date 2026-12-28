import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_motion.dart';
import '../../../domain/club_session_board.dart';
import 'club_session_board_layout.dart';
import 'club_session_glass.dart';
import 'club_session_slot_balloon.dart';
import 'club_session_slot_motion.dart';
import 'club_session_slot_view.dart';

/// O tabuleiro de vagas: quem vai, quem está pagando e as livres.
///
/// A sua ficha cai no poço quando a sua vaga passa a confirmada com a tela
/// aberta, ou ao voltar do pagamento. Nunca na primeira carga.
class ClubSessionBoard extends StatefulWidget {
  const ClubSessionBoard({
    super.key,
    required this.slots,
    required this.isReady,
    required this.isFull,
    required this.scroll,
    required this.onJoin,
  });

  final List<ClubSlot> slots;

  /// Lista de nomes e a minha vaga já responderam: só daí em diante uma mudança é
  /// alguém entrando ou saindo, e não dado carregando.
  final bool isReady;
  final bool isFull;
  final ScrollController scroll;

  /// Entrar na lista (ou continuar o pagamento). Nulo quando a tela não oferece.
  final VoidCallback? onJoin;

  @override
  State<ClubSessionBoard> createState() => _ClubSessionBoardState();
}

class _ClubSessionBoardState extends State<ClubSessionBoard>
    with TickerProviderStateMixin {
  /// Rolagem que fecha o balão.
  static const double _closeAfterScroll = 12;

  /// A tela de pagamento ainda está saindo da frente.
  static const _afterReturn = Duration(milliseconds: 380);

  /// Rótulo além disto não caberia na célula; a escala do aparelho vale até aí.
  static const double _maxLabelScale = 1.3;

  late final AnimationController _arrival = AnimationController(
    vsync: this,
    duration: ClubSlotMotion.arrival,
    value: 1,
  );
  late final AnimationController _departure = AnimationController(
    vsync: this,
    duration: ClubSlotMotion.departure,
  )..addStatusListener((status) {
      if (status == AnimationStatus.completed) setState(() => _leaving = null);
    });

  int? _selected;
  double _selectedAt = 0;

  /// A minha ficha que acabou de sair, ainda voando.
  ClubSlot? _leaving;
  bool _arrivalWaits = false;
  bool _isOnTop = true;
  Timer? _returnTimer;

  @override
  void initState() {
    super.initState();
    widget.scroll.addListener(_onScroll);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final wasOnTop = _isOnTop;
    _isOnTop = ModalRoute.isCurrentOf(context) ?? true;
    if (_isOnTop && !wasOnTop && _arrivalWaits) {
      _returnTimer?.cancel();
      _returnTimer = Timer(_afterReturn, _dropToken);
    }
  }

  @override
  void didUpdateWidget(ClubSessionBoard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scroll != widget.scroll) {
      oldWidget.scroll.removeListener(_onScroll);
      widget.scroll.addListener(_onScroll);
    }
    if (_selected case final number?) {
      final before = oldWidget.slots.elementAtOrNull(number - 1);
      final after = widget.slots.elementAtOrNull(number - 1);
      if (before?.kind != after?.kind ||
          before?.participant?.athleteId != after?.participant?.athleteId) {
        _selected = null;
      }
    }
    if (!oldWidget.isReady || !widget.isReady) return;
    final before = _mineIn(oldWidget.slots);
    final after = _mineIn(widget.slots);
    if ((before == null) == (after == null)) return;
    if (MediaQuery.disableAnimationsOf(context)) return;
    if (after != null) {
      _leaving = null;
      _arrivalWaits = true;
      _arrival.value = 0;
      if (_isOnTop) _dropToken();
    } else {
      _cancelArrival();
      if (!_isOnTop) return;
      _leaving = before;
      _departure.forward(from: 0);
    }
  }

  @override
  void dispose() {
    widget.scroll.removeListener(_onScroll);
    _returnTimer?.cancel();
    _arrival.dispose();
    _departure.dispose();
    super.dispose();
  }

  static ClubSlot? _mineIn(List<ClubSlot> slots) =>
      slots.where((s) => s.isMineConfirmed).firstOrNull;

  void _dropToken() {
    _arrivalWaits = false;
    _arrival.forward(from: 0);
  }

  void _cancelArrival() {
    _returnTimer?.cancel();
    _arrivalWaits = false;
    _arrival.value = 1;
  }

  void _onScroll() {
    if (_selected == null) return;
    if ((widget.scroll.offset - _selectedAt).abs() > _closeAfterScroll) {
      _close();
    }
  }

  void _close() {
    if (_selected != null) setState(() => _selected = null);
  }

  void _toggle(int number) {
    _selectedAt = widget.scroll.hasClients ? widget.scroll.offset : 0;
    setState(() => _selected = _selected == number ? null : number);
  }

  /// Vaga livre entra na lista, a minha pendente abre o pagamento e o resto
  /// mostra o balão. Vaga vazia de sessão encerrada não faz nada.
  VoidCallback? _onTapOf(ClubSlot slot) {
    final joins = slot.kind == ClubSlotKind.free ||
        (slot.kind == ClubSlotKind.pending && slot.isMine);
    if (joins && widget.onJoin != null) return widget.onJoin;
    if (slot.kind == ClubSlotKind.closed) return null;
    return () => _toggle(slot.number);
  }

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context)
        .clamp(maxScaleFactor: _maxLabelScale);
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: scaler),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final layout = ClubBoardLayout(
            width: constraints.maxWidth,
            count: widget.slots.length,
            labelHeight: math.max(18, scaler.scale(13) * 17 / 13),
          );
          return TapRegion(
            onTapOutside: _selected == null ? null : (_) => _close(),
            child: SizedBox(
              height: layout.height,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      excludeFromSemantics: true,
                      onTap: _close,
                    ),
                  ),
                  ..._slots(layout),
                  if (_leaving case final slot?) _ghost(layout, slot),
                  ?_balloon(layout),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  /// A minha ficha e a selecionada pintam por último: elas passam por cima das
  /// vizinhas.
  Iterable<Widget> _slots(ClubBoardLayout layout) sync* {
    int layer(ClubSlot s) => s.number == _selected ? 2 : (s.isMine ? 1 : 0);
    final origin = _mineIn(widget.slots);
    for (var z = 0; z <= 2; z++) {
      for (final slot in widget.slots) {
        if (layer(slot) == z) yield _slot(layout, slot, origin);
      }
    }
  }

  Widget _slot(ClubBoardLayout layout, ClubSlot slot, ClubSlot? origin) {
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : AppMotion.base;
    final isSelected = _selected == slot.number;
    final onTap = _onTapOf(slot);
    final label = slot.spokenLabel(canJoin: widget.onJoin != null);
    final view = ClubSessionSlotView(
      slot: slot,
      isBoardFull: widget.isFull,
      showsTakenLabel: widget.isReady,
      tokenBuilder: slot.isMineConfirmed
          ? (token) => ClubSlotFall(animation: _arrival, child: token)
          : null,
    );
    return Positioned.fromRect(
      key: ValueKey('club-slot-${slot.number}'),
      rect: layout.cellAt(slot.number - 1),
      child: ClubSlotRipple(
        animation: _arrival,
        distance: origin == null || slot.isMineConfirmed
            ? null
            : layout.distance(slot.number - 1, origin.number - 1),
        child: AnimatedOpacity(
          opacity: _selected == null || isSelected ? 1 : 0.34,
          duration: duration,
          child: AnimatedScale(
            scale: isSelected ? 1.09 : 1,
            duration: duration,
            curve: const Cubic(0.3, 1.5, 0.5, 1),
            child: onTap == null
                ? Semantics(label: label, excludeSemantics: true, child: view)
                : ClubSessionPressable(
                    semanticLabel: label,
                    selected: isSelected ? true : null,
                    pressedScale: 0.92,
                    onTap: onTap,
                    child: view,
                  ),
          ),
        ),
      ),
    );
  }

  Widget _ghost(ClubBoardLayout layout, ClubSlot slot) => Positioned.fromRect(
        rect: layout.cellAt(slot.number - 1),
        child: IgnorePointer(
          child: ExcludeSemantics(
            child: ClubSlotExit(
              animation: _departure,
              slot: slot,
            ),
          ),
        ),
      );

  Widget? _balloon(ClubBoardLayout layout) {
    final slot = widget.slots.where((s) => s.number == _selected).firstOrNull;
    if (slot == null) return null;
    final cell = layout.cellAt(slot.number - 1);
    final isBelow = layout.rowOf(slot.number - 1) == 0 && layout.rows > 1;
    const overhang = 4.0;
    final left = (cell.center.dx - ClubSessionSlotBalloon.width / 2).clamp(
      -overhang,
      math.max(
        -overhang,
        layout.width + overhang - ClubSessionSlotBalloon.width,
      ),
    );
    return Positioned(
      left: left.toDouble(),
      top: isBelow ? cell.bottom + 11 : null,
      bottom: isBelow ? null : layout.height - cell.top + 6,
      child: IgnorePointer(
        child: ClubSessionSlotBalloon(
          key: ValueKey(slot.number),
          slot: slot,
          pointerX: cell.center.dx - left,
          isBelow: isBelow,
        ),
      ),
    );
  }
}
