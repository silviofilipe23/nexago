import 'package:flutter/material.dart';

import '../../../domain/registration_credential/credential_front.dart';
import 'credential_dock.dart';
import 'credential_front_parts.dart';
import 'credential_lanyard.dart';
import 'credential_layout.dart';
import 'credential_look.dart';
import 'credential_room.dart';
import 'credential_top.dart';

/// Uma credencial em branco: enquanto carrega, ou quando não há o que mostrar.
class CredentialBlank extends StatelessWidget {
  const CredentialBlank({
    super.key,
    required this.onBack,
    this.title,
    this.message,
    this.button,
    this.onButton,
  });

  final VoidCallback onBack;

  /// Sem título, está carregando.
  final String? title;
  final String? message;
  final String? button;
  final VoidCallback? onButton;

  static const double _left = 18 + CredentialLayout.alone;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Stack(
      children: [
        const Positioned.fill(child: CredentialBackdrop(tone: null)),
        Positioned.fill(
          child: CredentialCanvas(builder: (_, layout) => _column(layout)),
        ),
      ],
    ),
  );

  Widget _column(CredentialLayout layout) => Stack(
    clipBehavior: Clip.none,
    children: [
      Positioned(
        left: _left,
        top: layout.cardTop,
        width: CredentialLook.front.width,
        height: layout.cardHeight,
        child: _card(),
      ),
      Positioned(
        left: 168 + CredentialLayout.alone - CredentialLanyard.center,
        top: layout.cardTop - 160,
        child: const ExcludeSemantics(
          child: CredentialLanyard(
            word: 'NEXAGO',
            color: CredentialLook.silver,
          ),
        ),
      ),
      Positioned(
        left: 16,
        top: layout.headerTop,
        child: CredentialGlassButton(
          glyph: CredentialGlyph.back,
          label: 'Voltar',
          onTap: onBack,
        ),
      ),
      if (button case final button?)
        Positioned(
          left: 16,
          right: 16,
          top: layout.dockTop + 16,
          child: CredentialCta(label: button, onTap: onButton),
        ),
    ],
  );

  Widget _card() => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(CredentialLook.frontRadius),
      border: Border.all(color: const Color(0x4DFFFFFF), width: 1.5),
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF2B2A2E), Color(0xFF151517)],
      ),
      boxShadow: const [
        BoxShadow(
          color: Color(0x66000000),
          offset: Offset(0, 24),
          blurRadius: 44,
        ),
      ],
    ),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(24, 18, 24, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Center(child: CredentialSlot()),
          const Spacer(),
          if (title case final title?) ...[
            Semantics(
              header: true,
              child: Text(
                title,
                style: CredentialLook.sora(
                  24,
                  weight: FontWeight.w800,
                  color: CredentialLook.text,
                  spacing: -0.7,
                  line: 29,
                ),
              ),
            ),
            if (message case final message?) ...[
              const SizedBox(height: 10),
              Text(
                message,
                style: CredentialLook.sora(
                  15,
                  weight: FontWeight.w500,
                  color: CredentialLook.support,
                  line: 22,
                ),
              ),
            ],
          ] else
            Semantics(label: 'Carregando a inscrição', child: _bars()),
        ],
      ),
    ),
  );

  Widget _bars() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 12,
    children: [
      for (final width in const [180.0, 220.0, 120.0])
        Container(
          width: width,
          height: 16,
          decoration: BoxDecoration(
            color: const Color(0x1FFFFFFF),
            borderRadius: BorderRadius.circular(8),
          ),
        ),
    ],
  );
}
