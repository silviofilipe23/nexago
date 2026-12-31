import 'package:flutter/material.dart';

import '../../../domain/registration_credential/credential_format.dart';
import '../../../domain/registration_credential/credential_front.dart';
import '../../../domain/registration_credential/credential_scene.dart';
import 'credential_atoms.dart';
import 'credential_back_mode.dart';
import 'credential_icon.dart';
import 'credential_look.dart';

/// O título do verso e o botão que vira ou fecha.
class CredentialBackHeader extends StatelessWidget {
  const CredentialBackHeader({
    super.key,
    required this.scene,
    required this.mode,
    required this.onTap,
  });

  final CredentialScene scene;
  final CredentialBackMode mode;

  /// Nulo enquanto algo é enviado.
  final VoidCallback? onTap;

  (String, String) get _texts {
    final back = scene.back;
    final category = scene.credential.categoryName;
    final deadline = scene.uniform?.deadline;
    return switch (mode) {
      CredentialBackMode.summary => (back.title, back.subtitle),
      CredentialBackMode.uniform => (
        'Seu uniforme',
        deadline == null
            ? category
            : 'Dá para trocar até ${credentialWeekday(deadline)}',
      ),
      CredentialBackMode.cancel => (scene.cancel.title, category),
    };
  }

  @override
  Widget build(BuildContext context) {
    final (title, subtitle) = _texts;
    final uniform = scene.uniform;
    final isPending =
        mode != CredentialBackMode.cancel &&
        uniform != null &&
        uniform.isOpen &&
        !uniform.isChosen;
    final isSummary = mode == CredentialBackMode.summary;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 46),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 10,
        children: [
          Expanded(
            child: _words(
              title,
              subtitle,
              isPending ? CredentialLook.inkWarning : CredentialLook.inkSupport,
            ),
          ),
          _RoundButton(
            label: isSummary ? 'Virar para a frente' : 'Fechar sem mudar',
            glyph: isSummary ? CredentialGlyph.flip : CredentialGlyph.close,
            onTap: onTap,
          ),
        ],
      ),
    );
  }

  Widget _words(String title, String subtitle, Color color) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 2,
    children: [
      Semantics(
        header: true,
        child: Text(
          title,
          maxLines: mode == CredentialBackMode.summary ? 1 : 2,
          overflow: TextOverflow.ellipsis,
          style: CredentialLook.sora(
            21,
            weight: FontWeight.w800,
            color: CredentialLook.ink,
            spacing: -0.8,
            line: 26,
          ),
        ),
      ),
      if (subtitle.isNotEmpty)
        Text(
          subtitle,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: CredentialLook.sora(
            13,
            weight: FontWeight.w600,
            color: color,
            line: 18,
          ),
        ),
    ],
  );
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.label,
    required this.glyph,
    required this.onTap,
  });

  final String label;
  final CredentialGlyph glyph;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => CredentialPressable(
    label: label,
    onTap: onTap,
    child: Container(
      width: CredentialLook.minTarget,
      height: CredentialLook.minTarget,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        color: CredentialLook.ink,
      ),
      child: CredentialIcon(
        glyph,
        size: 21,
        color: CredentialLook.text,
        stroke: 2.1,
      ),
    ),
  );
}
