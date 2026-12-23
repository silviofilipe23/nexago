import 'package:flutter/material.dart';

import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../domain/league_season/league_season_view.dart';
import '../tournament_poster/poster_atoms.dart';
import 'season_rules_diagrams.dart';
import 'season_rank_text.dart';

final _blankLines = RegExp(r'\n\s*\n');

/// A folha "Como pontua": a regra com um exemplo, as vagas da Grande Final, o
/// regulamento e quem organiza.
///
/// [onOpenOrganizer] recebe o id do organizador; a folha continua aberta por
/// baixo do perfil.
Future<void> showSeasonRulesSheet(
  BuildContext context, {
  required LeagueSeasonRules rules,
  ValueChanged<String>? onOpenOrganizer,
}) => showPosterSheet<void>(
  context,
  title: 'Como pontua',
  maxHeightFactor: 0.9,
  builder: (_) =>
      SeasonRulesContent(rules: rules, onOpenOrganizer: onOpenOrganizer),
);

/// O miolo da folha, sem a moldura.
class SeasonRulesContent extends StatelessWidget {
  const SeasonRulesContent({
    super.key,
    required this.rules,
    this.onOpenOrganizer,
  });

  static const double _sectionGap = 28;

  final LeagueSeasonRules rules;
  final ValueChanged<String>? onOpenOrganizer;

  @override
  Widget build(BuildContext context) {
    final sum = rules.exampleSum;
    final finalTitle = rules.finalTitle;
    final organizer = rules.organizerName;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionText(title: rules.title, body: rules.body),
        if (rules.exampleBars.isNotEmpty) ...[
          const SizedBox(height: 16),
          SeasonRulesBars(bars: rules.exampleBars),
        ],
        if (sum != null) ...[
          const SizedBox(height: 12),
          Text(
            sum,
            style: seasonRankText(
              13,
              20,
              FontWeight.w600,
              context.themeColors.onSurface,
            ),
          ),
        ],
        if (finalTitle != null) ...[
          const SizedBox(height: _sectionGap),
          _SectionText(title: finalTitle, body: rules.finalBody),
          if (rules.finalSpots > 0) ...[
            const SizedBox(height: 12),
            SeasonRulesSpots(
              spots: rules.finalSpots,
              semanticLabel: finalTitle,
            ),
          ],
        ],
        const SizedBox(height: _sectionGap),
        _Regulation(text: rules.regulation),
        if (organizer != null) ...[
          const SizedBox(height: 20),
          _OrganizerRow(
            name: organizer,
            caption: rules.organizerCaption,
            onTap: _organizerTap(),
          ),
        ],
      ],
    );
  }

  VoidCallback? _organizerTap() {
    final id = rules.organizerId;
    final open = onOpenOrganizer;
    return id == null || open == null ? null : () => open(id);
  }
}

class _SectionText extends StatelessWidget {
  const _SectionText({required this.title, this.body});

  final String title;
  final String? body;

  @override
  Widget build(BuildContext context) {
    final body = this.body;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            title,
            style: seasonRankText(
              16,
              24,
              FontWeight.w700,
              context.themeColors.onSurface,
            ),
          ),
        ),
        if (body != null && body.isNotEmpty)
          Text(
            body,
            style: seasonRankText(
              13,
              20,
              FontWeight.w400,
              posterSecondary(context),
            ),
          ),
      ],
    );
  }
}

class _Regulation extends StatelessWidget {
  const _Regulation({required this.text});

  static const _missing =
      'O organizador ainda não publicou o regulamento completo.';

  final String? text;

  @override
  Widget build(BuildContext context) {
    final paragraphs = (text ?? '')
        .replaceAll('\r\n', '\n')
        .split(_blankLines)
        .map((paragraph) => paragraph.trim())
        .where((paragraph) => paragraph.isNotEmpty)
        .toList(growable: false);
    final style = seasonRankText(
      14,
      22,
      FontWeight.w400,
      posterSecondary(context),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SectionText(title: 'Regulamento'),
        const SizedBox(height: 4),
        if (paragraphs.isEmpty)
          Text(_missing, style: style)
        else
          SelectionArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (index, paragraph) in paragraphs.indexed)
                  Padding(
                    padding: EdgeInsets.only(top: index == 0 ? 0 : 12),
                    child: Text(paragraph, style: style),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _OrganizerRow extends StatelessWidget {
  const _OrganizerRow({required this.name, this.caption, this.onTap});

  final String name;
  final String? caption;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final secondary = posterSecondary(context);
    final caption = this.caption;
    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 56),
      child: Row(
        children: [
          _OrganizerMark(name: name),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: seasonRankText(
                    14,
                    20,
                    FontWeight.w700,
                    colors.onSurface,
                  ),
                ),
                if (caption != null)
                  Text(
                    caption,
                    style: seasonRankText(12, 16, FontWeight.w400, secondary),
                  ),
              ],
            ),
          ),
          if (onTap != null)
            Icon(Icons.chevron_right_rounded, size: 22, color: secondary),
        ],
      ),
    );
    return PosterPressable(
      onTap: onTap,
      semanticLabel: caption == null ? name : '$name. $caption',
      child: row,
    );
  }
}

/// As iniciais do organizador (a liga não traz o logo dele).
class _OrganizerMark extends StatelessWidget {
  const _OrganizerMark({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final initials = name
        .split(' ')
        .where((word) => word.isNotEmpty)
        .take(2)
        .map((word) => word.characters.first.toUpperCase())
        .join();
    return ExcludeSemantics(
      child: Container(
        width: 40,
        height: 40,
        alignment: Alignment.center,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: colors.onSurface,
          borderRadius: AppRadii.mdAll,
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            initials,
            style: seasonRankText(14, 16, FontWeight.w800, colors.canvas),
          ),
        ),
      ),
    );
  }
}
