import 'package:flutter/material.dart';

import '../../../domain/registration_wallet/wallet_copy.dart';
import '../../../domain/registration_wallet/wallet_scene.dart';
import '../registration_partner_seat/partner_seat_look.dart';
import '../registration_spot/spot_atoms.dart';
import '../registration_spot/spot_glyph.dart';
import '../registration_spot/spot_look.dart';
import '../registration_spot/spot_text.dart';
import '../registration_waiting_ring/waiting_ring_button.dart';
import 'wallet_look.dart';
import 'wallet_view_data.dart';

/// A ação da cena e, embaixo dela, os caminhos menores.
class WalletDock extends StatelessWidget {
  const WalletDock({
    super.key,
    required this.data,
    required this.actions,
    required this.bottom,
    this.document,
    this.isFloating = false,
  });

  final WalletViewData data;
  final WalletActions actions;
  final WalletDocumentForm? document;
  final double bottom;

  /// O conteúdo rola por baixo: a doca ganha fundo.
  final bool isFloating;

  @override
  Widget build(BuildContext context) {
    final palette = WalletPalette.of(context);
    final links = document == null ? data.links : const <WalletLink>[];
    final column = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          spacing: 10,
          children: [
            Expanded(child: _main()),
            if (data.stage == WalletStage.pix) _send(palette),
          ],
        ),
        if (links.isNotEmpty) ...[
          const SizedBox(height: 5),
          _links(context, links),
        ],
      ],
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: isFloating
            ? LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: const [0, 0.14, 1],
                colors: [
                  palette.pocket.last.withValues(alpha: 0),
                  palette.pocket.last,
                  palette.pocket.last,
                ],
              )
            : null,
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          WalletLook.margin,
          isFloating ? 12 : 0,
          WalletLook.margin,
          bottom,
        ),
        child: column,
      ),
    );
  }

  Widget _main() {
    final (label, kind, onTap) = _action();
    return WaitingRingButton(
      key: const Key('wallet-action'),
      label: label,
      kind: kind,
      height: WalletLook.buttonHeight,
      radius: WalletLook.buttonRadius,
      textSize: 16.5,
      isBusy: data.isBusy,
      onTap: data.isBusy ? null : onTap,
    );
  }

  (String, WaitingRingButtonKind, VoidCallback) _action() {
    const accent = WaitingRingButtonKind.accent;
    const quiet = WaitingRingButtonKind.quiet;
    final form = document;
    if (form != null) {
      return ('Usar este CPF', form.isReady ? accent : quiet, form.onSubmit);
    }
    final card = data.front;
    return switch (data.stage) {
      WalletStage.generating => (
        walletGeneratingLabel(card),
        accent,
        actions.onPay,
      ),
      WalletStage.choosing => (
        data.notice?.isError ?? false
            ? 'Tentar de novo'
            : walletPayLabel(
                card,
                totalCents: data.frontCard.price?.totalCents ?? 0,
              ),
        accent,
        actions.onPay,
      ),
      WalletStage.pix => (
        data.hasCopied ? 'Copiar de novo' : 'Copiar código Pix',
        data.hasCopied ? quiet : accent,
        actions.onCopy,
      ),
      WalletStage.card => (
        data.hasOpenedCheckout ? 'Abrir de novo' : 'Abrir pagamento seguro',
        accent,
        actions.onOpenCheckout,
      ),
      WalletStage.paid => (
        data.copy.paidAction,
        accent,
        data.copy.kind == WalletKind.solo ? actions.onInvite : actions.onCall,
      ),
      WalletStage.confirmed => (
        'Ver minha inscrição',
        WaitingRingButtonKind.solid,
        actions.onRegistration,
      ),
      WalletStage.expired || WalletStage.cancelled => (
        'Ver o torneio',
        WaitingRingButtonKind.solid,
        actions.onTournament,
      ),
    };
  }

  Widget _send(WalletPalette palette) => SpotPressable(
    key: const Key('wallet-send-code'),
    label: 'Enviar o código Pix para outra pessoa pagar',
    radius: WalletLook.buttonRadius,
    onTap: data.isBusy ? null : actions.onSendCode,
    child: Container(
      width: WalletLook.buttonHeight,
      height: WalletLook.buttonHeight,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(WalletLook.buttonRadius),
        gradient: SpotPalette.down(palette.neutral),
        border: Border.all(color: palette.neutralEdge),
      ),
      child: SpotIcon(
        SpotGlyph.share,
        size: 23,
        color: palette.text,
        stroke: 2.1,
      ),
    ),
  );

  static const double _linkGap = 6;
  static const double _linkSide = 8;

  /// Os caminhos menores. Cada um leva a fatia do próprio texto: apertou,
  /// encolhem juntos e no mesmo tanto.
  Widget _links(BuildContext context, List<WalletLink> links) {
    final style = _linkStyle(WalletPalette.of(context));
    int share(WalletLink link) =>
        (PartnerSeatFitText.widthOf(context, link.label, style) + _linkSide * 2)
            .ceil();
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: _linkGap,
      children: [
        for (final link in links)
          Flexible(flex: share(link), child: _link(link, style)),
      ],
    );
  }

  static TextStyle _linkStyle(WalletPalette palette) => SpotText.sora(
    13.5,
    weight: FontWeight.w600,
    color: palette.link,
    spacing: -0.3,
    line: 18,
  );

  Widget _link(WalletLink link, TextStyle style) => SpotPressable(
    key: link.key,
    label: link.label,
    radius: 14,
    onTap: data.isBusy ? null : link.onTap,
    child: SizedBox(
      height: WalletLook.link,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: _linkSide),
        child: Center(widthFactor: 1, child: SpotFit(link.label, style: style)),
      ),
    ),
  );
}
