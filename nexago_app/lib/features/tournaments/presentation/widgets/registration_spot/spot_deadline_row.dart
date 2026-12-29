import 'package:flutter/material.dart';

import '../../../domain/registration_spot/registration_spot_deadline.dart';
import 'spot_look.dart';
import 'spot_text.dart';

/// Quanto falta, em destaque, e a data por extenso ao lado.
class SpotDeadlineRow extends StatelessWidget {
  const SpotDeadlineRow(this.deadline, {super.key});

  final RegistrationSpotDeadline deadline;

  static const double _gap = 14;
  static const double _ruleHeight = 40;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    final highlight = deadline.highlight;
    return MergeSemantics(
      child: Row(
        children: [
          if (highlight != null) ...[
            _Highlight(eyebrow: deadline.eyebrow, text: highlight),
            const SizedBox(width: _gap),
            Container(width: 1, height: _ruleHeight, color: palette.divider),
            const SizedBox(width: _gap),
          ],
          Expanded(child: _Details(deadline)),
        ],
      ),
    );
  }
}

class _Highlight extends StatelessWidget {
  const _Highlight({required this.eyebrow, required this.text});

  final String? eyebrow;
  final String text;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    final eyebrow = this.eyebrow;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (eyebrow != null)
          Text(eyebrow, style: SpotText.label(palette.quiet)),
        Text(
          text,
          style: SpotText.sora(
            28,
            weight: FontWeight.w800,
            color: palette.pending,
            spacing: -1.3,
            line: 32,
          ),
        ),
      ],
    );
  }
}

class _Details extends StatelessWidget {
  const _Details(this.deadline);

  final RegistrationSpotDeadline deadline;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    final note = deadline.note;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          deadline.title,
          style: SpotText.sora(
            13.5,
            color: palette.text,
            spacing: -0.35,
            line: 20,
          ),
        ),
        if (note != null) Text(note, style: SpotText.support(palette)),
      ],
    );
  }
}
