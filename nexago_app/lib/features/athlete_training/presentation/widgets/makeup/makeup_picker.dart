import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../athlete/presentation/widgets/class_ticket/class_ticket_look.dart';
import '../../../domain/class_presence.dart';
import '../../../domain/makeup_stack.dart';
import '../not_going/not_going_motion.dart';
import 'makeup_card.dart';
import 'makeup_card_body.dart';
import 'makeup_look.dart';
import 'makeup_metrics.dart';
import 'makeup_pile.dart';
import 'makeup_voucher.dart';

/// O vale com a pilha de turmas por cima. Cabe na tela sem rolar; com muitas
/// turmas, tela baixa ou fonte grande, rola e leva até a turma aberta.
class MakeupPicker extends StatefulWidget {
  const MakeupPicker({
    super.key,
    required this.credits,
    required this.credit,
    required this.stack,
    required this.picked,
    required this.hasPick,
    required this.waiting,
    required this.today,
    required this.isLocked,
    required this.onCredit,
    required this.onPick,
  });

  final List<ClassMakeupCredit> credits;
  final ClassMakeupCredit credit;

  /// Nunca vazia.
  final List<MakeupClass> stack;

  /// A aula à mostra; [hasPick] diz se ela está escolhida.
  final ClassMakeupOption picked;

  /// `false` quando a escolhida saiu da lista: nada fica marcado.
  final bool hasPick;

  /// As turmas em cuja fila o atleta acabou de entrar.
  final Set<String> waiting;
  final String today;

  /// Uma resposta está a caminho: nada muda debaixo dela.
  final bool isLocked;
  final ValueChanged<String> onCredit;
  final ValueChanged<ClassMakeupOption> onPick;

  int get openIndex {
    final index = stack.indexWhere((c) => makeupIsInClass(c, picked));
    return index < 0 ? 0 : index;
  }

  @override
  State<MakeupPicker> createState() => _MakeupPickerState();
}

class _MakeupPickerState extends State<MakeupPicker> {
  final _scroll = ScrollController();

  /// Onde rolar para ver a turma aberta; 0 quando tudo cabe.
  double _openTop = 0;

  @override
  void didUpdateWidget(MakeupPicker old) {
    super.didUpdateWidget(old);
    final isOther =
        old.stack[old.openIndex].key != widget.stack[widget.openIndex].key;
    if (isOther) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _revealOpen());
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _revealOpen() {
    if (!mounted || !_scroll.hasClients) return;
    final offset = _openTop.clamp(0.0, _scroll.position.maxScrollExtent);
    if (MediaQuery.disableAnimationsOf(context)) {
      _scroll.jumpTo(offset);
      return;
    }
    unawaited(
      _scroll.animateTo(
        offset,
        duration: MakeupLook.turn,
        curve: ClassTicketLook.curve,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: _column);

  MakeupMetrics _metrics(
    double voucher,
    BoxConstraints box,
    MakeupClass open,
  ) => MakeupMetrics.fit(
    context,
    height: box.maxHeight - voucher,
    width: box.maxWidth - MakeupLook.margin * 2,
    count: widget.stack.length,
    panel: widget.hasPick && widget.picked.full
        ? makeupQueuePanel(isWaiting: _isWaiting(open))
        : null,
  );

  Widget _column(BuildContext context, BoxConstraints box) {
    final open = widget.openIndex;
    final voucher = MakeupTextMetrics.of(
      context,
    ).voucher(hasTabs: widget.credits.length > 1);
    final metrics = _metrics(voucher, box, widget.stack[open]);
    // Com um cartão, o vale fica à vista; nos de baixo, o fim do anterior.
    _openTop = open == 0
        ? 0
        : voucher + MakeupPile.topOf(open, open, metrics) - MakeupLook.inset;
    return NotGoingEdgeFade(
      controller: _scroll,
      child: SingleChildScrollView(
        controller: _scroll,
        physics: metrics.scrolls ? null : const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: MakeupLook.margin),
        child: IgnorePointer(
          ignoring: widget.isLocked,
          child: Stack(
            children: [
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                child: _voucher(widget.stack[open]),
              ),
              Padding(
                padding: EdgeInsets.only(top: voucher),
                child: MakeupPile(
                  cards: [
                    for (final (i, c) in widget.stack.indexed)
                      _card(c, metrics, isOpen: i == open),
                  ],
                  open: open,
                  metrics: metrics,
                  onOpen: (i) => widget.onPick(widget.stack[i].entryLesson),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _voucher(MakeupClass open) => MakeupVoucher(
    credits: widget.credits,
    credit: widget.credit,
    track: buildMakeupTrack(
      widget.credit,
      makeupClass: open,
      picked: widget.hasPick ? widget.picked : null,
      today: widget.today,
    ),
    onCredit: widget.onCredit,
  );

  bool _isWaiting(MakeupClass c) => widget.waiting.contains(c.classId);

  MakeupPileCard _card(
    MakeupClass c,
    MakeupMetrics metrics, {
    required bool isOpen,
  }) {
    final palette = MakeupPalette.of(makeupLightOf(c.startTime));
    return MakeupPileCard(
      id: c.key,
      palette: palette,
      label: MakeupCardCompact.label(c, widget.today, isWaiting: _isWaiting(c)),
      compact: MakeupCardCompact(
        makeupClass: c,
        palette: palette,
        today: widget.today,
        isWaiting: _isWaiting(c),
      ),
      body: MakeupCardBody(
        makeupClass: c,
        lesson: isOpen ? widget.picked : c.entryLesson,
        arenaName: widget.credit.arenaName,
        palette: palette,
        hourSize: metrics.hour,
        today: widget.today,
        isPicked: isOpen && widget.hasPick,
        isWaiting: _isWaiting(c),
        onPick: widget.onPick,
      ),
    );
  }
}
