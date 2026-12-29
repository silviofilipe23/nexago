import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../domain/registration_spot/registration_spot.dart';
import 'spot_atoms.dart';
import 'spot_disc.dart';
import 'spot_holes.dart';
import 'spot_look.dart';
import 'spot_photo.dart';
import 'spot_recess.dart';
import 'spot_well.dart';

/// O que a vaga faz e em que estado ela está.
@immutable
class SpotSlotState {
  const SpotSlotState({
    required this.cover,
    required this.isBusy,
    required this.isHeld,
    required this.openingLabel,
    required this.seatLabel,
    required this.onOpening,
    required this.onSeat,
  });

  final SpotCover cover;

  /// A inscrição está a caminho: o arco gira no lugar.
  final bool isBusy;

  /// O dedo está em "Guardar minha vaga": o lugar mostra como fica guardado.
  final bool isHeld;

  /// O que o leitor de tela diz de cada lugar.
  final String openingLabel;
  final String seatLabel;

  /// Nulos com tudo travado.
  final VoidCallback? onOpening;
  final VoidCallback? onSeat;
}

/// O encaixe da vaga: um lugar só ou, em cápsula, quem já está e o que falta.
class SpotSlot extends StatelessWidget {
  const SpotSlot({
    super.key,
    required this.spot,
    required this.state,
    required this.scale,
  });

  final RegistrationSpot spot;
  final SpotSlotState state;

  /// Ver [SpotLook.scaleFor].
  final double scale;

  @override
  Widget build(BuildContext context) {
    final opening = spot.opening;
    return opening == null
        ? _SingleSlot(seat: spot.seated, state: state, scale: scale)
        : _SharedSlot(
            seat: spot.seated,
            opening: opening,
            state: state,
            scale: scale,
          );
  }
}

class _SharedSlot extends StatelessWidget {
  const _SharedSlot({
    required this.seat,
    required this.opening,
    required this.state,
    required this.scale,
  });

  final RegistrationSpotSeat seat;
  final RegistrationSpotOpening opening;
  final SpotSlotState state;
  final double scale;

  static const double _height = 146;
  static const double _disc = 128;
  static const double _discInset = 9;
  static const double _well = 132;
  static const double _wellInset = 7;
  static const double _cluster = 136;
  static const double _clusterInset = 5;

  @override
  Widget build(BuildContext context) {
    final isLit = !state.isHeld;
    return SpotRecess(
      radius: _height,
      child: SizedBox(
        width: SpotLook.caseContentWidth * scale,
        height: _height * scale,
        child: Stack(
          children: [
            Positioned.fill(child: _SlotGlow(isLit: isLit)),
            Positioned(
              left: _discInset * scale,
              top: _discInset * scale,
              child: SpotPressable(
                key: const Key('spot-seat'),
                label: state.seatLabel,
                onTap: state.onSeat,
                child: SpotDisc(
                  seat: seat,
                  size: _disc * scale,
                  isLitFromRight: isLit,
                ),
              ),
            ),
            _opening(),
          ],
        ),
      ),
    );
  }

  Widget _opening() {
    final isCluster = opening.count > 1;
    final inset = (isCluster ? _clusterInset : _wellInset) * scale;
    final size = (isCluster ? _cluster : _well) * scale;
    return Positioned(
      right: inset,
      top: inset,
      child: SpotPressable(
        key: const Key('spot-opening'),
        label: state.openingLabel,
        onTap: state.onOpening,
        child: SizedBox.square(
          dimension: size,
          child: Stack(
            children: [
              for (final (i, hole) in spotHoles(opening.count).indexed)
                Positioned(
                  left: hole.left * size,
                  top: hole.top * size,
                  child: SpotWell(
                    cover: state.cover,
                    size: hole.size * size,
                    occupant: opening.occupant,
                    isHeld: state.isHeld,
                    isBusy: state.isBusy,
                    isSmall: isCluster,
                    order: i,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A luz que escapa do lugar aceso para dentro do encaixe.
class _SlotGlow extends StatelessWidget {
  const _SlotGlow({required this.isLit});

  final bool isLit;

  @override
  Widget build(BuildContext context) {
    final glow = SpotPalette.of(context).slotGlow;
    return AnimatedOpacity(
      opacity: isLit ? 1 : 0,
      duration: SpotLook.motion(context, SpotLook.light),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(_SharedSlot._height),
          gradient: RadialGradient(
            center: const Alignment(0.55, 0),
            radius: 1,
            stops: const [0, 0.6, 1],
            colors: [
              glow,
              glow.withValues(alpha: glow.a * 0.29),
              glow.withValues(alpha: 0),
            ],
          ),
        ),
      ),
    );
  }
}

/// Um lugar só: o atleta sentado, com a luz em volta.
class _SingleSlot extends StatelessWidget {
  const _SingleSlot({
    required this.seat,
    required this.state,
    required this.scale,
  });

  final RegistrationSpotSeat seat;
  final SpotSlotState state;
  final double scale;

  static const double _size = 196;
  static const double _disc = 148;
  static const double _rim = 8;
  static const double _blur = 5;
  static const double _spinnerStroke = 4;

  @override
  Widget build(BuildContext context) {
    final size = _size * scale;
    return SpotRecess(
      radius: size,
      child: SizedBox.square(
        dimension: size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            _SeatHalo(cover: state.cover, size: size - _rim * 2, blur: _blur),
            SpotPressable(
              key: const Key('spot-seat'),
              label: state.seatLabel,
              onTap: state.onSeat,
              child: SpotDisc(seat: seat, size: _disc * scale),
            ),
            if (state.isBusy)
              SpotSpinner(
                size: size - _rim * 2,
                stroke: _spinnerStroke,
                color: const Color(0xFFFFFFFF),
                sweep: 0.21,
              ),
          ],
        ),
      ),
    );
  }
}

class _SeatHalo extends StatelessWidget {
  const _SeatHalo({
    required this.cover,
    required this.size,
    required this.blur,
  });

  final SpotCover cover;
  final double size;
  final double blur;

  static const double _ring = 2.5;

  @override
  Widget build(BuildContext context) => SpotEntrance(
    duration: const Duration(milliseconds: 420),
    delay: const Duration(milliseconds: 200),
    builder: (_, t, child) => Opacity(opacity: 0.15 + 0.85 * t, child: child),
    child: DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: SpotLitHole.ring.withValues(alpha: 0.5),
            blurRadius: 34,
          ),
        ],
      ),
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: SpotLitHole.ring, width: _ring),
        ),
        child: ClipOval(
          child: ImageFiltered(
            imageFilter: ui.ImageFilter.blur(sigmaX: blur, sigmaY: blur),
            child: SpotLight(cover: cover, size: size),
          ),
        ),
      ),
    ),
  );
}
