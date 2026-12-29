import 'package:flutter/material.dart';

import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../athlete/presentation/widgets/class_ticket/class_ticket_look.dart';
import '../../../domain/not_going_note.dart';
import 'not_going_glyph.dart';
import 'not_going_look.dart';
import 'not_going_motion.dart';

/// O recado com a faixa do crédito saindo de trás dele.
class NotGoingStripFrame extends StatelessWidget {
  const NotGoingStripFrame({
    super.key,
    required this.strip,
    required this.card,
  });

  /// `null` = não há nada a dizer sobre crédito: fica só o recado.
  final NotGoingStrip? strip;
  final Widget card;

  /// Onde a faixa começa, atrás do cartão.
  static const double _tuck = 40;

  @override
  Widget build(BuildContext context) {
    final shown = strip;
    return Stack(
      children: [
        if (shown != null)
          Positioned.fill(top: _tuck, child: _StripBack(shown.tone)),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            card,
            NotGoingGrow(
              child: shown == null
                  ? const SizedBox(width: double.infinity)
                  : Padding(
                      padding: const EdgeInsets.fromLTRB(
                        NotGoingLook.cardInset,
                        12,
                        NotGoingLook.cardInset,
                        14,
                      ),
                      child: _StripBody(shown),
                    ),
            ),
          ],
        ),
      ],
    );
  }
}

class _StripBack extends StatelessWidget {
  const _StripBack(this.tone);

  final NotGoingTone tone;

  @override
  Widget build(BuildContext context) {
    final palette = NotGoingStripPalette.of(context.themeColors, tone);
    return AnimatedContainer(
      duration: NotGoingLook.motion(context, NotGoingLook.swap),
      curve: ClassTicketLook.curve,
      decoration: BoxDecoration(
        color: palette.fill,
        borderRadius: BorderRadius.circular(NotGoingLook.cardRadius),
        border: Border.all(color: palette.edge),
      ),
    );
  }
}

class _StripBody extends StatelessWidget {
  const _StripBody(this.strip);

  final NotGoingStrip strip;

  @override
  Widget build(BuildContext context) {
    final isPrize =
        strip.tone == NotGoingTone.earned && strip.mark == NotGoingMark.plusOne;
    return MergeSemantics(
      child: isPrize
          ? _Prize(strip)
          : KeyedSubtree(key: _keyOf(strip), child: _Line(strip)),
    );
  }

  static Key? _keyOf(NotGoingStrip strip) => switch ((strip.tone, strip.mark)) {
    (NotGoingTone.promise, NotGoingMark.plusOne) => const Key(
      'training-credit-yes',
    ),
    (NotGoingTone.late, _) => const Key('training-credit-no'),
    _ => null,
  };
}

/// O que acontece com o crédito: a marca, o título e uma ou duas linhas.
class _Line extends StatelessWidget {
  const _Line(this.strip);

  final NotGoingStrip strip;

  static const double _disc = 36;

  @override
  Widget build(BuildContext context) {
    final palette = NotGoingStripPalette.of(context.themeColors, strip.tone);
    final hasLines = strip.lines.isNotEmpty;
    return Row(
      crossAxisAlignment: hasLines
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.center,
      children: [
        Container(
          width: _disc,
          height: _disc,
          margin: EdgeInsets.only(top: hasLines ? 2 : 0),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: palette.disc,
          ),
          child: ExcludeSemantics(child: _mark(palette.onDisc)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _StripText(
            strip: strip,
            palette: palette,
            title: ClassTicketText.sora(
              15,
              color: palette.title,
              spacing: -0.4,
              line: 20,
            ),
            weight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _mark(Color color) {
    final glyph = NotGoingGlyph.ofMark(strip.mark);
    if (glyph != null) return NotGoingIcon(glyph, size: 18, color: color);
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        '+1',
        style: ClassTicketText.sora(
          15,
          weight: FontWeight.w800,
          color: color,
          spacing: -0.8,
        ),
      ),
    );
  }
}

/// O crédito que acabou de entrar, com o tamanho de um prêmio.
class _Prize extends StatelessWidget {
  const _Prize(this.strip);

  final NotGoingStrip strip;

  @override
  Widget build(BuildContext context) {
    final palette = NotGoingStripPalette.of(context.themeColors, strip.tone);
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 6, 0, 4),
      child: Row(
        children: [
          NotGoingEntrance.stamp(
            delay: const Duration(milliseconds: 320),
            child: Text(
              '+1',
              // Já é enorme: não acompanha a fonte do sistema.
              textScaler: TextScaler.noScaling,
              style: ClassTicketText.sora(
                56,
                weight: FontWeight.w800,
                color: palette.title,
                spacing: -4,
                line: 56,
              ).copyWith(fontSize: 56),
            ),
          ),
          const SizedBox(width: 18),
          Expanded(
            child: _StripText(
              strip: strip,
              palette: palette,
              title: ClassTicketText.sora(
                18,
                weight: FontWeight.w800,
                color: palette.title,
                spacing: -0.6,
                line: 24,
              ),
              weight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _StripText extends StatelessWidget {
  const _StripText({
    required this.strip,
    required this.palette,
    required this.title,
    required this.weight,
  });

  final NotGoingStrip strip;
  final NotGoingStripPalette palette;
  final TextStyle title;
  final FontWeight weight;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(strip.title, style: title),
      if (strip.lines.isNotEmpty) const SizedBox(height: 2),
      for (final line in strip.lines)
        Text(
          line,
          style: ClassTicketText.sora(
            12.5,
            weight: weight,
            color: palette.text,
            spacing: -0.2,
            line: 17,
          ),
        ),
    ],
  );
}
