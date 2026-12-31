import 'package:flutter/material.dart';

import '../../../../domain/partner_swap/partner_swap_copy.dart';
import '../../registration_partner_seat/partner_seat_look.dart';
import '../../registration_spot/spot_atoms.dart';
import '../../registration_spot/spot_glyph.dart';
import '../../registration_spot/spot_look.dart';
import '../../registration_spot/spot_recess.dart';
import '../../registration_spot/spot_text.dart';
import '../partner_swap_button.dart';
import '../partner_swap_look.dart';

const double _actionHeight = 58;
const double _actionText = 15.5;
const double _iconScale = 1.15;

/// O que fazer enquanto a resposta não vem.
class PartnerSwapWaitActions extends StatelessWidget {
  const PartnerSwapWaitActions({
    super.key,
    required this.copy,
    required this.reminderWait,
    required this.isReminding,
    required this.onRemind,
    required this.onMessage,
    required this.onCancel,
  });

  final PartnerSwapCopy copy;

  /// "Outro em 6 horas"; `null` quando já dá para lembrar.
  final String? reminderWait;
  final bool isReminding;
  final VoidCallback onRemind;
  final VoidCallback onMessage;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    spacing: 8,
    children: [
      Row(
        spacing: 8,
        children: [
          Expanded(flex: 167, child: _reminder()),
          Expanded(
            flex: 183,
            child: PartnerSwapButton(
              label: PartnerSwapCopy.message,
              kind: PartnerSwapButtonKind.quiet,
              // Na fonte grande o texto inteiro vale mais do que o ícone.
              leading: SpotLook.systemScale(context) > _iconScale
                  ? null
                  : SpotGlyph.share,
              height: _actionHeight,
              textSize: 14.5,
              onTap: onMessage,
            ),
          ),
        ],
      ),
      _CancelLink(onTap: onCancel),
    ],
  );

  Widget _reminder() => switch (reminderWait) {
    final wait? => _ReminderSent(wait: wait),
    null => PartnerSwapButton(
      label: copy.remind,
      leading: SpotGlyph.bell,
      height: _actionHeight,
      textSize: _actionText,
      isBusy: isReminding,
      onTap: onRemind,
    ),
  };
}

/// O lembrete saiu; o próximo só depois da pausa.
class _ReminderSent extends StatelessWidget {
  const _ReminderSent({required this.wait});

  final String wait;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    return Semantics(
      container: true,
      liveRegion: true,
      label: 'Lembrete enviado. $wait',
      excludeSemantics: true,
      child: SpotRecess(
        radius: PartnerSwapLook.buttonRadius,
        depth: 4,
        child: Container(
          constraints: const BoxConstraints(minHeight: _actionHeight),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            spacing: 8,
            children: [
              SpotIcon(
                SpotGlyph.check,
                size: 20,
                color: palette.pending,
                stroke: 2.6,
              ),
              Expanded(child: _texts(palette)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _texts(SpotPalette palette) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      PartnerSeatFitText(
        'Lembrete enviado',
        alignment: Alignment.centerLeft,
        style: SpotText.sora(
          13.5,
          color: palette.text,
          spacing: -0.3,
          line: 18,
        ),
      ),
      PartnerSeatFitText(
        wait,
        alignment: Alignment.centerLeft,
        style: SpotText.sora(
          12,
          weight: FontWeight.w500,
          color: palette.support,
          spacing: -0.2,
          line: 16,
        ),
      ),
    ],
  );
}

class _CancelLink extends StatelessWidget {
  const _CancelLink({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => SpotPressable(
    label: PartnerSwapCopy.cancel,
    onTap: onTap,
    radius: PartnerSwapLook.buttonRadius,
    child: Container(
      constraints: const BoxConstraints(minHeight: 48),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
      child: Center(
        widthFactor: 1,
        heightFactor: 1,
        child: Text(
          PartnerSwapCopy.cancel,
          style: SpotText.sora(
            14.5,
            color: SpotPalette.of(context).error,
            spacing: -0.4,
            line: 19,
          ),
        ),
      ),
    ),
  );
}

/// A pergunta antes de desfazer, no lugar das notas.
class PartnerSwapCancelAsk extends StatelessWidget {
  const PartnerSwapCancelAsk({super.key, required this.copy});

  final PartnerSwapCopy copy;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        SpotLook.textInset,
        20,
        SpotLook.textInset,
        0,
      ),
      child: Semantics(
        container: true,
        liveRegion: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            Text(
              PartnerSwapCopy.cancelTitle,
              style: SpotText.sora(
                22,
                weight: FontWeight.w800,
                color: palette.text,
                spacing: -0.9,
                line: 27,
              ),
            ),
            Text(
              copy.cancelNote,
              style: SpotText.sora(
                14,
                weight: FontWeight.w500,
                color: PartnerSwapLook.reading(palette),
                spacing: -0.25,
                line: 20,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class PartnerSwapCancelActions extends StatelessWidget {
  const PartnerSwapCancelActions({
    super.key,
    required this.isBusy,
    required this.onKeep,
    required this.onCancel,
  });

  final bool isBusy;
  final VoidCallback onKeep;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 8,
    children: [
      Expanded(
        child: PartnerSwapButton(
          label: PartnerSwapCopy.keep,
          kind: PartnerSwapButtonKind.quiet,
          height: _actionHeight,
          textSize: _actionText,
          onTap: isBusy ? null : onKeep,
        ),
      ),
      Expanded(
        child: PartnerSwapButton(
          label: isBusy ? 'Cancelando' : PartnerSwapCopy.cancel,
          kind: PartnerSwapButtonKind.danger,
          height: _actionHeight,
          textSize: _actionText,
          isBusy: isBusy,
          onTap: onCancel,
        ),
      ),
    ],
  );
}
