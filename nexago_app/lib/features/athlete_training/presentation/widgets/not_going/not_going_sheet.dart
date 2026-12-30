import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/errors/friendly_error_message.dart';
import '../../../../athlete/domain/athlete_profile_providers.dart';
import '../../../../professor_links/application/professor_links_providers.dart';
import '../../../application/athlete_training_providers.dart';
import '../../../domain/athlete_training.dart';
import '../../../domain/class_presence.dart';
import '../../../domain/not_going_note.dart';
import '../../../infrastructure/class_presence_repository.dart';
import 'not_going_layout.dart';

/// Folha "Não vou à aula" (canvas "Recado"): o aviso ao professor, escrito na
/// frente do atleta, e o resultado dele na mesma folha.
///
/// Fecha com o id do crédito quando o atleta vai escolher a reposição, e com
/// `null` em qualquer outra saída.
class TrainingNotGoingSheet extends ConsumerStatefulWidget {
  const TrainingNotGoingSheet({super.key, required this.training, this.after});

  final TrainingSession training;

  /// Um "Vou" ainda a caminho: o aviso só sai depois dele, para ser a última
  /// palavra.
  final Future<void>? after;

  @override
  ConsumerState<TrainingNotGoingSheet> createState() =>
      _TrainingNotGoingSheetState();
}

class _TrainingNotGoingSheetState extends ConsumerState<TrainingNotGoingSheet> {
  /// De quanto em quanto tempo o prazo do crédito é conferido.
  static const _tick = Duration(seconds: 20);

  /// Em "Avisar e repor", o tempo de ver que o aviso chegou.
  static const _resultPause = Duration(milliseconds: 900);

  final _message = TextEditingController();
  final _messageFocus = FocusNode();
  late final Timer _clock = Timer.periodic(_tick, (_) => setState(() {}));
  Timer? _autoPick;

  String _reason = kNotGoingReasons.first.$1;
  NotGoingActionKind? _sending;
  ClassRsvpResult? _outcome;
  String? _error;

  @override
  void initState() {
    super.initState();
    _clock;
  }

  @override
  void dispose() {
    _clock.cancel();
    _autoPick?.cancel();
    _message.dispose();
    _messageFocus.dispose();
    super.dispose();
  }

  bool get _isExtra => widget.training.isMakeup || widget.training.isTrial;

  void _run(NotGoingActionKind kind) => switch (kind) {
    NotGoingActionKind.notify ||
    NotGoingActionKind.notifyAndMakeup => unawaited(_send(kind)),
    NotGoingActionKind.close => _close(),
    NotGoingActionKind.pickMakeup => _close(_outcome?.creditId),
  };

  /// Só fecha a folha que ainda está na frente: a pausa do "Avisar e repor"
  /// pode vencer com ela já saindo, e um segundo `pop` levaria a tela de trás.
  void _close([String? creditId]) {
    _autoPick?.cancel();
    if (!(ModalRoute.of(context)?.isCurrent ?? false)) return;
    Navigator.of(context).pop(creditId);
  }

  Future<void> _send(NotGoingActionKind kind) async {
    setState(() {
      _sending = kind;
      _error = null;
    });
    try {
      final repository = ref.read(classPresenceRepositoryProvider);
      final message = _message.text;
      await widget.after;
      final outcome = await repository.respond(
        sessionId: widget.training.id,
        going: false,
        reason: _reason,
        message: message,
      );
      if (mounted) _showResult(outcome, kind);
    } on ClassPresenceException catch (e) {
      if (mounted) _showError(e.message);
    } on Exception catch (e) {
      // A folha fica travada durante o envio: falha nenhuma pode prendê-la.
      final message = friendlyErrorMessage(
        e,
        action: _isExtra
            ? 'Não foi possível sair da aula'
            : 'Não foi possível enviar o aviso',
        logReason: 'training_not_going',
      );
      if (mounted) _showError(message);
    }
  }

  void _showError(String message) => setState(() {
    _sending = null;
    _error = message;
  });

  void _showResult(ClassRsvpResult outcome, NotGoingActionKind kind) {
    refreshAthleteClassPresence(ref);
    _messageFocus.unfocus();
    _clock.cancel();
    setState(() {
      _sending = null;
      _outcome = outcome;
    });
    _announce(outcome);
    final creditId = outcome.creditId;
    final picks = kind == NotGoingActionKind.notifyAndMakeup;
    if (picks && outcome.granted && creditId != null) {
      _autoPick = Timer(_resultPause, () => _close(creditId));
    }
  }

  void _announce(ClassRsvpResult outcome) {
    final text = buildNotGoingResult(
      widget.training,
      outcome,
      athleteName: '',
    ).announcement;
    if (text == null) return;
    unawaited(
      SemanticsService.sendAnnouncement(
        View.of(context),
        text,
        Directionality.of(context),
      ),
    );
  }

  NotGoingNote _watchNote() {
    // O perfil já está vivo: o router o acompanha em toda a sessão.
    final athlete = ref.watch(athleteProfileProvider).valueOrNull?.name ?? '';
    final outcome = _outcome;
    if (outcome != null) {
      return buildNotGoingResult(
        widget.training,
        outcome,
        athleteName: athlete,
      );
    }
    return buildNotGoingNote(
      widget.training,
      now: ref.watch(professorLinksClockProvider)(),
      athleteName: athlete,
    );
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _sending == null,
    child: NotGoingLayout(
      key: const Key('training-not-going-sheet'),
      note: _watchNote(),
      teacherName: widget.training.professorName,
      reason: _reason,
      onReason: (id) => setState(() => _reason = id),
      message: _message,
      messageFocus: _messageFocus,
      sending: _sending,
      error: _error,
      onAction: _run,
      onClose: _close,
    ),
  );
}
