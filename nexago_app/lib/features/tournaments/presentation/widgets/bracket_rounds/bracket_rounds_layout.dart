import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Geometria da chave em rodadas — só contas, sem widget.
///
/// Cada fase tem um "repouso" ([BracketRoundsRest]): a própria fase em lista
/// compacta, a seguinte alinhada ao meio dos pares que a alimentam e a anterior
/// espremida ao lado do jogo para onde ela avança. Arrastar de uma fase para a
/// outra é interpolar entre dois repousos vizinhos — por isso não há salto.

/// Vaga vertical de uma partida: o card fica centrado nela.
class BracketRoundsSlot {
  const BracketRoundsSlot(this.top, this.height);

  final double top;
  final double height;

  double get center => top + height / 2;
  double get bottom => top + height;

  static BracketRoundsSlot lerp(
    BracketRoundsSlot a,
    BracketRoundsSlot b,
    double t,
  ) =>
      BracketRoundsSlot(
        a.top + (b.top - a.top) * t,
        a.height + (b.height - a.height) * t,
      );
}

/// O que a geometria precisa saber de uma fase.
class BracketRoundsColumnSpec {
  const BracketRoundsColumnSpec({
    required this.restHeights,
    required this.peekHeights,
    required this.leads,
    required this.advance,
  })  : assert(restHeights.length == peekHeights.length),
        assert(restHeights.length == leads.length),
        assert(restHeights.length == advance.length);

  /// Altura de cada vaga (card + respiro) quando a fase é a página atual.
  final List<double> restHeights;

  /// Altura na fatia da direita. Só difere no jogo do atleta, que cresce para
  /// o destaque quando a fase dele chega ao centro.
  final List<double> peekHeights;

  /// Espaço reservado ACIMA da vaga (cabeçalho de grupo).
  final List<double> leads;

  /// Índice do jogo da próxima fase que cada partida alimenta.
  final List<int?> advance;

  int get length => restHeights.length;
}

class BracketRoundsRest {
  const BracketRoundsRest({
    required this.previous,
    required this.current,
    required this.next,
    required this.beyond,
    required this.height,
  });

  final List<BracketRoundsSlot> previous;
  final List<BracketRoundsSlot> current;
  final List<BracketRoundsSlot> next;

  /// Da segunda fase à frente em diante: tela larga mostra mais de duas.
  final List<List<BracketRoundsSlot>> beyond;

  /// Altura total do conteúdo da página.
  final double height;
}

List<BracketRoundsRest> computeBracketRoundsRests(
  List<BracketRoundsColumnSpec> columns,
) {
  final flows = [
    for (var p = 0; p < columns.length; p++)
      _flow(columns[p], p + 1 < columns.length ? columns[p + 1] : null),
  ];
  return [
    for (var p = 0; p < columns.length; p++)
      BracketRoundsRest(
        previous: p == 0
            ? const []
            : _squeezed(
                columns[p - 1],
                own: flows[p - 1].current,
                targets: flows[p].current,
              ),
        current: flows[p].current,
        next: flows[p].next,
        beyond: _beyond(columns, p, flows[p].next),
        height: flows[p].height,
      ),
  ];
}

List<List<BracketRoundsSlot>> _beyond(
  List<BracketRoundsColumnSpec> columns,
  int page,
  List<BracketRoundsSlot> next,
) {
  final result = <List<BracketRoundsSlot>>[];
  var feeders = next;
  for (var p = page + 2; p < columns.length; p++) {
    feeders = _centeredOn(columns[p - 1].advance, feeders, columns[p]);
    result.add(feeders);
  }
  return result;
}

/// Cada jogo no meio dos que o alimentam, na posição em que eles já estão.
/// Quem ninguém alimenta entra logo abaixo do anterior.
List<BracketRoundsSlot> _centeredOn(
  List<int?> advance,
  List<BracketRoundsSlot> feeders,
  BracketRoundsColumnSpec column,
) {
  if (!_isAlignable(advance, column.length)) {
    return _stack(column.peekHeights, column.leads).slots;
  }
  final slots = <BracketRoundsSlot>[];
  var y = 0.0;
  for (var i = 0; i < column.length; i++) {
    final first = advance.indexOf(i);
    final height = column.peekHeights[i];
    if (first >= 0) {
      final center =
          (feeders[first].top + feeders[advance.lastIndexOf(i)].bottom) / 2;
      y = math.max(y, center - height / 2);
    }
    slots.add(BracketRoundsSlot(y, height));
    y += height;
  }
  return slots;
}

typedef _Flow = ({
  List<BracketRoundsSlot> current,
  List<BracketRoundsSlot> next,
  double height,
});

/// Lista de cima para baixo, sem alinhar com ninguém.
({List<BracketRoundsSlot> slots, double height}) _stack(
  List<double> heights,
  List<double> leads,
) {
  var y = 0.0;
  final slots = <BracketRoundsSlot>[];
  for (var i = 0; i < heights.length; i++) {
    y += leads[i];
    slots.add(BracketRoundsSlot(y, heights[i]));
    y += heights[i];
  }
  return (slots: slots, height: y);
}

