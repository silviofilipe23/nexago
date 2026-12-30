import 'package:flutter/material.dart';

import '../../../domain/registration_wallet/wallet_copy.dart';
import '../registration_partner_seat/partner_seat_look.dart';
import '../registration_spot/spot_atoms.dart';
import '../registration_spot/spot_look.dart';
import '../registration_spot/spot_recess.dart';
import '../registration_spot/spot_text.dart';
import 'wallet_card_body.dart';
import 'wallet_look.dart';
import 'wallet_person_disc.dart';
import 'wallet_view_data.dart';

/// Só a parte de quem paga, ou a inscrição inteira.
class WalletAmountPicker extends StatelessWidget {
  const WalletAmountPicker({
    super.key,
    required this.data,
    required this.cardData,
    required this.material,
    required this.onAmount,
  });

  final WalletViewData data;
  final WalletCardData cardData;
  final WalletMaterial material;
  final ValueChanged<String>? onAmount;

  static const double _inset = 4;
  static const double _thumbRadius = 18;

  @override
  Widget build(BuildContext context) => _Recess(
    material: material,
    child: Padding(
      padding: const EdgeInsets.all(_inset),
      child: Stack(
        children: [
          AnimatedAlign(
            duration: SpotLook.motion(context, WalletLook.fade),
            curve: SpotLook.curve,
            alignment: data.isFull
                ? Alignment.centerRight
                : Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: 0.5,
              heightFactor: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(_thumbRadius),
                  gradient: SpotPalette.down(material.thumb),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x59000000),
                      offset: Offset(0, 4),
                      blurRadius: 8,
                    ),
                  ],
                ),
              ),
            ),
          ),
          Row(
            children: [
              for (final isFull in const [false, true])
                Expanded(child: _option(isFull)),
            ],
          ),
        ],
      ),
    ),
  );

  Widget _option(bool isFull) {
    final isOn = data.isFull == isFull;
    final ink = isOn ? material.onThumb : material.ink;
    final title = isFull ? data.copy.fullOption : WalletCopy.shareOption;
    final amount = (isFull ? cardData.fullLabel : cardData.shareLabel) ?? '';
    return Semantics(
      container: true,
      inMutuallyExclusiveGroup: true,
      checked: isOn,
      child: SpotPressable(
        key: Key('wallet-amount-${isFull ? 'full' : 'share'}'),
        label: '$title, $amount',
        radius: _thumbRadius,
        onTap: onAmount == null
            ? null
            : () => onAmount!(isFull ? 'full' : 'share'),
        child: Padding(
          padding: const EdgeInsets.only(left: 10, right: 6),
          child: Row(
            children: [
              _discs(isFull),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    PartnerSeatFitText(
                      title,
                      alignment: Alignment.centerLeft,
                      smallest: 0.65,
                      style: SpotText.sora(
                        12.5,
                        color: ink,
                        spacing: -0.3,
                        line: 17,
                      ),
                    ),
                    PartnerSeatFitText(
                      amount,
                      alignment: Alignment.centerLeft,
                      smallest: 0.65,
                      style: SpotText.sora(
                        13,
                        weight: FontWeight.w600,
                        color: ink,
                        spacing: -0.3,
                        line: 18,
                      ).copyWith(fontFeatures: WalletLook.figures),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static const double _disc = 28;
  static const double _behind = 15;

  Widget _discs(bool isFull) {
    final me = WalletPersonDisc(person: data.copy.me, size: _disc);
    if (!isFull) return me;
    final other = data.copy.others.firstOrNull;
    return SizedBox(
      width: _disc + _behind,
      height: _disc,
      child: Stack(
        children: [
          Positioned(
            left: _behind,
            child: WalletPersonDisc(person: other, size: _disc, isShaded: true),
          ),
          me,
        ],
      ),
    );
  }
}

/// No lugar da escolha, quando alguém já pagou a parte dele.
class WalletAlreadyPaid extends StatelessWidget {
  const WalletAlreadyPaid({
    super.key,
    required this.data,
    required this.material,
  });

  final WalletViewData data;
  final WalletMaterial material;

  @override
  Widget build(BuildContext context) {
    final payer = data.copy.others.where((p) => p.hasPaid).firstOrNull;
    return _Recess(
      material: material,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Row(
          spacing: 12,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                WalletPersonDisc(person: payer, size: 40),
                const Positioned(
                  right: -7,
                  bottom: -6,
                  child: WalletCheckBadge(),
                ),
              ],
            ),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  PartnerSeatFitText(
                    data.copy.alreadyPaid(data.shareCents),
                    alignment: Alignment.centerLeft,
                    smallest: 0.65,
                    style: SpotText.sora(
                      14,
                      color: material.ink,
                      spacing: -0.3,
                      line: 18,
                    ),
                  ),
                  PartnerSeatFitText(
                    data.copy.onlyYouLeft,
                    alignment: Alignment.centerLeft,
                    smallest: 0.65,
                    style: SpotText.sora(
                      12.5,
                      weight: FontWeight.w600,
                      color: material.support,
                      spacing: -0.2,
                      line: 17,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A calha cavada no cartão.
class _Recess extends StatelessWidget {
  const _Recess({required this.material, required this.child});

  final WalletMaterial material;
  final Widget child;

  @override
  Widget build(BuildContext context) => WalletRecess(
    fill: material.recess,
    shade: Color(material.isDark ? 0x99000000 : 0x47141428),
    light: material.recessEdge,
    radius: 22,
    child: child,
  );
}

/// Uma peça cavada em qualquer material.
class WalletRecess extends StatelessWidget {
  const WalletRecess({
    super.key,
    required this.fill,
    required this.shade,
    required this.light,
    required this.radius,
    required this.child,
  });

  final Color fill;
  final Color shade;
  final Color light;
  final double radius;
  final Widget child;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _RecessPainter(fill, shade, light, radius),
    child: child,
  );
}

class _RecessPainter extends CustomPainter {
  const _RecessPainter(this.fill, this.shade, this.light, this.radius);

  final Color fill;
  final Color shade;
  final Color light;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final shape = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    );
    canvas
      ..drawRRect(shape.shift(const Offset(0, 1.5)), Paint()..color = light)
      ..drawRRect(shape, Paint()..color = fill);
    paintInnerShade(
      canvas,
      Path()..addRRect(shape),
      color: shade,
      offset: const Offset(0, 2),
      blur: 5,
    );
  }

  @override
  bool shouldRepaint(_RecessPainter old) =>
      old.fill != fill || old.shade != shade || old.light != light;
}
