import 'package:flutter/material.dart';

import '../../../domain/registration_waiting_ring/waiting_ring_copy.dart';
import '../registration_partner_seat/partner_seat_look.dart';
import '../registration_spot/spot_atoms.dart';
import '../registration_spot/spot_glyph.dart';
import '../registration_spot/spot_look.dart';
import '../registration_spot/spot_text.dart';
import 'waiting_ring_look.dart';

/// O que já foi feito e o que esperar, embaixo da vaga; e o jeito de avisar a
/// pessoa por fora do app.
class WaitingRingNotices extends StatelessWidget {
  const WaitingRingNotices({
    super.key,
    required this.copy,
    required this.onMessage,
  });

  final WaitingRingCopy copy;

  /// `null` quando outra ação ocupa o lugar desta.
  final VoidCallback? onMessage;

  static const int _tight = 3;

  @override
  Widget build(BuildContext context) {
    final notices = copy.notices;
    final isTight = notices.length >= _tight;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final notice in notices)
          _Line(notice: notice, height: isTight ? 33 : 36),
        if (onMessage case final onMessage?) ...[
          SizedBox(height: isTight ? 7 : 10),
          _MessagePill(
            label: copy.messageLabel,
            isUrgent: copy.time?.isLow ?? false,
            onTap: onMessage,
          ),
        ],
      ],
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.notice, required this.height});

  final WaitingRingNotice notice;
  final double height;

  static const double _text = 13.5;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    return MergeSemantics(
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: height),
        child: Padding(
          padding: const EdgeInsets.only(left: 4),
          child: Row(
            spacing: 12,
            children: [
              ExcludeSemantics(
                child: SpotIcon(
                  _glyph,
                  size: 22,
                  color: palette.pending,
                  stroke: 2.1,
                ),
              ),
              Expanded(
                child: PartnerSeatFitText(
                  notice.text,
                  alignment: Alignment.centerLeft,
                  style: SpotText.sora(
                    _text,
                    weight: FontWeight.w500,
                    color: WaitingRingLook.notice(palette),
                    spacing: -0.25,
                    line: 18,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  SpotGlyph get _glyph => switch (notice.kind) {
    WaitingRingNoticeKind.spot => SpotGlyph.ticket,
    WaitingRingNoticeKind.sent => SpotGlyph.bell,
    WaitingRingNoticeKind.leave => SpotGlyph.leave,
  };
}

class _MessagePill extends StatelessWidget {
  const _MessagePill({
    required this.label,
    required this.isUrgent,
    required this.onTap,
  });

  final String label;

  /// Resta pouco tempo: a pílula acende.
  final bool isUrgent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    final ink = isUrgent ? WaitingRingLook.onAmberTint(palette) : palette.text;
    return SpotPressable(
      key: const Key('waiting-ring-message'),
      label: label,
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: SpotLook.minTarget),
        padding: const EdgeInsets.fromLTRB(14, 0, 18, 0),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          color: isUrgent
              ? PartnerSeatLook.amber.withValues(alpha: 0.16)
              : palette.text.withValues(alpha: palette.isDark ? 0.07 : 0.04),
          border: Border.all(
            color: isUrgent
                ? palette.pending.withValues(alpha: 0.60)
                : palette.text.withValues(alpha: 0.14),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 10,
          children: [
            SpotIcon(SpotGlyph.share, size: 20, color: ink, stroke: 2.2),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: SpotText.sora(13.5, color: ink, spacing: -0.3, line: 18),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
