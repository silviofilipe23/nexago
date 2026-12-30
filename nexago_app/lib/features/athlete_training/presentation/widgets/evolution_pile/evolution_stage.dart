import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../professor_mode/domain/professor_evaluations.dart';
import '../../../domain/evolution_pile.dart';
import '../not_going/not_going_motion.dart';
import 'evolution_band.dart';
import 'evolution_comment_sheet.dart';
import 'evolution_deck.dart';
import 'evolution_frequency.dart';
import 'evolution_header.dart';
import 'evolution_look.dart';
import 'evolution_metrics.dart';

enum _Sheet { comment, months, frequency }

/// A tela com avaliação: o mês no alto, a avaliação do professor por trás da
/// pilha de cartas e a frequência no pé.
class EvolutionStage extends StatefulWidget {
  const EvolutionStage({
    super.key,
    required this.received,
    required this.onBack,
  });

  /// Do mês mais novo ao mais antigo; nunca vazia.
  final List<ProfessorEvaluation> received;
  final VoidCallback onBack;

  @override
  State<EvolutionStage> createState() => _EvolutionStageState();
}

class _EvolutionStageState extends State<EvolutionStage> {
  static const double _groupsRoom = EvolutionGroupPills.height + 10;
  static const double _groupsTop = 2;

  final _scroll = ScrollController();

  /// `null` até o atleta escolher: vale a mais recente.
  String? _selectedId;

  /// A ordem em que o atleta deixou as cartas.
  List<String> _order = const [];
  bool _isOpen = false;
  int? _step;
  _Sheet? _sheet;
  int _dealFrom = 1;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(EvolutionStage old) {
    super.didUpdateWidget(old);
    if (identical(old.received, widget.received)) return;
    if (_selectedId == null) {
      final (_, _, before) = _resolve(old.received);
      final (_, _, now) = _resolve(widget.received);
      if (before.id != now.id) {
        if (_sheet != null || _isOpen) {
          // Quem está lendo continua no mês que lia; a seta leva ao novo.
          _selectedId = before.id;
        } else {
          _order = const [];
          _step = null;
          _dealFrom = 1;
        }
      }
    }
    // A avaliação editada pode pôr na frente uma carta que não abre.
    final (_, group, e) = _resolve(widget.received);
    final cards = evolutionPile(group, e);
    if (cards.any((c) => c.isLoose && c.id == _orderOf(cards).first)) {
      _isOpen = false;
      _step = null;
    }
  }

  /// Os grupos, o grupo e a avaliação na tela.
  (List<EvolutionGroup>, EvolutionGroup, ProfessorEvaluation) _resolve(
    List<ProfessorEvaluation> received,
  ) {
    final groups = evolutionGroups(received);
    final group = groups.firstWhere(
      (g) => g.evaluations.any((e) => e.id == _selectedId),
      orElse: () => groups.first,
    );
    final evaluation = group.evaluations.firstWhere(
      (e) => e.id == _selectedId,
      orElse: () => group.latest,
    );
    return (groups, group, evaluation);
  }

  void _select(ProfessorEvaluation e, {required int from}) {
    unawaited(HapticFeedback.selectionClick());
    setState(() {
      _selectedId = e.id;
      _order = const [];
      _isOpen = false;
      _step = null;
      _sheet = null;
      _dealFrom = from;
    });
  }

  void _show(_Sheet? sheet) => setState(() => _sheet = sheet);

  void _setOrder(List<String> order) => setState(() {
    _order = order;
    _isOpen = false;
    _step = null;
    _sheet = null;
  });

  void _toggle(EvolutionCard front) {
    if (front.isLoose) {
      _show(_Sheet.comment);
      return;
    }
    setState(() {
      _isOpen = !_isOpen;
      _step = null;
    });
  }

