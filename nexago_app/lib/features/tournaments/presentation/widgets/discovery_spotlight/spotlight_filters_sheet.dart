import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../domain/discovery_spotlight_models.dart';
import '../../../domain/tournament_discovery_models.dart';
import 'spotlight_filter_chips.dart';
import 'spotlight_filter_price_steps.dart';
import 'spotlight_filter_sheet_frame.dart';
import 'spotlight_filter_switch_row.dart';

/// Abre a folha de filtros. Devolve os filtros aplicados; nulo = fechou sem
/// aplicar.
Future<DiscoveryFilters?> showSpotlightFiltersSheet(
  BuildContext context, {
  required DiscoveryFilters initial,
  required List<SpotlightOption<String>> sportOptions,
  required List<SpotlightOption<DateTime>> dateShortcuts,
  required List<double> priceStops,
  required int Function(DiscoveryFilters draft) countFor,
}) {
  return showModalBottomSheet<DiscoveryFilters>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: context.themeColors.surfaceSheet,
    barrierColor: AppColors.black.withValues(alpha: 0.64),
    clipBehavior: Clip.antiAlias,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadii.xl)),
    ),
    sheetAnimationStyle: MediaQuery.disableAnimationsOf(context)
        ? AnimationStyle.noAnimation
        : null,
    builder: (_) => _FiltersSheet(
      initial: initial,
      sportOptions: sportOptions,
      dateShortcuts: dateShortcuts,
      priceStops: priceStops,
      countFor: countFor,
    ),
  );
}

class _FiltersSheet extends StatefulWidget {
  const _FiltersSheet({
    required this.initial,
    required this.sportOptions,
    required this.dateShortcuts,
    required this.priceStops,
    required this.countFor,
  });

  final DiscoveryFilters initial;
  final List<SpotlightOption<String>> sportOptions;
  final List<SpotlightOption<DateTime>> dateShortcuts;
  final List<double> priceStops;
  final int Function(DiscoveryFilters draft) countFor;

  @override
  State<_FiltersSheet> createState() => _FiltersSheetState();
}

class _FiltersSheetState extends State<_FiltersSheet> {
  static const double _groupGap = 14;
  static const _pickerRange = Duration(days: 730);

  late DiscoveryFilters _draft = widget.initial;

  /// O teto já aplicado entra na régua mesmo que os degraus tenham mudado.
  late final List<double> _priceStops = <double>{
    ...widget.priceStops,
    if (widget.initial.priceMax case final price?) price,
  }.toList()
    ..sort();

  void _update(DiscoveryFilters next) => setState(() => _draft = next);

  void _toggleSport(String sport) {
    final sports = _draft.sports.contains(sport)
        ? _draft.sports.difference({sport})
        : {..._draft.sports, sport};
    _update(_draft.copyWith(sports: sports));
  }

  bool get _isCustomDate {
    final date = _draft.dateFrom;
    return date != null &&
        !widget.dateShortcuts.any((o) => DateUtils.isSameDay(o.value, date));
  }

