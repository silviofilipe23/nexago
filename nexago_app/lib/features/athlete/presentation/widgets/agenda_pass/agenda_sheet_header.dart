import 'package:flutter/material.dart';

import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/agenda/athlete_agenda_models.dart';
import 'agenda_sheet_tone.dart';

/// Cabeçalho fixo da folha aberta: Próximos e Histórico são o título e as
/// abas; à direita, busca, filtro e ir para data.
class AgendaSheetHeader extends StatelessWidget {
  const AgendaSheetHeader({
    super.key,
    required this.tab,
    required this.upcomingCount,
    required this.historyCount,
    required this.isSearching,
    required this.filterKind,
    required this.onTabChanged,
    required this.onSearch,
    required this.onFilter,
    required this.onJumpToDate,
  });

  final AthleteAgendaTimeTab tab;
  final int upcomingCount;
  final int historyCount;
  final bool isSearching;

  /// O tipo do filtro ativo pinta o botão; `null` sem filtro.
  final AthleteAgendaItemKind? filterKind;
  final ValueChanged<AthleteAgendaTimeTab> onTabChanged;
  final VoidCallback onSearch;

  /// Recebe o contexto do botão: o menu se ancora nele.
  final ValueChanged<BuildContext> onFilter;
  final VoidCallback onJumpToDate;

  @override
  Widget build(BuildContext context) {
    final tones = AgendaSheetTones.of(context);
    final kind = filterKind;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 20, 8, 3),
      child: Row(
        children: [
          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: _TabTitle(
                    label: 'Próximos',
                    count: upcomingCount,
                    isActive: tab == AthleteAgendaTimeTab.upcoming,
                    onTap: () => onTabChanged(AthleteAgendaTimeTab.upcoming),
                  ),
                ),
                Flexible(
                  child: _TabTitle(
                    label: 'Histórico',
                    count: historyCount,
                    isActive: tab == AthleteAgendaTimeTab.past,
                    onTap: () => onTabChanged(AthleteAgendaTimeTab.past),
                  ),
                ),
              ],
            ),
          ),
          _HeaderButton(
            icon: isSearching ? Icons.close_rounded : Icons.search_rounded,
            tooltip: isSearching ? 'Fechar busca' : 'Buscar na agenda',
            onPressed: onSearch,
          ),
          Builder(
            builder: (buttonContext) => _HeaderButton(
              icon: Icons.filter_list_rounded,
              tooltip: 'Filtrar por tipo',
              color: kind == null ? null : tones.kindInk(kind),
              background: kind == null ? null : tones.kindTile(kind),
              onPressed: () => onFilter(buttonContext),
            ),
          ),
          _HeaderButton(
            icon: Icons.calendar_today_outlined,
            iconSize: 20,
            tooltip: 'Ir para uma data',
            onPressed: onJumpToDate,
          ),
        ],
      ),
    );
  }
}

class _TabTitle extends StatelessWidget {
  const _TabTitle({
    required this.label,
    required this.count,
    required this.isActive,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool isActive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tones = AgendaSheetTones.of(context);
    final spokenCount = count == 1 ? '1 compromisso' : '$count compromissos';
    return Semantics(
      container: true,
      button: true,
      selected: isActive,
      label: '$label, $spokenCount',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        // O título troca de cor na hora: é o retorno do toque.
        splashFactory: NoSplash.splashFactory,
        highlightColor: Colors.transparent,
        child: Container(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: ExcludeSemantics(
            // Encolhe junto com a tela estreita ou a fonte aumentada; o alvo
            // continua com 48 de altura.
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: _content(context, tones),
            ),
          ),
        ),
      ),
    );
  }

  Widget _content(BuildContext context, AgendaSheetTones tones) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        label,
        style: AppTypography.soraRegular(
          fontSize: 20,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.8,
          color: isActive ? tones.ink : tones.secondary,
        ),
      ),
      if (count > 0)
        Padding(
          padding: const EdgeInsets.only(left: 5, bottom: 8),
          child: Text(
            '$count',
            style: AppTypography.mono(
              fontSize: 12,
              color: isActive ? context.themeColors.brandText : tones.secondary,
            ),
          ),
        ),
    ],
  );
}

class _HeaderButton extends StatelessWidget {
  const _HeaderButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.iconSize = 23,
    this.color,
    this.background,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final double iconSize;
  final Color? color;
  final Color? background;

  @override
  Widget build(BuildContext context) => IconButton(
    onPressed: onPressed,
    tooltip: tooltip,
    icon: Icon(icon, size: iconSize),
    color: color ?? AgendaSheetTones.of(context).ink,
    constraints: const BoxConstraints.tightFor(width: 44, height: 44),
    padding: EdgeInsets.zero,
    style: IconButton.styleFrom(
      backgroundColor: background,
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    ),
  );
}

/// Campo da busca, sob o cabeçalho. Abre já com o teclado.
class AgendaSheetSearchField extends StatelessWidget {
  const AgendaSheetSearchField({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.onChanged,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final tones = AgendaSheetTones.of(context);
    final colors = context.themeColors;
    OutlineInputBorder border(Color color) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(color: color),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 12),
      child: TextField(
        controller: controller,
        focusNode: focusNode,
        autofocus: true,
        onChanged: onChanged,
        textInputAction: TextInputAction.search,
        style: AppTypography.soraRegular(
          fontSize: 15,
          fontWeight: FontWeight.w500,
          letterSpacing: -0.3,
          color: tones.ink,
        ),
        decoration: InputDecoration(
          hintText: 'Buscar na agenda',
          hintStyle: AppTypography.soraRegular(
            fontSize: 15,
            fontWeight: FontWeight.w500,
            letterSpacing: -0.3,
            color: tones.secondary,
          ),
          prefixIcon: Icon(
            Icons.search_rounded,
            size: 20,
            color: tones.secondary,
          ),
          filled: true,
          fillColor: tones.card,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 12,
          ),
          border: border(tones.hairline),
          enabledBorder: border(tones.hairline),
          focusedBorder: border(colors.brandText),
        ),
      ),
    );
  }
}
