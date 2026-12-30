import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../domain/credential_identity.dart';
import '../../../domain/credential_pose.dart';
import '../../../domain/credential_progress.dart';
import 'credential_clock.dart';
import 'credential_home_landing.dart';
import 'credential_layout.dart';
import 'credential_screen.dart';

/// Leva a credencial por cima da troca de tela.
///
/// A peça continua à vista numa camada do navegador raiz enquanto o destino é
/// montado e entra por baixo, escondido. Depois ela sai: para a Início, o disco
/// pousa no avatar do cabeçalho; para o resto, encolhe e some. Chame logo antes
/// de navegar.
void startCredentialHandoff(
  OverlayState overlay, {
  required CredentialProgress progress,
  required CredentialIdentity identity,
  required double now,
  required bool still,
  required bool toHome,
}) {
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => _CredentialHandoff(
      progress: progress.leave(_leavesAt(progress, now)),
      identity: identity,
      startAt: now,
      still: still,
      toHome: toHome && !still,
      onDone: () {
        entry
          ..remove()
          ..dispose();
      },
    ),
  );
  overlay.insert(entry);
}

/// O mínimo por cima do destino antes de sair: esconde a transição de página do
/// sistema e o primeiro quadro, o mais pesado, da tela nova.
const double _coverMs = 200;

/// A peça completa fica um instante à vista; já ficou, sai assim que puder.
double _leavesAt(CredentialProgress progress, double now) {
  final completeAt = progress.profileDoneAt;
  final covered = now + _coverMs;
  if (completeAt == null) return covered;
  return math.max(covered, completeAt + CredentialProgress.completeHoldMs);
}

class _CredentialHandoff extends StatefulWidget {
  const _CredentialHandoff({
    required this.progress,
    required this.identity,
    required this.startAt,
    required this.still,
    required this.toHome,
    required this.onDone,
  });

  final CredentialProgress progress;
  final CredentialIdentity identity;
  final double startAt;
  final bool still;
  final bool toHome;
  final VoidCallback onDone;

  @override
  State<_CredentialHandoff> createState() => _CredentialHandoffState();
}

class _CredentialHandoffState extends State<_CredentialHandoff>
    with SingleTickerProviderStateMixin {
  late final CredentialClock _clock = CredentialClock(
    this,
    startAt: widget.startAt,
  );

  /// Onde pousar, atualizado enquanto a página de baixo termina de entrar.
  CredentialHomeLanding? _landing;

  /// Definido quando a peça começa a sair: não troca de saída no meio.
  bool? _landsHome;

  double get _leavesAt => widget.progress.leavesAt ?? widget.startAt;

  @override
  void initState() {
    super.initState();
    _clock
      ..addListener(_onTick)
      ..run();
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  void _onTick() {
    final landsHome = _landsHome ?? false;
    final total = CredentialExitPose.totalMs(
      still: widget.still,
      toHome: landsHome,
    );
    if (_clock.now >= _leavesAt + total) {
      _clock.stop();
      widget.onDone();
    }
  }

  @override
  Widget build(BuildContext context) => AbsorbPointer(
        // Fora de qualquer tela: sem o `Material`, o texto não tem estilo de base.
        child: Material(
          type: MaterialType.transparency,
          child: CredentialScreen(
            clock: _clock,
            progress: widget.progress,
            identity: widget.identity,
            still: widget.still,
            findLanding: widget.toHome ? _findLanding : null,
          ),
        ),
      );

  CredentialHomeLanding? _findLanding(
    BuildContext context,
    CredentialLayout layout,
  ) {
    if (_clock.now < _leavesAt) return null;
    final found = CredentialHomeLanding.find(context, layout, widget.identity);
    _landing = found ?? _landing;
    final landsHome = _landsHome ??= found != null;
    return landsHome ? _landing : null;
  }
}
