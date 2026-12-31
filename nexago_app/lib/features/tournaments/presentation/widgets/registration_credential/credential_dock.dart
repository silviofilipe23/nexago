import 'package:flutter/material.dart';

import '../../../domain/registration_credential/credential_actions.dart';
import 'credential_atoms.dart';
import 'credential_icon.dart';
import 'credential_look.dart';

/// O que dá para fazer, embaixo da credencial.
class CredentialDockBar extends StatelessWidget {
  const CredentialDockBar({
    super.key,
    required this.dock,
    required this.onAction,
  });

  final CredentialDock dock;
  final ValueChanged<CredentialAction> onAction;

  static const double _knob = 60;

  @override
  Widget build(BuildContext context) {
    final main = dock.main;
    return main == null ? _knobs(context) : _withMain(context, main);
  }

  Widget _withMain(BuildContext context, CredentialButton main) => Padding(
    padding: const EdgeInsets.only(top: 16),
    child: Row(
      children: [
        Expanded(
          child: CredentialCta(
            label: main.label,
            onTap: () => onAction(main.action),
          ),
        ),
        for (final button in dock.others) ...[
          const SizedBox(width: 10),
          CredentialPressable(
            label: button.spoken ?? button.label,
            onTap: () => onAction(button.action),
            child: _disc(context, button),
          ),
        ],
      ],
    ),
  );

  Widget _knobs(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final button in dock.others)
        Flexible(
          child: SizedBox(
            width: 104,
            child: CredentialPressable(
              label: button.spoken ?? button.label,
              onTap: () => onAction(button.action),
              child: Column(
                children: [
                  _disc(context, button),
                  const SizedBox(height: 7),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        button.label,
                        maxLines: 1,
                        style: CredentialLook.sora(
                          12.5,
                          weight: FontWeight.w600,
                          color: CredentialRoom.of(context).text,
                          line: 16,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
    ],
  );

  Widget _disc(BuildContext context, CredentialButton button) {
    final room = CredentialRoom.of(context);
    return Container(
      width: _knob,
      height: _knob,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: room.knobEdge),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: room.knob,
        ),
      ),
      child: CredentialIcon(button.glyph, size: 24, color: room.text),
    );
  }
}

/// O botão laranja. Só existe um na tela.
class CredentialCta extends StatelessWidget {
  const CredentialCta({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => CredentialPressable(
    label: label,
    onTap: onTap,
    child: Container(
      constraints: const BoxConstraints(minHeight: 60),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: CredentialLook.ctaStops,
          colors: CredentialLook.cta,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x4DFF6A1A),
            offset: Offset(0, 10),
            blurRadius: 26,
          ),
        ],
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          label,
          maxLines: 1,
          style: CredentialLook.sora(
            16,
            weight: FontWeight.w800,
            color: CredentialLook.onCta,
            spacing: -0.45,
            line: 22,
          ),
        ),
      ),
    ),
  );
}
