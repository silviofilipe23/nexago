import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../registration_partner_seat/partner_seat_look.dart';
import '../registration_spot/spot_atoms.dart';
import '../registration_spot/spot_look.dart';
import '../registration_spot/spot_text.dart';
import 'wallet_amount_picker.dart';
import 'wallet_look.dart';
import 'wallet_view_data.dart';

/// Cashback, código e CPF, cavados no bolso.
class WalletOptionsRow extends StatelessWidget {
  const WalletOptionsRow({
    super.key,
    required this.data,
    required this.actions,
  });

  final WalletViewData data;
  final WalletActions actions;

  static double heightFor(double scale) => math.max(52, 14 + 36 * scale);

  @override
  Widget build(BuildContext context) {
    final options = data.options;
    final palette = WalletPalette.of(context);
    final cashback = options.cashback;
    final hint = options.cashbackHint;
    VoidCallback? when(VoidCallback action) => data.isBusy ? null : action;
    return SizedBox(
      height: heightFor(walletTextScale(context)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          if (cashback != null)
            Expanded(
              flex: 142,
              child: Semantics(
                toggled: options.isCashbackOn,
                child: _Tile(
                  key: const Key('wallet-cashback'),
                  label: 'Cashback',
                  value: cashback,
                  spoken: options.cashbackSpoken ?? 'Usar meu cashback',
                  onTap: when(actions.onCashback),
                  trailing: _Switch(isOn: options.isCashbackOn),
                ),
              ),
            )
          else if (hint != null)
            Expanded(
              flex: 112,
              child: Semantics(
                container: true,
                label: options.cashbackSpoken,
                excludeSemantics: true,
                child: _Tile(
                  key: const Key('wallet-cashback-hint'),
                  label: 'Cashback',
                  value: hint,
                ),
              ),
            ),
          Expanded(
            flex: 100,
            child: _Tile(
              key: const Key('wallet-code'),
              label: options.codeLabel,
              value: options.code,
              spoken: options.codeSpoken,
              onTap: when(actions.onCode),
            ),
          ),
          Expanded(
            flex: 100,
            child: _Tile(
              key: const Key('wallet-document'),
              label: options.documentLabel,
              value: options.document,
              valueColor: options.hasDocument ? null : palette.warning,
              spoken: options.documentSpoken,
              onTap: when(actions.onDocument),
            ),
          ),
        ],
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    super.key,
    required this.label,
    required this.value,
    this.spoken,
    this.onTap,
    this.trailing,
    this.valueColor,
  });

  final String label;
  final String value;

  /// `null` quando a peça só informa.
  final String? spoken;
  final VoidCallback? onTap;
  final Widget? trailing;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final palette = WalletPalette.of(context);
    final tile = WalletRecess(
      fill: palette.tile,
      shade: palette.tileShade,
      light: palette.tileLight,
      radius: WalletLook.tileRadius,
      child: Padding(
        padding: EdgeInsets.only(left: 13, right: trailing == null ? 9 : 8),
        child: Row(
          children: [
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  PartnerSeatFitText(
                    label,
                    alignment: Alignment.centerLeft,
                    style: SpotText.sora(
                      12,
                      weight: FontWeight.w600,
                      color: palette.support,
                      spacing: -0.2,
                      line: 16,
                    ),
                  ),
                  PartnerSeatFitText(
                    value,
                    alignment: Alignment.centerLeft,
                    smallest: 0.7,
                    style: SpotText.sora(
                      14,
                      color: valueColor ?? palette.text,
                      spacing: -0.4,
                      line: 19,
                    ).copyWith(fontFeatures: WalletLook.figures),
                  ),
                ],
              ),
            ),
            if (trailing case final trailing?) ...[
              const SizedBox(width: 4),
              trailing,
            ],
          ],
        ),
      ),
    );
    final phrase = spoken;
    if (phrase == null) return tile;
    return SpotPressable(
      label: phrase,
      radius: WalletLook.tileRadius,
      onTap: onTap,
      child: tile,
    );
  }
}

class _Switch extends StatelessWidget {
  const _Switch({required this.isOn});

  final bool isOn;

  static const double _knob = 20;

  @override
  Widget build(BuildContext context) {
    final palette = WalletPalette.of(context);
    final duration = SpotLook.motion(context, WalletLook.swap);
    return AnimatedContainer(
      duration: duration,
      width: 42,
      height: 26,
      padding: const EdgeInsets.all(3),
      alignment: isOn ? Alignment.centerRight : Alignment.centerLeft,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(13),
        color: isOn ? palette.trackOn : palette.track,
        border: isOn ? null : Border.all(color: palette.idle),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: isOn ? palette.knobOn : palette.knob,
        ),
        child: SizedBox.square(dimension: isOn ? _knob : _knob - 2),
      ),
    );
  }
}
