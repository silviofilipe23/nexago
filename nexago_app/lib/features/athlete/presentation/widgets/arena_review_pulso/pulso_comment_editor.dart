import 'package:flutter/material.dart';

import '../../../../../core/theme/app_radii.dart';
import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_look.dart'
    show SumulaType;
import '../../../domain/arena_review_eligibility.dart';
import 'pulso_glass.dart';
import 'pulso_look.dart';
import 'pulso_star_painter.dart';

/// O palco vira página em branco: a nota pequena em cima, o texto grande e o
/// contador. "Concluir" ou tocar fora do texto fecha o teclado.
class PulsoCommentEditor extends StatelessWidget {
  const PulsoCommentEditor({
    super.key,
    required this.rating,
    required this.controller,
    required this.focusNode,
    required this.enabled,
    required this.onDone,
  });

  final int rating;
  final TextEditingController controller;
  final FocusNode focusNode;
  final bool enabled;
  final VoidCallback onDone;

  /// Abaixo disso (celular deitado com teclado) só cabe uma linha: o texto e o
  /// "Concluir" ao lado.
  static const double _roomyHeight = 150;

  @override
  Widget build(BuildContext context) => PulsoRise(
        child: LayoutBuilder(
          builder: (_, box) => _page(roomy: box.maxHeight >= _roomyHeight),
        ),
      );

  Widget _page({required bool roomy}) => Padding(
        padding: roomy
            ? const EdgeInsets.fromLTRB(20, 17, 20, 8)
            : const EdgeInsets.fromLTRB(20, 4, 20, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (roomy) ...[_heading(), const SizedBox(height: 12)],
            // A chave guarda o campo (e o teclado) quando o arranjo muda.
            Expanded(
              key: const ValueKey('arena-review-comment-area'),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: _field()),
                  if (!roomy) Center(child: _done()),
                ],
              ),
            ),
            if (roomy) ...[const SizedBox(height: 4), _footer()],
          ],
        ),
      );

  Widget _heading() => Row(
        children: [
          Expanded(
            child: Text(
              arenaReviewMoodLabel(rating),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: SumulaType.sora(
                22,
                line: 28,
                weight: FontWeight.w800,
                spacing: -0.88,
                color: PulsoLook.text,
              ),
            ),
          ),
          const SizedBox(width: 12),
          PulsoMiniStars(rating: rating),
        ],
      );

  Widget _field() => TextField(
        key: const ValueKey('arena-review-comment'),
        controller: controller,
        focusNode: focusNode,
        autofocus: true,
        enabled: enabled,
        expands: true,
        maxLines: null,
        maxLength: arenaReviewCommentMax,
        textAlignVertical: TextAlignVertical.top,
        textCapitalization: TextCapitalization.sentences,
        keyboardType: TextInputType.multiline,
        keyboardAppearance: Brightness.dark,
        cursorColor: PulsoLook.brandMark,
        style: _textStyle(PulsoLook.text),
        decoration: InputDecoration(
          hintText: 'O que a arena deveria manter ou mudar?',
          hintMaxLines: 3,
          hintStyle: _textStyle(PulsoLook.textMuted),
          counterText: '',
          filled: false,
          isCollapsed: true,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          disabledBorder: InputBorder.none,
        ),
      );

  TextStyle _textStyle(Color color) =>
      SumulaType.sora(20, line: 28, spacing: -0.3, color: color);

  Widget _footer() => Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          ValueListenableBuilder(
            valueListenable: controller,
            builder: (_, value, _) => Text(
              '${value.text.characters.length}/$arenaReviewCommentMax',
              style: SumulaType.mono(
                11,
                line: 16,
                weight: FontWeight.w600,
                color: PulsoLook.textMuted,
              ),
            ),
          ),
          _done(),
        ],
      );

  Widget _done() => PulsoPressable(
        key: const ValueKey('arena-review-comment-done'),
        onTap: onDone,
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
          decoration: BoxDecoration(
            color: PulsoLook.white(0.14),
            borderRadius: AppRadii.pillAll,
          ),
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: Text(
              'Concluir',
              style: SumulaType.sora(
                14,
                line: 20,
                weight: FontWeight.w600,
                color: PulsoLook.text,
              ),
            ),
          ),
        ),
      );
}
