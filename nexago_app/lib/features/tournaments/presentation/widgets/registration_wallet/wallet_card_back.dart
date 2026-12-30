import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../domain/registration_wallet/wallet_scene.dart';
import '../../../../athlete/presentation/widgets/class_ticket/class_ticket_look.dart';
import '../registration_partner_seat/partner_seat_look.dart';
import '../registration_spot/spot_atoms.dart';
import '../registration_spot/spot_glyph.dart';
import '../registration_spot/spot_look.dart';
import '../registration_spot/spot_text.dart';
import 'wallet_amount_picker.dart';
import 'wallet_card_front.dart';
import 'wallet_glyphs.dart';
import 'wallet_look.dart';
import 'wallet_qr.dart';
import 'wallet_steps.dart';
import 'wallet_value.dart';
import 'wallet_view_data.dart';

/// O verso do cartão, com a cobrança viva.
class WalletCardBack extends StatelessWidget {
  const WalletCardBack({
    super.key,
    required this.data,
    required this.material,
    required this.height,
    required this.onCopy,
  });

  final WalletViewData data;
  final WalletMaterial material;

  /// Quanto do cartão está à vista.
  final double height;
  final VoidCallback onCopy;

  static const double _side = 22;
  static const double _top = 20;
  static const double _bottom = 26;
  static const double _title = 26;
  static const double _line = 19;
  static const double _leastValue = 46;

  static double need(WalletViewData data, double scale) {
    final isPix = data.front == WalletCard.pix;
    return _fixed(data, scale) +
        math.max(
          WalletValue.heightFor(_leastValue),
          isPix ? WalletQrThumb.size + 7 + 15 * scale - _title * scale : 0,
        );
  }

  static double _fixed(WalletViewData data, double scale) =>
      _top +
      _bottom +
      _title * scale +
      _line * scale * data.frontCard.lines.length +
      WalletSteps.heightFor(scale) +
      (data.front == WalletCard.pix
          ? _plate(scale) + 28
          : 34 * scale * (scale > 1.1 ? 1.5 : 1) + 28);

  static double _plate(double scale) => math.max(76, 28 + 34 * scale);

  @override
  Widget build(BuildContext context) => switch (data.front) {
    WalletCard.pix => _PixBack(
      data: data,
      material: material,
      height: height,
      onCopy: onCopy,
    ),
    _ => _padded(_card(walletTextScale(context))),
  };

  /// O corpo do cartão segue por trás do bolso; o que se lê, não.
  Widget _padded(Widget child) => Align(
    alignment: Alignment.topCenter,
    child: SizedBox(
      height: height,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(_side, _top, _side, _bottom),
        child: child,
      ),
    ),
  );

  Widget _card(double scale) {
    final room = (height - _fixed(data, scale)) / WalletValue.lineRatio;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: _title * scale,
          child: Row(
            spacing: 10,
            children: [
              SpotIcon(SpotGlyph.lock, size: 22, color: material.ink),
              Expanded(
                child: PartnerSeatFitText(
                  'Página segura do Asaas',
                  alignment: Alignment.centerLeft,
                  style: SpotText.sora(
                    15,
                    color: material.ink,
                    spacing: -0.3,
                    line: 20,
                  ),
                ),
              ),
            ],
          ),
        ),
        const Spacer(),
        WalletValue(
          data.frontCard.amount,
          size: room.clamp(
            _leastValue,
            data.frontCard.amount.length > 8 ? 82 : 98,
          ),
          color: material.ink,
        ),
        _PriceLines(data: data, material: material, height: _line),
        const Spacer(),
        WalletSteps(
          labels: const [
            'Abra\na página',
            'Pague com\no cartão',
            'Volte\npara cá',
          ],
          current: data.hasOpenedCheckout ? 1 : 0,
          material: material,
        ),
        const Spacer(),
        Text(
          'O pagamento acontece no ambiente do Asaas. Seus dados de cartão '
          'não passam pelo nexaGO.',
          style: SpotText.sora(
            12.5,
            weight: FontWeight.w500,
            color: material.support,
            spacing: -0.2,
            line: 17,
          ),
        ),
      ],
    );
  }
}

class _PriceLines extends StatelessWidget {
  const _PriceLines({
    required this.data,
    required this.material,
    required this.height,
  });

  final WalletViewData data;
  final WalletMaterial material;
  final double height;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final line in data.frontCard.lines)
        SpotFit(
          line.text,
          key: walletLineKey(line.kinds),
          style: SpotText.sora(
            13.5,
            weight: FontWeight.w600,
            color: material.support,
            spacing: -0.25,
            line: height,
          ),
        ),
    ],
  );
}

class _PixBack extends StatefulWidget {
  const _PixBack({
    required this.data,
    required this.material,
    required this.height,
    required this.onCopy,
  });

  final WalletViewData data;
  final WalletMaterial material;
  final double height;
  final VoidCallback onCopy;

  @override
  State<_PixBack> createState() => _PixBackState();
}

class _PixBackState extends State<_PixBack> {
  WalletQrSource? _qr;
  bool _isQrOpen = false;

  @override
  void initState() {
    super.initState();
    _qr = _source();
  }

