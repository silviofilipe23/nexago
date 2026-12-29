import 'package:flutter/material.dart';

import '../../../domain/registration_partner_seat/partner_seat_copy.dart';
import '../registration_spot/spot_atoms.dart';
import '../registration_spot/spot_glyph.dart';
import '../registration_spot/spot_look.dart';
import '../registration_spot/spot_text.dart';
import 'partner_seat_look.dart';
import 'partner_seat_recents.dart';

/// Os caminhos além de sentar alguém, e o que está em andamento.
@immutable
class PartnerSeatExits {
  const PartnerSeatExits({
    required this.items,
    required this.onTap,
    this.busy,
    this.isLocked = false,
  });

  final List<PartnerSeatExit> items;
  final ValueChanged<PartnerSeatExitKind> onTap;
  final PartnerSeatExitKind? busy;
  final bool isLocked;

  PartnerSeatExits only(Iterable<PartnerSeatExit> items) => PartnerSeatExits(
    items: items.toList(),
    onTap: onTap,
    busy: busy,
    isLocked: isLocked,
  );

  VoidCallback? tap(PartnerSeatExit exit) =>
      isLocked ? null : () => onTap(exit.kind);

  static Key keyOf(PartnerSeatExit exit) =>
      Key('partner-seat-exit-${exit.kind.name}');
}

/// Uma saída embaixo da outra, no fim da lista.
class PartnerSeatExitRows extends StatelessWidget {
  const PartnerSeatExitRows({super.key, required this.exits});

  final PartnerSeatExits exits;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: SpotLook.margin),
      child: Column(
        spacing: 8,
        children: [
          for (final exit in exits.items)
            SpotPressable(
              key: PartnerSeatExits.keyOf(exit),
              radius: SpotLook.actionRadius,
              label: '${exit.title}. ${exit.note}',
              onTap: exits.tap(exit),
              child: Container(
                constraints: const BoxConstraints(minHeight: 60),
                padding: const EdgeInsets.fromLTRB(16, 8, 18, 8),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(SpotLook.actionRadius),
                  // No claro, cinza pareceria desligado.
                  color: palette.isDark
                      ? palette.text.withValues(alpha: 0.04)
                      : palette.glass.first,
                  border: Border.all(
                    color: palette.text.withValues(alpha: 0.12),
                  ),
                ),
                child: _ExitLine(
                  exit: exit,
                  isBusy: exits.busy == exit.kind,
                  linkColor: palette.text,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ExitLine extends StatelessWidget {
  const _ExitLine({
    required this.exit,
    required this.isBusy,
    required this.linkColor,
  });

  final PartnerSeatExit exit;
  final bool isBusy;
  final Color linkColor;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    return Row(
      spacing: 14,
      children: [
        SizedBox(
          width: 44,
          child: Center(
            child: _ExitMark(exit: exit, linkColor: linkColor),
          ),
        ),
        Expanded(child: _ExitTexts(exit: exit)),
        if (isBusy)
          SpotSpinner(size: 20, stroke: 2.6, color: palette.text, sweep: 0.62),
      ],
    );
  }
}

class _ExitTexts extends StatelessWidget {
  const _ExitTexts({required this.exit, this.spacing = 0});

  final PartnerSeatExit exit;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      spacing: spacing,
      children: [
        Text(
          exit.title,
          style: SpotText.sora(
            14,
            color: palette.text,
            spacing: -0.45,
            line: 20,
          ),
        ),
        Text(
          exit.note,
          style: SpotText.sora(
            12,
            weight: FontWeight.w500,
            color: palette.support,
            spacing: -0.2,
            line: 16,
          ),
        ),
      ],
    );
  }
}

/// O elo do link, ou os dois lugares com um ainda por preencher.
class _ExitMark extends StatelessWidget {
  const _ExitMark({
    required this.exit,
    required this.linkColor,
    this.isLarge = false,
  });

  final PartnerSeatExit exit;
  final Color linkColor;
  final bool isLarge;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    if (exit.kind == PartnerSeatExitKind.link) {
      return SpotIcon(
        SpotGlyph.link,
        size: isLarge ? 31 : 24,
        color: linkColor,
        stroke: 2.1,
      );
    }
    return CustomPaint(
      size: isLarge ? const Size(57, 34) : const Size(44, 26),
      painter: _TwoSeatsPainter(filled: palette.text, open: palette.pending),
    );
  }
}

class _TwoSeatsPainter extends CustomPainter {
  const _TwoSeatsPainter({required this.filled, required this.open});

  final Color filled;
  final Color open;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..scale(size.width / 44)
      ..drawCircle(const Offset(11, 13), 10, Paint()..color = filled);
    paintDashedCircle(
      canvas,
      const Offset(33, 13),
      9,
      Paint()
        ..color = open
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
      dash: 3.7,
      gap: 2.58,
    );
  }

  @override
  bool shouldRepaint(_TwoSeatsPainter old) =>
      old.filled != filled || old.open != open;
}

/// Sem parceiras anteriores, as duas saídas ganham o espaço delas.
class PartnerSeatExitBlocks extends StatelessWidget {
  const PartnerSeatExitBlocks({super.key, required this.exits});

  final PartnerSeatExits exits;

