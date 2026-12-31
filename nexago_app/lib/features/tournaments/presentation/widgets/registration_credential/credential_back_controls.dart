import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'credential_atoms.dart';
import 'credential_look.dart';

enum CredentialWideKind { primary, danger, outline }

/// O botão da largura do verso. Sem [onTap], fica apagado; com [isBusy],
/// mantém a cor e não responde.
class CredentialWideButton extends StatelessWidget {
  const CredentialWideButton({
    super.key,
    required this.label,
    required this.onTap,
    this.kind = CredentialWideKind.primary,
    this.isBusy = false,
  });

  final String label;
  final VoidCallback? onTap;
  final CredentialWideKind kind;
  final bool isBusy;

  static const double _height = 56;
  static const double _outlineHeight = 52;
  static const double _radius = 20;
  static const Color _off = Color(0x1A131316);

  @override
  Widget build(BuildContext context) {
    final isOutline = kind == CredentialWideKind.outline;
    final isOff = onTap == null && !isBusy && !isOutline;
    return CredentialPressable(
      label: label,
      onTap: isBusy ? null : onTap,
      child: AnimatedContainer(
        duration: CredentialLook.motion(context, CredentialLook.tint),
        curve: CredentialLook.curve,
        constraints: BoxConstraints(
          minHeight: isOutline ? _outlineHeight : _height,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        alignment: Alignment.center,
        decoration: _decoration(isOff),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: CredentialLook.sora(
            isOutline ? 15 : 16,
            weight: isOutline ? FontWeight.w700 : FontWeight.w800,
            color: isOff
                ? CredentialLook.inkSupport
                : switch (kind) {
                    CredentialWideKind.primary => CredentialLook.onCta,
                    CredentialWideKind.danger => Colors.white,
                    CredentialWideKind.outline => CredentialLook.ink,
                  },
            spacing: isOutline ? -0.3 : -0.4,
            line: 20,
          ),
        ),
      ),
    );
  }

  BoxDecoration _decoration(bool isOff) {
    final radius = BorderRadius.circular(_radius);
    if (isOff) return BoxDecoration(borderRadius: radius, color: _off);
    return switch (kind) {
      CredentialWideKind.primary => BoxDecoration(
        borderRadius: radius,
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: CredentialLook.cta,
          stops: CredentialLook.ctaStops,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x52FF6A1A),
            offset: Offset(0, 8),
            blurRadius: 18,
          ),
        ],
      ),
      CredentialWideKind.danger => BoxDecoration(
        borderRadius: radius,
        color: CredentialLook.danger,
      ),
      CredentialWideKind.outline => BoxDecoration(
        borderRadius: radius,
        border: Border.all(color: CredentialLook.hairline),
      ),
    };
  }
}

/// O nome de um campo; o leitor de tela já ouve o do próprio campo.
class CredentialFieldLabel extends StatelessWidget {
  const CredentialFieldLabel(this.text, {super.key, this.px = 13});

  final String text;
  final double px;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Text(
      text,
      style: CredentialLook.sora(px, color: CredentialLook.ink, line: 18),
    ),
  );
}

/// Um campo branco sobre o verso, com botões opcionais dos lados.
class CredentialField extends StatefulWidget {
  const CredentialField({
    super.key,
    required this.controller,
    required this.label,
    required this.style,
    required this.formatters,
    required this.action,
    this.keyboard = TextInputType.text,
    this.capitalization = TextCapitalization.none,
    this.hint,
    this.radius = 16,
    this.height = 50,
    this.isMultiline = false,
    this.isEnabled = true,
    this.isWord = false,
    this.align = TextAlign.start,
    this.padding = const EdgeInsets.symmetric(horizontal: 13, vertical: 15),
    this.before,
    this.after,
  });

  final TextEditingController controller;

  /// Lido pelo leitor de tela.
  final String label;
  final TextStyle style;
  final List<TextInputFormatter> formatters;
  final TextInputAction action;
  final TextInputType keyboard;
  final TextCapitalization capitalization;
  final String? hint;
  final double radius;
  final double height;
  final bool isMultiline;
  final bool isEnabled;

  /// Um nome ou número: o teclado não corrige nem sugere.
  final bool isWord;
  final TextAlign align;
  final EdgeInsets padding;
  final Widget? before;
  final Widget? after;

  @override
  State<CredentialField> createState() => _CredentialFieldState();
}

class _CredentialFieldState extends State<CredentialField> {
  static const Color _focus = Color(0xFFFF8A4A);

  bool _hasFocus = false;

  @override
  Widget build(BuildContext context) => Container(
    height: widget.isMultiline ? widget.height : null,
    constraints: BoxConstraints(minHeight: widget.height),
    foregroundDecoration: BoxDecoration(
      borderRadius: BorderRadius.circular(widget.radius),
      border: Border.all(
        color: _hasFocus ? _focus : CredentialLook.hairline,
        width: _hasFocus ? 2 : 1,
      ),
    ),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(widget.radius),
      color: Colors.white,
    ),
    child: Row(
      children: [
        ?widget.before,
        Expanded(child: _input()),
        ?widget.after,
      ],
    ),
  );

  Widget _input() => Focus(
    canRequestFocus: false,
    skipTraversal: true,
    onFocusChange: (hasFocus) => setState(() => _hasFocus = hasFocus),
    child: MergeSemantics(
      child: Semantics(
        label: widget.label,
        child: TextField(
          controller: widget.controller,
          readOnly: !widget.isEnabled,
          keyboardType: widget.keyboard,
          textInputAction: widget.action,
          textCapitalization: widget.capitalization,
          autocorrect: !widget.isWord,
          enableSuggestions: !widget.isWord,
          inputFormatters: widget.formatters,
          expands: widget.isMultiline,
          maxLines: widget.isMultiline ? null : 1,
          textAlign: widget.align,
          textAlignVertical: widget.isMultiline
              ? TextAlignVertical.top
              : TextAlignVertical.center,
          cursorColor: CredentialLook.cta.last,
          style: widget.style,
          onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
          decoration: InputDecoration(
            isDense: true,
            border: InputBorder.none,
            contentPadding: widget.padding,
            hintText: widget.hint,
            hintStyle: widget.style.copyWith(color: CredentialLook.inkFaint),
          ),
        ),
      ),
    ),
  );
}
