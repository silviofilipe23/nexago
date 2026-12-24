import 'package:flutter/material.dart';

import '../../../../../core/theme/app_spacing.dart';
import '../../../domain/predictions/ranking/prediction_ranking_view.dart';
import 'ranking_avatar.dart';
import 'ranking_compare_game.dart';
import 'ranking_person_compare.dart';
import 'ranking_person_neighbors.dart';
import 'ranking_person_stats.dart';
import 'ranking_sheet_frame.dart';

/// Sobe a folha de uma pessoa do ranking. [onAction] roda depois de a folha
/// fechar pelo botão do pé (abrir o perfil ou compartilhar a posição).
///
/// Com [onOpenPerson], os vizinhos de quem olha viram botões: o toque fecha
/// esta folha e só então entrega o `userId` de quem foi tocado.
Future<void> showPredictionPersonSheet(
  BuildContext context, {
  required PredictionPersonSheet sheet,
  required VoidCallback onAction,
  ValueChanged<String>? onOpenPerson,
}) => showRankingSheet(
  context,
  builder: (_) => RankingSheetFrame(
    heading: _Heading(sheet: sheet),
    body: _Body(sheet: sheet, onOpenPerson: onOpenPerson),
    action: (label: sheet.actionLabel, onTap: onAction),
  ),
);

class _Heading extends StatelessWidget {
  const _Heading({required this.sheet});

  static const double _avatarSize = 64;

  final PredictionPersonSheet sheet;

  @override
  Widget build(BuildContext context) => Row(
    spacing: AppSpacing.md,
    children: [
      RankingAvatar(person: sheet.person, size: _avatarSize),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 2,
          children: [
            RankingSheetTitle.person(sheet.person.name),
            if (sheet.subtitle.isNotEmpty) RankingSheetNote(sheet.subtitle),
          ],
        ),
      ),
    ],
  );
}

/// Os números rolam junto com o resto: parados no alto, em tela baixa com texto
/// grande, sobraria pouco para os jogos.
class _Body extends StatelessWidget {
  const _Body({required this.sheet, required this.onOpenPerson});

  final PredictionPersonSheet sheet;
  final ValueChanged<String>? onOpenPerson;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (sheet.stats.isEmpty)
        const SizedBox(height: AppSpacing.md)
      else
        RankingPersonStats(stats: sheet.stats),
      if (sheet.isViewer)
        _ViewerBody(sheet: sheet, onOpenPerson: onOpenPerson)
      else
        _OtherBody(sheet: sheet),
    ],
  );
}

/// Outra pessoa: os palpites dela ao lado dos de quem olha.
class _OtherBody extends StatelessWidget {
  const _OtherBody({required this.sheet});

  final PredictionPersonSheet sheet;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _SectionHeading(title: sheet.sectionTitle, line: sheet.sectionLine),
      if (sheet.tabs.isNotEmpty) ...[
        const SizedBox(height: AppSpacing.md),
        RankingPersonCompare(
          tabs: sheet.tabs,
          initialTab: sheet.initialTab,
          otherName: sheet.person.firstName,
        ),
      ],
      _Footnote(sheet.note),
    ],
  );
}

/// Quem olha: os vizinhos de classificação e os palpites ainda em jogo.
class _ViewerBody extends StatelessWidget {
  const _ViewerBody({required this.sheet, required this.onOpenPerson});

  final PredictionPersonSheet sheet;
  final ValueChanged<String>? onOpenPerson;

  /// Sem palpite em jogo, a linha da seção é quem conta isso.
  bool get _hasPendingSection =>
      sheet.pendingGames.isNotEmpty || sheet.sectionLine.isNotEmpty;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (sheet.neighbors.isNotEmpty)
        RankingPersonNeighbors(
          neighbors: sheet.neighbors,
          onOpenPerson: onOpenPerson,
        ),
      if (_hasPendingSection) ...[
        if (sheet.neighbors.isNotEmpty) const SizedBox(height: AppSpacing.lg),
        _SectionHeading(title: sheet.sectionTitle, line: sheet.sectionLine),
        const SizedBox(height: AppSpacing.sm),
        for (final game in sheet.pendingGames)
          RankingCompareGame(
            key: ValueKey(game.matchId),
            game: game,
            otherName: '',
          ),
      ],
      _Footnote(sheet.note),
    ],
  );
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.title, required this.line});

  final String title;
  final String line;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 2,
    children: [
      if (title.isNotEmpty) RankingSheetTitle.section(title),
      if (line.isNotEmpty) RankingSheetNote(line),
    ],
  );
}

class _Footnote extends StatelessWidget {
  const _Footnote(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => text.isEmpty
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(top: AppSpacing.sm),
          child: RankingSheetNote(text),
        );
}
