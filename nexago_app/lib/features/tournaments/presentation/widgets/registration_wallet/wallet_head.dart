import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../domain/registration_wallet/wallet_copy.dart';
import '../../../domain/registration_wallet/wallet_deadline.dart';
import '../registration_partner_seat/partner_seat_look.dart';
import '../registration_spot/spot_atoms.dart';
import '../registration_spot/spot_glyph.dart';
import '../registration_spot/spot_look.dart';
import '../registration_spot/spot_recess.dart';
import '../registration_spot/spot_text.dart';
import 'wallet_look.dart';
import 'wallet_person_disc.dart';
import 'wallet_pulse.dart';
import 'wallet_view_data.dart';

/// O fundo: a luz da fenda e o painel de cima.
class WalletBackdrop extends StatelessWidget {
  const WalletBackdrop({super.key, required this.light, required this.lip});

  final WalletLight light;

  /// Onde o painel acaba.
  final double lip;

  @override
  Widget build(BuildContext context) {
    final palette = WalletPalette.of(context);
    return TweenAnimationBuilder<Color?>(
      tween: ColorTween(end: palette.glow(light)),
      duration: SpotLook.motion(context, WalletLook.slide),
      builder: (_, glow, _) => CustomPaint(
        size: Size.infinite,
        painter: _BackdropPainter(
          palette: palette,
          glow: glow ?? palette.glow(light),
          lip: lip,
        ),
      ),
    );
  }
}

class _BackdropPainter extends CustomPainter {
  const _BackdropPainter({
    required this.palette,
    required this.glow,
    required this.lip,
  });

  final WalletPalette palette;
  final Color glow;
  final double lip;

  static const double _corner = 22;

  @override
  void paint(Canvas canvas, Size size) {
    final screen = Offset.zero & size;
    canvas
      ..drawRect(
        screen,
        Paint()
          ..shader = SpotPalette.down(
            palette.canvas,
            stops: const [0, 0.7],
          ).createShader(screen),
      )
      ..drawRect(
        screen,
        Paint()..shader = _spot(Offset(size.width / 2, lip - 6), 330, 300),
      );
    final panel = Rect.fromLTRB(0, -40, size.width, lip);
    final shape = RRect.fromRectAndCorners(
      panel,
      bottomLeft: const Radius.circular(_corner),
      bottomRight: const Radius.circular(_corner),
    );
    canvas
      ..drawRRect(
        shape.shift(const Offset(0, 12)),
        Paint()
          ..color = palette.machineShadow
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 13),
      )
      ..drawRRect(
        shape,
        Paint()
          ..shader = SpotPalette.down(
            palette.machine,
            stops: const [0.16, 0.62, 1],
          ).createShader(panel),
      )
      ..save()
      ..clipRRect(shape)
      ..drawRect(
        panel,
        Paint()..shader = _spot(Offset(size.width / 2, lip - 6), 300, 120),
      )
      ..restore()
      ..drawRRect(
        shape.deflate(0.75),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: const [0.82, 1],
            colors: [
              palette.machineEdge.withValues(alpha: 0),
              palette.machineEdge,
            ],
          ).createShader(panel),
      );
  }

  Shader _spot(Offset center, double rx, double ry) => RadialGradient(
    colors: [glow, glow.withValues(alpha: 0)],
    transform: _Squash(center, ry / rx),
  ).createShader(Rect.fromCircle(center: center, radius: rx));

  @override
  bool shouldRepaint(_BackdropPainter old) =>
      old.glow != glow || old.lip != lip || old.palette != palette;
}

/// Achata um degradê redondo na vertical, em volta de [center].
class _Squash extends GradientTransform {
  const _Squash(this.center, this.ratio);

  final Offset center;
  final double ratio;

  @override
  Matrix4 transform(Rect bounds, {TextDirection? textDirection}) =>
      Matrix4.identity()
        ..translateByDouble(0, center.dy * (1 - ratio), 0, 1)
        ..scaleByDouble(1, ratio, 1, 1);
}

/// O relógio, ou o que se diz no lugar dele, e quem está na inscrição.
class WalletDeadlineRow extends StatelessWidget {
  const WalletDeadlineRow({
    super.key,
    required this.data,
    required this.actions,
  });

