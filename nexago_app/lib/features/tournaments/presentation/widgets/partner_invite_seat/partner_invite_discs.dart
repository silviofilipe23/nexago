import 'package:flutter/material.dart';

import '../../../domain/registration_spot/registration_spot.dart';
import '../registration_partner_seat/partner_seat_discs.dart';
import '../registration_spot/spot_atoms.dart';
import '../registration_spot/spot_disc.dart';
import '../registration_spot/spot_glyph.dart';
import '../registration_spot/spot_look.dart';
import '../registration_spot/spot_recess.dart';
import '../registration_spot/spot_text.dart';
import 'partner_invite_look.dart';

/// O disco de quem convidou. Tocar abre o perfil.
class PartnerInviteHostDisc extends StatelessWidget {
  const PartnerInviteHostDisc({
    super.key,
    required this.seat,
    required this.tone,
    required this.onTap,
    required this.hasBadge,
  });

  final RegistrationSpotSeat seat;
  final PartnerInviteTone tone;
  final VoidCallback? onTap;

  /// O sinal de que o disco abre o perfil.
  final bool hasBadge;

  static const double _size = PartnerInvitePlan.inviterSize;

  /// O lugar fica embaixo, à direita: a luz vem de lá.
  static const Alignment _fromSeat = Alignment(0.94, 0.5);

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    final disc = FittedBox(
      child: SizedBox.square(
        dimension: _size,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            SpotDisc(
              seat: seat,
              size: _size,
              isLitFromRight: tone != PartnerInviteTone.gone,
              light: tone.light,
              lightFrom: _fromSeat,
              hasEntrance: false,
            ),
            if (hasBadge)
              Positioned(
                left: 10,
                bottom: 16,
                child: PartnerSeatBadge(
                  size: 36,
                  color: palette.isDark
                      ? const Color(0xFF2A2729)
                      : palette.plate.first,
                  rim: palette.recess,
                  rimWidth: 4,
                  glyph: SpotGlyph.person,
                  ink: palette.text,
                  stroke: 2.4,
                  hasEdge: palette.isDark,
                ),
              ),
          ],
        ),
      ),
    );
    final tap = onTap;
    if (tap == null) {
      return Semantics(label: seat.name, image: true, child: disc);
    }
    return SpotPressable(
      key: const Key('partner-invite-inviter'),
      label: '${seat.name}. Abrir o perfil',
      onTap: tap,
      child: disc,
    );
  }
}

/// O disco de quem está com o aparelho.
class PartnerInviteGuestDisc extends StatelessWidget {
  const PartnerInviteGuestDisc({
    super.key,
    required this.seat,
    required this.tone,
    required this.isLocked,
    required this.isInvite,
    required this.label,
    required this.onTap,
  });

  final RegistrationSpotSeat seat;
  final PartnerInviteTone tone;

  /// Apagado enquanto o perfil não está completo.
  final bool isLocked;
  final bool isInvite;
  final String label;
  final VoidCallback onTap;

  static const Alignment _fromSeat = Alignment(0, -1.1);
  static const ColorFilter _dim = ColorFilter.mode(
    Color(0x61000000),
    BlendMode.srcATop,
  );

  @override
  Widget build(BuildContext context) {
    final Widget disc = FittedBox(
      child: SpotDisc(
        seat: seat,
        size: PartnerInvitePlan.seatSize,
        isLitFromRight: tone != PartnerInviteTone.gone,
        light: tone.light,
        lightFrom: _fromSeat,
        hasEntrance: false,
        isFlat: tone == PartnerInviteTone.joined,
      ),
    );
    return SpotPressable(
      label: label,
      onTap: isInvite ? onTap : null,
      child: isLocked ? ColorFiltered(colorFilter: _dim, child: disc) : disc,
    );
  }
}

/// O lugar vazio, aceso e com o nome dele.
class PartnerInviteWell extends StatelessWidget {
  const PartnerInviteWell({super.key, required this.tone, required this.label});

  final PartnerInviteTone tone;
  final String label;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    return CustomPaint(
      painter: _WellPainter(palette: palette, tone: tone),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 86),
              child: Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: SpotText.sora(
                  15,
                  color: tone.wellText(palette),
                  spacing: -0.4,
                  line: 19,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _WellPainter extends CustomPainter {
  const _WellPainter({required this.palette, required this.tone});

  final SpotPalette palette;
  final PartnerInviteTone tone;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawOval(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0, 0.24),
          radius: 0.62,
          colors: tone.well(palette),
        ).createShader(rect),
    );
    paintInnerShade(
      canvas,
      Path()..addOval(rect),
      color: palette.recessShade.withValues(alpha: palette.isDark ? 0.7 : 0.3),
      offset: const Offset(0, 7),
      blur: 14,
    );
    canvas.drawOval(
      rect.deflate(0.75),
      Paint()
        ..color = tone.wellEdge(palette)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }

  @override
  bool shouldRepaint(_WellPainter old) =>
      old.tone != tone || old.palette.isDark != palette.isDark;
}
