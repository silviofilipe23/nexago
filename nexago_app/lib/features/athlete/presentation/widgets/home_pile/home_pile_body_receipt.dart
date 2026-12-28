import 'package:flutter/material.dart';

import '../../../../../core/formatting/app_currency_format.dart';
import '../../../../athlete_billing/domain/athlete_billing.dart';
import 'home_pile_body_plan.dart';
import 'home_pile_body_style.dart';

/// O recibo saindo da fenda, com a borda picotada: a quem se deve e, com mais
/// de uma cobrança, a lista.
class HomePileReceipt extends StatelessWidget {
  const HomePileReceipt({super.key, required this.charges, required this.ink});

  final List<AthleteCharge> charges;
  final HomePileInk ink;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _ReceiptPainter(
      slot: ink.isDark ? const Color(0xFF120706) : ink.faint(0.22),
      paper: ink.isDark ? ink.faint(0.09) : Colors.white,
      line: ink.faint(0.3),
    ),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 18),
      child: charges.length == 1 ? _single(charges.single) : _many(),
    ),
  );

  Widget _single(AthleteCharge charge) {
    final due = homePileDueLabel(charge);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        _shrinking(Text('Para', style: _support)),
        _shrinking(
          Text(
            charge.payee.trim().isEmpty ? charge.title : charge.payee,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: homePileText(17, ink.text, weight: FontWeight.w700),
          ),
        ),
        _shrinking(
          Text(
            homePileJoined([
              if (charge.payee.trim().isNotEmpty) charge.title,
              due,
            ]),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _support,
          ),
        ),
        Flexible(
          flex: 2,
          child: ExcludeSemantics(
            child: CustomPaint(
              size: const Size(double.infinity, 34),
              painter: _BarcodePainter(color: ink.faint(0.5)),
            ),
          ),
        ),
      ],
    );
  }

  Widget _many() {
    const shown = 3;
    final hidden = charges.length - shown;
    return Column(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        for (final charge in charges.take(hidden > 0 ? shown - 1 : shown))
          _shrinking(
            Row(
              spacing: 12,
              children: [
                Expanded(
                  child: HomePileLine(
                    homePileJoined([charge.title, charge.payee]),
                    style: homePileText(14, ink.text),
                  ),
                ),
                Text(
                  formatBRL(charge.amountReais),
                  style: homePileText(14, ink.text, weight: FontWeight.w700),
                ),
              ],
            ),
          ),
        if (hidden > 0)
          _shrinking(
            Align(
              alignment: Alignment.centerLeft,
              child: Text('e mais ${hidden + 1}', style: _support),
            ),
          ),
      ],
    );
  }

  /// Papel baixo: a linha cede altura em vez de estourar.
  Widget _shrinking(Widget child) => Flexible(child: child);

  TextStyle get _support =>
      homePileText(13, ink.muted, weight: FontWeight.w500);
}

/// "Venceu em 10/12"; vazio sem vencimento.
String homePileDueLabel(AthleteCharge charge) {
  final due = DateTime.tryParse(charge.dueDate ?? '');
  if (due == null) return '';
  String two(int value) => value.toString().padLeft(2, '0');
  return 'venceu em ${two(due.day)}/${two(due.month)}';
}

class _ReceiptPainter extends CustomPainter {
  const _ReceiptPainter({
    required this.slot,
    required this.paper,
    required this.line,
  });

  final Color slot;
  final Color paper;
  final Color line;

  static const double _slotHeight = 12;
  static const double _side = 6;
  static const double _tooth = 11;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(0, 0, size.width, _slotHeight),
        const Radius.circular(_slotHeight / 2),
      ),
      Paint()..color = slot,
    );
    canvas.drawPath(_paperPath(size), Paint()..color = paper);
  }

  Path _paperPath(Size size) {
    const left = _side;
    final right = size.width - _side;
    final base = size.height - _tooth * 0.6;
    final teeth = ((right - left) / _tooth).round();
    final step = (right - left) / teeth;
    final path = Path()
      ..moveTo(left, _slotHeight / 2)
      ..lineTo(right, _slotHeight / 2)
      ..lineTo(right, base);
    for (var i = 0; i < teeth; i++) {
      path
        ..lineTo(right - step * (i + 0.5), size.height)
        ..lineTo(right - step * (i + 1), base);
    }
    return path..close();
  }

  @override
  bool shouldRepaint(_ReceiptPainter old) =>
      old.slot != slot || old.paper != paper || old.line != line;
}

/// Barras só de enfeite: não codificam nada.
class _BarcodePainter extends CustomPainter {
  const _BarcodePainter({required this.color});

  final Color color;

  static const _widths = [3, 1, 2, 1, 1, 3, 1, 2, 2, 1, 3, 1, 1, 2, 1, 3];

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    var x = 0.0;
    for (var i = 0; x < size.width; i++) {
      final width = _widths[i % _widths.length] * 1.5;
      if (i.isEven && x + width <= size.width) {
        canvas.drawRect(Rect.fromLTWH(x, 0, width, size.height), paint);
      }
      x += width + 1.5;
    }
  }

  @override
  bool shouldRepaint(_BarcodePainter old) => old.color != color;
}
