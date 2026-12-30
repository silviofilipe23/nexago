import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../domain/registration_partner_seat/partner_seat_spot.dart';
import '../../../domain/registration_spot/registration_spot.dart';
import '../registration_spot/spot_atoms.dart';
import '../registration_spot/spot_disc.dart';
import '../registration_spot/spot_glyph.dart';
import '../registration_spot/spot_look.dart';
import '../registration_spot/spot_photo.dart';
import '../registration_spot/spot_well.dart';
import 'partner_seat_look.dart';

/// Como os lugares estão agora.
@immutable
class PartnerSeatDiscState {
  const PartnerSeatDiscState({
    required this.cover,
    required this.isBand,
    required this.isTeam,
    required this.isSent,
    required this.isLocked,
    required this.isLanding,
    required this.onOpen,
    required this.onClear,
  });

  final SpotCover cover;
  final bool isBand;
  final bool isTeam;
  final bool isSent;
  final bool isLocked;

  /// O disco da escolhida ainda vem pelo ar.
  final bool isLanding;

  /// Tocar no lugar aceso leva à busca; `null` para quem não convida.
  final VoidCallback? onOpen;
  final VoidCallback onClear;
}

/// Um lugar da vaga, do tamanho que a peça de fora mandar.
class PartnerSeatDisc extends StatelessWidget {
  const PartnerSeatDisc({
    super.key,
    required this.seat,
    required this.state,
    this.isBusy = false,
    this.order = 0,
  });

  final PartnerSeat seat;
  final PartnerSeatDiscState state;

  /// O arco gira em volta deste lugar.
  final bool isBusy;
  final int order;

  /// O disco é desenhado neste tamanho e encolhe inteiro.
  static const double _drawn = 128;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final size = box.maxWidth;
      return Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          Positioned.fill(child: _face(context, size)),
          if (isBusy)
            Positioned.fill(
              left: -size * 0.0625,
              top: -size * 0.0625,
              right: -size * 0.0625,
              bottom: -size * 0.0625,
              child: SpotSpinner(
                size: size * 1.125,
                stroke: size * 0.031,
                color: SpotPalette.of(context).text,
                sweep: 0.22,
              ),
            ),
        ],
      );
    },
  );

  Widget _face(BuildContext context, double size) => switch (seat.kind) {
    PartnerSeatKind.taken => Semantics(
      label: [seat.name, ?seat.note].join(', '),
      image: true,
      excludeSemantics: true,
      child: _whiteDisc(isLit: !state.isTeam),
    ),
    PartnerSeatKind.pending => Semantics(
      label: '${seat.name}, convite pendente',
      image: true,
      excludeSemantics: true,
      child: _PendingDisc(initials: seat.initials, size: size),
    ),
    PartnerSeatKind.open => _well(size),
    _ when state.isLanding => _well(size),
    PartnerSeatKind.chosen || PartnerSeatKind.sent => SpotPressable(
      key: const Key('partner-seat-chosen'),
      label: state.isSent
          ? '${seat.name}, convite a caminho'
          : 'Tirar ${seat.name} do lugar',
      onTap: state.isLocked ? null : state.onClear,
      child: _ChosenDisc(size: size, state: state, child: _whiteDisc()),
    ),
  };

  Widget _well(double size) {
    final well = SpotWell(
      cover: state.cover,
      size: size,
      isSmall: state.isTeam || state.isBand,
      order: order,
    );
    final onOpen = state.onOpen;
    if (onOpen == null) {
      return Semantics(
        label: 'Lugar aberto',
        image: true,
        excludeSemantics: true,
        child: well,
      );
    }
    return SpotPressable(
      key: order == 0 ? const Key('partner-seat-open') : null,
      label: 'Lugar aberto. Buscar atleta',
      onTap: state.isLocked ? null : onOpen,
      child: well,
    );
  }

  Widget _whiteDisc({bool isLit = false}) => FittedBox(
    child: SpotDisc(
      seat: RegistrationSpotSeat(
        name: seat.name,
        initials: seat.initials,
        photoUrl: seat.photoUrl,
      ),
      size: _drawn,
      isLitFromRight: isLit,
      light: state.isSent ? PartnerSeatLook.amber : AppColors.brand,
      hasEntrance: false,
    ),
  );
}

/// A escolhida no lugar: o aro aceso, a luz em volta e o selo no canto.
class _ChosenDisc extends StatelessWidget {
  const _ChosenDisc({
    required this.size,
    required this.state,
    required this.child,
  });

  final double size;
  final PartnerSeatDiscState state;
  final Widget child;

