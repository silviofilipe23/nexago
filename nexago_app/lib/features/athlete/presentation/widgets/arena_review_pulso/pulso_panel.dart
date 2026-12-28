import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_look.dart'
    show SumulaType;
import '../../../domain/arena_review_form_logic.dart';
import '../../../domain/arena_review_pulso_logic.dart';
import 'pulso_glass.dart';
import 'pulso_glyph.dart';
import 'pulso_look.dart';
import 'pulso_on_time.dart';

/// O que sobe quando a nota firma: opções do tom, horário e comentário.
class PulsoPanel extends StatelessWidget {
  const PulsoPanel({
    super.key,
    required this.metrics,
    required this.rating,
    required this.tags,
    required this.onTime,
    required this.comment,
    required this.enabled,
    required this.onToggleTag,
    required this.onOnTime,
    required this.onComment,
  });

  final ArenaPulsoMetrics metrics;

  /// Nota firme: as opções não trocam enquanto o dedo ainda passeia na trilha.
  final int rating;
  final Set<String> tags;
  final bool? onTime;
  final String comment;

  /// Desligado enquanto o dedo está na trilha ou a avaliação está saindo.
  final bool enabled;
  final ValueChanged<String> onToggleTag;
  final ValueChanged<bool?> onOnTime;
  final VoidCallback onComment;

  static const double _restingOpacity = 0.35;
  static const double _textInset = 20;

  @override
  Widget build(BuildContext context) {
    final tone = arenaReviewToneFor(rating);
    return AnimatedOpacity(
      opacity: enabled ? 1 : _restingOpacity,
      duration: PulsoMotion.of(context, PulsoMotion.light),
      child: IgnorePointer(
        ignoring: !enabled,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 16),
            PulsoRise(
              key: ValueKey(('title', tone)),
              delay: const Duration(milliseconds: 40),
              child: _title(tone),
            ),
            const SizedBox(height: 8),
            _TagRail(
              key: ValueKey(('tags', tone)),
              tone: tone,
              selected: tags,
              textScale: metrics.textScale,
              onToggle: onToggleTag,
            ),
            const SizedBox(height: 12),
            PulsoRise(
              delay: const Duration(milliseconds: 120),
              child: PulsoOnTime(
                value: onTime,
                stacked: metrics.stacksOnTime,
                onChanged: onOnTime,
              ),
            ),
            const SizedBox(height: 12),
            PulsoRise(
              delay: const Duration(milliseconds: 170),
              child: _CommentEntry(comment: comment, onTap: onComment),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _title(ArenaReviewTone tone) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: _textInset),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  arenaReviewTagsTitle(tone),
                  key: const ValueKey('arena-review-tags-title'),
                  style: SumulaType.sora(
                    16,
                    line: 22,
                    weight: FontWeight.w700,
                    spacing: -0.24,
                    color: PulsoLook.text,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Text(
              arenaReviewTagsCount(tags.length),
              style: SumulaType.sora(
                12,
                line: 16,
                weight: FontWeight.w400,
                color: PulsoLook.textMuted,
              ),
            ),
          ],
        ),
      );
}

/// As opções do tom, em fila que corre para o lado.
class _TagRail extends StatelessWidget {
  const _TagRail({
    super.key,
    required this.tone,
    required this.selected,
    required this.textScale,
    required this.onToggle,
  });

  final ArenaReviewTone tone;
  final Set<String> selected;
  final double textScale;
  final ValueChanged<String> onToggle;

  static const double _height = 88;
  static const double _width = 104;

  /// Palavra única comprida ("Estacionamento") não tem onde quebrar.
  static const double _wideWidth = 122;
  static const int _longWord = 13;
  static const Duration _step = Duration(milliseconds: 30);

  double _widthOf(String tag) =>
      (tag.length > _longWord && !tag.contains(' ') ? _wideWidth : _width) *
      _growth;

  double get _growth => textScale < 1 ? 1 : textScale;