  Future<void> _pickDay() async {
    final today = DateUtils.dateOnly(DateTime.now());
    // Desde o começo do ano passado: recorta também os concluídos.
    final firstDate = DateTime(today.year - 1);
    final current = _draft.dateFrom;
    final lastDate = today.add(_pickerRange);
    final isInRange = current != null &&
        !current.isBefore(firstDate) &&
        !current.isAfter(lastDate);
    final picked = await showDatePicker(
      context: context,
      locale: const Locale('pt', 'BR'),
      helpText: 'A partir de',
      initialDate: isInRange ? current : today,
      firstDate: firstDate,
      lastDate: lastDate,
    );
    if (picked == null || !mounted) return;
    _update(_draft.copyWith(dateFrom: DateUtils.dateOnly(picked)));
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SpotlightFilterSheetHeader(
          onClose: () => Navigator.pop(context),
          onClear:
              _draft.isActive ? () => _update(DiscoveryFilters.empty) : null,
        ),
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.only(top: 4, bottom: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _categoryGroup(),
                const SizedBox(height: _groupGap),
                _formatGroup(),
                if (widget.sportOptions.isNotEmpty) ...[
                  const SizedBox(height: _groupGap),
                  _sportGroup(),
                ],
                const SizedBox(height: _groupGap),
                _dateGroup(),
                if (widget.priceStops.isNotEmpty) ...[
                  const SizedBox(height: _groupGap),
                  _priceGroup(),
                ],
                const SizedBox(height: _groupGap),
                SpotlightFilterSwitchRow(
                  label: 'Só com inscrições abertas',
                  value: _draft.openOnly,
                  onChanged: (value) =>
                      _update(_draft.copyWith(openOnly: value)),
                ),
              ],
            ),
          ),
        ),
        SpotlightFilterApplyButton(
          count: widget.countFor(_draft),
          hasChanges: _draft != widget.initial,
          onApply: () => Navigator.pop(context, _draft),
        ),
      ],
    );
  }

  Widget _categoryGroup() {
    const options = [
      (TournamentDiscoveryCategoryFilter.all, 'Todas'),
      (TournamentDiscoveryCategoryFilter.m, 'Masc'),
      (TournamentDiscoveryCategoryFilter.f, 'Fem'),
      (TournamentDiscoveryCategoryFilter.mix, 'Misto'),
    ];
    return SpotlightFilterGroup(
      title: 'Categoria',
      child: SpotlightFilterChipRow(
        chips: [
          for (final (value, label) in options)
            SpotlightFilterChip(
              key: ValueKey('spotlight-filter-category-${value.name}'),
              label: label,
              selected: _draft.category == value,
              isDefault: value == TournamentDiscoveryCategoryFilter.all,
              onTap: () => _update(_draft.copyWith(category: value)),
            ),
        ],
      ),
    );
  }

  Widget _formatGroup() {
    const options = [
      (null, 'Todos'),
      (TournamentFormat.dupla, 'Dupla'),
      (TournamentFormat.individual, 'Individual'),
    ];
    return SpotlightFilterGroup(
      title: 'Formato',
      child: SpotlightFilterChipRow(
        chips: [
          for (final (value, label) in options)
            SpotlightFilterChip(
              key: ValueKey('spotlight-filter-format-${value?.name ?? 'all'}'),
              label: label,
              selected: _draft.format == value,
              isDefault: value == null,
              onTap: () => _update(
                _draft.copyWith(format: value, clearFormat: value == null),
              ),
            ),
        ],
      ),
    );
  }

  Widget _sportGroup() {
    return SpotlightFilterGroup(
      title: 'Esporte',
      child: SpotlightFilterChipRow(
        chips: [
          SpotlightFilterChip(
            key: const ValueKey('spotlight-filter-sport-all'),
            label: 'Todos',
            selected: _draft.sports.isEmpty,
            isDefault: true,
            onTap: () => _update(_draft.copyWith(sports: const {})),
          ),
          for (final option in widget.sportOptions)
            SpotlightFilterChip(
              key: ValueKey('spotlight-filter-sport-${option.value}'),
              label: option.label,
              selected: _draft.sports.contains(option.value),
              onTap: () => _toggleSport(option.value),
            ),
        ],
      ),
    );
  }

  Widget _dateGroup() {
    final date = _draft.dateFrom;
    return SpotlightFilterGroup(
      title: 'A partir de',
      valueLabel: date == null ? 'Qualquer' : _dayLabel(date),
      isFiltering: date != null,
      child: SpotlightFilterChipRow(
        chips: [
          SpotlightFilterChip(
            key: const ValueKey('spotlight-filter-date-any'),
            label: 'Qualquer data',
            selected: date == null,
            isDefault: true,
            onTap: () => _update(_draft.copyWith(clearDateFrom: true)),
          ),
          for (final option in widget.dateShortcuts)
            SpotlightFilterChip(
              label: option.label,
              selected: DateUtils.isSameDay(option.value, date),
              onTap: () => _update(_draft.copyWith(dateFrom: option.value)),
            ),
          SpotlightFilterChip(
            key: const ValueKey('spotlight-filter-date-custom'),
            label: 'Escolher dia',
            selected: _isCustomDate,
            onTap: _pickDay,
          ),
        ],
      ),
    );
  }

  Widget _priceGroup() {
    final price = _draft.priceMax;
    return SpotlightFilterGroup(
      title: 'Preço até',
      valueLabel:
          price == null ? 'Qualquer' : 'R\$ ${spotlightPriceNumber(price)}',
      isFiltering: price != null,
      child: SpotlightFilterPriceSteps(
        stops: _priceStops,
        selected: price,
        onChanged: (value) => _update(
          _draft.copyWith(priceMax: value, clearPriceMax: value == null),
        ),
      ),
    );
  }

  /// "05/01"; com o ano quando não é o corrente ("05/01/2025").
  static String _dayLabel(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    final isCurrentYear = date.year == DateTime.now().year;
    return isCurrentYear ? '$day/$month' : '$day/$month/${date.year}';
  }
}