  @override
  void didUpdateWidget(_PixBack old) {
    super.didUpdateWidget(old);
    if (old.data.pixImage != widget.data.pixImage ||
        old.data.pixCode != widget.data.pixCode) {
      _qr = _source();
      _isQrOpen = false;
      _check();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _check();
  }

  WalletQrSource? _source() =>
      WalletQrSource.of(image: widget.data.pixImage, code: widget.data.pixCode);

  /// Bytes que não são imagem: some o QR inteiro, moldura junto.
  void _check() {
    final bytes = _qr?.bytes;
    if (bytes == null) return;
    precacheImage(
      MemoryImage(bytes),
      context,
      onError: (_, _) {
        if (mounted) setState(() => _qr = null);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final scale = walletTextScale(context);
    final qr = _qr;
    return Stack(
      children: [
        SizedBox(
          height: widget.height,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              WalletCardBack._side,
              WalletCardBack._top,
              WalletCardBack._side,
              WalletCardBack._bottom,
            ),
            child: _content(scale, qr),
          ),
        ),
        if (qr != null)
          Positioned.fill(
            bottom: null,
            child: SizedBox(
              height: widget.height,
              child: AnimatedSwitcher(
                duration: SpotLook.motion(context, WalletLook.slide),
                switchInCurve: SpotLook.curve,
                switchOutCurve: SpotLook.curve.flipped,
                transitionBuilder: (child, t) => ScaleTransition(
                  alignment: const Alignment(0.78, -0.72),
                  scale: Tween(begin: 0.24, end: 1.0).animate(t),
                  child: FadeTransition(opacity: t, child: child),
                ),
                child: _isQrOpen
                    ? WalletQrPanel(
                        source: qr,
                        onClose: () => setState(() => _isQrOpen = false),
                      )
                    : const SizedBox.shrink(),
              ),
            ),
          ),
      ],
    );
  }

  Widget _content(double scale, WalletQrSource? qr) {
    final data = widget.data;
    final material = widget.material;
    final room =
        (widget.height - WalletCardBack._fixed(data, scale)) /
        WalletValue.lineRatio;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    height: WalletCardBack._title * scale,
                    child: Row(
                      spacing: 8,
                      children: [
                        const WalletPixMark(size: 22),
                        Expanded(
                          child: PartnerSeatFitText(
                            data.copy.chargeTitle(isFull: data.isFull),
                            alignment: Alignment.centerLeft,
                            style: SpotText.sora(
                              15,
                              color: material.ink,
                              spacing: -0.3,
                              line: 20,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  WalletValue(
                    data.frontCard.amount,
                    size: room.clamp(
                      WalletCardBack._leastValue,
                      data.frontCard.amount.length > 8 ? 52 : 60,
                    ),
                    symbolSize: 21,
                    color: material.ink,
                  ),
                  _PriceLines(
                    data: data,
                    material: material,
                    height: WalletCardBack._line,
                  ),
                ],
              ),
            ),
            if (qr != null) ...[
              const SizedBox(width: 14),
              WalletQrThumb(
                source: qr,
                onTap: () => setState(() => _isQrOpen = true),
              ),
            ],
          ],
        ),
        const Spacer(),
        SizedBox(
          height: WalletCardBack._plate(scale),
          child: _CopyPlate(data: data, onTap: widget.onCopy),
        ),
        const Spacer(),
        WalletSteps(
          labels: const [
            'Copie\no código',
            'Abra\nseu banco',
            'Cole em Pix\nCopia e Cola',
          ],
          current: data.hasCopied ? 1 : 0,
          material: material,
        ),
      ],
    );
  }
}

/// O código, que se copia tocando nele.
class _CopyPlate extends StatelessWidget {
  const _CopyPlate({required this.data, required this.onTap});

  final WalletViewData data;
  final VoidCallback onTap;

  static const Color _fill = Color(0xFFD9D9DF);

  @override
  Widget build(BuildContext context) {
    final isDone = data.hasCopied;
    final ink = isDone ? Colors.white : WalletLook.ink;
    final row = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        spacing: 12,
        children: [
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                PartnerSeatFitText(
                  isDone ? 'Código Pix copiado' : 'Pix Copia e Cola',
                  alignment: Alignment.centerLeft,
                  style: SpotText.sora(14, color: ink, spacing: -0.3, line: 18),
                ),
                Text(
                  data.pixCode,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ClassTicketText.mono(
                    12,
                    color: ink,
                    line: 17,
                  ).copyWith(fontWeight: FontWeight.w600, letterSpacing: 0),
                ),
              ],
            ),
          ),
          if (isDone)
            const SpotIcon(
              SpotGlyph.check,
              size: 24,
              color: Colors.white,
              stroke: 3,
            )
          else
            const WalletIcon(WalletGlyph.copy, size: 22, color: WalletLook.ink),
        ],
      ),
    );
    return SpotPressable(
      key: const Key('wallet-copy-plate'),
      label: isDone
          ? 'Código Pix copiado. Copiar de novo'
          : 'Copiar código Pix',
      radius: 22,
      onTap: onTap,
      child: AnimatedSwitcher(
        duration: SpotLook.motion(context, WalletLook.fade),
        child: SizedBox.expand(
          key: ValueKey(isDone),
          child: isDone
              ? DecoratedBox(
                  decoration: BoxDecoration(
                    color: WalletLook.ink,
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: row,
                )
              : WalletRecess(
                  fill: _fill,
                  shade: const Color(0x47141428),
                  light: Colors.white,
                  radius: 22,
                  child: row,
                ),
        ),
      ),
    );
  }
}
