import 'package:flutter/material.dart';

import 'credential_atoms.dart';
import 'credential_back_controls.dart';
import 'credential_look.dart';

/// Os tamanhos de uma peça: uma linha só, ou várias quando não cabem.
class CredentialSizePicker extends StatelessWidget {
  const CredentialSizePicker({
    super.key,
    required this.title,
    required this.options,
    required this.value,
    required this.onPick,
  });

  final String title;
  final List<String> options;
  final String? value;
  final ValueChanged<String> onPick;

  static const double _inset = 3;
  static const int _maxInRow = 6;

  /// Largura de uma letra e a folga dos lados, para saber se cabe.
  static const double _letter = 10;
  static const double _air = 14;

  bool get _fitsInRow {
    const width = CredentialLook.backWidth - CredentialLook.backInset * 2;
    final each = (width - _inset * 2) / options.length;
    return options.length <= _maxInRow &&
        options.every((o) => o.length * _letter + _air <= each);
  }

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    label: 'Tamanho, $title',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CredentialFieldLabel(title),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.all(_inset),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(17),
            // A sombra de dentro, no alto do trilho.
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0x2B131316), Color(0x17131316)],
              stops: [0, 0.08],
            ),
          ),
          child: _fitsInRow
              ? Row(
                  children: [
                    for (final option in options)
                      Expanded(child: _option(option)),
                  ],
                )
              : Wrap(
                  children: [
                    for (final option in options)
                      IntrinsicWidth(child: _option(option)),
                  ],
                ),
        ),
      ],
    ),
  );

  Widget _option(String option) => _SizeOption(
    text: option,
    label: '$title $option',
    isSelected: option == value,
    onTap: () => onPick(option),
  );
}

class _SizeOption extends StatelessWidget {
  const _SizeOption({
    required this.text,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final String text;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  static const double _height = 46;
  static const Duration _time = Duration(milliseconds: 180);
  static const Color _ink = Color(0xFF2A2A31);

  @override
  Widget build(BuildContext context) => CredentialPressable(
    label: label,
    isSelected: isSelected,
    onTap: onTap,
    child: AnimatedContainer(
      duration: CredentialLook.motion(context, _time),
      curve: CredentialLook.curve,
      height: _height,
      constraints: const BoxConstraints(minWidth: CredentialLook.minTarget),
      padding: const EdgeInsets.symmetric(horizontal: 7),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        color: isSelected ? CredentialLook.ink : const Color(0x00131316),
        boxShadow: [
          if (isSelected)
            const BoxShadow(
              color: Color(0x4D131316),
              offset: Offset(0, 3),
              blurRadius: 8,
            ),
        ],
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          text,
          maxLines: 1,
          style: CredentialLook.sora(
            14.5,
            color: isSelected ? Colors.white : _ink,
            spacing: -0.3,
            line: 18,
          ),
        ),
      ),
    ),
  );
}
