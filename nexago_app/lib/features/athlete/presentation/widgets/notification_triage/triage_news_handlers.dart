import 'package:flutter/foundation.dart';

import '../../../domain/notification_triage/notification_triage.dart';

/// O que a página faz com cada gesto das Novidades.
@immutable
class TriageNewsHandlers {
  const TriageNewsHandlers({
    required this.onOpen,
    required this.onAction,
    required this.onMarkRead,
    required this.onDismiss,
    required this.onTogglePile,
    required this.onMarkPileRead,
    required this.onDismissPile,
  });

  final void Function(TriageItem item) onOpen;
  final void Function(TriageItem item) onAction;
  final void Function(String id) onMarkRead;
  final void Function(String id) onDismiss;
  final void Function(String tournamentId) onTogglePile;
  final void Function(String tournamentId) onMarkPileRead;
  final void Function(String tournamentId) onDismissPile;
}
