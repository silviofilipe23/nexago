import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../domain/registration_partner_seat/partner_seat_copy.dart';
import '../registration_spot/spot_atoms.dart';
import '../registration_spot/spot_glyph.dart';
import '../registration_spot/spot_look.dart';
import '../registration_spot/spot_text.dart';
import 'partner_seat_look.dart';

/// Até onde os passos já andaram, com a cor de cada um.
@immutable
class PartnerSeatTrack {
  const PartnerSeatTrack({
    required this.marks,
    required this.line,
    required this.progress,
  });

  final List<PartnerSeatMark> marks;

  /// As cores do trecho andado, da esquerda para a direita.
  final List<Color> line;

  /// Parte da linha já andada, de 0 a 1.
  final double progress;
}

@immutable
class PartnerSeatMark {
  const PartnerSeatMark({
    required this.color,
    required this.note,
    this.isDone = false,
  });

  final Color color;

  /// A cor da frase embaixo do passo.
  final Color note;

  /// Ponto cheio; sem isto, só o contorno.
  final bool isDone;
}

/// Convite, aceite e pagamento: o que acontece depois de convidar.
class PartnerSeatSteps extends StatelessWidget {
  const PartnerSeatSteps({super.key, required this.steps, this.track});

  final List<({String title, String note})> steps;

  /// Sem ele os passos só anunciam o que vem: nada andou ainda.
  final PartnerSeatTrack? track;

  static const double _dot = 9;
  static const double _trackDot = 12;
  static const double _dotRing = 4;

