import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/sports/scoring_profile.dart';
import '../../../../core/sports/scoring_rules.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../domain/ladder_group.dart';
import '../../domain/ladder_score_draft.dart';
import 'ladder_sheet_frame.dart';

/// "Lançar placar" dos jogos do rodízio. Devolve os jogos no formato da
/// callable (já validados como o servidor valida) ou `null`.
Future<List<Map<String, Object?>>?> showLadderScoreSheet(
  BuildContext context, {
  required LadderGroup group,
  required ScoringProfile profile,
}) =>
    showLadderSheet<List<Map<String, Object?>>>(
      context,
      (_) => _ScoreSheet(group: group, profile: profile),
    );

String _sideNames(LadderGroup group, List<String> side) =>
    side.map(group.firstNameOf).join(' e ');

class _ScoreSheet extends StatefulWidget {
  const _ScoreSheet({required this.group, required this.profile});

  final LadderGroup group;
  final ScoringProfile profile;

  @override
  State<_ScoreSheet> createState() => _ScoreSheetState();
}

class _ScoreSheetState extends State<_ScoreSheet> {
  late List<LadderGameDraft> _drafts =
      widget.group.games.map(LadderGameDraft.fromGame).toList();
  String? _error;

  void _update(int index, LadderGameDraft draft) => setState(() {
        _error = null;
        _drafts = [
          for (var i = 0; i < _drafts.length; i++)
            i == index ? draft : _drafts[i],
        ];
      });

  void _submit() {
    final result = resultPayload(_drafts, widget.profile);
    if (result.error != null) {
      setState(() => _error = result.error);
      return;
    }
    Navigator.pop(context, result.games);
  }

  @override
  Widget build(BuildContext context) {
    final group = widget.group;
    return LadderSheetFrame(
      title: 'Lançar placar',
      subtitle: 'Placar de games de cada jogo, na ordem do rodízio. O grupo '
          'tem 24h para conferir.',
      children: [
        for (var i = 0; i < group.games.length; i++) ...[
          _GameFields(
            index: i,
            title: '${_sideNames(group, group.games[i].sideA)} × '
                '${_sideNames(group, group.games[i].sideB)}',
            sitsOut: group.games[i].sitsOut == null
                ? null
                : group.firstNameOf(group.games[i].sitsOut!),
            draft: _drafts[i],
            kind: draftKind(_drafts[i], widget.profile),
            onChanged: (d) => _update(i, d),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        if (_error != null) ...[
          Text(
            _error!,
            key: const Key('ladder-score-error'),
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        FilledButton(
          key: const Key('ladder-score-submit'),
          onPressed: _submit,
          child: const Text('Lançar placar'),
        ),
      ],
    );
  }
}

class _GameFields extends StatelessWidget {
  const _GameFields({
    required this.index,
    required this.title,
    required this.sitsOut,
    required this.draft,
    required this.kind,
    required this.onChanged,
  });

  final int index;
  final String title;
  final String? sitsOut;
  final LadderGameDraft draft;
  final QuickSetKind kind;
  final ValueChanged<LadderGameDraft> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final superTb = kind == QuickSetKind.superTiebreak;
    final showTb = kind == QuickSetKind.gamesTiebreak || superTb;
    // Material (e não Container com cor): o CheckboxListTile pinta o toque
    // no Material mais próximo.
    return Material(
      color: colors.surfaceRaised,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'JOGO ${index + 1}${sitsOut == null ? '' : ' · $sitsOut folga'}',
              style:
                  AppTypography.eyebrow.copyWith(color: colors.onSurfaceMuted),
            ),
            const SizedBox(height: 4),
            Text(
              title,
              style: AppTypography.titleS.copyWith(color: colors.onSurface),
            ),
            const SizedBox(height: AppSpacing.sm),
            if (!superTb)
              _ScorePair(
                keyPrefix: 'ladder-score-$index',
                label: 'Games',
                a: draft.a,
                b: draft.b,
                onA: (v) => onChanged(draft.copyWith(a: v)),
                onB: (v) => onChanged(draft.copyWith(b: v)),
              ),
            if (showTb) ...[
              const SizedBox(height: AppSpacing.sm),
              _ScorePair(
                keyPrefix: 'ladder-score-$index-tb',
                label: superTb ? 'Super tie-break' : 'Tie-break',
                a: draft.tbA,
                b: draft.tbB,
                onA: (v) => onChanged(draft.copyWith(tbA: v)),
                onB: (v) => onChanged(draft.copyWith(tbB: v)),
              ),
            ],
            CheckboxListTile(
              key: Key('ladder-score-$index-interrupted'),
              contentPadding: EdgeInsets.zero,
              dense: true,
              controlAffinity: ListTileControlAffinity.leading,
              value: draft.interrupted,
              onChanged: (v) => onChanged(draft.copyWith(interrupted: v)),
              title: const Text('Interrompido (acabou o horário)'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ScorePair extends StatelessWidget {
  const _ScorePair({
    required this.keyPrefix,
    required this.label,
    required this.a,
    required this.b,
    required this.onA,
    required this.onB,
  });

  final String keyPrefix;
  final String label;
  final String a;
  final String b;
  final ValueChanged<String> onA;
  final ValueChanged<String> onB;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: AppTypography.bodyM
                .copyWith(color: context.themeColors.onSurfaceMuted),
          ),
        ),
        _ScoreField(key: Key('$keyPrefix-a'), value: a, onChanged: onA),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 8),
          child: Text('×'),
        ),
        _ScoreField(key: Key('$keyPrefix-b'), value: b, onChanged: onB),
      ],
    );
  }
}

class _ScoreField extends StatelessWidget {
  const _ScoreField({super.key, required this.value, required this.onChanged});

  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 56,
        child: TextFormField(
          initialValue: value,
          onChanged: onChanged,
          textAlign: TextAlign.center,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(2),
          ],
          decoration: const InputDecoration(
            isDense: true,
            contentPadding: EdgeInsets.symmetric(vertical: 10),
          ),
        ),
      );
}
