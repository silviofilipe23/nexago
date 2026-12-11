import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nexago_app/core/theme/app_colors.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';

import '../../../domain/tournament_create/tournament_create_draft.dart';
import '../../../domain/tournament_create/tournament_create_logic.dart';
import '../../../domain/tournament_create/tournament_create_providers.dart';
import '../widgets/organizer_category_format_section.dart';
import '../widgets/organizer_category_scoring_section.dart';
import '../widgets/organizer_form_widgets.dart';

Future<void> showTournamentCategoryEditorSheet(
  BuildContext context,
  WidgetRef ref, {
  TournamentCategoryDraft? existing,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: context.themeColors.canvas,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (context) => _CategoryEditorSheet(existing: existing),
  );
}

class _CategoryEditorSheet extends ConsumerStatefulWidget {
  const _CategoryEditorSheet({this.existing});

  final TournamentCategoryDraft? existing;

  @override
  ConsumerState<_CategoryEditorSheet> createState() =>
      _CategoryEditorSheetState();
}

class _CategoryEditorSheetState extends ConsumerState<_CategoryEditorSheet> {
  late TournamentCategoryDraft _category;

  /// "Até um nível" escolhido nesta edição; null = deriva da faixa gravada.
  /// Sem isso, escolher Iniciante 2 ou Open na escada faria o chip pular para
  /// Iniciante/Livre no meio da edição (0–1 e 0–6 são esses presets).
  bool? _levelUpToChoice;

  bool get _levelUpToActive =>
      _levelUpToChoice ?? categoryLevelUpToCeiling(_category) != null;

  void _selectLevelChip(String? label) {
    if (label == categoryLevelUpToChipLabel) {
      // Mantém o teto atual; teto legado (fora da escada de 7) vira Open.
      final max = categoryLevelLadder.contains(_category.skillLevel)
          ? _category.skillLevel
          : TournamentSkillLevel.open;
      setState(() {
        _levelUpToChoice = true;
        _category = _category.copyWith(skillLevel: max, minLevel: 'Iniciante 1');
      });
      return;
    }
    final preset = categoryLevelPresets.firstWhere((p) => p.label == label);
    setState(() {
      _levelUpToChoice = false;
      _category = _category.copyWith(
        skillLevel: preset.maxSkillLevel,
        minLevel: preset.minLevel,
      );
    });
  }
  late final TextEditingController _nameController;
  late final TextEditingController _priceController;
  late final TextEditingController _ageMinController;
  late final TextEditingController _ageMaxController;