  static const double _gap = 2.5;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    final tone = state.isSent
        ? PartnerSeatLook.amber
        : PartnerSeatLook.ring(palette);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color:
                      (state.isSent ? PartnerSeatLook.amber : AppColors.brand)
                          .withValues(alpha: state.isSent ? 0.5 : 0.6),
                  blurRadius: state.isBand ? 16 : 40,
                ),
                BoxShadow(color: tone, spreadRadius: state.isBand ? 4 : 5),
                BoxShadow(color: palette.recess, spreadRadius: _gap),
              ],
            ),
            child: child,
          ),
        ),
        if (!state.isBand) _badge(context, palette),
      ],
    );
  }

  Widget _badge(BuildContext context, SpotPalette palette) {
    if (state.isSent) {
      final badge = size * 0.328;
      return Positioned(
        right: -badge * 0.1,
        top: -badge * 0.1,
        child: PartnerSeatBadge(
          size: badge,
          color: PartnerSeatLook.amber,
          rim: palette.recess,
          rimWidth: state.isTeam ? 2.5 : 4,
          glyph: SpotGlyph.send,
          ink: PartnerSeatLook.onAmber,
        ),
      );
    }
    final inset = state.isTeam ? -6.0 : -2.0;
    return Positioned(
      right: inset,
      top: inset,
      child: AnimatedOpacity(
        opacity: state.isLocked ? 0 : 1,
        duration: SpotLook.motion(context, SpotLook.light),
        child: PartnerSeatBadge(
          size: state.isTeam ? 24 : 28,
          color: const Color(0xFF2A2729),
          rim: palette.recess,
          rimWidth: _gap,
          glyph: SpotGlyph.close,
          ink: PartnerSeatLook.onGraphite,
          stroke: 3.4,
          hasEdge: true,
        ),
      ),
    );
  }
}

/// O selo no canto de um disco.
class PartnerSeatBadge extends StatelessWidget {
  const PartnerSeatBadge({
    super.key,
    required this.size,
    required this.color,
    required this.rim,
    required this.rimWidth,
    required this.glyph,
    required this.ink,
    this.stroke = 2.2,
    this.hasEdge = false,
  });

  final double size;
  final Color color;
  final Color rim;
  final double rimWidth;
  final SpotGlyph glyph;
  final Color ink;
  final double stroke;
  final bool hasEdge;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: color,
      border: hasEdge
          ? Border.all(color: const Color(0x4DFFFFFF), width: 1.5)
          : null,
      boxShadow: [BoxShadow(color: rim, spreadRadius: rimWidth)],
    ),
    child: SpotIcon(glyph, size: size * 0.52, color: ink, stroke: stroke),
  );
}

class _PendingDisc extends StatelessWidget {
  const _PendingDisc({required this.initials, required this.size});

  final String initials;
  final double size;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    return CustomPaint(
      foregroundPainter: PartnerSeatDashedRing(
        color: palette.pending,
        width: size * 0.031,
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: PartnerSeatLook.amber.withValues(alpha: 0.12),
        ),
        child: SpotInitials(
          initials,
          discSize: size,
          color: palette.isDark ? const Color(0xFFF7DC8C) : palette.pending,
        ),
      ),
    );
  }
}

/// O aro tracejado de um lugar que está esperando alguém, ou de onde alguém
/// saiu.
class PartnerSeatDashedRing extends CustomPainter {
  const PartnerSeatDashedRing({
    required this.color,
    required this.width,
    this.dash = 2.75,
    this.gap = 2.08,
  });

  final Color color;
  final double width;

  /// Traço e intervalo, em larguras do aro.
  final double dash;
  final double gap;

  @override
  void paint(Canvas canvas, Size size) => paintDashedCircle(
    canvas,
    size.center(Offset.zero),
    size.width / 2 - width / 2,
    Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round,
    dash: width * dash,
    gap: width * gap,
  );

  @override
  bool shouldRepaint(PartnerSeatDashedRing old) =>
      old.color != color || old.width != width;
}

/// O disco vazio de quem foi sentar: o aro tracejado e a seta para cima.
class PartnerSeatLeftDisc extends StatelessWidget {
  const PartnerSeatLeftDisc({super.key, required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    return CustomPaint(
      painter: PartnerSeatDashedRing(
        color: PartnerSeatLook.ring(palette),
        width: size > 60 ? 2 : 1.8,
      ),
      child: SizedBox.square(
        dimension: size,
        child: Center(
          child: SpotIcon(
            SpotGlyph.up,
            size: size > 60 ? 36 : 24,
            color: palette.accent,
            stroke: size > 60 ? 1.7 : 2.2,
          ),
        ),
      ),
    );
  }
}
