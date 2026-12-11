import 'dart:math' as math;

/// Uma partida no eixo da grade, em minutos contados do início do eixo.
class ScheduleGridSpan {
  const ScheduleGridSpan({
    required this.startMin,
    required this.durMin,
    this.minPx,
  });

  final double startMin;
  final double durMin;

  /// Altura que o card pede; sem valor vale [ScheduleGridScale.fullCardPx].
  final double? minPx;
}

/// Escala da linha do tempo da grade — o mesmo cálculo do portal
/// (`agenda-scale.ts`).
///
/// A base é [baseSlotPx] por slot de 30 min. Cada partida pede a escala em que
/// o card inteiro cabe na duração dela; o eixo é cortado no início e no fim de
/// cada uma e cada trecho fica com o maior pedido entre as partidas que passam
/// por ele. Assim o card nunca fica menor que o conteúdo, e o resto da grade
/// segue na escala base.
class ScheduleGridScale {
  const ScheduleGridScale._(this.mins, this.ys);

  /// Minutos de um slot da grade.
  static const int slotMinutes = 30;

  /// Altura do slot de 30 min sem ampliação.
  static const double baseSlotPx = 112;

  /// Respiro entre um card e a linha/cartão de baixo.
  static const double blockGapPx = 3;

  /// Altura do card inteiro: horário, as duas equipes e a linha de meta.
  static const double fullCardPx = 92;

  static const double basePxPerMin = baseSlotPx / slotMinutes;

  /// Pontos de quebra do eixo: `ys[i]` é a posição (px) do minuto `mins[i]`.
  final List<double> mins;
  final List<double> ys;

  factory ScheduleGridScale.fromSpans(
    Iterable<ScheduleGridSpan> spans, {
    required double minuteCount,
  }) {
    const axisStart = 0.0;
    final axisEnd = math.max(0.0, minuteCount);
    final asks = <({double from, double to, double rate})>[];
    for (final span in spans) {
      if (!span.startMin.isFinite || !span.durMin.isFinite) continue;
      if (span.durMin <= 0) continue;
      final rate = ((span.minPx ?? fullCardPx) + blockGapPx) / span.durMin;
      if (rate <= basePxPerMin) continue;
      final from = math.max(axisStart, span.startMin);
      final to = math.min(axisEnd, span.startMin + span.durMin);
      if (to > from) asks.add((from: from, to: to, rate: rate));
    }
    final mins = <double>{
      axisStart,
      axisEnd,
      for (final ask in asks) ...[ask.from, ask.to],
    }.toList()
      ..sort();
    final ys = <double>[0];
    for (var i = 1; i < mins.length; i++) {
      final from = mins[i - 1];
      final to = mins[i];
      var rate = basePxPerMin;
      for (final ask in asks) {
        if (ask.from <= from && ask.to >= to && ask.rate > rate) {
          rate = ask.rate;
        }
      }
      ys.add(ys[i - 1] + (to - from) * rate);
    }
    return ScheduleGridScale._(
      List.unmodifiable(mins),
      List.unmodifiable(ys),
    );
  }

  /// Altura total do eixo desenhado.
  double get totalHeight => ys.last;

  /// Posição (px) de um minuto. Fora do trecho desenhado segue a escala base.
  double minuteToY(double min) {
    final last = mins.length - 1;
    if (min <= mins.first || last <= 0) {
      return (min - mins.first) * basePxPerMin;
    }
    if (min >= mins[last]) return ys[last] + (min - mins[last]) * basePxPerMin;
    final i = _segmentIndex(mins, min);
    return ys[i] +
        ((min - mins[i]) * (ys[i + 1] - ys[i])) / (mins[i + 1] - mins[i]);
  }

  /// Altura desenhada do card: do início ao fim reais, menos o respiro.
  double blockHeight(ScheduleGridSpan span) {
    final height = minuteToY(span.startMin + span.durMin) -
        minuteToY(span.startMin) -
        blockGapPx;
    // Centésimo de px: a soma em ponto flutuante devolve 91,99999 no lugar
    // de 92.
    return math.max(0, (height * 100).roundToDouble() / 100);
  }

  /// Último índice de [values] (crescente) que não passa de [target],
  /// limitado ao penúltimo.
  static int _segmentIndex(List<double> values, double target) {
    var low = 0;
    var high = values.length - 2;
    while (low < high) {
      final mid = (low + high + 1) >> 1;
      if (values[mid] <= target) {
        low = mid;
      } else {
        high = mid - 1;
      }
    }
    return low;
  }
}
