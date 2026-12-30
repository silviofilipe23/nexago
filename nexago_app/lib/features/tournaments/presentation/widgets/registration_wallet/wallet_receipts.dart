import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../domain/registration_wallet/wallet_scene.dart';
import '../registration_partner_seat/partner_seat_look.dart';
import '../registration_spot/spot_atoms.dart';
import '../registration_spot/spot_glyph.dart';
import '../registration_spot/spot_look.dart';
import '../registration_spot/spot_text.dart';
import 'wallet_look.dart';
import 'wallet_person_disc.dart';
import 'wallet_view_data.dart';

/// Um recibo por pessoa, saindo da fenda. Todos pagos, viram um papel só.
class WalletReceipts extends StatelessWidget {
  const WalletReceipts({super.key, required this.data, required this.height});

  final WalletViewData data;

  /// O espaço até o bolso.
  final double height;

  static const double _side = 20;
  static const double _sealSize = 56;
  static const double _paidHeight = 296;
  static const double _openHeight = 230;
  static const double _air = 26;

  /// O mínimo para o recibo não cortar nada.
  static double need(WalletViewData data, double scale) {
    final isPair = data.receipts.length <= 2;
    return (isPair ? 176 + 84 * scale : 150 + 60 * scale) + _air;
  }

  bool get _isJoined => data.stage == WalletStage.confirmed;

  @override
  Widget build(BuildContext context) {
    final receipts = data.receipts;
    final count = receipts.length;
    final gap = _isJoined
        ? 0.0
        : count < 3
        ? 10.0
        : 6.0;
    final room = height - _air;
    final paid = math.min(_paidHeight, room);
    final open = math.min(_openHeight, room);
    Widget enter(int i, Widget child) => SpotEntrance(
      duration: WalletLook.move,
      delay: Duration(milliseconds: 160 + 70 * i),
      builder: (_, t, child) => FractionalTranslation(
        translation: Offset(0, -1.1 * (1 - t)),
        child: child,
      ),
      child: child,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: _side),
      child: LayoutBuilder(
        builder: (context, box) {
          // Um recibo só não vira faixa.
          final width = count == 1
              ? math.min(box.maxWidth, 230.0)
              : (box.maxWidth - gap * (count - 1)) / count;
          final papers = [
            for (final receipt in receipts)
              SizedBox(
                width: width,
                child: _Receipt(
                  data: data,
                  receipt: receipt,
                  height: receipt.isPaid ? paid : open,
                  isWide: count < 3,
                  hasPaper: !_isJoined,
                ),
              ),
          ];
          final row = Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: gap,
            children: _isJoined
                ? papers
                : [for (final (i, p) in papers.indexed) enter(i, p)],
          );
          return Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.topCenter,
            children: [
              if (_isJoined) ...[
                enter(
                  0,
                  CustomPaint(
                    painter: const _PaperPainter(isPaid: true),
                    child: row,
                  ),
                ),
                Positioned(
                  top: paid - _sealSize * 0.72 - 6,
                  child: const _Seal(),
                ),
              ] else
                row,
            ],
          );
        },
      ),
    );
  }
}

class _Seal extends StatelessWidget {
  const _Seal();

  @override
  Widget build(BuildContext context) => SpotEntrance(
    duration: WalletLook.slide,
    delay: const Duration(milliseconds: 240),
    builder: (_, t, child) => Transform.scale(scale: t, child: child),
    child: Container(
      width: WalletReceipts._sealSize + 12,
      height: WalletReceipts._sealSize + 12,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: WalletLook.green,
        border: Border.all(color: const Color(0xFF0B1410), width: 6),
        boxShadow: [
          BoxShadow(
            color: WalletLook.green.withValues(alpha: 0.35),
            offset: const Offset(0, 8),
            blurRadius: 24,
          ),
        ],
      ),
      child: const SpotIcon(
        SpotGlyph.check,
        size: 32,
        color: WalletLook.onGreen,
        stroke: 3.2,
      ),
    ),
  );
}

class _Receipt extends StatelessWidget {
  const _Receipt({
    required this.data,
    required this.receipt,
    required this.height,
    required this.isWide,
    required this.hasPaper,
  });

  final WalletViewData data;
  final WalletReceipt receipt;
  final double height;
  final bool isWide;

  /// Colados, os recibos dividem o mesmo papel.
  final bool hasPaper;

  static const Color _onDark = Color(0xFFF5F5F7);

