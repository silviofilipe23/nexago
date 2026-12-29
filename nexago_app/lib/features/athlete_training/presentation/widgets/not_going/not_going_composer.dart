import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../athlete/presentation/widgets/class_ticket/class_ticket_look.dart';
import 'not_going_glyph.dart';
import 'not_going_look.dart';

/// O máximo que o servidor guarda da mensagem.
const int kNotGoingMessageMax = 280;

/// A barra de escrever a mensagem opcional.
class NotGoingComposer extends StatelessWidget {
  const NotGoingComposer({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.enabled,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool enabled;

  static const double _minHeight = 48;
  static const int _maxLines = 3;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([controller, focusNode]),
    builder: (context, _) {
      final colors = context.themeColors;
      final hasFocus = focusNode.hasFocus;
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: enabled ? focusNode.requestFocus : null,
        child: Container(
          constraints: const BoxConstraints(minHeight: _minHeight),
          padding: const EdgeInsets.fromLTRB(16, 14, 18, 14),
          decoration: BoxDecoration(
            color: NotGoingLook.field(colors),
            borderRadius: BorderRadius.circular(_minHeight / 2),
          ),
          foregroundDecoration: BoxDecoration(
            borderRadius: BorderRadius.circular(_minHeight / 2),
            border: Border.all(
              color: colors.onSurface.withValues(alpha: hasFocus ? 0.44 : 0.16),
              width: hasFocus ? 1.5 : 1,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(child: _input(colors)),
              _Counter(length: controller.text.characters.length),
            ],
          ),
        ),
      );
    },
  );

  Widget _input(AppThemeColors colors) {
    TextStyle style(Color color) => ClassTicketText.sora(
      14,
      weight: FontWeight.w500,
      color: color,
      spacing: -0.2,
      line: 20,
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: NotGoingIcon(
            NotGoingGlyph.pencil,
            size: 18,
            color: NotGoingLook.support(colors),
            stroke: 2,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: TextField(
            key: const Key('training-not-going-message'),
            controller: controller,
            focusNode: focusNode,
            enabled: enabled,
            minLines: 1,
            maxLines: _maxLines,
            maxLength: kNotGoingMessageMax,
            // O recado é uma frase: a tecla de baixo conclui em vez de pular
            // linha, e a quebra colada vira espaço.
            keyboardType: TextInputType.text,
            textInputAction: TextInputAction.done,
            textCapitalization: TextCapitalization.sentences,
            inputFormatters: [
              FilteringTextInputFormatter.deny(
                RegExp(r'\s*\n\s*'),
                replacementString: ' ',
              ),
            ],
            style: style(colors.onSurface),
            decoration: InputDecoration.collapsed(
              hintText: 'Mensagem opcional para o professor…',
              hintMaxLines: 1,
              hintStyle: style(NotGoingLook.support(colors)),
            ).copyWith(counterText: ''),
          ),
        ),
      ],
    );
  }
}

/// Quanto já foi escrito, só quando o limite está perto.
class _Counter extends StatelessWidget {
  const _Counter({required this.length});

  final int length;

  static const int _showFrom = 220;

  @override
  Widget build(BuildContext context) {
    if (length < _showFrom) return const SizedBox.shrink();
    final colors = context.themeColors;
    return Padding(
      padding: const EdgeInsets.only(left: 8),
      child: Text(
        '$length/$kNotGoingMessageMax',
        semanticsLabel: '$length de $kNotGoingMessageMax caracteres',
        style: ClassTicketText.mono(
          11,
          color: length >= kNotGoingMessageMax
              ? colors.pending
              : NotGoingLook.support(colors),
          line: 20,
        ),
      ),
    );
  }
}
