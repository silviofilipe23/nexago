import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../../../../core/theme/app_theme_colors.dart';
import '../../../domain/class_directory_logic.dart'
    show directoryLevelLabel, isAthleteClassLevel;
import '../../../domain/class_trial.dart';
import '../../../domain/class_trial_sheet.dart';
import '../imersiva/class_look.dart';
import '../palco/palco_look.dart';
import 'trial_card_parts.dart';
import 'trial_card_type.dart';
import 'trial_error_band.dart';
import 'trial_option_card.dart';
import 'trial_scroll_fade.dart';
import 'trial_sheet_look.dart';

/// O que não deu certo, e com qual aula.
class TrialFailure {
  const TrialFailure({
    required this.message,
    required this.option,
    this.unanswered = false,
  });

  final String message;
  final ClassTrialOption option;

  /// O servidor não respondeu: a aula pode ter entrado.
  final bool unanswered;

  /// "Qui 31 · 20:00 · Vôlei Avançado".
  String get detail => '${trialOptionWhen(option)} · ${option.className}';
}

/// As aulas do dia aberto. Ocupa sempre a mesma altura: uma aula enche a área,
/// duas dividem, três ou mais rolam dentro dela.
class TrialStage extends StatelessWidget {
  const TrialStage({
    super.key,
    required this.choice,
    required this.today,
    required this.athleteLevel,
    required this.tone,
    required this.failure,
    required this.locked,
    required this.flowing,
    required this.onPick,
    this.round = 0,
    this.onRetry,
    this.retrying = false,
  });

  final TrialChoice choice;
  final String today;
  final String? athleteLevel;
  final ClassOriginTone tone;

  /// Faixa de erro presa sob os cartões.
  final TrialFailure? failure;
  final bool locked;

  /// Tela apertada: quem rola é a folha, e aqui tudo tem a altura que pede.
  final bool flowing;
  final ValueChanged<ClassTrialOption> onPick;

  /// Quantas falhas já houve: a cada uma, a lista do dia recomeça do alto.
  final int round;

  /// Recarregar os horários, quando a lista nova também falhou.
  final VoidCallback? onRetry;
  final bool retrying;

  @override
  Widget build(BuildContext context) {
    final type = TrialCardType.of(context);
    final failure = this.failure;
    final cards = AbsorbPointer(
      absorbing: locked,
      child: _cards(context, type),
    );
    final bands = [
      if (failure != null)
        TrialErrorBand(
          message: failure.message,
          detail: failure.detail,
          onRetry: onRetry,
          retrying: retrying,
        ),
    ];
    // Uma aula com a faixa não rola: o cartão fica inteiro e a folha cresce se
    // a mensagem pedir mais linhas.
    final fits = failure != null && choice.options.length == 1;
    final loose = flowing || fits;
    final content = Column(
      mainAxisSize: loose ? MainAxisSize.min : MainAxisSize.max,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TrialSheetLook.cardGap,
      children: [
        // Na tela apertada a faixa vem antes, senão fica abaixo da dobra.
        if (flowing) ...bands,
        if (loose) cards else Expanded(child: cards),
        if (!flowing) ...bands,
      ],
    );
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: 'Aulas do dia',
      child: loose
          ? content
          : SizedBox(
              height: type.stage +
                  (onRetry == null ? 0 : TrialErrorBand.retryHeight),
              child: content,
            ),
    );
  }

  Widget _cards(BuildContext context, TrialCardType type) {
    final options = choice.options;
    if (options.length == 1) return _single(context, type, options.single);
    final dense = options.length > 2;
    final height = type.compact(dense: dense);
    final list = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TrialSheetLook.cardGap,
      children: [
        for (final o in options)
          TrialCompactCard(
            key: _keyOf(o),
            option: o,
            today: today,
            athleteLevel: athleteLevel,
            selected: o.sessionId == choice.selected?.sessionId,
            dense: dense,
            tone: tone,
            onTap: () => onPick(o),
          ),
      ],
    );
    if (flowing) return list;
    return _ScrollingCards(
      // Outro dia recomeça do alto; depois de uma falha, também.
      key: ValueKey((choice.day, round)),
      reveal: math.max(
        0,
        options.indexWhere((o) => o == choice.selected),
      ),
      step: height + TrialSheetLook.cardGap,
      child: list,
    );
  }

  Widget _single(BuildContext context, TrialCardType type, ClassTrialOption o) {
    final colors = context.themeColors;
    final selected = o.sessionId == choice.selected?.sessionId;
    final failure = this.failure;
    final short = failure != null;
    final height = short
        ? type.medium
        : flowing
            ? type.full
            : type.stage;
    final suggested = failure != null &&
        failure.option.date == o.date &&
        failure.option.sessionId != o.sessionId;
    final mine = isAthleteClassLevel(o.level, athleteLevel);
    final card = TrialTallCard(
      key: _keyOf(o),
      option: o,
      today: today,
      metrics: short ? TrialTallMetrics.medium : TrialTallMetrics.full,
      height: height,
      light: selected ? TrialCardLight.chosen(tone.base) : null,
      tag: TrialTag(
        suggested ? _otherTag(o) : trialLevelTag(o, athleteLevel),
        fill: mine && !suggested ? tone.base : null,
        ink: mine && !suggested ? PalcoLook.onTone : PalcoLook.support(colors),
      ),
      semanticLabel: trialOptionSemanticLabel(
        o,
        today: today,
        athleteLevel: athleteLevel,
      ),
      selected: selected,
      onTap: selected ? null : () => onPick(o),
    );
    return SizedBox(height: height, child: card);
  }

  static Key _keyOf(ClassTrialOption o) =>
      Key('class-trial-option-${o.sessionId}');

  static String _otherTag(ClassTrialOption o) => [
        'Outra aula do dia',
        if (o.level.isNotEmpty) directoryLevelLabel(o.level),
      ].join(' · ');
}

/// Cartões que rolam na área deles, já com o escolhido à vista.
class _ScrollingCards extends StatefulWidget {
  const _ScrollingCards({
    super.key,
    required this.reveal,
    required this.step,
    required this.child,
  });

  final int reveal;
  final double step;
  final Widget child;

  @override
  State<_ScrollingCards> createState() => _ScrollingCardsState();
}

class _ScrollingCardsState extends State<_ScrollingCards> {
  /// O segundo já cabe com o primeiro; do terceiro em diante, desce até ele.
  late final ScrollController _scroll = ScrollController(
    initialScrollOffset: widget.reveal < 2 ? 0 : widget.reveal * widget.step,
  );

  @override
  void initState() {
    super.initState();
    if (widget.reveal < 2) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      final max = _scroll.position.maxScrollExtent;
      if (_scroll.offset > max) _scroll.jumpTo(max);
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TrialScrollFade(
        child: SingleChildScrollView(
          controller: _scroll,
          child: widget.child,
        ),
      );
}