  @override
  Widget build(BuildContext context) {
    final isPaid = receipt.isPaid;
    final ink = isPaid ? WalletLook.ink : _onDark;
    final tone = isPaid ? WalletLook.paperPaid : WalletLook.amber;
    final amount = receipt.amount;
    final footer = [?data.copy.venue, ?data.copy.dateLabel];
    return Semantics(
      container: true,
      label: [receipt.name, ?amount, receipt.status].join(', '),
      excludeSemantics: true,
      child: CustomPaint(
        painter: hasPaper ? _PaperPainter(isPaid: isPaid) : null,
        child: SizedBox(
          height: height,
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              isWide ? 16 : 9,
              isWide ? 32 : 28,
              isWide ? 16 : 9,
              12,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _disc(),
                const SizedBox(height: 10),
                _fit(
                  receipt.name,
                  isWide ? 17 : 14,
                  FontWeight.w700,
                  ink,
                  22,
                  -0.5,
                ),
                if (amount != null)
                  _fit(
                    amount,
                    isWide ? 28 : 15.5,
                    FontWeight.w800,
                    ink,
                    isWide ? 32 : 22,
                    isWide ? -1.4 : -0.6,
                  ),
                const SizedBox(height: 4),
                Row(
                  spacing: 5,
                  children: [
                    if (isPaid)
                      SpotIcon(
                        SpotGlyph.check,
                        size: isWide ? 15 : 12,
                        color: tone,
                        stroke: 3,
                      ),
                    Expanded(
                      child: _fit(
                        receipt.status,
                        isWide ? 14 : 12,
                        FontWeight.w700,
                        tone,
                        18,
                        -0.3,
                      ),
                    ),
                  ],
                ),
                if (isPaid && isWide && footer.isNotEmpty)
                  Expanded(child: _footer(footer)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _footer(List<String> lines) => LayoutBuilder(
    builder: (context, box) {
      final need = 16 + 12 + 19.0 * lines.length * walletTextScale(context);
      if (box.maxHeight < need) return const SizedBox.shrink();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 14),
          const CustomPaint(
            size: Size(double.infinity, 2),
            painter: _DashPainter(),
          ),
          const SizedBox(height: 12),
          for (final line in lines)
            PartnerSeatFitText(
              line,
              alignment: Alignment.centerLeft,
              style: SpotText.sora(
                12.5,
                weight: FontWeight.w600,
                color: const Color(0xFF4A4A52),
                spacing: -0.2,
                line: 18,
              ),
            ),
        ],
      );
    },
  );

  Widget _disc() {
    final size = isWide ? 60.0 : 46.0;
    if (!receipt.isOpenSlot) {
      return Container(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: receipt.isPaid
                ? const Color(0x2E141416)
                : const Color(0x2EFFFFFF),
          ),
        ),
        child: WalletPersonDisc(person: receipt.person, size: size),
      );
    }
    final color = receipt.isPaid
        ? const Color(0x99141416)
        : const Color(0xB3F5F5F7);
    return CustomPaint(
      painter: _OpenSlotPainter(color),
      child: SizedBox.square(
        dimension: size,
        child: Center(
          child: SpotIcon(SpotGlyph.plus, size: 22, color: color, stroke: 3),
        ),
      ),
    );
  }

  Widget _fit(
    String text,
    double px,
    FontWeight weight,
    Color color,
    double line,
    double spacing,
  ) => PartnerSeatFitText(
    text,
    alignment: Alignment.centerLeft,
    smallest: 0.6,
    style: SpotText.sora(
      px,
      weight: weight,
      color: color,
      spacing: spacing,
      line: line,
    ).copyWith(fontFeatures: WalletLook.figures),
  );
}

class _OpenSlotPainter extends CustomPainter {
  const _OpenSlotPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) => paintDashedCircle(
    canvas,
    size.center(Offset.zero),
    size.width / 2 - 1,
    Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2,
    dash: 5,
    gap: 4,
  );

  @override
  bool shouldRepaint(_OpenSlotPainter old) => old.color != color;
}

class _DashPainter extends CustomPainter {
  const _DashPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0x57141416)
      ..strokeWidth = 2;
    for (var x = 0.0; x < size.width; x += 10) {
      canvas.drawLine(
        Offset(x, 1),
        Offset(math.min(x + 6, size.width), 1),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_DashPainter old) => false;
}

/// O papel, com o pé serrilhado.
class _PaperPainter extends CustomPainter {
  const _PaperPainter({required this.isPaid});

  final bool isPaid;

  static const double _tooth = 7;
  static const List<Color> _paid = [
    Color(0xFFC9C9D0),
    Color(0xFFF6F6F8),
    Color(0xFFE9E9EE),
  ];
  static const List<Color> _open = [
    Color(0xFF121013),
    Color(0xFF2B282D),
    Color(0xFF232026),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final teeth = math.max(4, (size.width / 15).round());
    final step = size.width / teeth;
    final path = Path()
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height - _tooth);
    for (var i = 0; i < teeth; i++) {
      final x = size.width - i * step;
      path
        ..lineTo(x - step / 2, size.height)
        ..lineTo(x - step, size.height - _tooth);
    }
    path.close();
    final bounds = Offset.zero & size;
    canvas
      ..drawPath(
        path.shift(const Offset(0, 14)),
        Paint()
          ..color = const Color(0x66000000)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
      )
      ..drawPath(
        path,
        Paint()
          ..shader = SpotPalette.down(
            isPaid ? _paid : _open,
            stops: [0, isPaid ? 0.16 : 0.24, 1],
          ).createShader(bounds),
      );
  }

  @override
  bool shouldRepaint(_PaperPainter old) => old.isPaid != isPaid;
}
