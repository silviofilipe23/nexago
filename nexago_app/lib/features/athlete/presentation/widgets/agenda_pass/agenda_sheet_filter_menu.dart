import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/agenda/athlete_agenda_models.dart';
import 'agenda_sheet_tone.dart';

const _menuWidth = 244.0;
const _menuMargin = 14.0;

String agendaSheetFilterLabel(AthleteAgendaFilter filter) => switch (filter) {
  AthleteAgendaFilter.all => 'Tudo',
  AthleteAgendaFilter.rentals => 'Reservas',
  AthleteAgendaFilter.trainings => 'Treinos',
  AthleteAgendaFilter.tournaments => 'Torneios',
  AthleteAgendaFilter.challenges => 'Desafios',
};

/// O tipo que empresta cor e ícone ao filtro; `null` em Tudo.
AthleteAgendaItemKind? agendaSheetFilterKind(AthleteAgendaFilter filter) =>
    switch (filter) {
      AthleteAgendaFilter.all => null,
      AthleteAgendaFilter.rentals => AthleteAgendaItemKind.rental,
      AthleteAgendaFilter.trainings => AthleteAgendaItemKind.classSession,
      AthleteAgendaFilter.tournaments => AthleteAgendaItemKind.tournament,
      AthleteAgendaFilter.challenges => AthleteAgendaItemKind.friendlyMatch,
    };

int _countOf(AthleteAgendaFilterCounts counts, AthleteAgendaFilter filter) =>
    switch (filter) {
      AthleteAgendaFilter.all => counts.all,
      AthleteAgendaFilter.rentals => counts.rentals,
      AthleteAgendaFilter.trainings => counts.trainings,
      AthleteAgendaFilter.tournaments => counts.tournaments,
      AthleteAgendaFilter.challenges => counts.challenges,
    };

/// Abre o menu de tipos colado no botão [anchor]. Devolve o filtro tocado, ou
/// `null` se o atleta fechar. É uma rota: o voltar do Android fecha o menu, e
/// não a tela.
Future<AthleteAgendaFilter?> showAgendaSheetFilterMenu(
  BuildContext anchor, {
  required AthleteAgendaFilter selected,
  required AthleteAgendaFilterCounts counts,
}) {
  final button = anchor.findRenderObject()! as RenderBox;
  final navigator = Navigator.of(anchor, rootNavigator: true);
  final overlay = navigator.overlay!.context.findRenderObject()! as RenderBox;
  final rect =
      button.localToGlobal(Offset.zero, ancestor: overlay) & button.size;

  return showGeneralDialog<AthleteAgendaFilter>(
    context: anchor,
    barrierDismissible: true,
    barrierLabel: 'Fechar filtro',
    barrierColor: AppThemeColors.ofBrightness(
      Brightness.dark,
    ).canvas.withValues(alpha: 0.4),
    transitionDuration: const Duration(milliseconds: 200),
    pageBuilder: (_, _, _) => _FilterMenuLayout(
      anchor: rect,
      child: _FilterMenu(selected: selected, counts: counts),
    ),
    transitionBuilder: (_, animation, _, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return FadeTransition(opacity: curved, child: child);
    },
  );
}

/// Menu sob o botão, encostado na margem direita da tela.
class _FilterMenuLayout extends StatelessWidget {
  const _FilterMenuLayout({required this.anchor, required this.child});

  final Rect anchor;
  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final safeBottom = MediaQuery.viewPaddingOf(context).bottom;
      final top = anchor.bottom + 2;
      final right = math.max(
        _menuMargin,
        constraints.maxWidth - anchor.right - 44 - _menuMargin,
      );
      return Stack(
        children: [
          Positioned(
            top: top,
            right: right,
            width: math.min(_menuWidth, constraints.maxWidth - 2 * _menuMargin),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: math.max(
                  120,
                  constraints.maxHeight - top - safeBottom - _menuMargin,
                ),
              ),
              child: child,
            ),
          ),
        ],
      );
    },
  );
}

