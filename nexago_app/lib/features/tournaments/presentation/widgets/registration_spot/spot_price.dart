import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

import '../../../domain/registration_spot/registration_spot.dart';
import 'spot_atoms.dart';
import 'spot_glyph.dart';
import 'spot_look.dart';
import 'spot_recess.dart';
import 'spot_text.dart';

/// O dinheiro: a parte do atleta embaixo do lugar dele, a outra ao lado, e o
/// total.
///
/// "Ver tudo por você" (ou arrastar a calha) junta as duas partes só para ver:
/// a divisão se escolhe na hora de pagar, e nada aqui é gravado.
class SpotPrice extends StatefulWidget {
  const SpotPrice({
    super.key,
    required this.price,
    required this.isMineOnRight,
    required this.isLocked,
    required this.width,
  });

  final RegistrationSpotPrice price;

  /// No convite o lugar do atleta é o da direita.
  final bool isMineOnRight;
  final bool isLocked;

  /// Largura da calha.
  final double width;

  @override
  State<SpotPrice> createState() => _SpotPriceState();
}

class _SpotPriceState extends State<SpotPrice>
    with SingleTickerProviderStateMixin {
  /// 0 com as partes separadas, 1 com tudo na do atleta.
  late final AnimationController _merge = AnimationController(vsync: this);
  bool _isWhole = false;

  @override
  void dispose() {
    _merge.dispose();
    super.dispose();
  }

  void _settle(bool isWhole) {
    setState(() => _isWhole = isWhole);
    _merge.animateTo(
      isWhole ? 1 : 0,
      duration: SpotLook.motion(context, SpotLook.merge),
      curve: SpotLook.curve,
    );
  }

  void _drag(DragUpdateDetails details) {
    final travel = widget.width * (1 - _TroughShape.openShare);
    final towards = widget.isMineOnRight ? -1 : 1;
    _merge.value += details.delta.dx * towards / travel;
  }

  @override
  Widget build(BuildContext context) {
    final canMerge = widget.price.isSplit && !widget.isLocked;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GestureDetector(
          onHorizontalDragUpdate: canMerge ? _drag : null,
          onHorizontalDragEnd: canMerge
              ? (_) => _settle(_merge.value > 0.5)
              : null,
          onHorizontalDragCancel: canMerge ? () => _settle(_isWhole) : null,
          child: AnimatedBuilder(
            animation: _merge,
            builder: (context, _) => _Trough(
              price: widget.price,
              shape: _TroughShape(
                width: widget.width,
                merge: widget.price.isSplit ? _merge.value : 1,
                isMineOnRight: widget.isMineOnRight,
              ),
            ),
          ),
        ),
        if (widget.price.isSplit)
          _TotalRow(
            price: widget.price,
            isWhole: _isWhole,
            onToggle: canMerge ? () => _settle(!_isWhole) : null,
          ),
      ],
    );
  }
}

/// Onde fica cada parte dentro da calha.
@immutable
class _TroughShape {
  const _TroughShape({
    required this.width,
    required this.merge,
    required this.isMineOnRight,
  });

  final double width;
  final double merge;
  final bool isMineOnRight;

  static const double inset = 4;
  static const double openShare = 138 / 322;
  static const double _otherShare = 146 / 322;
  static const double _otherSlide = 60;

  /// A outra parte some antes de a do atleta chegar nela.
  static const double _fadeRate = 1.6;

  bool get isWhole => merge > 0.5;
  double get mineWidth =>
      lerpDouble(width * openShare, width - inset * 2, merge) ?? width;
  double get otherWidth => width * _otherShare;
  double get otherOpacity => math.max(0, 1 - _fadeRate * merge);
  double get otherShift => (isMineOnRight ? 1 : -1) * _otherSlide * merge;
}

class _Trough extends StatelessWidget {
  const _Trough({required this.price, required this.shape});

  final RegistrationSpotPrice price;
  final _TroughShape shape;

  static const double _radius = 22;
  static const double _minHeight = 60;

  /// As duas linhas da parte do atleta e o respiro em volta.
  static const double _lines = 42;
  static const double _air = 18;