/// A fiação só serve para alinhar se existir e andar na ordem da lista. Chave
/// antiga sem fiação (ou cruzada) cai na lista simples.
bool _isAlignable(List<int?> advance, int nextLength) {
  int? last;
  for (final target in advance) {
    if (target == null) continue;
    if (target < 0 || target >= nextLength) return false;
    if (last != null && target < last) return false;
    last = target;
  }
  return last != null;
}

_Flow _flow(BracketRoundsColumnSpec column, BracketRoundsColumnSpec? next) {
  final own = _stack(column.restHeights, column.leads);
  if (next == null) {
    return (current: own.slots, next: const [], height: own.height);
  }
  if (!_isAlignable(column.advance, next.length)) {
    return (
      current: own.slots,
      next: _stack(next.peekHeights, next.leads).slots,
      height: own.height,
    );
  }

  final current = <BracketRoundsSlot>[];
  final aligned = <BracketRoundsSlot>[];
  var y = 0.0;

  // Jogo da próxima fase que ninguém daqui alimenta (cabeça de chave que entrou
  // direto, 3º lugar) ocupa a própria faixa: assim os vizinhos continuam no
  // meio dos pares deles, em vez de serem empurrados.
  void placeUnfedBefore(int target) {
    while (aligned.length < target) {
      final height = next.peekHeights[aligned.length];
      aligned.add(BracketRoundsSlot(y, height));
      y += height;
    }
  }

  var i = 0;
  while (i < column.length) {
    y += column.leads[i];
    final target = column.advance[i];
    if (target == null) {
      current.add(BracketRoundsSlot(y, column.restHeights[i]));
      y += column.restHeights[i];
      i++;
      continue;
    }
    placeUnfedBefore(target);
    var end = i;
    var feeders = 0.0;
    while (end < column.length && column.advance[end] == target) {
      feeders += column.restHeights[end];
      end++;
    }
    if (aligned.length > target) {
      // Alimentador separado do seu par por um jogo sem ligação: fica na lista
      // e o conector acha o caminho.
      for (; i < end; i++) {
        current.add(BracketRoundsSlot(y, column.restHeights[i]));
        y += column.restHeights[i];
      }
      continue;
    }
    final block = math.max(feeders, next.peekHeights[target]);
    final extra = (block - feeders) / (end - i);
    final blockTop = y;
    for (; i < end; i++) {
      final height = column.restHeights[i] + extra;
      current.add(BracketRoundsSlot(y, height));
      y += height;
    }
    aligned.add(BracketRoundsSlot(blockTop, block));
  }
  placeUnfedBefore(next.length);

  return (current: current, next: aligned, height: y);
}

/// A fase que ficou para trás: cada par divide a altura do jogo que alimentou.
List<BracketRoundsSlot> _squeezed(
  BracketRoundsColumnSpec column, {
  required List<BracketRoundsSlot> own,
  required List<BracketRoundsSlot> targets,
}) {
  if (!_isAlignable(column.advance, targets.length)) return own;
  final count = <int, int>{};
  for (final target in column.advance) {
    if (target != null) count[target] = (count[target] ?? 0) + 1;
  }
  final seen = <int, int>{};
  return [
    for (var i = 0; i < column.length; i++)
      if (column.advance[i] case final target?)
        () {
          final share = targets[target].height / count[target]!;
          final order = seen[target] ?? 0;
          seen[target] = order + 1;
          return BracketRoundsSlot(targets[target].top + share * order, share);
        }()
      else
        own[i],
  ];
}

/// Paginação nativa para páginas menores que a tela (a fatia da próxima fase
/// aparece). É a física do `PageView` — meia página ou um impulso decidem —
/// aplicada a um passo que não é a largura do viewport.
class BracketRoundsPagePhysics extends ScrollPhysics {
  const BracketRoundsPagePhysics({required this.stride, super.parent});

  /// Lido a cada soltura: o `Scrollable` guarda a física antiga quando só um
  /// campo dela muda, e a largura da página muda ao girar o aparelho.
  final ValueGetter<double> stride;

  @override
  BracketRoundsPagePhysics applyTo(ScrollPhysics? ancestor) =>
      BracketRoundsPagePhysics(stride: stride, parent: buildParent(ancestor));

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    if ((velocity <= 0 && position.pixels <= position.minScrollExtent) ||
        (velocity >= 0 && position.pixels >= position.maxScrollExtent)) {
      return super.createBallisticSimulation(position, velocity);
    }
    final tolerance = toleranceFor(position);
    var page = position.pixels / stride();
    if (velocity < -tolerance.velocity) {
      page -= 0.5;
    } else if (velocity > tolerance.velocity) {
      page += 0.5;
    }
    final target = (page.roundToDouble() * stride()).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if (target == position.pixels) return null;
    return ScrollSpringSimulation(
      spring,
      position.pixels,
      target,
      velocity,
      tolerance: tolerance,
    );
  }

  @override
  bool get allowImplicitScrolling => false;
}
