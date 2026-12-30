import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../domain/partner_swap/partner_swap_choice.dart';
import '../../../../domain/partner_swap/partner_swap_copy.dart';
import '../../../../domain/substitution_journey_logic.dart';
import '../../partner_invite_seat/partner_invite_term_panel.dart'
    show PartnerInviteSheet;
import '../../registration_spot/spot_look.dart';
import '../../registration_spot/spot_recess.dart';
import '../../registration_spot/spot_text.dart';
import '../partner_swap_button.dart';
import '../partner_swap_look.dart';

/// Por que a pessoa sai: opcional, e só o organizador lê.
class PartnerSwapReasonSheet extends StatelessWidget {
  const PartnerSwapReasonSheet({
    super.key,
    required this.copy,
    required this.choice,
    required this.note,
    required this.onReason,
    required this.onNote,
    required this.onClose,
  });

  final PartnerSwapCopy copy;
  final PartnerSwapChoice choice;
  final TextEditingController note;

  /// Tocar de novo no mesmo motivo o tira.
  final ValueChanged<String?> onReason;
  final ValueChanged<String> onNote;
  final VoidCallback onClose;

  static const double _inset = 20;

  @override
  Widget build(BuildContext context) => BlockSemantics(
    child: Stack(
      children: [
        Positioned.fill(
          child: Semantics(
            label: 'Fechar',
            button: true,
            onTap: onClose,
            child: GestureDetector(
              onTap: onClose,
              behavior: HitTestBehavior.opaque,
              child: const ColoredBox(color: Color(0x99000000)),
            ),
          ),
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: SpotLook.columnWidth),
            child: PartnerInviteSheet(
              label: copy.reasonTitle,
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  _inset,
                  24,
                  _inset,
                  math.max(MediaQuery.paddingOf(context).bottom + 8, 20),
                ),
                child: _content(context),
              ),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _content(BuildContext context) {
    final palette = SpotPalette.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          spacing: 12,
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  copy.reasonTitle,
                  style: SpotText.sora(
                    22,
                    weight: FontWeight.w800,
                    color: palette.text,
                    spacing: -0.8,
                    line: 28,
                  ),
                ),
              ),
            ),
            Text('Opcional', style: _small(palette)),
          ],
        ),
        const SizedBox(height: 4),
        Text(PartnerSwapCopy.reasonDestination, style: _small(palette)),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final MapEntry(:key, :value)
                in substitutionReasonLabels.entries)
              _Chip(
                key: ValueKey('reason-$key'),
                label: value,
                isOn: choice.reason == key,
                onTap: () => onReason(choice.reason == key ? null : key),
              ),
          ],
        ),
        const SizedBox(height: 14),
        _NoteField(controller: note, onChanged: onNote),
        const SizedBox(height: 16),
        PartnerSwapButton(
          key: const Key('partner-swap-reason-done'),
          kind: PartnerSwapButtonKind.solid,
          label: 'Pronto',
          height: 56,
          onTap: onClose,
        ),
      ],
    );
  }

  static TextStyle _small(SpotPalette palette) => SpotText.sora(
    13,
    weight: FontWeight.w500,
    color: PartnerSwapLook.note(palette),
    spacing: -0.25,
    line: 19,
  );
}

class _Chip extends StatelessWidget {
  const _Chip({
    super.key,
    required this.label,
    required this.isOn,
    required this.onTap,
  });

  final String label;
  final bool isOn;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    return Semantics(
      container: true,
      button: true,
      selected: isOn,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: SpotLook.motion(context, SpotLook.light),
          constraints: const BoxConstraints(minHeight: SpotLook.minTarget),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            color: isOn ? palette.text : palette.text.withValues(alpha: 0.09),
          ),
          child: Text(
            label,
            style: SpotText.sora(
              14.5,
              color: isOn
                  ? (palette.isDark ? SpotLook.ink : Colors.white)
                  : palette.text,
              spacing: -0.35,
              line: 22,
            ),
          ),
        ),
      ),
    );
  }
}

class _NoteField extends StatelessWidget {
  const _NoteField({required this.controller, required this.onChanged});

  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  static const String _hint = 'Recado para o organizador';

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    TextStyle style(Color color, double px) => SpotText.sora(
      px,
      weight: FontWeight.w500,
      color: color,
      spacing: -0.25,
      line: px + 6,
    );
    return SpotRecess(
      radius: 22,
      depth: 3,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
        child: TextField(
          key: const Key('partner-swap-note'),
          controller: controller,
          onChanged: onChanged,
          minLines: 2,
          maxLines: 4,
          maxLength: PartnerSwapChoice.noteLimit,
          textCapitalization: TextCapitalization.sentences,
          cursorColor: palette.badge,
          style: style(palette.text, 15),
          decoration: InputDecoration(
            isDense: true,
            filled: false,
            contentPadding: EdgeInsets.zero,
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            hintText: _hint,
            hintStyle: style(PartnerSwapLook.note(palette), 15),
            counterStyle: style(PartnerSwapLook.note(palette), 12),
          ),
        ),
      ),
    );
  }
}
