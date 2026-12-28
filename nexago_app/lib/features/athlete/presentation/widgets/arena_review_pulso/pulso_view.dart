import 'package:flutter/material.dart';

import '../../../domain/arena_review.dart';
import '../../../domain/arena_review_form_logic.dart';
import '../../../domain/arena_review_pulso_logic.dart';
import 'pulso_backdrop.dart';
import 'pulso_comment_editor.dart';
import 'pulso_dock.dart';
import 'pulso_header.dart';
import 'pulso_look.dart';
import 'pulso_panel.dart';
import 'pulso_sent.dart';
import 'pulso_stage_text.dart';
import 'pulso_star_track.dart';

/// O que o atleta já respondeu e em que pé está a avaliação.
@immutable
class PulsoAnswers {
  const PulsoAnswers({
    this.rating,
    this.settled,
    this.tags = const {},
    this.onTime,
    this.writing = false,
    this.sending = false,
    this.sent = false,
  });

  /// Nota sob o dedo; [settled] é a última em que ele soltou.
  final int? rating;
  final int? settled;
  final Set<String> tags;
  final bool? onTime;
  final bool writing;
  final bool sending;
  final bool sent;

  /// O dedo ainda está passeando na trilha.
  bool get wandering => rating != settled;

  ArenaPulsoStage get stage => arenaPulsoStageFor(
        rating: rating,
        settled: settled,
        writing: writing,
        sent: sent,
      );
}

/// O que cada toque do palco faz.
@immutable
class PulsoActions {
  const PulsoActions({
    required this.onCross,
    required this.onSettle,
    required this.onToggleTag,
    required this.onOnTime,
    required this.onWrite,
    required this.onStopWriting,
    required this.onSubmit,
    required this.onRebook,
    required this.onBack,
  });

  /// Estrela cruzada pelo dedo, e a nota em que ele soltou.
  final ValueChanged<int> onCross;
  final ValueChanged<int> onSettle;
  final ValueChanged<String> onToggleTag;
  final ValueChanged<bool?> onOnTime;
  final VoidCallback onWrite;
  final VoidCallback onStopWriting;
  final VoidCallback onSubmit;
  final VoidCallback onRebook;
  final VoidCallback onBack;
}

/// "Avaliar a arena" num palco só, sem rolagem: a capa ao fundo, o humor no meio e
/// tudo que se toca na metade de baixo. Quem guarda as respostas é a página.
class PulsoView extends StatefulWidget {
  const PulsoView({
    super.key,
    required this.target,
    required this.answers,
    required this.actions,
    required this.author,
    required this.comment,
    required this.commentFocus,
    required this.rebook,
  });

  final PendingArenaReview target;
  final PulsoAnswers answers;
  final PulsoActions actions;
  final PulsoAuthor author;
  final TextEditingController comment;
  final FocusNode commentFocus;
  final ArenaReviewRebookSuggestion? rebook;

  @override
  State<PulsoView> createState() => _PulsoViewState();
}

