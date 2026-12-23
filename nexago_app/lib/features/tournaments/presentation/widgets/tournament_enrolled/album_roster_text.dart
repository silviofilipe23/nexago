import 'package:flutter/material.dart';

import '../../../../../core/theme/app_typography.dart';
import '../../../domain/enrolled_album/enrolled_album_view.dart';
import 'album_grid_rows.dart';
import 'album_palette.dart';

/// As linhas pequenas embaixo do nome do bloco.
///
/// Dupla: um atleta por linha. Equipe ([flows]): os nomes correm em sequência
/// e a quebra só acontece entre uma pessoa e outra, nunca no meio do nome.
class AlbumRosterText extends StatelessWidget {
  const AlbumRosterText({
    super.key,
    required this.lines,
    required this.flows,
    this.textAlign = TextAlign.center,
  });

  /// A partir deste tamanho o elenco corre em sequência.
  static const int flowFrom = 3;
  static const String _noBreakSpace = '\u00A0';

  /// Prende as palavras de cada nome em [text] (um nome ou o elenco inteiro numa
  /// frase), para a quebra cair entre uma pessoa e outra.
  static String unbrokenNames(BuildContext context, String text) {
    final longest = _longestUnbroken / AlbumGridLayout.enlargedBy(context);
    return text.splitMapJoin(
      _nameEnd,
      onNonMatch: (name) => name.length > longest
          ? name
          : name.replaceAll(_nameSpace, _noBreakSpace),
    );
  }

  /// Nome maior que isto não cabe na linha do bloco mais estreito, então pode
  /// quebrar entre as palavras.
  static const int _longestUnbroken = 18;

  /// Os espaços de dentro de um nome: todos, menos o que vem depois de vírgula
  /// e o que vem antes do "e".
  static final RegExp _nameSpace = RegExp('(?<!,) (?!e )');
  static final RegExp _nameEnd = RegExp(', | (?=e )');

  final List<EnrolledAlbumSearchLine> lines;
  final bool flows;
  final TextAlign textAlign;

  @override
  Widget build(BuildContext context) {
    final palette = AlbumPalette.of(context);
    TextSpan span(EnrolledAlbumSearchLine line, String text) => TextSpan(
      text: text,
      style: line.isHit ? TextStyle(color: palette.ink) : null,
    );
    final style = AppTypography.soraRegular(
      fontSize: 13,
      fontWeight: FontWeight.w500,
      color: palette.inkSoft,
      height: 18 / 13,
    );
    if (!flows) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final line in lines)
            Text.rich(
              span(line, line.text),
              style: style,
              textAlign: textAlign,
            ),
        ],
      );
    }
    return Text.rich(
      TextSpan(
        children: [
          for (final (i, line) in lines.indexed)
            span(line, unbrokenNames(context, line.text) + _separatorAfter(i)),
        ],
      ),
      style: style,
      textAlign: textAlign,
    );
  }

  /// Respeita a pontuação que já veio no texto.
  String _separatorAfter(int index) {
    if (index == lines.length - 1) return '';
    final isPunctuated =
        lines[index].text.trimRight().endsWith(',') ||
        lines[index + 1].text.startsWith('e ');
    return isPunctuated ? ' ' : ', ';
  }
}

/// As linhas grandes do bloco. Com nome comprido, um respiro separa uma pessoa
/// da outra, porque cada nome pode ocupar duas linhas.
class AlbumTitleLines extends StatelessWidget {
  const AlbumTitleLines({
    super.key,
    required this.lines,
    this.dimsMisses = false,
  });

  static const int _longName = 19;
  static const double _longNameGap = 6;

  final List<EnrolledAlbumSearchLine> lines;

  /// Na busca, a linha que não bate com o texto apaga.
  final bool dimsMisses;

  @override
  Widget build(BuildContext context) {
    final palette = AlbumPalette.of(context);
    final gap = lines.any((line) => line.text.length > _longName)
        ? _longNameGap
        : 0.0;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, line) in lines.indexed)
          Padding(
            padding: EdgeInsets.only(top: i == 0 ? 0 : gap),
            child: Text(
              line.text,
              textAlign: TextAlign.center,
              style: AppTypography.soraRegular(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: dimsMisses && !line.isHit
                    ? palette.inkSoft
                    : palette.ink,
                height: 19 / 15,
                letterSpacing: -0.3,
              ),
            ),
          ),
      ],
    );
  }
}
