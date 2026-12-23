import 'package:flutter/material.dart';

import '../../../../../core/theme/app_typography.dart';
import 'poster_atoms.dart';

final _blankLines = RegExp(r'\n\s*\n');

/// Folha com o regulamento escrito pelo organizador, um parágrafo por bloco.
Future<void> showPosterRegulationSheet(
  BuildContext context, {
  required String text,
}) {
  final paragraphs = text
      .replaceAll('\r\n', '\n')
      .split(_blankLines)
      .map((p) => p.trim())
      .where((p) => p.isNotEmpty)
      .toList(growable: false);
  return showPosterSheet<void>(
    context,
    title: 'Regulamento',
    builder: (_) => _RegulationText(paragraphs: paragraphs),
  );
}

class _RegulationText extends StatelessWidget {
  const _RegulationText({required this.paragraphs});

  final List<String> paragraphs;

  @override
  Widget build(BuildContext context) {
    final style = AppTypography.soraRegular(
      fontSize: 14,
      fontWeight: FontWeight.w400,
      color: posterSecondary(context),
      height: 22 / 14,
    );
    return SelectionArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final paragraph in paragraphs)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(paragraph, style: style),
            ),
        ],
      ),
    );
  }
}