  /// A ordem do atleta, com o que a avaliação ganhou ou perdeu depois.
  List<String> _orderOf(List<EvolutionCard> cards) {
    final ids = [for (final c in cards) c.id];
    return [
      ..._order.where(ids.contains),
      ...ids.where((id) => !_order.contains(id)),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final (groups, group, evaluation) = _resolve(widget.received);
    // Na raiz da aba, o roteador não pergunta ao `PopScope`: quem responde ao
    // voltar é o `BackButtonListener`. O `PopScope` avisa o Android de que o
    // app trata o gesto.
    return PopScope(
      canPop: _sheet == null && !_isOpen,
      child: BackButtonListener(
        onBackButtonPressed: () async => _closeTop(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _header(group, evaluation),
            const SizedBox(height: 5),
            Expanded(child: _body(groups, group, evaluation)),
          ],
        ),
      ),
    );
  }

  /// Fecha o painel ou, sem painel, a carta aberta. `false` = nada a fechar.
  bool _closeTop() {
    // A aba guardada atrás de outra tela não responde.
    if (!TickerMode.valuesOf(context).enabled) return false;
    if (_sheet == null && !_isOpen) return false;
    setState(() {
      if (_sheet == null) _isOpen = false;
      _sheet = null;
    });
    return true;
  }

  Widget _header(EvolutionGroup group, ProfessorEvaluation e) {
    final months = group.evaluations;
    final at = months.indexOf(e);
    return EvolutionHeader(
      subtitle: evaluationSportLabel(e.sport),
      onBack: widget.onBack,
      trailing: EvolutionMonthPill(
        period: e.period,
        isAlone: months.length == 1,
        isExpanded: _sheet == _Sheet.months,
        onBefore: at > 0 ? () => _select(months[at - 1], from: -1) : null,
        onAfter: at < months.length - 1
            ? () => _select(months[at + 1], from: 1)
            : null,
        onPick: () => _show(_sheet == _Sheet.months ? null : _Sheet.months),
      ),
    );
  }