  final WalletViewData data;
  final WalletActions actions;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: ValueListenableBuilder(
          valueListenable: data.clock,
          builder: (_, now, _) => _Deadline(data.deadlineAt(now)),
        ),
      ),
      const SizedBox(width: 10),
      if (data.canInvite)
        _InvitePill(onTap: data.isBusy ? null : actions.onInvite)
      else if (!data.stage.isOut && data.copy.kind != WalletKind.solo)
        _People(data: data, onTap: actions.onRoster),
    ],
  );
}

class _Deadline extends StatelessWidget {
  const _Deadline(this.deadline);

  final WalletDeadline deadline;

  @override
  Widget build(BuildContext context) {
    final palette = WalletPalette.of(context);
    final clock = deadline.clock;
    final isLow = deadline.light == WalletLight.low;
    final caption = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PartnerSeatFitText(
          deadline.title,
          alignment: Alignment.centerLeft,
          style: SpotText.sora(
            clock == null ? 18 : 13,
            color: deadline.light == WalletLight.secured
                ? palette.secured
                : palette.text,
            spacing: -0.3,
            line: clock == null ? 21 : 17,
          ),
        ),
        PartnerSeatFitText(
          deadline.detail,
          alignment: Alignment.centerLeft,
          smallest: 0.7,
          style: SpotText.sora(
            12.5,
            weight: FontWeight.w500,
            color: palette.support,
            spacing: -0.2,
            line: 17,
          ),
        ),
      ],
    );
    if (clock == null) return caption;
    return Row(
      children: [
        Semantics(
          label: deadline.spoken,
          excludeSemantics: true,
          child: Container(
            key: const Key('wallet-clock'),
            padding: EdgeInsets.symmetric(horizontal: isLow ? 10 : 0),
            decoration: isLow
                ? BoxDecoration(
                    color: WalletLook.amber,
                    borderRadius: BorderRadius.circular(13),
                  )
                : null,
            child: Text(
              clock,
              maxLines: 1,
              style: SpotText.sora(
                30,
                weight: FontWeight.w800,
                color: isLow ? WalletLook.onAmber : palette.clock,
                spacing: -1.4,
                line: 38,
              ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(child: caption),
      ],
    );
  }
}

class _InvitePill extends StatelessWidget {
  const _InvitePill({required this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = WalletPalette.of(context);
    return SpotPressable(
      key: const Key('wallet-invite'),
      label: 'Convidar dupla',
      onTap: onTap,
      child: Container(
        height: 44,
        padding: const EdgeInsets.fromLTRB(8, 0, 14, 0),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          color: palette.text.withValues(alpha: 0.08),
          border: Border.all(color: palette.neutralEdge),
        ),
        child: Row(
          spacing: 8,
          children: [
            CustomPaint(
              painter: _DashedRing(palette.text.withValues(alpha: 0.6)),
              child: SizedBox.square(
                dimension: 28,
                child: Center(
                  child: SpotIcon(
                    SpotGlyph.plus,
                    size: 14,
                    color: palette.text,
                    stroke: 3,
                  ),
                ),
              ),
            ),
            Text(
              'Convidar',
              style: SpotText.sora(
                13,
                color: palette.text,
                spacing: -0.2,
                line: 17,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DashedRing extends CustomPainter {
  const _DashedRing(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) => paintDashedCircle(
    canvas,
    size.center(Offset.zero),
    size.width / 2 - 0.75,
    Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5,
    dash: 3.5,
    gap: 2.5,
  );

  @override
  bool shouldRepaint(_DashedRing old) => old.color != color;
}

class _People extends StatelessWidget {
  const _People({required this.data, required this.onTap});

  final WalletViewData data;
  final VoidCallback? onTap;

  static const double _size = 32;
  static const double _overlap = 2;
  static const int _most = 4;
  static const double _widestLabel = 104;

  static TextStyle _labelStyle(WalletPalette palette) =>
      SpotText.sora(13, color: palette.text, spacing: -0.2, line: 17);

  /// Nome que não cabe inteiro não aparece: o prazo vale mais que ele, e as
  /// fotos já dizem quem é.
  String? _fitting(BuildContext context, String? label, WalletPalette palette) {
    if (label == null) return null;
    final width = PartnerSeatFitText.widthOf(
      context,
      label,
      _labelStyle(palette),
    );
    final share = MediaQuery.sizeOf(context).width < 375 ? 0.8 : 1;
    return width > _widestLabel * share / walletTextScale(context)
        ? null
        : label;
  }

  @override
  Widget build(BuildContext context) {
    final palette = WalletPalette.of(context);
    final copy = data.copy;
    // Na dupla, quem está na tela fica por último, como no nome.
    final people = copy.isTeam ? copy.people : [...copy.others, ?copy.me];
    if (people.isEmpty) return const SizedBox.shrink();
    final shown = people.take(_most).toList();
    final hasClock =
        data.deadlineAt(data.clock.value).clock != null && copy.isTeam;
    final label = hasClock ? null : _fitting(context, copy.pairLabel, palette);
    final row = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (label != null)
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _widestLabel),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _labelStyle(palette),
            ),
          ),
        const SizedBox(width: 10),
        for (final (i, person) in shown.indexed)
          Transform.translate(
            offset: Offset(-_overlap * i, 0),
            child: Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: palette.machine.last,
              ),
              child: WalletPersonDisc(person: person, size: _size),
            ),
          ),
      ],
    );
    final names = people.map((p) => p.firstName).whereType<String>().toList();
    if (onTap == null) {
      return Semantics(
        label: names.isEmpty ? null : walletNames(names),
        excludeSemantics: true,
        child: row,
      );
    }
    return SpotPressable(
      key: const Key('wallet-people'),
      label: 'Ver a equipe',
      radius: 16,
      onTap: onTap,
      child: SizedBox(
        height: math.max(44, 40 * walletTextScale(context)),
        child: row,
      ),
    );
  }
}

/// A fenda e os gomos acesos dentro dela.
class WalletSlot extends StatelessWidget {
  const WalletSlot({super.key, required this.data});

  final WalletViewData data;

  static const double height = 24;
  static const Duration _beat = Duration(milliseconds: 1600);

  @override
  Widget build(BuildContext context) {
    final palette = WalletPalette.of(context);
    return ExcludeSemantics(
      child: ValueListenableBuilder(
        valueListenable: data.clock,
        builder: (_, now, _) {
          final deadline = data.deadlineAt(now);
          CustomPaint paint(double strength) => CustomPaint(
            size: const Size(double.infinity, height),
            painter: _SlotPainter(
              palette: palette,
              light: deadline.light,
              lit: deadline.litSegments,
              strength: strength,
            ),
          );
          if (deadline.light != WalletLight.low) return paint(1);
          return WalletPulse(
            duration: _beat,
            builder: (_, t) =>
                paint(1 - 0.38 * (0.5 - 0.5 * math.cos(2 * math.pi * t))),
          );
        },
      ),
    );
  }
}

class _SlotPainter extends CustomPainter {
  const _SlotPainter({
    required this.palette,
    required this.light,
    required this.lit,
    required this.strength,
  });

  final WalletPalette palette;
  final WalletLight light;
  final int lit;
  final double strength;

  static const double _side = 9;
  static const double _top = 4;
  static const double _gap = 3;
  static const double _tall = 9;

  @override
  void paint(Canvas canvas, Size size) {
    final shape = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(9),
    );
    canvas
      ..drawRRect(
        shape.shift(const Offset(0, 1.5)),
        Paint()..color = palette.slotLight,
      )
      ..drawRRect(shape, Paint()..color = palette.slot);
    paintInnerShade(
      canvas,
      Path()..addRRect(shape),
      color: const Color(0xE6000000),
      offset: const Offset(0, 3),
      blur: 6,
    );
    const count = WalletDeadline.segments;
    final width = (size.width - _side * 2 - _gap * (count - 1)) / count;
    final tone = switch (light) {
      WalletLight.secured => WalletLook.green,
      WalletLight.open => palette.idle,
      _ => WalletLook.amber,
    };
    for (var i = 0; i < count; i++) {
      final segment = RRect.fromRectAndRadius(
        Rect.fromLTWH(_side + i * (width + _gap), _top, width, _tall),
        const Radius.circular(2),
      );
      final isLit = light != WalletLight.out && i < lit;
      if (isLit && light != WalletLight.open) {
        canvas.drawRRect(
          segment,
          Paint()
            ..color = tone.withValues(alpha: 0.42 * strength)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
        );
      }
      canvas.drawRRect(
        segment,
        Paint()
          ..color = isLit
              ? tone.withValues(alpha: tone.a * strength)
              : palette.unlit,
      );
    }
  }

  @override
  bool shouldRepaint(_SlotPainter old) =>
      old.light != light ||
      old.lit != lit ||
      old.strength != strength ||
      old.palette != palette;
}