  @override
  void initState() {
    super.initState();
    final draft = ref.read(tournamentCreateDraftProvider);
    _category =
        widget.existing ??
        emptyCategoryDraft(
          DateTime.now().microsecondsSinceEpoch.toString(),
        ).copyWith(
          priceCents: draft.defaultPriceCents,
          useDefaultPrice: true,
        );
    // Categoria NOVA nasce com o placar sugerido do esporte (gravado explícito).
    final scoringSport = scoringSportOf(draft.sport, draft.sportRaw);
    if (widget.existing == null && scoringSport != null) {
      _category = _category.copyWith(
        scoringProfileRaw: suggestedScoringProfile(
          scoringSport,
          _category.bestOf,
        ),
      );
    }
    _nameController = TextEditingController(text: _category.name);
    _priceController = TextEditingController(
      text: formatCents(_category.priceCents).replaceAll(r'R$', '').trim(),
    );
    _ageMinController = TextEditingController(
      text: _category.ageMinYears?.toString() ?? '',
    );
    _ageMaxController = TextEditingController(
      text: _category.ageMaxYears?.toString() ?? '',
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _priceController.dispose();
    _ageMinController.dispose();
    _ageMaxController.dispose();
    super.dispose();
  }

  Future<void> _pickStartsAt() async {
    final window = categoryStartWindow(ref.read(tournamentCreateDraftProvider));
    if (window == null) return;
    final current = _category.startsAt;
    final initialDay = current != null &&
            !current.isBefore(window.min) &&
            !current.isAfter(window.max)
        ? current
        : window.min;
    final day = await showDatePicker(
      context: context,
      initialDate: initialDay,
      firstDate: window.min,
      lastDate: window.max,
    );
    if (day == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(current ?? DateTime(0, 1, 1, 8)),
    );
    if (time == null || !mounted) return;
    setState(
      () => _category = _category.copyWith(
        startsAt: DateTime(
          day.year,
          day.month,
          day.day,
          time.hour,
          time.minute,
        ),
      ),
    );
  }

  void _save() {
    final startError = categoryStartError(
      _category,
      ref.read(tournamentCreateDraftProvider),
    );
    if (startError != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(startError)));
      return;
    }
    final name = _nameController.text.trim().isEmpty
        ? suggestCategoryName(_category)
        : _nameController.text.trim();
    // A disputa carregada é preservada: o editor do app não oferece o seletor,
    // mas uma categoria trio/quarteto/quinteto criada no portal não pode ser
    // rebaixada para dupla ao reeditar qualquer outro campo.
    final saved = _category.copyWith(name: name);
    final notifier = ref.read(tournamentCreateWizardProvider.notifier);
    if (widget.existing != null) {
      notifier.updateCategory(saved);
    } else {
      notifier.addCategory(saved);
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final bottom = media.viewInsets.bottom;
    final maxHeight = media.size.height - media.padding.top - 12;

    return SafeArea(
      bottom: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, 12, 20, 20 + bottom),
          child: SingleChildScrollView(
            clipBehavior: Clip.none,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: context.themeColors.onSurfaceMuted.withValues(
                        alpha: 0.3,
                      ),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 32),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        widget.existing == null
                            ? 'Nova categoria'
                            : 'Editar categoria',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const OrganizerSectionLabel('NOME DA CATEGORIA'),
                const SizedBox(height: 8),
                OrganizerTextField(
                  controller: _nameController,
                  hintText: suggestCategoryName(_category),
                ),
                const SizedBox(height: 16),
                const OrganizerSectionLabel('GÊNERO'),
                const SizedBox(height: 8),
                OrganizerSegmentedControl(
                  options: TournamentCategoryGender.values,
                  selected: _category.gender,
                  labelBuilder: categoryGenderLabel,
                  onSelected: (value) => setState(
                    () => _category = _category.copyWith(gender: value),
                  ),
                ),
                const SizedBox(height: 16),
                const OrganizerSectionLabel('FAIXA ETÁRIA'),
                const SizedBox(height: 8),
                OrganizerChipSelector(
                  horizontalScroll: true,
                  options: TournamentAgeBand.values,
                  selected: _category.ageBand,
                  labelBuilder: ageBandLabel,
                  onSelected: (value) => setState(
                    () => _category = _category.copyWith(ageBand: value),
                  ),
                ),
                const SizedBox(height: 12),
                _AgeRestrictionSection(
                  category: _category,
                  minController: _ageMinController,
                  maxController: _ageMaxController,
                  onReferenceChanged: (ref) => setState(
                    () => _category = _category.copyWith(ageReference: ref),
                  ),
                  onCustomToggled: (enabled) => setState(
                    () => _category =
                        _category.copyWith(ageCustomEnabled: enabled),
                  ),
                  onMinChanged: (value) => setState(
                    () => _category = _category.copyWith(
                      ageMinYears: value,
                      clearAgeMinYears: value == null,
                    ),
                  ),
                  onMaxChanged: (value) => setState(
                    () => _category = _category.copyWith(
                      ageMaxYears: value,
                      clearAgeMaxYears: value == null,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const OrganizerSectionLabel('FAIXA DE NÍVEL'),
                const SizedBox(height: 8),
                // Quebra linha em vez de rolar: com 7 chips o "Até um nível"
                // (e o Livre, o preset padrão) nasciam fora da tela do celular.
                OrganizerChipSelector<String?>(
                  key: const Key('category-level-preset-selector'),
                  options: [
                    for (final preset in categoryLevelPresets) preset.label,
                    categoryLevelUpToChipLabel,
                  ],
                  selected: _levelUpToActive
                      ? categoryLevelUpToChipLabel
                      : activeCategoryLevelPreset(_category),
                  labelBuilder: (label) => label ?? '',
                  onSelected: _selectLevelChip,
                ),
                if (_levelUpToActive) ...[
                  const SizedBox(height: 12),
                  const OrganizerSectionLabel('ATÉ O NÍVEL'),
                  const SizedBox(height: 8),
                  // Quebra linha em vez de rolar: com 7 degraus numa linha só o
                  // nível marcado ficava fora da tela do celular ao reabrir.
                  OrganizerChipSelector<TournamentSkillLevel>(
                    key: const Key('category-level-up-to-selector'),
                    options: categoryLevelLadder,
                    selected: _category.skillLevel,
                    labelBuilder: skillLevelLabel,
                    onSelected: (level) => setState(() {
                      // Fixa o modo: numa categoria reaberta ele vinha só da
                      // faixa, e Iniciante 2/Open (faixas dos presets
                      // Iniciante/Livre) fariam a escada sumir na edição.
                      _levelUpToChoice = true;
                      _category = _category.copyWith(
                        skillLevel: level,
                        minLevel: 'Iniciante 1',
                      );
                    }),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    categoryLevelUpToHint(_category.skillLevel),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: context.themeColors.onSurfaceMuted,
                    ),
                  ),
                ],
                if (activeCategoryLevelPreset(_category) == null &&
                    !_levelUpToActive) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Faixa personalizada (legado) — escolha um preset para '
                    'alterar.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: context.themeColors.onSurfaceMuted,
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                _CategoryStartSection(
                  category: _category,
                  draft: ref.watch(tournamentCreateDraftProvider),
                  onPick: _pickStartsAt,
                  onClear: () => setState(
                    () => _category = _category.copyWith(clearStartsAt: true),
                  ),
                ),
                const SizedBox(height: 20),
                OrganizerCategoryFormatSection(
                  sport: ref.watch(tournamentCreateDraftProvider).sport,
                  bracketSystem: _category.bracketSystem,
                  teamsPerGroup: _category.teamsPerGroup,
                  qualifiersPerGroup: _category.qualifiersPerGroup,
                  overallQualifiers: _category.overallQualifiers,
                  spots: _category.spots,
                  kocTeamsPerCourt: _category.kocTeamsPerCourt,
                  kocQualifiersPerRound: _category.kocQualifiersPerRound,
                  kocRoundDurationSec: _category.kocRoundDurationSec,
                  onKocTeamsPerCourtChanged: (value) => setState(
                    () => _category = _category.copyWith(kocTeamsPerCourt: value),
                  ),
                  onKocQualifiersPerRoundChanged: (value) => setState(
                    () => _category = _category.copyWith(
                      kocQualifiersPerRound: value,
                    ),
                  ),
                  onKocRoundDurationSecChanged: (value) => setState(
                    () => _category = _category.copyWith(
                      kocRoundDurationSec: value,
                    ),
                  ),
                  onBracketSystemChanged: (system) => setState(
                    () => _category = _category.copyWith(bracketSystem: system),
                  ),
                  onTeamsPerGroupChanged: (value) {
                    if (value < 2) return;
                    setState(
                      () =>
                          _category = _category.copyWith(teamsPerGroup: value),
                    );
                  },
                  onQualifiersPerGroupChanged: (value) {
                    if (value < 1) return;
                    setState(
                      () => _category = _category.copyWith(
                        qualifiersPerGroup: value,
                      ),
                    );
                  },
                ),
                if (scoringSportOf(
                      ref.watch(tournamentCreateDraftProvider).sport,
                      ref.watch(tournamentCreateDraftProvider).sportRaw,
                    )
                    case final scoringSport?) ...[
                  const SizedBox(height: 20),
                  OrganizerCategoryScoringSection(
                    category: _category,
                    sport: scoringSport,
                    onChanged: (c) => setState(() => _category = c),
                  ),
                ],
                const SizedBox(height: 20),
                const OrganizerSectionLabel('VAGAS & PREÇO'),
                const SizedBox(height: 12),
                OrganizerNumericStepper(
                  valueLabel: spotsUnitLabel(
                    _category.dispute,
                    _category.spots,
                  ),
                  minReached: _category.spots <= 2,
                  onDecrement: () => setState(
                    () => _category = _category.copyWith(
                      spots: _category.spots - 1,
                    ),
                  ),
                  onIncrement: () => setState(
                    () => _category = _category.copyWith(
                      spots: _category.spots + 1,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                OrganizerToggleSettingRow(
                  icon: Icons.account_balance_wallet_outlined,
                  title: 'Usar preço padrão do torneio',
                  subtitle:
                      '${formatCents(ref.read(tournamentCreateDraftProvider).defaultPriceCents)} por ${categoryDisputeShort(_category.dispute).toLowerCase()}',
                  value: _category.useDefaultPrice,
                  onChanged: (value) {
                    final defaultPrice = ref
                        .read(tournamentCreateDraftProvider)
                        .defaultPriceCents;
                    setState(
                      () => _category = _category.copyWith(
                        useDefaultPrice: value,
                        priceCents: value ? defaultPrice : _category.priceCents,
                      ),
                    );
                  },
                ),
                if (!_category.useDefaultPrice) ...[
                  const SizedBox(height: 12),
                  OrganizerTextField(
                    controller: _priceController,
                    hintText: '180',
                    keyboardType: TextInputType.number,
                    onChanged: (value) {
                      final parsed = int.tryParse(
                        value.replaceAll(RegExp(r'[^0-9]'), ''),
                      );
                      if (parsed != null) {
                        setState(
                          () => _category = _category.copyWith(
                            priceCents: parsed * 100,
                          ),
                        );
                      }
                    },
                  ),
                ],
                const SizedBox(height: 20),
                SizedBox(
                  height: 52,
                  child: FilledButton(
                    onPressed: _save,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.brand,
                      foregroundColor: AppColors.black,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          'Salvar categoria',
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                        SizedBox(width: 8),
                        Icon(Icons.check_rounded, size: 18),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Início da categoria: opcional, e o seletor só oferece dias dentro do
/// período do torneio. O erro aparece quando as datas do torneio mudaram
/// depois e o horário gravado ficou de fora.
class _CategoryStartSection extends StatelessWidget {
  const _CategoryStartSection({
    required this.category,
    required this.draft,
    required this.onPick,
    required this.onClear,
  });

  final TournamentCategoryDraft category;
  final TournamentCreateDraft draft;
  final VoidCallback onPick;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final hintStyle = Theme.of(context).textTheme.bodySmall;
    final window = categoryStartWindow(draft);
    if (window == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const OrganizerSectionLabel('INÍCIO DA CATEGORIA'),
          const SizedBox(height: 8),
          Text(
            'Defina o início e o fim do torneio no passo "Local e data" para '
            'escolher quando esta categoria começa.',
            style: hintStyle?.copyWith(color: colors.onSurfaceMuted),
          ),
        ],
      );
    }
    final error = categoryStartError(category, draft);
    final startsAt = category.startsAt;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OrganizerDateField(
          key: const Key('category-starts-at-field'),
          label: 'INÍCIO DA CATEGORIA (OPCIONAL)',
          value: startsAt == null
              ? 'Sem horário definido'
              : formatCategoryStartLabel(startsAt),
          onTap: onPick,
        ),
        const SizedBox(height: 6),
        Text(
          error ?? categoryStartHint(draft, hasValue: startsAt != null),
          style: hintStyle?.copyWith(
            color: error != null ? colors.live : colors.onSurfaceMuted,
          ),
        ),
        if (startsAt != null)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: onClear,
              child: const Text('Remover horário'),
            ),
          ),
      ],
    );
  }
}

/// Referência da idade + restrição personalizada (mín/máx/faixa).
class _AgeRestrictionSection extends StatelessWidget {
  const _AgeRestrictionSection({
    required this.category,
    required this.minController,
    required this.maxController,
    required this.onReferenceChanged,
    required this.onCustomToggled,
    required this.onMinChanged,
    required this.onMaxChanged,
  });

  final TournamentCategoryDraft category;
  final TextEditingController minController;
  final TextEditingController maxController;
  final ValueChanged<TournamentAgeReference> onReferenceChanged;
  final ValueChanged<bool> onCustomToggled;
  final ValueChanged<int?> onMinChanged;
  final ValueChanged<int?> onMaxChanged;

  int? _parseAge(String raw) {
    final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    return digits.isEmpty ? null : int.tryParse(digits);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const OrganizerSectionLabel('REFERÊNCIA DA IDADE'),
        const SizedBox(height: 8),
        DropdownButtonFormField<TournamentAgeReference>(
          initialValue: category.ageReference,
          isExpanded: true,
          decoration: InputDecoration(
            filled: true,
            fillColor: context.themeColors.surfaceCard,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(
                color:
                    context.themeColors.onSurfaceMuted.withValues(alpha: 0.15),
              ),
            ),
          ),
          items: [
            for (final ref in TournamentAgeReference.values)
              DropdownMenuItem(value: ref, child: Text(ageReferenceLabel(ref))),
          ],
          onChanged: (value) {
            if (value != null) onReferenceChanged(value);
          },
        ),
        const SizedBox(height: 8),
        OrganizerToggleSettingRow(
          icon: Icons.tune_rounded,
          title: 'Personalizar restrição de idade',
          subtitle: 'Defina idade mínima, máxima ou faixa (sobrepõe o preset).',
          value: category.ageCustomEnabled,
          onChanged: onCustomToggled,
        ),
        if (category.ageCustomEnabled) ...[
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const OrganizerSectionLabel('IDADE MÍNIMA'),
                    const SizedBox(height: 8),
                    OrganizerTextField(
                      controller: minController,
                      hintText: 'ex.: 18',
                      keyboardType: TextInputType.number,
                      onChanged: (v) => onMinChanged(_parseAge(v)),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const OrganizerSectionLabel('IDADE MÁXIMA'),
                    const SizedBox(height: 8),
                    OrganizerTextField(
                      controller: maxController,
                      hintText: 'ex.: 35',
                      keyboardType: TextInputType.number,
                      onChanged: (v) => onMaxChanged(_parseAge(v)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}
