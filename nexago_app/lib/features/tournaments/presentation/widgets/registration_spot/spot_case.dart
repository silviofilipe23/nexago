import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../friendly_match/presentation/widgets/hub_ticket/ticket_balanced_text.dart';
import '../../../domain/registration_spot/registration_spot.dart';
import 'spot_atoms.dart';
import 'spot_captions.dart';
import 'spot_glyph.dart';
import 'spot_look.dart';
import 'spot_price.dart';
import 'spot_slot.dart';
import 'spot_text.dart';

/// O estojo da vaga: a categoria, o encaixe com os lugares, o dinheiro
/// embaixo deles e a promessa no pé.
class SpotCase extends StatelessWidget {
  const SpotCase({
    super.key,
    required this.spot,
    required this.slot,
    required this.guarantee,
    required this.guardsMoney,
    required this.isLocked,
    required this.width,
    required this.onOtherCategories,
  });

  final RegistrationSpot spot;
  final SpotSlotState slot;
  final String guarantee;

  /// [guarantee] fala de cobrança: ganha o cadeado.
  final bool guardsMoney;
  final bool isLocked;
  final double width;

  /// `null` no convite, que não troca de categoria.
  final VoidCallback? onOtherCategories;

  static const double _priceGap = 12;
  static const double _aloneStripGap = 14;

  @override
  Widget build(BuildContext context) {
    final contentWidth = width - SpotLook.caseInset * 2;
    final scale = SpotLook.scaleFor(contentWidth);
    final isAlone = spot.opening == null;
    return _CaseBody(
      isLit: !slot.isHeld,
      glowAt: isAlone ? 0 : 0.48,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _CaseHeader(
            spot: spot,
            width: width,
            isLocked: isLocked,
            onOtherCategories: onOtherCategories,
          ),
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: SpotLook.caseInset - SpotCaptions.bleed * scale,
            ),
            child: Column(
              children: [
                SpotSlot(spot: spot, state: slot, scale: scale),
                const SizedBox(height: 8),
                SpotCaptions(spot: spot, scale: scale),
                const SizedBox(height: _priceGap),
                SizedBox(
                  width: contentWidth,
                  child: SpotPrice(
                    price: spot.price,
                    isMineOnRight: spot.isInvite,
                    isLocked: isLocked,
                    width: contentWidth,
                  ),
                ),
              ],
            ),
          ),
          if (isAlone) const SizedBox(height: _aloneStripGap),
          _Guarantee(text: guarantee, hasLock: guardsMoney),
        ],
      ),
    );
  }
}

class _CaseBody extends StatelessWidget {
  const _CaseBody({
    required this.isLit,
    required this.glowAt,
    required this.child,
  });

  final bool isLit;

  /// Onde a luz bate no tampo, de -1 a 1.
  final double glowAt;
  final Widget child;

