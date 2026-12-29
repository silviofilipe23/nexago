import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Margem do texto dentro do cartão.
const double kHomePileTextInset = 18;

/// Margem dos botões e do desenho: o arredondado chega mais perto da borda.
const double kHomePileActionInset = 14;

/// Medidas do miolo para o tamanho que a pilha deu. O cartão não rola: quando
/// falta altura, primeiro sai o desenho, depois encolhe a tipografia.
@immutable
class HomePileBodyMetrics {
  const HomePileBodyMetrics({
    required this.size,
    required this.scaler,
    this.growth = 1,
  });

  factory HomePileBodyMetrics.of(
    BuildContext context,
    BoxConstraints constraints,
  ) {
    final growth = growthFor(constraints.biggest);
    final scaler = MediaQuery.textScalerOf(context);
    return HomePileBodyMetrics(
      size: constraints.biggest,
      scaler: growth == 1 ? scaler : _grown(scaler, growth),
      growth: growth,
    );
  }

  final Size size;
  final TextScaler scaler;

  /// Quanto o desenho cresce num cartão maior que o do celular (tablet): sem
  /// isso, o miolo de celular boiaria num cartão vazio.
  final double growth;

  static const Size _phone = Size(400, 460);
  static const double _maxGrowth = 1.75;

  static double growthFor(Size size) => math
      .min(size.width / _phone.width, size.height / _phone.height)
      .clamp(1.0, _maxGrowth);

  /// A letra cresce menos que os desenhos: de perto ela já se lê.
  static TextScaler _grown(TextScaler scaler, double growth) =>
      TextScaler.linear(
        scaler.scale(_bodySize) / _bodySize * (1 + (growth - 1) * 0.5),
      );
  static const double _bodySize = 16;

  /// Altura curta: os botões viram uma fileira só, de ícones.
  bool get isTight => size.height < 250;

  double get bottomInset => isTight ? 10 : kHomePileActionInset;

  /// Altura de uma linha de texto de [fontSize], na fonte do aparelho.
  double line(double fontSize, [double ratio = 1.3]) =>
      (scaler.scale(fontSize) * ratio).ceilToDouble();
}

/// Uma faixa do miolo, de cima para baixo.
@immutable
class HomePileSlot {
  const HomePileSlot({
    required this.height,
    required this.child,
    double? minHeight,
    double? maxHeight,
    this.gap = 0,
    this.drop,
    this.inset = kHomePileTextInset,
  }) : minHeight = minHeight ?? height,
       maxHeight = maxHeight ?? height;

  /// Altura do desenho aprovado.
  final double height;

  /// Encolhe até aqui antes de alguém sair.
  final double minHeight;

  /// Cresce até aqui quando sobra altura.
  final double maxHeight;

  /// Respiro acima, quando não é a primeira faixa.
  final double gap;

  /// Ordem de saída quando falta altura: 1 sai primeiro. `null` nunca sai.
  final int? drop;

  /// Margem lateral.
  final double inset;
  final Widget child;
}

typedef HomePilePlacement = ({HomePileSlot slot, double top, double height});

/// Coloca as [slots] em [available]: tira as que não cabem nem encolhidas (na
/// ordem de [HomePileSlot.drop]), encolhe o que precisar e, sobrando altura,
/// cresce quem pode e abre os respiros.
List<HomePilePlacement> placeHomePileSlots(
  List<HomePileSlot> slots,
  double available, {
  double growth = 1,
}) {
  final kept = _slotsThatFit(slots, available);
  if (kept.isEmpty) return const [];
  final gaps = _gapsOf(kept);
  final room = math.max(0.0, available - gaps);
  final heights = _heightsFor(kept, room, growth);
  final spare = math.max(0.0, room - heights.fold(0.0, (a, b) => a + b));
  // O que sobrar vai para os respiros, com teto: solto demais perde o grupo.
  final extraGap = math.min(_maxExtraGap * growth, spare / (kept.length + 1));
  var top = extraGap;
  final placed = <HomePilePlacement>[];
  for (final (index, slot) in kept.indexed) {
    if (index > 0) top += slot.gap + extraGap;
    placed.add((slot: slot, top: top, height: heights[index]));
    top += heights[index];
  }
  return placed;
}

const double _maxExtraGap = 16;

double _gapsOf(List<HomePileSlot> slots) =>
    slots.skip(1).fold(0, (sum, slot) => sum + slot.gap);

/// Altura do desenho aprovado, com os respiros.
double homePileSlotsHeight(List<HomePileSlot> slots) =>
    slots.fold(_gapsOf(slots), (sum, slot) => sum + slot.height);

List<HomePileSlot> _slotsThatFit(List<HomePileSlot> slots, double available) {
  var kept = slots;
  while (_gapsOf(kept) + kept.fold(0.0, (sum, s) => sum + s.minHeight) >
      available) {
    final next = kept
        .where((slot) => slot.drop != null)
        .fold<HomePileSlot?>(
          null,
          (first, slot) =>
              first == null || slot.drop! < first.drop! ? slot : first,
        );
    if (next == null) break;
    kept = [
      for (final slot in kept)
        if (!identical(slot, next)) slot,
    ];
  }
  return kept;
}

List<double> _heightsFor(List<HomePileSlot> slots, double room, double growth) {
  // Só cresce além do desenho quem já podia crescer: linha de texto não.
  double tallest(HomePileSlot slot) =>
      slot.maxHeight > slot.height ? slot.maxHeight * growth : slot.maxHeight;
  double sum(double Function(HomePileSlot) of) =>
      slots.fold(0, (total, slot) => total + of(slot));
  final (min, ideal, max) = (
    sum((s) => s.minHeight),
    sum((s) => s.height),
    sum(tallest),
  );
  double share(double from, double to) =>
      to <= from ? 0 : ((room - from) / (to - from)).clamp(0.0, 1.0);

  if (room < min) {
    return [for (final s in slots) s.minHeight * room / min];
  }
  final (shrink, grow) = (share(min, ideal), share(ideal, max));
  return [
    for (final s in slots)
      room < ideal
          ? s.minHeight + (s.height - s.minHeight) * shrink
          : s.height + (tallest(s) - s.height) * grow,
  ];
}

/// As faixas do miolo empilhadas na altura que sobrou acima dos botões.
class HomePileSlots extends StatelessWidget {
  const HomePileSlots({super.key, required this.slots, this.growth = 1});

  final List<HomePileSlot> slots;

  /// [HomePileBodyMetrics.growth].
  final double growth;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => Stack(
      children: [
        for (final placed in placeHomePileSlots(
          slots,
          constraints.maxHeight,
          growth: growth,
        ))
          Positioned(
            top: placed.top,
            left: placed.slot.inset,
            right: placed.slot.inset,
            height: placed.height,
            child: placed.slot.child,
          ),
      ],
    ),
  );
}
