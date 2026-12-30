import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/layout/nexa_content_width.dart';
import '../../../domain/registration_wallet/wallet_copy.dart';
import '../../../domain/registration_wallet/wallet_scene.dart';
import '../registration_partner_seat/partner_seat_look.dart';
import '../registration_spot/spot_header.dart';
import '../registration_spot/spot_look.dart';
import '../registration_spot/spot_text.dart';
import 'wallet_card_back.dart';
import 'wallet_card_front.dart';
import 'wallet_dock.dart';
import 'wallet_head.dart';
import 'wallet_look.dart';
import 'wallet_plan.dart';
import 'wallet_pocket.dart';
import 'wallet_pulse.dart';
import 'wallet_receipts.dart';
import 'wallet_stage.dart';
import 'wallet_view_data.dart';

/// A carteira inteira: a fenda com o prazo, os cartões e o bolso.
class RegistrationWalletView extends StatelessWidget {
  const RegistrationWalletView({
    super.key,
    required this.data,
    required this.actions,
    this.document,
  });

  final WalletViewData data;
  final WalletActions actions;
  final WalletDocumentForm? document;

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
    maxScaleFactor: PartnerSeatLook.maxTextScale,
    child: NexaReadableInset(
      maxWidth: SpotLook.columnWidth,
      builder: (context, inset) => LayoutBuilder(
        builder: (context, box) => _layout(context, box.biggest, inset),
      ),
    ),
  );

  Widget _layout(BuildContext context, Size size, double inset) {
    final column = size.width - inset * 2;
    final scale = walletTextScale(context);
    final plan = WalletPlan.of(
      size: size,
      safe: MediaQuery.paddingOf(context),
      scale: scale,
      stage: data.stage,
      hasBack: data.back != null && !data.isEnteringDocument,
      isEnteringDocument: data.isEnteringDocument,
      frontNeed: _need(scale),
      pocketBody: WalletPocketBody.heightFor(context, data, document, column),
      // O botão de quem saiu fica na mesma altura das outras cenas.
      hasLinks: (data.links.isNotEmpty || data.stage.isOut) && document == null,
    );
    final scene = SizedBox(
      height: plan.contentHeight,
      child: _scene(context, plan, inset),
    );
    final dock = Padding(
      padding: EdgeInsets.symmetric(horizontal: inset),
      child: WalletDock(
        data: data,
        actions: actions,
        document: document,
        bottom: plan.bottomPadding,
        isFloating: plan.isScrollable,
      ),
    );
    if (!plan.isScrollable) {
      return Stack(
        children: [
          Positioned.fill(child: scene),
          Positioned(left: 0, right: 0, top: plan.buttonTop, child: dock),
        ],
      );
    }
    return Stack(
      children: [
        Positioned.fill(
          child: SingleChildScrollView(
            key: const Key('wallet-scroll'),
            physics: const ClampingScrollPhysics(),
            child: scene,
          ),
        ),
        Positioned(left: 0, right: 0, bottom: 0, child: dock),
      ],
    );
  }

  double _need(double scale) => switch (data.stage) {
    WalletStage.choosing ||
    WalletStage.generating => WalletCardFront.need(data, scale),
    WalletStage.pix || WalletStage.card => WalletCardBack.need(data, scale),
    WalletStage.paid ||
    WalletStage.confirmed => WalletReceipts.need(data, scale),
    WalletStage.expired ||
    WalletStage.cancelled => 84 + (38 * 2 + 21 * 4) * scale + 90,
  };

  Widget _scene(BuildContext context, WalletPlan plan, double inset) {
    final palette = WalletPalette.of(context);
    final move = SpotLook.motion(context, WalletLook.move);
    Widget column({
      required double top,
      required Widget child,
      double side = 0,
      double? height,
    }) => Positioned(
      left: inset + side,
      right: inset + side,
      top: top,
      height: height,
      child: child,
    );
    return Stack(
      children: [
        Positioned.fill(
          child: WalletBackdrop(light: data.light, lip: plan.stageTop + 22),
        ),
        column(
          top: plan.headerTop,
          side: WalletLook.margin,
          child: LayoutBuilder(
            builder: (_, box) => SpotHeader(
              name: data.copy.tournamentName,
              details: data.headline,
              cover: data.cover,
              width: box.maxWidth,
              onBack: actions.onBack,
              onCover: actions.onTournament,
              coverLabel: 'Ver o torneio',
              hasSportArt: true,
              isSingleLine: true,
            ),
          ),
        ),
        column(
          top: plan.rowTop,
          height: plan.rowHeight,
          child: Padding(
            padding: const EdgeInsets.only(left: 20, right: 16),
            child: WalletDeadlineRow(data: data, actions: actions),
          ),
        ),
        column(
          top: plan.slotTop,
          side: 14,
          height: WalletSlot.height,
          child: WalletSlot(data: data),
        ),
        Positioned(
          left: 0,
          right: 0,
          top: plan.stageTop,
          bottom: 0,
          child: ClipRect(
            child: Stack(
              children: [
                if (data.stage.isOut)
                  Positioned(
                    left: inset + 24,
                    right: inset + 24,
                    top: math.min(84, plan.stageHeight * 0.18),
                    child: _Farewell(stage: data.stage),
                  ),
                Positioned(
                  left: inset,
                  right: inset,
                  top: 0,
                  height: plan.contentHeight - plan.stageTop,
                  child: WalletCardStage(
                    data: data,
                    actions: actions,
                    plan: plan,
                  ),
                ),
                if (data.stage.isSettled) const _SlotShade(),
              ],
            ),
          ),
        ),
        AnimatedPositioned(
          duration: move,
          curve: WalletLook.spring,
          left: 0,
          right: 0,
          top: plan.pocketTop,
          // A mola passa do ponto: sobra couro embaixo.
          height: plan.contentHeight - plan.pocketTop + 80,
          child: CustomPaint(
            painter: WalletPocketPainter(palette),
            child: Align(
              alignment: Alignment.topCenter,
              child: SizedBox(
                height: plan.pocketBody,
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: inset),
                  child: WalletPocketBody(
                    data: data,
                    actions: actions,
                    document: document,
                  ),
                ),
              ),
            ),
          ),
        ),
        if (data.stage == WalletStage.choosing &&
            !plan.isScrollable &&
            !data.isEnteringDocument &&
            !data.isBusy)
          AnimatedPositioned(
            duration: move,
            curve: WalletLook.spring,
            left: 0,
            right: 0,
            top: plan.pocketTop - 9,
            child: IgnorePointer(
              child: Center(
                child: _Chevrons(WalletMaterial.of(data.front).ink),
              ),
            ),
          ),
      ],
    );
  }
}

