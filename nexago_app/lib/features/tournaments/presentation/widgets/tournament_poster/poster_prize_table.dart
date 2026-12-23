import 'package:flutter/material.dart';

import '../../../../../core/theme/app_borders.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/tournament_poster_models.dart';
import 'poster_atoms.dart';

/// Uma coluna da tabela: só existe se alguma categoria premia a posição.
typedef _PrizeColumn = ({
  String label,
  double width,
  bool first,
  String? Function(PosterPrizeRow row) amount,
});

final List<_PrizeColumn> _allColumns = [
  (label: '1º', width: 76, first: true, amount: (row) => row.first),
  (label: '2º', width: 68, first: false, amount: (row) => row.second),
  (label: '3º', width: 68, first: false, amount: (row) => row.third),
];

/// Tabela leve de prêmios: uma linha por categoria com 1º, 2º e 3º.
class PosterPrizeTable extends StatelessWidget {
  const PosterPrizeTable({
    super.key,
    required this.rows,
    required this.stacked,
    required this.onOpenCategory,
  });

  final List<PosterPrizeRow> rows;

  /// Valores embaixo do nome, quando não cabem ao lado.
  final bool stacked;
  final ValueChanged<String>? onOpenCategory;

  @override
  Widget build(BuildContext context) {
    final columns = _allColumns
        .where((column) => rows.any((row) => column.amount(row) != null))
        .toList(growable: false);
    final open = onOpenCategory;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeSemantics(
          child: _TableHeader(columns: columns, stacked: stacked),
        ),
        for (final row in rows)
          _Row(
            row: row,
            columns: columns,
            stacked: stacked,
            onTap: open == null ? null : () => open(row.categoryId),
          ),
      ],
    );
  }
}

/// Distribui uma célula por coluna: larguras fixas à direita do nome ou, na
/// versão empilhada, partes iguais da linha. Valor grande demais encolhe.
List<Widget> _cells(
  List<_PrizeColumn> columns, {
  required bool stacked,
  required Widget Function(_PrizeColumn column) cell,
}) {
  Widget fitted(_PrizeColumn column) => Align(
    alignment: stacked ? Alignment.centerLeft : Alignment.centerRight,
    child: FittedBox(fit: BoxFit.scaleDown, child: cell(column)),
  );
  return [
    for (final column in columns)
      if (stacked)
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(right: 8),
            child: fitted(column),
          ),
        )
      else
        SizedBox(
          width: column.width,
          child: Padding(
            padding: const EdgeInsets.only(left: 4),
            child: fitted(column),
          ),
        ),
  ];
}

class _TableHeader extends StatelessWidget {
  const _TableHeader({required this.columns, required this.stacked});

  final List<_PrizeColumn> columns;
  final bool stacked;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Row(
      children: [
        if (!stacked) const Spacer(),
        ..._cells(
          columns,
          stacked: stacked,
          cell: (column) => Text(
            column.label,
            style: AppTypography.soraRegular(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.4,
              color: column.first ? colors.brandText : posterSecondary(context),
              height: 16 / 11,
            ),
          ),
        ),
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.row,
    required this.columns,
    required this.stacked,
    required this.onTap,
  });

  final PosterPrizeRow row;
  final List<_PrizeColumn> columns;
  final bool stacked;
  final VoidCallback? onTap;

  String get _semanticLabel => [
    row.title,
    for (final column in columns)
      if (column.amount(row) case final amount?)
        '${column.label} lugar $amount',
  ].join(', ');

  @override
  Widget build(BuildContext context) {
    final amounts = _cells(
      columns,
      stacked: stacked,
      cell: (column) => _Amount(value: column.amount(row), first: column.first),
    );
    final content = stacked
        ? Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _RowTitle(row: row),
              const SizedBox(height: 4),
              Row(children: amounts),
            ],
          )
        : Row(
            children: [
              Expanded(child: _RowTitle(row: row)),
              const SizedBox(width: 8),
              ...amounts,
            ],
          );
    return Semantics(
      label: onTap == null ? _semanticLabel : null,
      excludeSemantics: onTap == null,
      child: PosterPressable(
        onTap: onTap,
        semanticLabel: _semanticLabel,
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            border: Border(bottom: AppBorders.baseSide(context.themeColors)),
          ),
          child: content,
        ),
      ),
    );
  }
}

class _Amount extends StatelessWidget {
  const _Amount({required this.value, required this.first});

  final String? value;
  final bool first;

  @override
  Widget build(BuildContext context) {
    return Text(
      value ?? '',
      maxLines: 1,
      style: AppTypography.mono(
        fontSize: first ? 14 : 13,
        fontWeight: first ? FontWeight.w700 : FontWeight.w600,
        color: first ? context.themeColors.onSurface : posterSecondary(context),
        height: 20 / (first ? 14 : 13),
      ),
    );
  }
}

class _RowTitle extends StatelessWidget {
  const _RowTitle({required this.row});

  final PosterPrizeRow row;

  @override
  Widget build(BuildContext context) {
    final subtitle = row.subtitle?.trim() ?? '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          row.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.soraRegular(
            fontSize: 14,
            color: context.themeColors.onSurface,
            height: 20 / 14,
          ),
        ),
        if (subtitle.isNotEmpty)
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.soraRegular(
              fontSize: 12,
              fontWeight: FontWeight.w400,
              color: posterSecondary(context),
              height: 16 / 12,
            ),
          ),
      ],
    );
  }
}
