import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../domain/registration_wallet/wallet_copy.dart';
import '../../../domain/registration_wallet/wallet_scene.dart';
import '../registration_partner_seat/partner_seat_look.dart';
import '../registration_spot/spot_atoms.dart';
import '../registration_spot/spot_glyph.dart';
import '../registration_spot/spot_look.dart';
import '../registration_spot/spot_text.dart';
import 'wallet_document_form.dart';
import 'wallet_look.dart';
import 'wallet_options_row.dart';
import 'wallet_pulse.dart';
import 'wallet_view_data.dart';

/// O couro do bolso, com o recorte onde o cartão entra.
class WalletPocketPainter extends CustomPainter {
  const WalletPocketPainter(this.palette);

  final WalletPalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    final path = _shape(size);
    canvas
      ..drawPath(
        path.shift(const Offset(0, -12)),
        Paint()
          ..color = palette.pocketShadow
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
      )
      ..drawPath(
        path,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: palette.pocket,
            stops: [
              for (final y in WalletPalette.pocketStops)
                (y / size.height).clamp(0, 1),
            ],
          ).createShader(Offset.zero & size),
      )
      ..drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = palette.pocketEdge,
      );
  }

  Path _shape(Size size) {
    final x = size.width / 2;
    return Path()
      ..moveTo(0, 32)
      ..quadraticBezierTo(0, 0, 32, 0)
      ..lineTo(x - 61, 0)
      ..cubicTo(x - 47, 0, x - 42, 5, x - 34, 13)
      ..cubicTo(x - 24, 22, x - 13, 26, x, 26)
      ..cubicTo(x + 13, 26, x + 24, 22, x + 34, 13)
      ..cubicTo(x + 42, 5, x + 47, 0, x + 61, 0)
      ..lineTo(size.width - 32, 0)
      ..quadraticBezierTo(size.width, 0, size.width, 32)
      ..lineTo(size.width, size.height + 4)
      ..lineTo(0, size.height + 4)
      ..close();
  }

  @override
  bool shouldRepaint(WalletPocketPainter old) => old.palette != palette;
}

/// O que está escrito no bolso, acima do botão.
class WalletPocketBody extends StatelessWidget {
  const WalletPocketBody({
    super.key,
    required this.data,
    required this.actions,
    this.document,
  });

  final WalletViewData data;
  final WalletActions actions;

  /// Presente com o teclado do CPF de pé.
  final WalletDocumentForm? document;

  static const double _optionsTop = 36;
  static const double _noticeTop = 34;
  static const double _endTop = 40;
  static const double _bottom = 10;

  /// A altura até o botão, medida no texto de verdade.
  static double heightFor(
    BuildContext context,
    WalletViewData data,
    WalletDocumentForm? document,
    double width,
  ) {
    final scale = walletTextScale(context);
    if (document != null) {
      return WalletDocumentFormView.top +
          WalletDocumentFormView.heightFor(scale);
    }
    final stage = data.stage;
    if (data.notice case final notice? when stage.isBeforeCharge) {
      return _noticeTop +
          _Notice.heightFor(context, notice.text, width) +
          _bottom;
    }
    if (stage.isBeforeCharge) {
      return _optionsTop + WalletOptionsRow.heightFor(scale) + _bottom;
    }
    if (stage.isLive) {
      return _optionsTop + math.max(52, 38 * scale) + _bottom;
    }
    // O bolso de quem saiu fala lá em cima, no lugar dos cartões.
    if (stage.isOut) return 58;
    final palette = WalletPalette.of(context);
    final (_, body) = _endText(data);
    final inner = width - _endInset * 2;
    return math.max(
      168,
      _endTop +
          _titleLine * scale +
          6 +
          _measure(context, body, _bodyStyle(palette), inner) +
          22,
    );
  }

  static const double _endInset = 20;
  static const double _titleLine = 38;

  static TextStyle _titleStyle(WalletPalette palette) => SpotText.sora(
    30,
    weight: FontWeight.w800,
    color: palette.text,
    spacing: -1.4,
    line: _titleLine,
  );

  static TextStyle _bodyStyle(WalletPalette palette) => SpotText.sora(
    14.5,
    weight: FontWeight.w500,
    color: palette.link,
    spacing: -0.2,
    line: 21,
  );

  static (String, String) _endText(WalletViewData data) =>
      data.stage == WalletStage.confirmed
      ? (WalletCopy.confirmedTitle, data.copy.confirmedBody)
      : (
          data.copy.paidTitle(isWholePaid: data.isWholePaid),
          data.copy.paidBody(
            isWholePaid: data.isWholePaid,
            shareCents: data.shareCents,
            openSlots: data.openSlots,
          ),
        );