class _PulsoViewState extends State<PulsoView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _clock =
      AnimationController(vsync: this, duration: arenaPulsoInviteLength);

  /// Tempo do convite, em ms.
  late final Animation<double> _invite = _clock.drive(
    Tween(begin: 0, end: arenaPulsoInviteLength.inMilliseconds.toDouble()),
  );

  PulsoAnswers get _answers => widget.answers;
  PulsoActions get _actions => widget.actions;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _playInvite();
  }

  @override
  void didUpdateWidget(PulsoView old) {
    super.didUpdateWidget(old);
    _playInvite();
  }

  /// O convite toca só enquanto falta a nota.
  void _playInvite() {
    final wanted = _answers.rating == null && !PulsoMotion.still(context);
    if (!wanted) {
      _clock.stop();
    } else if (_clock.isDismissed) {
      _clock.forward();
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final metrics = ArenaPulsoMetrics(
      width: media.size.width,
      height: media.size.height,
      safeTop: media.padding.top,
      safeBottom: media.padding.bottom,
      keyboard: media.viewInsets.bottom,
      textScale: media.textScaler.scale(_scaleProbe) / _scaleProbe,
    );
    return Stack(
      fit: StackFit.expand,
      children: [
        PulsoBackdrop(
          metrics: metrics,
          stage: _answers.stage,
          rating: _answers.rating,
          coverUrl: widget.target.coverUrl,
          invite: _invite,
        ),
        if (_answers.writing)
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTap: _actions.onStopWriting,
          ),
        Positioned(
          left: metrics.columnLeft,
          width: metrics.columnWidth,
          top: metrics.headerTop,
          bottom: metrics.dockBottom,
          child: _column(metrics),
        ),
      ],
    );
  }

  /// Tamanho de letra usado para ler a escala de fonte do sistema.
  static const double _scaleProbe = 16;

  Widget _column(ArenaPulsoMetrics metrics) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: ArenaPulsoMetrics.margin,
            ),
            child: PulsoHeader(
              arenaName: widget.target.arenaName,
              bookingLine: arenaReviewBookingLine(widget.target),
              onBack: _actions.onBack,
            ),
          ),
          Expanded(
            child: _answers.stage == ArenaPulsoStage.write
                ? PulsoCommentEditor(
                    rating: _answers.rating!,
                    controller: widget.comment,
                    focusNode: widget.commentFocus,
                    enabled: !_answers.sending,
                    onDone: _actions.onStopWriting,
                  )
                : _middle(metrics),
          ),
          _dock(),
        ],
      );

  /// O miolo apoia embaixo, perto do polegar. Só rola quando não cabe (fonte muito
  /// grande ou celular deitado).
  Widget _middle(ArenaPulsoMetrics metrics) => LayoutBuilder(
        builder: (context, box) => SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: box.maxHeight),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _headline(metrics),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: ArenaPulsoMetrics.margin,
                  ),
                  child: PulsoStarTrack(
                    rating: _answers.rating,
                    stage: _answers.stage,
                    enabled: !_answers.sending,
                    invite: _invite,
                    onCross: _actions.onCross,
                    onSettle: _actions.onSettle,
                  ),
                ),
                _grow(context, _belowTrack(metrics)),
              ],
            ),
          ),
        ),
      );

  /// A trilha sobe porque o que está embaixo dela cresce.
  Widget _grow(BuildContext context, Widget child) => PulsoMotion.still(context)
      ? child
      : AnimatedSize(
          duration: PulsoMotion.stage,
          curve: PulsoMotion.ease,
          alignment: Alignment.topCenter,
          child: child,
        );

  Widget _headline(ArenaPulsoMetrics metrics) {
    const side = EdgeInsets.symmetric(horizontal: 20);
    return switch (_answers.stage) {
      ArenaPulsoStage.sent => const SizedBox.shrink(),
      ArenaPulsoStage.ask => Padding(
          padding: side.copyWith(top: 12, bottom: 18),
          child: PulsoQuestion(arenaName: widget.target.arenaName),
        ),
      _ => Padding(
          padding: side.copyWith(bottom: 16),
          child: PulsoMoodWord(
            rating: _answers.rating!,
            size: metrics.moodSize,
          ),
        ),
    };
  }

  Widget _belowTrack(ArenaPulsoMetrics metrics) => switch (_answers.stage) {
        ArenaPulsoStage.ask => const PulsoTrackHint(),
        ArenaPulsoStage.sent => PulsoSent(
            arenaName: widget.target.arenaName,
            rating: _answers.rating!,
            rebook: widget.rebook,
            onRebook: _actions.onRebook,
          ),
        ArenaPulsoStage.rate => PulsoPanel(
            metrics: metrics,
            rating: _answers.settled!,
            tags: _answers.tags,
            onTime: _answers.onTime,
            comment: widget.comment.text,
            enabled: !_answers.wandering && !_answers.sending,
            onToggleTag: _actions.onToggleTag,
            onOnTime: _actions.onOnTime,
            onComment: _actions.onWrite,
          ),
        // Mesma altura da dica, para a trilha não andar sob o dedo.
        _ => const Opacity(opacity: 0, child: PulsoTrackHint()),
      };

  Widget _dock() {
    final sent = _answers.sent;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: ArenaPulsoMetrics.margin),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!sent) ...[
            PulsoPublicNotice(author: widget.author),
            const SizedBox(height: ArenaPulsoMetrics.noticeGap),
          ],
          SizedBox(
            height: ArenaPulsoMetrics.dockHeight,
            child: Align(
              alignment: Alignment.topCenter,
              child: sent
                  ? PulsoBackToAgenda(
                      prominent: widget.rebook == null,
                      onTap: _actions.onBack,
                    )
                  : PulsoSubmitButton(
                      rated: _answers.rating != null,
                      sending: _answers.sending,
                      onSubmit: _answers.settled == null || _answers.wandering
                          ? null
                          : _actions.onSubmit,
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
