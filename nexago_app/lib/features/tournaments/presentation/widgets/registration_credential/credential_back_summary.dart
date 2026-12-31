import 'package:flutter/material.dart';

import '../../../domain/registration_credential/credential_actions.dart';
import '../../../domain/registration_credential/credential_back.dart';
import '../../../domain/registration_credential/credential_front.dart';
import '../../../domain/registration_credential/credential_models.dart';
import '../../../domain/registration_credential/credential_scene.dart';
import 'credential_atoms.dart';
import 'credential_back_kits.dart';
import 'credential_back_parts.dart';
import 'credential_icon.dart';
import 'credential_look.dart';

/// O verso em repouso: os uniformes, o dinheiro, os recados e as saídas.
class CredentialBackSummary extends StatelessWidget {
  const CredentialBackSummary({
    super.key,
    required this.scene,
    required this.height,
    required this.onUniform,
    required this.onAction,
  });

  final CredentialScene scene;

  /// O espaço que há; o que passar dele rola.
  final double height;
  final VoidCallback onUniform;
  final ValueChanged<CredentialAction> onAction;

  @override
  Widget build(BuildContext context) {
    final back = scene.back;
    final kit = scene.uniform;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (kit != null)
          Expanded(
            child: Center(
              child: CredentialKits(
                credential: scene.credential,
                rules: kit.rules,
                space: _kitSpace,
              ),
            ),
          ),
        if (back.uniformButton case final label?)
          _UniformButton(
            label: label,
            isPending: !(kit?.isChosen ?? true),
            onTap: onUniform,
          ),
        const SizedBox(height: 16),
        _Money(back: back, isLarge: kit == null),
        if (back.parts.isNotEmpty) ...[
          const SizedBox(height: 8),
          CredentialParts(
            parts: back.parts,
            kind: scene.credential.kind,
            hasKit: kit != null,
            hasNotes: back.notes.isNotEmpty,
          ),
        ],
        for (final note in back.notes) ...[
          const SizedBox(height: 10),
          _NoteCard(note: note, onAction: onAction),
        ],
        if (kit == null) const Spacer(),
        const SizedBox(height: 12),
        _Exits(exits: back.exits, onAction: onAction),
      ],
    );
  }

  // Alturas aproximadas do que fica embaixo das camisas, para elas usarem o
  // que sobra em vez de empurrar as saídas para fora.
  static const double _exitsBlock = 76;
  static const double _buttonBlock = 56;
  static const double _moneyBlock = 49;
  static const double _noteBlock = 51;
  static const double _noteLine = 17;
  static const int _noteLetters = 44;

  double get _kitSpace {
    final back = scene.back;
    final rows = CredentialParts.rowsFor(back.parts.length);
    final isTeam = scene.credential.kind == CredentialKind.team;
    final notes = back.notes.fold<double>(
      0,
      (sum, n) =>
          sum + _noteBlock + _noteLine * (n.text.length / _noteLetters).ceil(),
    );
    return height -
        _exitsBlock -
        _moneyBlock -
        (back.uniformButton == null ? 0 : _buttonBlock) -
        rows * CredentialParts.rowHeight(isTeam: isTeam) -
        notes;
  }
}

class _UniformButton extends StatelessWidget {
  const _UniformButton({
    required this.label,
    required this.isPending,
    required this.onTap,
  });

  final String label;

  /// Falta escolher: é o que a tela pede.
  final bool isPending;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ink = isPending ? CredentialLook.onCta : CredentialLook.text;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Center(
        child: CredentialPressable(
          label: label,
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 46),
            padding: const EdgeInsets.fromLTRB(18, 8, 22, 8),
            decoration: ShapeDecoration(
              shape: const StadiumBorder(),
              color: isPending ? CredentialLook.cta.last : CredentialLook.ink,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 9,
              children: [
                CredentialIcon(
                  CredentialGlyph.pencil,
                  size: 19,
                  color: ink,
                  stroke: 2.1,
                ),
                Flexible(
                  child: Text(
                    label,
                    style: CredentialLook.sora(
                      14.5,
                      color: ink,
                      spacing: -0.3,
                      line: 18,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Money extends StatelessWidget {
  const _Money({required this.back, required this.isLarge});

  final CredentialBack back;
  final bool isLarge;

  @override
  Widget build(BuildContext context) {
    final px = isLarge ? 40.0 : 20.0;
    return MergeSemantics(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        spacing: 10,
        children: [
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                back.total,
                maxLines: 1,
                style: CredentialLook.sora(
                  px,
                  weight: FontWeight.w800,
                  color: CredentialLook.ink,
                  spacing: -0.9,
                  line: px * 1.25,
                  hasFigures: true,
                ),
              ),
            ),
          ),
          Text(
            back.balance,
            style: CredentialLook.sora(
              13,
              color: CredentialLook.inkTone(back.balanceTone),
              line: 17,
              hasFigures: true,
            ),
          ),
        ],
      ),
    );
  }
}

class _NoteCard extends StatelessWidget {
  const _NoteCard({required this.note, required this.onAction});

  final CredentialNote note;
  final ValueChanged<CredentialAction> onAction;

  static const Color _text = Color(0xFF3C3C45);

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(16),
      color: switch (note.tone) {
        CredentialTone.good => CredentialLook.goodFill,
        CredentialTone.warning => CredentialLook.warningFill,
        CredentialTone.danger => CredentialLook.dangerFill,
        CredentialTone.neutral => CredentialLook.neutralFill,
      },
    ),
    child: Row(
      spacing: 10,
      children: [
        Expanded(child: MergeSemantics(child: _words())),
        if (note.button case final button?) _button(button),
      ],
    ),
  );

  Widget _words() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 1,
    children: [
      Text(
        note.title,
        style: CredentialLook.sora(
          13.5,
          color: CredentialLook.ink,
          spacing: -0.3,
          line: 18,
        ),
      ),
      if (note.text.isNotEmpty)
        Text(
          note.text,
          style: CredentialLook.sora(
            12.5,
            weight: FontWeight.w500,
            color: _text,
            spacing: -0.15,
            line: 17,
          ),
        ),
    ],
  );

  Widget _button(CredentialButton button) => CredentialPressable(
    label: button.spoken ?? button.label,
    onTap: () => onAction(button.action),
    child: Container(
      height: CredentialLook.minTarget,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      alignment: Alignment.center,
      decoration: const ShapeDecoration(
        shape: StadiumBorder(),
        color: CredentialLook.ink,
      ),
      child: Text(
        button.label,
        style: CredentialLook.sora(13, color: CredentialLook.text, line: 17),
      ),
    ),
  );
}

class _Exits extends StatelessWidget {
  const _Exits({required this.exits, required this.onAction});

  final List<CredentialButton> exits;
  final ValueChanged<CredentialAction> onAction;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 6,
    children: [for (final exit in exits) Expanded(child: _exit(exit))],
  );

  Widget _exit(CredentialButton exit) => CredentialPressable(
    label: exit.spoken ?? exit.label,
    onTap: () => onAction(exit.action),
    child: Container(
      height: 64,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0x29131316)),
      ),
      child: Flex(
        direction: exits.length == 1 ? Axis.horizontal : Axis.vertical,
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: 5,
        children: [
          CredentialIcon(exit.glyph, size: 21, color: _ink),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                exit.label,
                maxLines: 1,
                style: CredentialLook.sora(
                  12.5,
                  color: _ink,
                  spacing: -0.25,
                  line: 16,
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );

  static const Color _ink = Color(0xFF2A2A31);
}