  static double _measure(
    BuildContext context,
    String text,
    TextStyle style,
    double width,
  ) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
    )..layout(maxWidth: width);
    final height = painter.height;
    painter.dispose();
    return height;
  }

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: SpotLook.motion(context, WalletLook.fade),
    layoutBuilder: (current, previous) =>
        Stack(fit: StackFit.expand, children: [...previous, ?current]),
    // Quem está saindo não se aperta na altura de quem entra.
    child: OverflowBox(
      key: _contentKey,
      alignment: Alignment.topCenter,
      minHeight: 0,
      maxHeight: double.infinity,
      child: _content(context),
    ),
  );

  /// Muda quando o que está escrito é outro.
  Key get _contentKey {
    if (document != null) return const ValueKey('document');
    final notice = data.notice;
    if (notice != null && data.stage.isBeforeCharge) {
      return ValueKey(notice.text);
    }
    return ValueKey(switch (data.stage) {
      WalletStage.generating => WalletStage.choosing,
      WalletStage.card => WalletStage.pix,
      final stage => stage,
    });
  }

  Widget _content(BuildContext context) {
    final form = document;
    if (form != null) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(
          20,
          WalletDocumentFormView.top,
          20,
          0,
        ),
        child: Align(
          alignment: Alignment.topCenter,
          child: WalletDocumentFormView(form: form),
        ),
      );
    }
    final stage = data.stage;
    if (stage.isOut) return const SizedBox.shrink();
    if (stage.isSettled) return _end(context);
    if (stage.isLive) {
      return Align(
        alignment: Alignment.topCenter,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, _optionsTop, 16, 0),
          child: _Waiting(isPix: stage == WalletStage.pix),
        ),
      );
    }
    if (data.notice case final notice?) {
      return Align(
        alignment: Alignment.topCenter,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, _noticeTop, 16, 0),
          child: _Notice(notice: notice, onClose: actions.onDismissNotice),
        ),
      );
    }
    return Align(
      alignment: Alignment.topCenter,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, _optionsTop, 16, 0),
        child: WalletOptionsRow(data: data, actions: actions),
      ),
    );
  }

  Widget _end(BuildContext context) {
    final palette = WalletPalette.of(context);
    final (title, body) = _endText(data);
    return Padding(
      padding: const EdgeInsets.fromLTRB(_endInset, _endTop, _endInset, 0),
      child: Semantics(
        liveRegion: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 6,
          children: [
            Semantics(
              header: true,
              child: PartnerSeatFitText(
                title,
                alignment: Alignment.centerLeft,
                smallest: 0.6,
                style: _titleStyle(palette),
              ),
            ),
            Text(body, style: _bodyStyle(palette)),
          ],
        ),
      ),
    );
  }
}

/// O erro da cobrança, ou o código que venceu.
class _Notice extends StatelessWidget {
  const _Notice({required this.notice, required this.onClose});

  final WalletNoticeData notice;
  final VoidCallback onClose;

  static double heightFor(BuildContext context, String text, double width) =>
      math.max(
        56,
        WalletPocketBody._measure(
              context,
              text,
              _style(Colors.white),
              width - 32 - 14 - 48,
            ) +
            20,
      );

  static TextStyle _style(Color color) => SpotText.sora(
    13,
    weight: FontWeight.w600,
    color: color,
    spacing: -0.2,
    line: 18,
  );

  @override
  Widget build(BuildContext context) {
    final palette = WalletPalette.of(context);
    final isError = notice.isError;
    final color = isError ? palette.errorText : palette.lapseText;
    return Semantics(
      liveRegion: true,
      child: Container(
        key: const Key('wallet-notice'),
        constraints: const BoxConstraints(minHeight: 56),
        padding: const EdgeInsets.only(left: 14, right: 4),
        decoration: BoxDecoration(
          color: isError ? palette.errorFill : palette.lapseFill,
          borderRadius: BorderRadius.circular(WalletLook.tileRadius),
          border: Border.all(
            color: isError ? palette.errorEdge : palette.lapseEdge,
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 9),
                child: Text(notice.text, style: _style(color)),
              ),
            ),
            SpotPressable(
              label: 'Fechar o aviso',
              onTap: onClose,
              child: SizedBox.square(
                dimension: 44,
                child: Center(
                  child: SpotIcon(
                    SpotGlyph.close,
                    size: 16,
                    color: color,
                    stroke: 2.6,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Waiting extends StatelessWidget {
  const _Waiting({required this.isPix});

  final bool isPix;

  @override
  Widget build(BuildContext context) {
    final palette = WalletPalette.of(context);
    return Semantics(
      container: true,
      liveRegion: true,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: 14,
        children: [
          _Dots(color: palette.clock),
          Flexible(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                PartnerSeatFitText(
                  'Aguardando confirmação',
                  alignment: Alignment.centerLeft,
                  style: SpotText.sora(
                    14,
                    color: palette.text,
                    spacing: -0.3,
                    line: 19,
                  ),
                ),
                PartnerSeatFitText(
                  isPix
                      ? 'Esta tela muda quando o Pix cair.'
                      : 'Esta tela muda quando o pagamento cair.',
                  alignment: Alignment.centerLeft,
                  style: SpotText.sora(
                    12.5,
                    weight: FontWeight.w500,
                    color: palette.support,
                    spacing: -0.2,
                    line: 17,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Dots extends StatelessWidget {
  const _Dots({required this.color});

  final Color color;

  static const Duration _breath = Duration(milliseconds: 1800);

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: WalletPulse(
      duration: _breath,
      builder: (_, t) => Row(
        spacing: 5,
        children: [
          for (var i = 0; i < 3; i++)
            DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: color.withValues(
                  alpha: 0.65 + 0.35 * math.cos(2 * math.pi * (t - i * 0.1333)),
                ),
              ),
              child: const SizedBox.square(dimension: 7),
            ),
        ],
      ),
    ),
  );
}
