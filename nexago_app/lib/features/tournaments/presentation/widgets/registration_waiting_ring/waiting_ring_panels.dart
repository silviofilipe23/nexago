import 'package:flutter/material.dart';

import '../../../domain/registration_waiting_ring/waiting_ring_copy.dart';
import '../registration_partner_seat/partner_seat_foot.dart';
import '../registration_partner_seat/partner_seat_look.dart';
import '../registration_spot/spot_atoms.dart';
import '../registration_spot/spot_glyph.dart';
import '../registration_spot/spot_look.dart';
import '../registration_spot/spot_text.dart';
import 'waiting_ring_button.dart';
import 'waiting_ring_look.dart';
import 'waiting_ring_scene.dart';

/// Sobe um pouco enquanto aparece.
class WaitingRingRise extends StatelessWidget {
  const WaitingRingRise({
    super.key,
    required this.child,
    this.delay = Duration.zero,
  });

  final Duration delay;
  final Widget child;

  static const double _drop = 14;

  @override
  Widget build(BuildContext context) => SpotEntrance(
    duration: SpotLook.merge,
    delay: delay,
    builder: (_, t, child) => Opacity(
      opacity: t,
      child: Transform.translate(
        offset: Offset(0, _drop * (1 - t)),
        child: child,
      ),
    ),
    child: child,
  );
}

/// "Cancelar o convite para Mari?", no pé da própria vaga.
class WaitingRingConfirmPanel extends StatelessWidget {
  const WaitingRingConfirmPanel({
    super.key,
    required this.scene,
    required this.onKeep,
    required this.onCancel,
  });