  Widget _body(
    List<EvolutionGroup> groups,
    EvolutionGroup group,
    ProfessorEvaluation e,
  ) {
    final cards = evolutionPile(group, e);
    final order = _orderOf(cards);
    final bandTop = groups.length > 1 ? _groupsRoom : 0.0;
    final months = group.evaluations;
    final outer = MediaQuery.of(context);
    return LayoutBuilder(
      builder: (context, box) => MediaQuery.withClampedTextScaling(
        maxScaleFactor: EvolutionLook.maxCardText,
        child: Builder(
          builder: (context) {
            final pileTop = bandTop + EvolutionLook.band;
            final metrics = EvolutionPileMetrics.fit(
              width: box.maxWidth,
              height: box.maxHeight - pileTop - EvolutionFrequencyLine.height,
              count: cards.length,
              ratio: evolutionTextRatio(context),
            );
            final content = SizedBox(
              height: pileTop + metrics.height + EvolutionFrequencyLine.height,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  if (groups.length > 1)
                    Positioned(
                      left: 0,
                      right: 0,
                      top: _groupsTop,
                      child: EvolutionGroupPills(
                        groups: groups,
                        selected: group,
                        onSelect: (g) => g.key == group.key
                            ? null
                            : _select(
                                g.latest,
                                from: groups.indexOf(g) > groups.indexOf(group)
                                    ? 1
                                    : -1,
                              ),
                      ),
                    ),
                  Positioned(
                    left: 0,
                    right: 0,
                    top: bandTop,
                    child: EvolutionBand(
                      evaluation: e,
                      delta: evolutionOverallDelta(group, e),
                      onOpen: () => _show(_Sheet.comment),
                      onMonth: (way) {
                        final at = months.indexOf(e) + way;
                        if (at < 0 || at >= months.length) return;
                        _select(months[at], from: way);
                      },
                    ),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    top: pileTop + metrics.height,
                    child: EvolutionFrequencyLine(
                      period: e.period,
                      onOpen: () => _show(_Sheet.frequency),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    top: pileTop,
                    child: EvolutionDeck(
                      // Outro professor é outra pilha.
                      key: ValueKey(group.key),
                      cards: cards,
                      order: order,
                      group: group,
                      evaluation: e,
                      metrics: metrics,
                      isOpen: _isOpen,
                      step: _step,
                      dealFrom: _dealFrom,
                      onOrder: _setOrder,
                      onToggle: () =>
                          _toggle(cards.firstWhere((c) => c.id == order.first)),
                      onStep: (i) => setState(() => _step = i),
                    ),
                  ),
                ],
              ),
            );
            return Stack(
              clipBehavior: Clip.none,
              children: [
                if (metrics.scrolls)
                  NotGoingEdgeFade(
                    controller: _scroll,
                    child: SingleChildScrollView(
                      controller: _scroll,
                      child: content,
                    ),
                  )
                else
                  content,
                // Os painéis rolam: o texto deles cresce sem limite.
                Positioned.fill(
                  child: MediaQuery(
                    data: outer,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: _sheets(
                        group,
                        e,
                        cards,
                        order,
                        bandTop,
                        box.maxHeight,
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  List<Widget> _sheets(
    EvolutionGroup group,
    ProfessorEvaluation e,
    List<EvolutionCard> cards,
    List<String> order,
    double bandTop,
    double height,
  ) {
    final sheet = _sheet;
    final veil = EvolutionLook.veil(context.themeColors);
    return [
      Positioned.fill(
        // O véu vai até as bordas da tela.
        left: -EvolutionLook.margin * 40,
        right: -EvolutionLook.margin * 40,
        bottom: -EvolutionLook.margin * 40,
        child: IgnorePointer(
          ignoring: sheet == null,
          child: AnimatedOpacity(
            opacity: sheet == null || sheet == _Sheet.months ? 0 : 1,
            duration: EvolutionLook.motion(context, EvolutionLook.sheet),
            child: sheet == null
                ? ColoredBox(color: veil)
                : Semantics(
                    label: 'Fechar',
                    button: true,
                    child: GestureDetector(
                      key: const Key('evolution-veil'),
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _show(null),
                      child: ColoredBox(color: veil),
                    ),
                  ),
          ),
        ),
      ),
      _slot(
        alignment: Alignment.topCenter,
        top: bandTop,
        height: height - bandTop,
        child: sheet == _Sheet.comment
            ? EvolutionCommentSheet(
                evaluation: e,
                delta: evolutionOverallDelta(group, e),
                cards: cards,
                onClose: () => _show(null),
                onFocus: (card) =>
                    _setOrder([card.id, ...order.where((id) => id != card.id)]),
              )
            : null,
      ),
      _slot(
        alignment: Alignment.topCenter,
        top: 0,
        height: height,
        isFloating: true,
        child: sheet == _Sheet.months
            // De altura fixa: o texto dele cresce só até o limite das cartas.
            ? MediaQuery.withClampedTextScaling(
                maxScaleFactor: EvolutionLook.maxCardText,
                child: EvolutionMonthPanel(
                  group: group,
                  selected: e,
                  onSelect: (picked) => picked.id == e.id
                      ? _show(null)
                      : _select(
                          picked,
                          from: picked.period.compareTo(e.period).sign,
                        ),
                ),
              )
            : null,
      ),
      _slot(
        alignment: Alignment.bottomCenter,
        top: 0,
        height: height,
        child: sheet == _Sheet.frequency
            ? SingleChildScrollView(
                child: EvolutionFrequencyPanel(period: e.period),
              )
            : null,
      ),
    ];
  }

  /// O lugar de um painel: abre de onde ele nasce e recolhe para lá. O que
  /// flutua ([isFloating]) só surge, com a sombra inteira.
  Widget _slot({
    required Alignment alignment,
    required double top,
    required double height,
    required Widget? child,
    bool isFloating = false,
  }) => Positioned(
    left: 0,
    right: 0,
    top: top,
    height: math.max(0, height),
    child: Align(
      alignment: alignment,
      child: AnimatedSwitcher(
        duration: EvolutionLook.motion(context, EvolutionLook.sheet),
        switchInCurve: EvolutionLook.curve,
        switchOutCurve: EvolutionLook.curve.flipped,
        layoutBuilder: (current, previous) =>
            Stack(alignment: alignment, children: [...previous, ?current]),
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: isFloating
              ? child
              : SizeTransition(
                  sizeFactor: animation,
                  alignment: alignment,
                  child: child,
                ),
        ),
        child: child ?? const SizedBox.shrink(),
      ),
    ),
  );
}