class _FilterMenu extends StatelessWidget {
  const _FilterMenu({required this.selected, required this.counts});

  final AthleteAgendaFilter selected;
  final AthleteAgendaFilterCounts counts;

  @override
  Widget build(BuildContext context) {
    final tones = AgendaSheetTones.of(context);
    final options = [
      for (final filter in AthleteAgendaFilter.values)
        // Sem jogo do Bora Jogar na aba, "Desafios" só levaria a um vazio.
        if (filter != AthleteAgendaFilter.challenges ||
            counts.challenges > 0 ||
            selected == filter)
          filter,
    ];
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: 'Filtrar por tipo',
      child: Material(
        color: tones.colors.isDark
            ? Color.alphaBlend(tones.hairline, tones.background)
            : tones.colors.surfaceCard,
        elevation: 16,
        shadowColor: tones.colors.black.withValues(alpha: 0.6),
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: tones.hairline),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final (index, filter) in options.indexed) ...[
                if (index > 0) Divider(height: 1, color: tones.hairline),
                _FilterOption(
                  filter: filter,
                  count: _countOf(counts, filter),
                  isSelected: filter == selected,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _FilterOption extends StatelessWidget {
  const _FilterOption({
    required this.filter,
    required this.count,
    required this.isSelected,
  });

  final AthleteAgendaFilter filter;
  final int count;
  final bool isSelected;

  @override
  Widget build(BuildContext context) {
    final tones = AgendaSheetTones.of(context);
    final kind = agendaSheetFilterKind(filter);
    return Semantics(
      container: true,
      button: true,
      selected: isSelected,
      label: '${agendaSheetFilterLabel(filter)}, $count',
      child: InkWell(
        onTap: () => Navigator.of(context).pop(filter),
        child: ExcludeSemantics(
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 49),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Icon(
                    kind == null
                        ? Icons.notes_rounded
                        : agendaSheetKindIcon(kind),
                    size: 20,
                    color: kind == null ? tones.ink : tones.kindInk(kind),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      agendaSheetFilterLabel(filter),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.soraRegular(
                        fontSize: 15,
                        fontWeight: isSelected
                            ? FontWeight.w700
                            : FontWeight.w600,
                        letterSpacing: -0.35,
                        color: tones.ink,
                      ),
                    ),
                  ),
                  Text(
                    '$count',
                    style: AppTypography.mono(
                      fontSize: 14,
                      color: tones.secondary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  SizedBox(
                    width: 18,
                    child: isSelected
                        ? Icon(
                            Icons.check_rounded,
                            size: 18,
                            color: context.themeColors.brandText,
                          )
                        : null,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Etiqueta do filtro ativo: tocar tira o filtro.
class AgendaSheetFilterTag extends StatelessWidget {
  const AgendaSheetFilterTag({
    super.key,
    required this.filter,
    required this.onRemove,
  });

  final AthleteAgendaFilter filter;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final tones = AgendaSheetTones.of(context);
    final kind = agendaSheetFilterKind(filter);
    final ink = kind == null ? tones.ink : tones.kindInk(kind);
    final label = agendaSheetFilterLabel(filter);
    return Semantics(
      container: true,
      button: true,
      label: 'Tirar o filtro $label',
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onRemove,
          customBorder: const StadiumBorder(),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: Ink(
                decoration: ShapeDecoration(
                  shape: const StadiumBorder(),
                  color: kind == null ? tones.raised : tones.kindTile(kind),
                ),
                padding: const EdgeInsets.fromLTRB(13, 8, 10, 8),
                child: ExcludeSemantics(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        label,
                        style: AppTypography.soraRegular(
                          fontSize: 13.5,
                          letterSpacing: -0.3,
                          height: 18 / 13.5,
                          color: ink,
                        ),
                      ),
                      const SizedBox(width: 7),
                      Icon(Icons.close_rounded, size: 16, color: ink),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