  final WaitingRingScene scene;
  final VoidCallback onKeep;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    final isBusy = scene.isBusy;
    return WaitingRingRise(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            container: true,
            liveRegion: true,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 4,
                children: [
                  PartnerSeatFitText(
                    scene.copy.cancelQuestion,
                    alignment: Alignment.centerLeft,
                    style: SpotText.sora(
                      17,
                      weight: FontWeight.w800,
                      color: palette.text,
                      spacing: -0.5,
                      line: 23,
                    ),
                  ),
                  Text(scene.copy.cancelNote, style: _paragraph(palette)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            spacing: 8,
            children: [
              Expanded(
                flex: 10,
                child: WaitingRingButton(
                  key: const Key('waiting-ring-keep'),
                  label: WaitingRingCopy.back,
                  kind: WaitingRingButtonKind.quiet,
                  onTap: isBusy ? null : onKeep,
                ),
              ),
              Expanded(
                flex: 15,
                child: WaitingRingButton(
                  key: const Key('waiting-ring-cancel'),
                  label: isBusy
                      ? WaitingRingCopy.cancelling
                      : WaitingRingCopy.cancel,
                  kind: WaitingRingButtonKind.danger,
                  isBusy: isBusy,
                  onTap: isBusy ? null : onCancel,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

TextStyle _paragraph(SpotPalette palette) => SpotText.sora(
  13,
  weight: FontWeight.w500,
  color: PartnerSeatLook.value(palette),
  spacing: -0.2,
  line: 19,
);

/// O cancelamento não foi: o convite segue de pé.
class WaitingRingErrorPanel extends StatelessWidget {
  const WaitingRingErrorPanel({
    super.key,
    required this.scene,
    required this.onKeep,
    required this.onRetry,
  });

  final WaitingRingScene scene;
  final VoidCallback onKeep;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    final isBusy = scene.isBusy;
    return WaitingRingRise(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            container: true,
            liveRegion: true,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Row(
                spacing: 12,
                children: [
                  SpotIcon(
                    SpotGlyph.alert,
                    size: 24,
                    color: palette.error,
                    stroke: 2.1,
                  ),
                  Expanded(
                    child: Padding(
                      // Sem isto a segunda linha fica com uma palavra só.
                      padding: const EdgeInsets.only(right: 24),
                      child: Text(
                        scene.errorMessage ?? WaitingRingCopy.cancelFailed,
                        style: SpotText.sora(
                          13.5,
                          weight: FontWeight.w600,
                          color: palette.error,
                          spacing: -0.25,
                          line: 19,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            spacing: 8,
            children: [
              Expanded(
                child: WaitingRingButton(
                  key: const Key('waiting-ring-keep'),
                  label: WaitingRingCopy.keep,
                  kind: WaitingRingButtonKind.quiet,
                  onTap: isBusy ? null : onKeep,
                ),
              ),
              Expanded(
                child: WaitingRingButton(
                  key: const Key('waiting-ring-retry'),
                  label: isBusy
                      ? WaitingRingCopy.cancelling
                      : WaitingRingCopy.retry,
                  kind: WaitingRingButtonKind.solid,
                  isBusy: isBusy,
                  onTap: isBusy ? null : onRetry,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// O convite saiu do ar: o disco desce do lugar e fica o que aconteceu.
class WaitingRingGonePanel extends StatelessWidget {
  const WaitingRingGonePanel({
    super.key,
    required this.copy,
    required this.onChooseAnother,
    this.photoUrl,
  });

  final WaitingRingCopy copy;

  /// A foto de quem estava no lugar.
  final String? photoUrl;
  final VoidCallback onChooseAnother;

  static const double _disc = 48;

  /// De onde o disco vem: o lugar dele, lá em cima.
  static const Offset _from = Offset(196, -196);
  static const double _fromScale = 3;
  static const Duration _actionDelay = Duration(milliseconds: 120);

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    final (what, next) = copy.goneNotes;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Row(
            spacing: 12,
            children: [
              ExcludeSemantics(child: _leavingDisc()),
              Expanded(child: Text('$what\n$next', style: _paragraph(palette))),
            ],
          ),
        ),
        const SizedBox(height: 14),
        WaitingRingRise(
          delay: _actionDelay,
          child: PartnerSeatAction(
            key: const Key('waiting-ring-another'),
            label: WaitingRingCopy.chooseAnother,
            glyph: SpotGlyph.forward,
            isBusy: false,
            onTap: onChooseAnother,
          ),
        ),
      ],
    );
  }

  Widget _leavingDisc() => SpotEntrance(
    duration: SpotLook.land,
    builder: (_, t, child) => Transform.translate(
      offset: _from * (1 - t),
      child: Transform.scale(
        scale: 1 + (_fromScale - 1) * (1 - t),
        child: child,
      ),
    ),
    child: PartnerSeatGraphiteDisc(
      initials: copy.guestInitials,
      size: _disc,
      photoUrl: photoUrl,
    ),
  );
}

/// Convite, aceite e pagamento: até onde já se andou.
class WaitingRingSteps extends StatelessWidget {
  const WaitingRingSteps({
    super.key,
    required this.copy,
    required this.isJoined,
  });

  final WaitingRingCopy copy;
  final bool isJoined;

  static const double _half = 0.5;
  static const Color _ahead = Color(0xFF8E8A8C);

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: 'O que acontece com o convite',
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: isJoined ? 1 : _half),
        duration: SpotLook.motion(context, WaitingRingLook.fill),
        curve: Curves.easeInOut,
        builder: (_, progress, _) => PartnerSeatSteps(
          steps: copy.steps,
          track: copy.stage.isAccepted
              ? _accepted(palette, progress)
              : _waiting(palette, progress),
        ),
      ),
    );
  }

  PartnerSeatTrack _waiting(SpotPalette palette, double progress) {
    final amber = palette.isDark ? PartnerSeatLook.amber : palette.pending;
    return PartnerSeatTrack(
      progress: progress,
      line: [amber, amber.withValues(alpha: 0.25)],
      marks: [
        PartnerSeatMark(color: amber, note: palette.pending, isDone: true),
        PartnerSeatMark(color: amber, note: palette.support),
        PartnerSeatMark(color: _ahead, note: palette.support),
      ],
    );
  }

  PartnerSeatTrack _accepted(SpotPalette palette, double progress) {
    final green = palette.isDark ? WaitingRingLook.green : palette.match;
    final orange = PartnerSeatLook.ring(palette);
    final done = PartnerSeatMark(
      color: green,
      note: WaitingRingLook.doneNote(palette),
      isDone: true,
    );
    return PartnerSeatTrack(
      progress: progress,
      line: [green, green, orange],
      marks: [
        done,
        done,
        PartnerSeatMark(color: orange, note: palette.accent, isDone: true),
      ],
    );
  }
}
