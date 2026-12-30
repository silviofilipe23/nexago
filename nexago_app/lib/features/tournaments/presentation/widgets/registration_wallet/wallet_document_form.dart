import 'package:flutter/material.dart';

import '../../../../../core/validation/cpf_cnpj.dart';
import '../registration_partner_seat/partner_seat_look.dart';
import '../registration_spot/spot_atoms.dart';
import '../registration_spot/spot_glyph.dart';
import '../registration_spot/spot_text.dart';
import 'wallet_look.dart';
import 'wallet_view_data.dart';

/// O CPF de quem paga, no lugar das opções, com o teclado do aparelho.
class WalletDocumentFormView extends StatelessWidget {
  const WalletDocumentFormView({super.key, required this.form});

  final WalletDocumentForm form;

  static const double top = 30;
  static const double _field = 46;
  static const double _foot = 46;

  static double heightFor(double scale) =>
      (18 + 17 + 38) * scale + (_field - 38) + _foot + 6;

  @override
  Widget build(BuildContext context) {
    final palette = WalletPalette.of(context);
    final error = form.error;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'CPF do titular',
          style: SpotText.sora(
            14,
            color: palette.text,
            spacing: -0.3,
            line: 18,
          ),
        ),
        Semantics(
          liveRegion: error != null,
          child: PartnerSeatFitText(
            error ?? 'Obrigatório para gerar a cobrança',
            style: SpotText.sora(
              12.5,
              weight: FontWeight.w500,
              color: error == null ? palette.support : palette.errorText,
              spacing: -0.2,
              line: 17,
            ),
          ),
        ),
        Semantics(
          label: 'CPF do titular',
          textField: true,
          child: TextField(
            key: const Key('wallet-document-field'),
            controller: form.controller,
            autofocus: true,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.done,
            textAlign: TextAlign.center,
            inputFormatters: [CpfCnpjInputFormatter()],
            // Vazio, o traço cortaria o exemplo no meio.
            showCursor: form.controller.text.isNotEmpty,
            cursorColor: palette.clock,
            onChanged: (_) => form.onEdited(),
            onSubmitted: (_) => form.onSubmit(),
            style: _number(palette.text),
            decoration: InputDecoration(
              isCollapsed: true,
              filled: false,
              contentPadding: const EdgeInsets.symmetric(vertical: 4),
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              hintText: '000.000.000-00',
              hintStyle: _number(palette.placeholder),
            ),
          ),
        ),
        SizedBox(
          height: _foot,
          child: Row(
            mainAxisAlignment: form.canSave
                ? MainAxisAlignment.spaceBetween
                : MainAxisAlignment.center,
            children: [
              if (form.canSave)
                Flexible(
                  child: _SaveToggle(
                    isOn: form.isSaving,
                    onTap: form.onToggleSave,
                  ),
                ),
              SpotPressable(
                key: const Key('wallet-document-dismiss'),
                label: 'Agora não',
                radius: 14,
                onTap: form.onDismiss,
                child: SizedBox(
                  height: WalletLook.link,
                  child: Center(
                    widthFactor: 1,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Text(
                        'Agora não',
                        style: SpotText.sora(
                          14,
                          color: palette.link,
                          spacing: -0.3,
                          line: 18,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  TextStyle _number(Color color) => SpotText.sora(
    30,
    weight: FontWeight.w800,
    color: color,
    spacing: -1.2,
    line: 38,
  ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
}

class _SaveToggle extends StatelessWidget {
  const _SaveToggle({required this.isOn, required this.onTap});

  final bool isOn;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = WalletPalette.of(context);
    return Semantics(
      checked: isOn,
      child: SpotPressable(
        key: const Key('wallet-document-save'),
        label: 'Salvar como meu CPF',
        radius: 14,
        onTap: onTap,
        child: SizedBox(
          height: WalletLook.link,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 10,
            children: [
              Container(
                width: 24,
                height: 24,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  color: isOn ? palette.solid : null,
                  border: Border.all(
                    width: 2,
                    color: isOn ? palette.solid : palette.support,
                  ),
                ),
                child: isOn
                    ? SpotIcon(
                        SpotGlyph.check,
                        size: 15,
                        color: palette.onSolid,
                        stroke: 3.4,
                      )
                    : null,
              ),
              Flexible(
                child: PartnerSeatFitText(
                  'Salvar como meu CPF',
                  alignment: Alignment.centerLeft,
                  style: SpotText.sora(
                    14,
                    weight: FontWeight.w600,
                    color: palette.text,
                    spacing: -0.3,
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
}
