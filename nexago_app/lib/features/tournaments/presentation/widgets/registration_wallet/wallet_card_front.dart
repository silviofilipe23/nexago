import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../domain/registration_wallet/wallet_copy.dart';
import '../../../domain/registration_wallet/wallet_price.dart';
import '../registration_partner_seat/partner_seat_look.dart';
import '../registration_spot/spot_text.dart';
import 'wallet_amount_picker.dart';
import 'wallet_card_body.dart';
import 'wallet_look.dart';
import 'wallet_value.dart';
import 'wallet_view_data.dart';

/// A frente de um cartão: o meio, de quem é o valor, o valor e a conta.
class WalletCardFront extends StatelessWidget {
  const WalletCardFront({
    super.key,
    required this.data,
    required this.cardData,
    required this.material,
    required this.isFront,
    required this.height,
    required this.hint,
    required this.onAmount,
    this.isBlank = false,
  });

  final WalletViewData data;
  final WalletCardData cardData;
  final WalletMaterial material;

  /// Está na frente; atrás, só a primeira linha aparece.
  final bool isFront;

  /// Quanto do cartão está à vista.
  final double height;
  final String hint;

  /// `null` com a escolha travada.
  final ValueChanged<String>? onAmount;

  /// O cartão que não serve mais: só o nome.
  final bool isBlank;

  static const double _side = 22;
  static const double _top = 16;
  static const double _bottom = 24;
  static const double _row = 28;
  static const double _para = 20;
  static const double _line = 19;
  static const double _air = 14;
  static const double _leastValue = 50;
  static const double _picker = 64;

  static List<String> _texts(WalletViewData data, WalletCardData card) => [
    for (final line in card.lines) line.text,
    if (data.settlement case final note? when card.price != null) note,
  ];

  /// Quanto do cabeçalho o valor ou a dica pode tomar do nome.
  static const double _sideShare = 0.56;

  static bool _hasPicker(WalletViewData data) =>
      !data.isEnteringDocument &&
      (data.canChooseAmount || data.someoneElsePaid);

  static double pickerHeight(double scale) =>
      math.max(_picker, 14 + 36 * scale);

  /// O mínimo que a frente precisa para não cortar nada.
  static double need(WalletViewData data, double scale) {
    if (data.isEnteringDocument) return _top + _row * scale + 14;
    return _fixed(data, data.frontCard, scale) +
        WalletValue.heightFor(_leastValue);
  }

  static double _fixed(WalletViewData data, WalletCardData card, double scale) {
    final lines = data.isEnteringDocument ? 0 : _texts(data, card).length;
    return _top +
        _bottom +
        _row * scale +
        _para * scale +
        _line * scale * lines +
        _air +
        (_hasPicker(data) ? pickerHeight(scale) : 0);
  }

  double _valueSize(double scale, int lines) {
    final wished = data.isEnteringDocument
        ? 70.0
        : lines > 2
        ? 72.0
        : cardData.amount.length > 'R\$ 00,00'.length
        ? 82.0
        : 98.0;
    final room =
        (height - _fixed(data, cardData, scale)) / WalletValue.lineRatio;
    return room.clamp(_leastValue, wished);
  }

  @override
  Widget build(BuildContext context) {
    final scale = walletTextScale(context);
    final hasBody = isFront && !isBlank;
    final isTight =
        data.isEnteringDocument &&
        height <
            _fixed(data, cardData, scale) + WalletValue.heightFor(_leastValue);
    return Padding(
      padding: const EdgeInsets.fromLTRB(_side, _top, _side, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: _row * scale,
            child: _heading(showsAmount: !isFront || isTight),
          ),
          if (hasBody && !isTight)
            SizedBox(
              height: math.max(0, height - _top - _bottom - _row * scale),
              child: _body(scale),
            ),
        ],
      ),
    );
  }

  Widget _heading({required bool showsAmount}) => LayoutBuilder(
    builder: (_, box) => _headingRow(
      showsAmount: showsAmount,
      widestSide: box.maxWidth * _sideShare,
    ),
  );

  Widget _headingRow({required bool showsAmount, required double widestSide}) =>
      Row(
        spacing: 10,
        children: [
          WalletCardMark(cardData.card, color: material.ink),
          Expanded(
            child: PartnerSeatFitText(
              walletCardName(cardData.card),
              alignment: Alignment.centerLeft,
              smallest: 0.65,
              style: SpotText.sora(
                18,
                weight: FontWeight.w800,
                color: material.ink,
                spacing: -0.6,
                line: 23,
              ),
            ),
          ),
          if (isBlank)
            const SizedBox.shrink()
          else if (showsAmount)
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: widestSide),
              child: _behind(),
            )
          else if (hint.isNotEmpty)
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: widestSide),
              child: SpotFit(
                hint,
                style: SpotText.sora(
                  12.5,
                  weight: FontWeight.w600,
                  color: material.support,
                  spacing: -0.2,
                  line: 17,
                ),
              ),
            ),
        ],
      );

  /// O valor e a diferença, de quando o cartão está atrás.
  Widget _behind() => FittedBox(
    fit: BoxFit.scaleDown,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          cardData.amount,
          style: SpotText.sora(
            17,
            weight: FontWeight.w800,
            color: material.ink,
            spacing: -0.6,
            line: 19,
          ).copyWith(fontFeatures: WalletLook.figures),
        ),
        if (cardData.summary case final summary?)
          Text(
            summary,
            style: SpotText.sora(
              12,
              weight: FontWeight.w600,
              color: material.support,
              spacing: -0.2,
              line: 15,
            ).copyWith(fontFeatures: WalletLook.figures),
          ),
      ],
    ),
  );

  Widget _body(double scale) {
    final lines = data.isEnteringDocument
        ? const <String>[]
        : _texts(data, cardData);
    final kinds = [for (final line in cardData.lines) line.kinds];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PartnerSeatFitText(
                data.copy.payingFor(isFull: data.isFull),
                alignment: Alignment.centerLeft,
                style: SpotText.sora(
                  15,
                  color: material.ink,
                  spacing: -0.3,
                  line: _para,
                ),
              ),
              WalletValue(
                cardData.amount,
                size: _valueSize(scale, lines.length),
                color: material.ink,
              ),
              for (final (i, text) in lines.indexed)
                Align(
                  alignment: Alignment.centerLeft,
                  child: SpotFit(
                    text,
                    key: i < kinds.length
                        ? walletLineKey(kinds[i])
                        : const Key('wallet-settlement'),
                    style: SpotText.sora(
                      13.5,
                      weight: FontWeight.w600,
                      color: material.support,
                      spacing: -0.25,
                      line: _line,
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (_hasPicker(data))
          SizedBox(
            height: pickerHeight(scale),
            child: data.someoneElsePaid
                ? WalletAlreadyPaid(data: data, material: material)
                : WalletAmountPicker(
                    data: data,
                    cardData: cardData,
                    material: material,
                    onAmount: onAmount,
                  ),
          ),
      ],
    );
  }
}

/// A linha da conta, pelo que ela diz.
Key walletLineKey(Set<WalletLineKind> kinds) =>
    Key('wallet-line-${kinds.map((k) => k.name).join('-')}');
