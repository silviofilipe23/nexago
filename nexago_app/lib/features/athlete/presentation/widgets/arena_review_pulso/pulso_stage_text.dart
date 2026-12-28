import 'package:flutter/material.dart';

import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_look.dart'
    show SumulaType;
import '../../../domain/arena_review_eligibility.dart';
import '../../../domain/arena_review_form_logic.dart';
import '../../../domain/arena_review_pulso_logic.dart';
import 'pulso_look.dart';

/// Sem nota: a pergunta grande no meio do palco.
class PulsoQuestion extends StatelessWidget {
  const PulsoQuestion({super.key, required this.arenaName});

  final String arenaName;

  /// Título deste tamanho já é grande: a fonte do sistema só o aumenta um pouco.
  static const double _maxScale = 1.15;
  static const int _maxLines = 4;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MediaQuery.withClampedTextScaling(
            maxScaleFactor: _maxScale,
            child: Text(
              arenaReviewQuestion(arenaName),
              textAlign: TextAlign.center,
              maxLines: _maxLines,
              overflow: TextOverflow.ellipsis,
              style: SumulaType.sora(
                36,
                line: 40,
                weight: FontWeight.w700,
                spacing: -1.26,
                color: PulsoLook.text,
              ).copyWith(shadows: [_shadow(0.7, 24)]),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            arenaReviewHint(null),
            key: const ValueKey('arena-review-hint'),
            textAlign: TextAlign.center,
            style: SumulaType.sora(
              14,
              line: 20,
              weight: FontWeight.w400,
              color: PulsoLook.textSoft,
            ),
          ),
        ],
      );
}

/// Com nota: a palavra do humor, que sobe ou desce conforme a nota, e a frase.
class PulsoMoodWord extends StatefulWidget {
  const PulsoMoodWord({super.key, required this.rating, required this.size});

  final int rating;
  final double size;

  @override
  State<PulsoMoodWord> createState() => _PulsoMoodWordState();
}

class _PulsoMoodWordState extends State<PulsoMoodWord> {
  static const double _tracking = -0.055;
  static const double _travel = 24;

  bool _up = true;

  @override
  void didUpdateWidget(PulsoMoodWord old) {
    super.didUpdateWidget(old);
    if (old.rating != widget.rating) _up = widget.rating > old.rating;
  }

  @override
  Widget build(BuildContext context) {
    final rating = widget.rating;
    final word = arenaReviewMoodLabel(rating);
    final hint = arenaReviewHint(rating);
    return Semantics(
      container: true,
      liveRegion: true,
      label: '$word. $hint',
      child: ExcludeSemantics(
        child: PulsoRise(
          key: ValueKey(rating),
          duration: PulsoMotion.word,
          offset: _up ? _travel : -_travel,
          scale: _up ? 0.94 : 1.04,
          child: Column(
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  word,
                  key: const ValueKey('arena-review-mood'),
                  maxLines: 1,
                  textScaler: TextScaler.noScaling,
                  style: SumulaType.sora(
                    widget.size,
                    line: widget.size * ArenaPulsoMetrics.moodLine,
                    weight: FontWeight.w800,
                    spacing: widget.size * _tracking,
                    color: Colors.white,
                  ).copyWith(shadows: [_shadow(0.65, 30, 4)]),
                ),
              ),
              Text(
                hint,
                key: const ValueKey('arena-review-hint'),
                textAlign: TextAlign.center,
                style: SumulaType.sora(
                  16,
                  line: 22,
                  weight: FontWeight.w600,
                  color: PulsoLook.mood(arenaPulsoMoodOf(rating)),
                ).copyWith(shadows: [_shadow(0.9, 12, 1)]),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Dica embaixo da trilha, antes da nota.
class PulsoTrackHint extends StatelessWidget {
  const PulsoTrackHint({super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        child: Text(
          'Toque nas estrelas ou arraste',
          textAlign: TextAlign.center,
          style: SumulaType.sora(
            13,
            line: 18,
            weight: FontWeight.w600,
            color: PulsoLook.text,
          ),
        ),
      );
}

Shadow _shadow(double alpha, double blur, [double dy = 2]) => Shadow(
      color: PulsoLook.shade(alpha),
      blurRadius: blur,
      offset: Offset(0, dy),
    );