  static const double _lipDrop = 7;
  static const Size _glowSize = Size.square(420);
  static const double _glowTop = -80;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    final radius = BorderRadius.circular(SpotLook.caseRadius);
    return CustomPaint(
      foregroundPainter: palette.edge(
        SpotLook.caseRadius,
        top: palette.caseEdgeTop,
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          gradient: SpotPalette.down(
            palette.caseFill,
            stops: const [0, 0.46, 1],
          ),
          boxShadow: [
            BoxShadow(
              color: palette.caseShadow,
              offset: const Offset(0, 28),
              blurRadius: 44,
            ),
            BoxShadow(
              color: palette.lipEdge,
              offset: const Offset(0, _lipDrop + 1),
              spreadRadius: -1,
            ),
            BoxShadow(
              color: palette.lip,
              offset: const Offset(0, _lipDrop),
              spreadRadius: -1,
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: radius,
          child: Stack(
            children: [
              Positioned(
                left: 0,
                right: 0,
                top: _glowTop,
                height: _glowSize.height,
                child: AnimatedOpacity(
                  opacity: isLit ? 1 : 0.2,
                  duration: SpotLook.motion(context, SpotLook.light),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: Alignment(glowAt, 0),
                        radius: 0.6,
                        colors: [
                          palette.caseGlow,
                          palette.caseGlow.withValues(alpha: 0),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              child,
            ],
          ),
        ),
      ),
    );
  }
}

/// A categoria, as vagas dela e, na mesma linha, a saída para outra.
class _CaseHeader extends StatelessWidget {
  const _CaseHeader({
    required this.spot,
    required this.width,
    required this.isLocked,
    required this.onOtherCategories,
  });

  final RegistrationSpot spot;
  final double width;
  final bool isLocked;
  final VoidCallback? onOtherCategories;

  /// Abaixo disto (por ponto de fonte) as vagas e o botão não cabem na mesma
  /// linha.
  static const double _rowWidth = 330;
  static const double _bottom = 16;

  @override
  Widget build(BuildContext context) {
    final onOther = onOtherCategories;
    final hasButton = onOther != null;
    final isStacked =
        hasButton && width < _rowWidth * SpotLook.systemScale(context);
    final button = hasButton
        ? _OtherCategories(onTap: isLocked ? null : onOther)
        : null;
    return Stack(
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(20, 14, 20, isStacked ? 0 : _bottom),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _names(context),
              if (isStacked && button != null)
                Transform.translate(
                  offset: const Offset(-_OtherCategories.padding, 0),
                  child: Align(alignment: Alignment.centerLeft, child: button),
                ),
            ],
          ),
        ),
        if (!isStacked && button != null)
          Positioned(right: 8, bottom: 1, child: button),
      ],
    );
  }

  Widget _names(BuildContext context) {
    final palette = SpotPalette.of(context);
    // Sem as vagas a linha continua lá: é nela que mora o botão.
    final spots = spot.spotsLabel ?? '';
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            spot.categoryName,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: SpotText.sora(
              14.5,
              color: palette.text,
              spacing: -0.35,
              line: 20,
            ),
          ),
          Text(spots, style: SpotText.support(palette)),
        ],
      ),
    );
  }
}

class _OtherCategories extends StatelessWidget {
  const _OtherCategories({required this.onTap});

  final VoidCallback? onTap;

  static const String _label = 'Ver outras categorias';
  static const double padding = 12;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    return Opacity(
      opacity: onTap == null ? SpotLook.lockedOpacity : 1,
      child: SpotPressable(
        key: const Key('spot-other-categories'),
        label: _label,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: SpotLook.minTarget),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: padding),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 2,
              children: [
                Flexible(
                  child: Text(
                    _label,
                    style: SpotText.sora(
                      12,
                      weight: FontWeight.w600,
                      color: palette.text,
                      spacing: -0.1,
                      line: 16,
                    ),
                  ),
                ),
                SpotIcon(SpotGlyph.chevron, size: 14, color: palette.text),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A promessa, gravada no pé do estojo.
class _Guarantee extends StatelessWidget {
  const _Guarantee({required this.text, required this.hasLock});

  final String text;
  final bool hasLock;

  static const double _minHeight = 34;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    final style = SpotText.sora(
      11.5,
      weight: FontWeight.w600,
      color: palette.text,
      spacing: -0.2,
      line: 17,
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.strip,
        border: Border(
          top: BorderSide(
            color: palette.isDark
                ? AppColors.black.withValues(alpha: 0.6)
                : palette.lipEdge,
          ),
        ),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: _minHeight),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 6,
            children: [
              if (hasLock)
                SpotIcon(SpotGlyph.lock, size: 14, color: palette.match),
              Flexible(child: _balanced(style)),
            ],
          ),
        ),
      ),
    );
  }

  /// Quando quebra, as linhas saem de comprimento parecido: sem palavra
  /// sozinha embaixo.
  Widget _balanced(TextStyle style) => LayoutBuilder(
    builder: (context, constraints) => ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: TicketBalancedText.widthFor(
          context,
          text: text,
          style: style,
          available: constraints.maxWidth,
        ),
      ),
      child: Text(text, textAlign: TextAlign.center, style: style),
    ),
  );
}