  static const double _radius = 26;
  static const double _minHeight = 172;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 10,
    children: [
      const PartnerSeatEyebrow('OUTROS CAMINHOS'),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: SpotLook.margin),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 10,
            children: [
              for (final exit in exits.items)
                Expanded(child: _block(context, exit)),
            ],
          ),
        ),
      ),
    ],
  );

  Widget _block(BuildContext context, PartnerSeatExit exit) {
    final palette = SpotPalette.of(context);
    return SpotPressable(
      key: PartnerSeatExits.keyOf(exit),
      radius: _radius,
      label: '${exit.title}. ${exit.note}',
      onTap: exits.tap(exit),
      child: Container(
        constraints: const BoxConstraints(minHeight: _minHeight),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(_radius),
          gradient: SpotPalette.down(
            palette.isDark
                ? [
                    palette.text.withValues(alpha: 0.09),
                    palette.text.withValues(alpha: 0.04),
                  ]
                : palette.glass,
          ),
          border: Border.all(color: palette.text.withValues(alpha: 0.10)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 16,
          children: [
            SizedBox(
              height: 34,
              child: Align(
                alignment: Alignment.centerLeft,
                child: exits.busy == exit.kind
                    ? SpotSpinner(
                        size: 26,
                        stroke: 3,
                        color: palette.text,
                        sweep: 0.62,
                      )
                    : _ExitMark(
                        exit: exit,
                        linkColor: palette.accent,
                        isLarge: true,
                      ),
              ),
            ),
            _ExitTexts(exit: exit, spacing: 3),
          ],
        ),
      ),
    );
  }
}

/// "Nenhum atleta encontrado.", saindo do lugar aceso, com o que dá para fazer.
class PartnerSeatNobody extends StatelessWidget {
  const PartnerSeatNobody({super.key, required this.exits, this.tailX});

  final PartnerSeatExits exits;

  /// Onde o bico aponta, a partir da borda do balão; `null` sem lugar aceso
  /// por perto.
  final double? tailX;

  static const String title = 'Nenhum atleta encontrado.';

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    final fills = palette.isDark
        ? const [Color(0xFF34221A), Color(0xFF1B1615)]
        : const [Color(0xFFFFF1E8), Color(0xFFFFFFFF)];
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        SpotLook.margin,
        8,
        SpotLook.margin,
        0,
      ),
      child: SpotEntrance(
        duration: SpotLook.merge,
        builder: (_, t, child) => Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, -8 * (1 - t)),
            child: child,
          ),
        ),
        child: CustomPaint(
          painter: _BalloonPainter(
            fills: fills,
            edge: PartnerSeatLook.ring(palette).withValues(alpha: 0.55),
            tailX: tailX,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                container: true,
                liveRegion: true,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 10),
                  child: _heading(palette),
                ),
              ),
              for (final exit in exits.items) _line(palette, exit),
            ],
          ),
        ),
      ),
    );
  }

  Widget _heading(SpotPalette palette) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 2,
    children: [
      Text(
        title,
        style: SpotText.sora(16, color: palette.text, spacing: -0.4, line: 21),
      ),
      Text(
        'Confira o nome ou siga por aqui',
        style: SpotText.sora(
          12.5,
          weight: FontWeight.w500,
          color: palette.isDark ? const Color(0xFFD0C7C3) : palette.support,
          spacing: -0.15,
          line: 18,
        ),
      ),
    ],
  );

  Widget _line(SpotPalette palette, PartnerSeatExit exit) => SpotPressable(
    key: PartnerSeatExits.keyOf(exit),
    radius: 0,
    label: '${exit.title}. ${exit.note}',
    onTap: exits.tap(exit),
    child: Container(
      constraints: const BoxConstraints(minHeight: 60),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: palette.text.withValues(alpha: 0.10)),
        ),
      ),
      child: _ExitLine(
        exit: exit,
        isBusy: exits.busy == exit.kind,
        linkColor: palette.accent,
      ),
    ),
  );
}

/// O balão com o bico numa forma só: a borda não corta o bico.
class _BalloonPainter extends CustomPainter {
  const _BalloonPainter({
    required this.fills,
    required this.edge,
    required this.tailX,
  });

  final List<Color> fills;
  final Color edge;
  final double? tailX;

  static const double _radius = 28;
  static const double _tail = 14;

  @override
  void paint(Canvas canvas, Size size) {
    final body = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Offset.zero & size,
          const Radius.circular(_radius),
        ),
      );
    final x = tailX;
    final shape = x == null
        ? body
        : Path.combine(PathOperation.union, body, _beak(x));
    canvas
      ..drawPath(
        shape,
        Paint()
          ..shader = SpotPalette.down(
            fills,
            stops: const [0, 0.6],
          ).createShader(Offset.zero & size),
      )
      ..drawPath(
        shape,
        Paint()
          ..color = edge
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
  }

  Path _beak(double x) => Path()
    ..moveTo(x - 15, 1)
    ..cubicTo(x - 7, 1, x - 5, -_tail + 1, x, -_tail + 1)
    ..cubicTo(x + 5, -_tail + 1, x + 7, 1, x + 15, 1)
    ..close();

  @override
  bool shouldRepaint(_BalloonPainter old) =>
      old.edge != edge || old.tailX != tailX || old.fills.first != fills.first;
}
