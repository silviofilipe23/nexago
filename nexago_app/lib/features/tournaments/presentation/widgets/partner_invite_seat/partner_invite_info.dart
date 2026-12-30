import 'package:flutter/material.dart';

import '../../../domain/partner_invite_seat/partner_invite_copy.dart';
import '../../../domain/partner_invite_seat/partner_invite_scene.dart';
import '../registration_partner_seat/partner_seat_look.dart';
import '../registration_spot/spot_atoms.dart';
import '../registration_spot/spot_glyph.dart';
import '../registration_spot/spot_look.dart';
import '../registration_spot/spot_text.dart';

/// Onde e quando, a categoria e o prêmio. O torneio se toca.
class PartnerInviteInfo extends StatelessWidget {
  const PartnerInviteInfo({
    super.key,
    required this.copy,
    required this.onTournament,
  });

  final PartnerInviteCopy copy;
  final VoidCallback? onTournament;

  static const int _longName = 28;

  /// O nome começa na altura do bojo do lugar e não pode entrar embaixo dele.
  static const double _nameWidth = 184;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    final name = copy.tournamentName;
    final category = copy.categoryTitle;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (name != null)
          SpotPressable(
            key: const Key('partner-invite-tournament'),
            radius: 12,
            label: [
              'Abrir o torneio $name',
              copy.dateLabel,
              copy.place,
            ].where((part) => part.isNotEmpty).join(', '),
            onTap: onTournament,
            child: _tournament(palette, name),
          ),
        if (category != null) ...[
          const SizedBox(height: 11),
          Text(
            category,
            style: SpotText.sora(
              14,
              color: palette.text,
              spacing: -0.35,
              line: 19,
            ),
          ),
          for (final note in copy.categoryNotes)
            Text(note, style: _support(palette)),
        ],
      ],
    );
  }

  Widget _tournament(SpotPalette palette, String name) {
    final size = name.length > _longName ? 16.0 : 20.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _nameWidth),
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(text: name),
                // Preso à última palavra: sozinha na linha a seta some.
                const TextSpan(text: '\u2060'),
                WidgetSpan(
                  alignment: PlaceholderAlignment.middle,
                  child: Padding(
                    padding: const EdgeInsets.only(left: 5),
                    child: SpotIcon(
                      SpotGlyph.chevron,
                      size: 15,
                      color: palette.support,
                      stroke: 3,
                    ),
                  ),
                ),
              ],
            ),
            maxLines: 5,
            overflow: TextOverflow.ellipsis,
            style: SpotText.sora(
              size,
              weight: FontWeight.w800,
              color: palette.text,
              spacing: -0.04 * size,
              line: size * 1.22,
            ),
          ),
        ),
        if (copy.dateLabel.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              copy.dateLabel,
              style: SpotText.sora(
                15,
                color: palette.text,
                spacing: -0.35,
                line: 20,
              ),
            ),
          ),
        if (copy.place.isNotEmpty)
          Text(
            copy.place,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: _support(palette),
          ),
      ],
    );
  }
}

TextStyle _support(SpotPalette palette, {double px = 13, double line = 18}) =>
    SpotText.sora(
      px,
      weight: FontWeight.w500,
      color: palette.support,
      spacing: -0.25,
      line: line,
    );

/// "Sua parte", o que falta no perfil, ou o erro no lugar dos dois.
class PartnerInviteShare extends StatelessWidget {
  const PartnerInviteShare({super.key, required this.scene});

  final PartnerInviteScene scene;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    // Com a recusa aberta, o erro é dela e aparece no painel.
    if (scene.error case final error? when scene.isInvite) {
      return _Failure(error: error);
    }
    final money = scene.copy.money(missing: scene.missing);
    final label = money.label;
    final value = money.value;
    final size = money.isMissing
        ? 17.0
        : scene.copy.isSubstitution
        ? 24.0
        : 30.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label != null)
          Text(
            label,
            style: SpotText.sora(
              13,
              weight: FontWeight.w600,
              color: money.isMissing ? palette.pending : palette.support,
              spacing: -0.2,
              line: 17,
            ),
          ),
        if (value != null)
          Text(
            value,
            style: SpotText.sora(
              size,
              weight: FontWeight.w800,
              color: palette.text,
              spacing: money.isMissing ? -0.5 : -1,
              line: (size * 1.28).roundToDouble(),
            ),
          ),
        const SizedBox(height: 5),
        Text(
          money.note,
          style: SpotText.sora(
            12.5,
            weight: FontWeight.w500,
            color: PartnerSeatLook.value(palette),
            spacing: -0.2,
            line: 17,
          ),
        ),
      ],
    );
  }
}

class _Failure extends StatelessWidget {
  const _Failure({required this.error});

  final PartnerInviteError error;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    return Semantics(
      liveRegion: true,
      container: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SpotIcon(
            SpotGlyph.alert,
            size: 26,
            color: palette.error,
            stroke: 2.2,
          ),
          const SizedBox(height: 8),
          Text(
            error.message,
            style: SpotText.sora(
              15,
              color: palette.error,
              spacing: -0.35,
              line: 20,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            error.note,
            style: SpotText.sora(
              12.5,
              weight: FontWeight.w500,
              color: PartnerSeatLook.value(palette),
              spacing: -0.2,
              line: 17,
            ),
          ),
        ],
      ),
    );
  }
}

/// O que fazer com o convite que não vale mais.
class PartnerInviteGoneText extends StatelessWidget {
  const PartnerInviteGoneText({super.key, required this.gone});

  final PartnerInviteGoneCopy gone;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          gone.lead.replaceFirst(', ', ',\n'),
          style: SpotText.sora(
            20,
            weight: FontWeight.w800,
            color: palette.text,
            spacing: -0.7,
            line: 26,
          ),
        ),
        const SizedBox(height: 6),
        Text(gone.note, style: _support(palette, px: 14, line: 20)),
      ],
    );
  }
}