/// O que se diz a quem ficou sem a vaga, no lugar dos cartões.
class _Farewell extends StatelessWidget {
  const _Farewell({required this.stage});

  final WalletStage stage;

  @override
  Widget build(BuildContext context) {
    final palette = WalletPalette.of(context);
    final isExpired = stage == WalletStage.expired;
    return Semantics(
      liveRegion: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          Semantics(
            header: true,
            child: Text(
              isExpired ? WalletCopy.expiredTitle : WalletCopy.cancelledTitle,
              style: SpotText.sora(
                32,
                weight: FontWeight.w800,
                color: palette.text,
                spacing: -1.4,
                line: 38,
              ),
            ),
          ),
          Text(
            isExpired ? WalletCopy.expiredBody : WalletCopy.cancelledBody,
            style: SpotText.sora(
              15,
              weight: FontWeight.w500,
              color: palette.support,
              spacing: -0.2,
              line: 22,
            ),
          ),
        ],
      ),
    );
  }
}

/// A sombra da fenda sobre os recibos.
class _SlotShade extends StatelessWidget {
  const _SlotShade();

  @override
  Widget build(BuildContext context) => const Positioned(
    left: 0,
    right: 0,
    top: 0,
    height: 12,
    child: IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0x80000000), Color(0x00000000)],
          ),
        ),
      ),
    ),
  );
}

/// A direção em que o cartão desliza, no recorte do bolso.
class _Chevrons extends StatelessWidget {
  const _Chevrons(this.color);

  final Color color;

  static const Duration _beat = Duration(milliseconds: 1700);

  @override
  Widget build(BuildContext context) {
    double wave(double t) => 0.5 - 0.5 * math.cos(2 * math.pi * t);
    return ExcludeSemantics(
      child: WalletPulse(
        duration: _beat,
        rest: 0.5,
        builder: (_, t) => SizedBox(
          width: 30,
          height: 26,
          child: Stack(
            alignment: Alignment.topCenter,
            children: [
              for (final (i, phase) in const [0.12, 0.0].indexed)
                Positioned(
                  top: i * 7.0,
                  child: Opacity(
                    opacity: 0.4 + 0.6 * wave((t + phase) % 1),
                    child: CustomPaint(
                      size: const Size(16, 9),
                      painter: _ChevronPainter(color),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChevronPainter extends CustomPainter {
  const _ChevronPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(
    Path()
      ..moveTo(0, size.height)
      ..lineTo(size.width / 2, 1)
      ..lineTo(size.width, size.height),
    Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round,
  );

  @override
  bool shouldRepaint(_ChevronPainter old) => old.color != color;
}