  @override
  Widget build(BuildContext context) {
    final tags = switch (tone) {
      ArenaReviewTone.praise => arenaReviewPraiseTags,
      ArenaReviewTone.improve => arenaReviewImprovementTags,
    };
    return SizedBox(
      height: _height * _growth,
      child: SingleChildScrollView(
        key: PageStorageKey(('arena-review-tags', tone)),
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        padding: const EdgeInsets.symmetric(
          horizontal: ArenaPulsoMetrics.margin,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (index, tag) in tags.indexed) ...[
              if (index > 0) const SizedBox(width: 8),
              PulsoRise(
                delay: const Duration(milliseconds: 60) + _step * index,
                child: SizedBox(
                  width: _widthOf(tag),
                  child: _TagTile(
                    label: tag,
                    glyph: PulsoGlyph.forTag(index),
                    tone: tone,
                    selected: selected.contains(tag),
                    onTap: () {
                      HapticFeedback.selectionClick();
                      onToggle(tag);
                    },
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _TagTile extends StatelessWidget {
  const _TagTile({
    required this.label,
    required this.glyph,
    required this.tone,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final PulsoGlyph glyph;
  final ArenaReviewTone tone;
  final bool selected;
  final VoidCallback onTap;

  static const _radius = BorderRadius.all(Radius.circular(20));

  @override
  Widget build(BuildContext context) {
    final (mark, fill) = switch (tone) {
      ArenaReviewTone.praise => (PulsoLook.brandMark, PulsoLook.praiseFill),
      ArenaReviewTone.improve => (PulsoLook.bad, PulsoLook.improveFill),
    };
    return PulsoPressable(
      onTap: onTap,
      radius: _radius,
      selected: selected,
      child: AnimatedContainer(
        duration: PulsoMotion.of(context, PulsoMotion.light),
        padding: const EdgeInsets.fromLTRB(12, 12, 0, 10),
        decoration: BoxDecoration(
          color: selected ? fill : PulsoLook.white(0.075),
          borderRadius: _radius,
        ),
        // Contorno por cima: a espessura muda sem empurrar o texto.
        foregroundDecoration: BoxDecoration(
          borderRadius: _radius,
          border: Border.all(
            color: selected ? mark : PulsoLook.white(0.1),
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                PulsoIcon(glyph, color: selected ? mark : PulsoLook.textSoft),
                const Spacer(),
                if (selected) _Check(color: mark),
                const SizedBox(width: 10),
              ],
            ),
            const Spacer(),
            Text(
              label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: SumulaType.sora(
                12,
                line: 15,
                weight: FontWeight.w600,
                spacing: -0.24,
                color: PulsoLook.text,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Check extends StatelessWidget {
  const _Check({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        child: const SizedBox.square(
          dimension: 20,
          child: Center(
            child: PulsoIcon(
              PulsoGlyph.check,
              color: PulsoLook.onBrand,
              size: 12,
              stroke: 3.6,
            ),
          ),
        ),
      );
}

/// Entrada do comentário: convida a escrever ou mostra o começo do que já foi.
class _CommentEntry extends StatelessWidget {
  const _CommentEntry({required this.comment, required this.onTap});

  final String comment;
  final VoidCallback onTap;

  static const _radius = BorderRadius.all(Radius.circular(26));

  @override
  Widget build(BuildContext context) {
    final written = comment.trim();
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: ArenaPulsoMetrics.margin,
      ),
      child: PulsoPressable(
        key: const ValueKey('arena-review-comment-toggle'),
        onTap: onTap,
        radius: _radius,
        child: Container(
          constraints: const BoxConstraints(minHeight: 52),
          padding: const EdgeInsets.fromLTRB(14, 8, 16, 8),
          decoration: BoxDecoration(
            color: PulsoLook.white(0.07),
            borderRadius: _radius,
            border: Border.all(color: PulsoLook.white(0.1)),
          ),
          child: Row(
            children: [
              const PulsoIcon(
                PulsoGlyph.pencil,
                color: PulsoLook.textSoft,
                size: 20,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  written.isEmpty ? 'Escrever um comentário' : written,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: SumulaType.sora(
                    written.isEmpty ? 14 : 12.5,
                    line: 17,
                    color: written.isEmpty
                        ? PulsoLook.textSoft
                        : PulsoLook.text,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