  @override
  Widget build(BuildContext context) {
    final height = math.max(
      _minHeight,
      _lines * SpotLook.systemScale(context) + _air,
    );
    final other = price.otherLabel;
    return Semantics(
      container: true,
      label: _spoken(),
      excludeSemantics: true,
      child: SpotRecess(
        radius: _radius,
        depth: 5,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(_radius),
          child: SizedBox(
            width: shape.width,
            height: height,
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (other != null) ..._otherPart(context, other),
                Positioned(
                  top: _TroughShape.inset,
                  bottom: _TroughShape.inset,
                  left: shape.isMineOnRight ? null : _TroughShape.inset,
                  right: shape.isMineOnRight ? _TroughShape.inset : null,
                  width: shape.mineWidth,
                  child: _MinePlate(price: price, isWhole: shape.isWhole),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _spoken() {
    final other = price.otherLabel;
    return other == null
        ? 'Você paga ${price.share}. ${price.totalName}.'
        : 'Você paga ${price.share}. '
              '${other.toLowerCase()}: ${price.otherValue}.';
  }

  List<Widget> _otherPart(BuildContext context, String label) {
    final palette = SpotPalette.of(context);
    return [
      Opacity(
        opacity: shape.otherOpacity,
        child: SpotIcon(
          SpotGlyph.plus,
          size: 14,
          color: palette.quiet,
          stroke: 3,
        ),
      ),
      Positioned(
        top: 0,
        bottom: 0,
        left: shape.isMineOnRight ? 0 : null,
        right: shape.isMineOnRight ? null : 0,
        width: shape.otherWidth,
        child: Transform.translate(
          offset: Offset(shape.otherShift, 0),
          child: Opacity(
            opacity: shape.otherOpacity,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SpotFit(label, style: SpotText.label(palette.quiet)),
                  SpotFit(
                    price.otherValue ?? '',
                    style: SpotText.sora(
                      16,
                      color: palette.support,
                      spacing: -0.5,
                      line: 22,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ];
  }
}

/// A parte do atleta, em relevo.
class _MinePlate extends StatelessWidget {
  const _MinePlate({required this.price, required this.isWhole});

  final RegistrationSpotPrice price;

  /// Ocupa a calha toda: na individual, ou com "tudo por você" à vista.
  final bool isWhole;

  static const double _radius = 18;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    return CustomPaint(
      foregroundPainter: palette.edge(_radius),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(_radius),
          gradient: SpotPalette.down(palette.plate),
          boxShadow: [
            BoxShadow(
              color: palette.plateShadow,
              offset: const Offset(0, 4),
              blurRadius: 10,
            ),
          ],
        ),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: isWhole ? 16 : 10),
          child: Row(
            mainAxisAlignment: isWhole
                ? MainAxisAlignment.spaceBetween
                : MainAxisAlignment.center,
            children: [
              Flexible(child: _amount(palette)),
              if (isWhole) ...[
                const SizedBox(width: 10),
                Flexible(child: _note(palette)),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _amount(SpotPalette palette) => Column(
    mainAxisAlignment: MainAxisAlignment.center,
    crossAxisAlignment: isWhole
        ? CrossAxisAlignment.start
        : CrossAxisAlignment.center,
    children: [
      SpotFit(
        isWhole && price.isSplit ? 'TUDO POR VOCÊ' : 'VOCÊ PAGA',
        style: SpotText.label(palette.accent),
      ),
      SpotFit(
        isWhole ? price.total : price.share,
        style: SpotText.sora(
          24,
          weight: FontWeight.w800,
          color: palette.text,
          spacing: -1,
          line: 28,
        ),
      ),
    ],
  );

  Widget _note(SpotPalette palette) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Text(
      price.wholeNote ?? price.totalName.replaceFirst(' ', '\n'),
      textAlign: TextAlign.right,
      style: SpotText.support(palette),
    ),
  );
}

/// O total, de onde sai a divisão, e o botão que junta as partes.
class _TotalRow extends StatelessWidget {
  const _TotalRow({
    required this.price,
    required this.isWhole,
    required this.onToggle,
  });

  final RegistrationSpotPrice price;
  final bool isWhole;
  final VoidCallback? onToggle;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 2, 0, 2),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [_total(palette), _toggle(palette)],
      ),
    );
  }

  Widget _total(SpotPalette palette) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text.rich(
        TextSpan(
          text: '${price.totalName} ',
          children: [
            TextSpan(
              text: price.total,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ],
        ),
        style: SpotText.sora(
          12.5,
          weight: FontWeight.w600,
          color: palette.text,
          spacing: -0.2,
          line: 17,
        ),
      ),
      Text(
        isWhole
            ? 'Só para ver. Você escolhe ao pagar'
            : 'A divisão você escolhe ao pagar',
        style: SpotText.support(palette, px: 11.5),
      ),
    ],
  );

  Widget _toggle(SpotPalette palette) {
    final label = isWhole
        ? price.splitAction ?? 'Ver dividido'
        : 'Ver tudo por você';
    return Opacity(
      opacity: onToggle == null ? SpotLook.lockedOpacity : 1,
      child: SpotPressable(
        key: const Key('spot-whole-toggle'),
        label: label,
        onTap: onToggle,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: SpotLook.minTarget),
          child: Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: Text(
                label,
                style: SpotText.sora(
                  12,
                  color: palette.accent,
                  spacing: -0.2,
                  line: 16,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