  double get _dotSize => track == null ? _dot : _trackDot;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    return SpotEntrance(
      duration: SpotLook.light,
      builder: (_, t, child) => Opacity(opacity: t, child: child),
      child: LayoutBuilder(
        builder: (context, box) {
          final reach = box.maxWidth / steps.length / 2;
          return Stack(
            children: [
              _line(palette, reach),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final (index, step) in steps.indexed)
                    Expanded(child: _step(palette, step, index)),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _line(SpotPalette palette, double reach) {
    final track = this.track;
    final height = track == null ? 1.5 : 2.0;
    final decoration = track == null
        ? BoxDecoration(
            gradient: LinearGradient(
              stops: const [0, 0.6],
              colors: [
                PartnerSeatLook.ring(palette),
                palette.text.withValues(alpha: 0.22),
              ],
            ),
          )
        : BoxDecoration(color: palette.text.withValues(alpha: 0.18));
    return Positioned(
      left: reach,
      right: reach,
      top: (_dotSize - height) / 2,
      height: height,
      child: DecoratedBox(
        decoration: decoration,
        child: track == null
            ? null
            : FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: track.progress,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(colors: track.line),
                  ),
                ),
              ),
      ),
    );
  }

  Widget _step(
    SpotPalette palette,
    ({String title, String note}) step,
    int index,
  ) {
    final mark = track?.marks[index];
    return MergeSemantics(
      child: Column(
        children: [
          _dotOf(palette, mark, isFirst: index == 0),
          SizedBox(height: mark == null ? 9 : 8),
          PartnerSeatFitText(
            step.title,
            style: SpotText.sora(
              mark == null ? 12.5 : 13,
              color: palette.text,
              spacing: -0.25,
              line: 17,
            ),
          ),
          Padding(
            // Com a fonte do aparelho grande as frases vizinhas se encostam.
            padding: EdgeInsets.symmetric(horizontal: mark == null ? 0 : 4),
            child: PartnerSeatFitText(
              step.note,
              style: SpotText.sora(
                mark == null ? 11.5 : 12,
                weight: mark == null ? FontWeight.w500 : FontWeight.w600,
                color: mark?.note ?? palette.support,
                spacing: mark == null ? -0.15 : -0.2,
                line: 16,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _dotOf(
    SpotPalette palette,
    PartnerSeatMark? mark, {
    required bool isFirst,
  }) {
    final rim = palette.caseFill[1];
    return Container(
      width: _dotSize,
      height: _dotSize,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: mark != null
            ? (mark.isDone ? mark.color : rim)
            : isFirst
            ? PartnerSeatLook.ring(palette)
            : const Color(0xFF8E8A8C),
        border: mark == null ? null : Border.all(color: mark.color, width: 2.5),
        boxShadow: [BoxShadow(color: rim, spreadRadius: _dotRing)],
      ),
    );
  }
}

/// A vaga já é dela: falta só quem joga junto.
class PartnerSeatReservationNote extends StatelessWidget {
  const PartnerSeatReservationNote({super.key, required this.note});

  final ({String title, String note}) note;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    return Semantics(
      container: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          color: palette.match.withValues(alpha: 0.13),
          border: Border.all(color: palette.match.withValues(alpha: 0.30)),
        ),
        child: Row(
          spacing: 12,
          children: [
            SpotIcon(
              SpotGlyph.check,
              size: 22,
              color: palette.match,
              stroke: 2.6,
            ),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _line(note.title, FontWeight.w700, palette.text),
                  _line(
                    note.note,
                    FontWeight.w500,
                    palette.isDark ? const Color(0xFFD5E8DD) : palette.support,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _line(String text, FontWeight weight, Color color) =>
      PartnerSeatFitText(
        text,
        alignment: Alignment.centerLeft,
        style: SpotText.sora(
          13,
          weight: weight,
          color: color,
          spacing: -0.2,
          line: 18,
        ),
      );
}

/// O convite não chegou: a frase fica em cima do botão que tenta de novo.
class PartnerSeatInviteError extends StatelessWidget {
  const PartnerSeatInviteError({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    final style = SpotText.sora(
      12.5,
      weight: FontWeight.w600,
      color: palette.error,
      spacing: -0.2,
      line: 16,
    );
    return Semantics(
      container: true,
      liveRegion: true,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: 8,
        children: [
          SpotIcon(
            SpotGlyph.alert,
            size: 18,
            color: palette.error,
            stroke: 2.2,
          ),
          Flexible(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(PartnerSeatCopy.failed, maxLines: 1, style: style),
                Text(PartnerSeatCopy.failedHint, maxLines: 1, style: style),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// O botão que nasce dentro da vaga quando alguém senta.
class PartnerSeatInviteButton extends StatelessWidget {
  const PartnerSeatInviteButton({
    super.key,
    required this.label,
    required this.note,
    required this.isBusy,
    required this.onTap,
  });

  final String label;
  final String note;
  final bool isBusy;
  final VoidCallback? onTap;

  static const Duration _birth = Duration(milliseconds: 340);
  static const Duration _wait = Duration(milliseconds: 120);

  @override
  Widget build(BuildContext context) => SpotEntrance(
    duration: _birth,
    delay: _wait,
    builder: (_, t, child) => Opacity(
      opacity: t,
      child: Transform.scale(scale: 0.94 + 0.06 * t, child: child),
    ),
    child: PartnerSeatAction(
      key: const Key('partner-seat-invite'),
      label: label,
      note: note,
      isBusy: isBusy,
      onTap: onTap,
    ),
  );
}

/// A ação laranja da tela. O ocupado é escuro sobre o laranja, que não apaga.
class PartnerSeatAction extends StatelessWidget {
  const PartnerSeatAction({
    super.key,
    required this.label,
    required this.isBusy,
    required this.onTap,
    this.note,
    this.glyph = SpotGlyph.send,
  });

  final String label;
  final String? note;
  final bool isBusy;
  final VoidCallback? onTap;
  final SpotGlyph glyph;

  static const double _radius = 20;

  @override
  Widget build(BuildContext context) => SpotPressable(
    label: [label, ?note].join('. '),
    onTap: onTap,
    radius: _radius,
    child: Container(
      constraints: const BoxConstraints(minHeight: 56),
      padding: const EdgeInsets.symmetric(horizontal: 18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(_radius),
        gradient: PartnerSeatLook.action,
        boxShadow: [
          BoxShadow(
            color: AppColors.brand.withValues(alpha: 0.45),
            offset: const Offset(0, 12),
            blurRadius: 26,
            spreadRadius: -10,
          ),
        ],
      ),
      child: Row(
        spacing: 12,
        children: [
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _line(label, 16, FontWeight.w800, -0.5, 21),
                if (note case final note?)
                  _line(note, 12, FontWeight.w600, -0.2, 16),
              ],
            ),
          ),
          isBusy
              ? const SpotSpinner(
                  size: 22,
                  stroke: 3,
                  color: SpotLook.ink,
                  sweep: 0.62,
                )
              : SpotIcon(glyph, size: 24, color: SpotLook.ink, stroke: 2.2),
        ],
      ),
    ),
  );

  Widget _line(
    String text,
    double px,
    FontWeight weight,
    double spacing,
    double line,
  ) => PartnerSeatFitText(
    text,
    alignment: Alignment.centerLeft,
    style: SpotText.sora(
      px,
      weight: weight,
      color: SpotLook.ink,
      spacing: spacing,
      line: line,
    ),
  );
}
