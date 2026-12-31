import 'package:flutter/material.dart';

import '../registration_spot/spot_atoms.dart';
import '../registration_spot/spot_look.dart';
import '../registration_spot/spot_text.dart';
import 'partner_swap_button.dart';
import 'partner_swap_look.dart';
import 'partner_swap_pieces.dart';
import 'partner_swap_shell.dart';

/// Uma tela da troca só com um recado e o que fazer com ele.
class PartnerSwapMessage extends StatelessWidget {
  const PartnerSwapMessage({
    super.key,
    required this.title,
    required this.note,
    required this.actionLabel,
    required this.onAction,
    required this.onBack,
  });

  final List<String> title;
  final String note;
  final String actionLabel;
  final VoidCallback onAction;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    return PartnerSwapShell(
      tone: PartnerSwapTone.rest,
      header: PartnerSwapHeader(title: 'Trocar quem joga', onBack: onBack),
      stage: Padding(
        padding: const EdgeInsets.fromLTRB(
          SpotLook.textInset,
          32,
          SpotLook.textInset,
          48,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            PartnerSwapTitle(lines: title),
            Text(
              note,
              style: SpotText.sora(
                14,
                weight: FontWeight.w500,
                color: PartnerSwapLook.reading(palette),
                spacing: -0.25,
                line: 21,
              ),
            ),
          ],
        ),
      ),
      footer: SizedBox(
        width: double.infinity,
        child: PartnerSwapButton(
          label: actionLabel,
          kind: PartnerSwapButtonKind.quiet,
          onTap: onAction,
        ),
      ),
    );
  }
}

/// Enquanto a inscrição não chega, com a saída à mão.
class PartnerSwapLoading extends StatelessWidget {
  const PartnerSwapLoading({super.key, required this.onBack});

  final VoidCallback onBack;

  static const double _height = 300;

  @override
  Widget build(BuildContext context) => PartnerSwapShell(
    tone: PartnerSwapTone.rest,
    header: PartnerSwapHeader(title: 'Trocar quem joga', onBack: onBack),
    stage: SizedBox(
      height: _height,
      child: Center(
        child: Semantics(
          label: 'Carregando a inscrição',
          child: SpotSpinner(
            size: 34,
            stroke: 4,
            color: SpotPalette.of(context).support,
          ),
        ),
      ),
    ),
  );
}
