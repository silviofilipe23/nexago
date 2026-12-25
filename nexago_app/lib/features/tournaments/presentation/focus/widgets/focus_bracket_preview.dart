import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_typography.dart';
import '../focus_palette.dart';
import 'focus_pass.dart';

/// Um lado de um confronto na prévia da chave.
class FocusPreviewSide {
  const FocusPreviewSide({
    required this.name,
    this.seed,
    this.isMe = false,
    this.won = false,
    this.lost = false,
    this.sets = const [],
    this.defined = true,
  });

  final String name;

  /// "1ºA".
  final String? seed;
  final bool isMe;
  final bool won;
  final bool lost;

  /// Pontos por set. Só aparecem na coluna única: em meia largura o nome da
  /// dupla vale mais.
  final List<int> sets;

  /// `false` para vaga: "Vencedor do Jogo 12" não é nome de dupla.
  final bool defined;
}

typedef FocusPreviewMatch = ({FocusPreviewSide a, FocusPreviewSide b});

/// "Ver chave completa" e, embaixo, a rodada atual em duas colunas.
class FocusBracketPreview extends StatelessWidget {
  const FocusBracketPreview({
    super.key,
    required this.matches,
    required this.onOpenBracket,
    this.caption,
  });

  static const Key openKey = Key('focus-chave-completa');

  /// Abaixo disto "Lucas & Caio" não cabe em meia largura.
  static const double _twoColumnsMin = 300;

  /// Vazia deixa só a linha "Ver chave completa".
  final List<FocusPreviewMatch> matches;
  final VoidCallback onOpenBracket;

  /// Qual rodada é esta, quando não é a do passe logo acima.
  final String? caption;

  @override
  Widget build(BuildContext context) {
    final hasSeeds = matches.any((m) => m.a.seed != null || m.b.seed != null);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          button: true,
          label: 'Ver chave completa',
          excludeSemantics: true,
          onTap: onOpenBracket,
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              key: openKey,
              onTap: onOpenBracket,
              borderRadius: AppRadii.mdAll,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Ver chave completa',
                        style: AppTypography.soraRegular(
                          fontSize: 15,
                          color: AppColors.onSurface,
                        ),
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right_rounded,
                      size: 24,
                      color: AppColors.onSurface,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (caption case final caption?)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: FocusPassLabel(caption.toUpperCase(), maxLines: 2),
          ),
        LayoutBuilder(
          builder: (context, constraints) {
            final roomy =
                constraints.maxWidth /
                MediaQuery.textScalerOf(context).scale(1);
            final columns = roomy >= _twoColumnsMin && matches.length > 1
                ? 2
                : 1;
            return Column(
              children: [
                for (var i = 0; i < matches.length; i += columns)
                  Padding(
                    padding: EdgeInsets.only(top: i == 0 ? 0 : 6),
                    child: Row(
                      children: [
                        for (var c = 0; c < columns; c++) ...[
                          if (c > 0) const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: i + c < matches.length
                                ? _Tile(
                                    match: matches[i + c],
                                    showSeeds: hasSeeds,
                                    showSets: columns == 1,
                                  )
                                : const SizedBox.shrink(),
                          ),
                        ],
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.match,
    required this.showSeeds,
    required this.showSets,
  });

  final FocusPreviewMatch match;
  final bool showSeeds;
  final bool showSets;

  @override
  Widget build(BuildContext context) {
    final (:a, :b) = match;
    String spoken(FocusPreviewSide s) => [
      s.name.replaceAll('\u00A0', ' '),
      if (s.isMe) 'sua dupla',
      if (s.lost) 'eliminada',
      if (showSets && s.sets.isNotEmpty) 'sets ${s.sets.join(', ')}',
    ].join(', ');

    return Semantics(
      container: true,
      label: '${spoken(a)}, contra ${spoken(b)}',
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: a.isMe || b.isMe
              ? FocusPalette.deckNear
              : AppColors.surfaceRaised,
          borderRadius: AppRadii.mdAll,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: 6,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _line(context, a),
              const SizedBox(height: 2),
              _line(context, b),
            ],
          ),
        ),
      ),
    );
  }

  Widget _line(BuildContext context, FocusPreviewSide side) => Row(
    children: [
      if (showSeeds && (side.defined || side.seed != null)) ...[
        SizedBox(
          width: MediaQuery.textScalerOf(context).scale(22),
          child: Text(
            side.seed ?? '',
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.visible,
            style: AppTypography.mono(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: AppColors.onSurfaceMuted,
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
      ],
      Expanded(
        child: Text(
          side.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.soraRegular(
            fontSize: 12,
            height: 1.25,
            fontWeight: side.lost
                ? FontWeight.w400
                : side.isMe || side.won
                ? FontWeight.w700
                : side.defined
                ? FontWeight.w600
                : FontWeight.w400,
            color: side.isMe
                ? AppColors.brandHover
                : side.lost || !side.defined
                ? AppColors.onSurfaceMuted
                : AppColors.onSurface,
          ),
        ),
      ),
      // O resultado não pode depender só do cinza: ele também é a cor da vaga
      // ainda sem dupla.
      if (side.won) ...[
        const SizedBox(width: AppSpacing.xs),
        const Icon(Icons.check_rounded, size: 14, color: AppColors.win),
      ],
      if (showSets)
        for (final points in side.sets) ...[
          const SizedBox(width: AppSpacing.sm),
          SizedBox(
            width: MediaQuery.textScalerOf(context).scale(16),
            child: Text(
              '$points',
              maxLines: 1,
              softWrap: false,
              textAlign: TextAlign.end,
              style: AppTypography.mono(
                fontSize: 12,
                height: 1.25,
                color: side.lost
                    ? AppColors.onSurfaceMuted
                    : AppColors.onSurface,
              ),
            ),
          ),
        ],
    ],
  );
}
