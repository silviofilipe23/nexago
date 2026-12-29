import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';

import '../../../../../core/theme/app_typography.dart';
import '../../../domain/notification_triage/notification_triage.dart';
import 'triage_menu.dart';
import 'triage_news_handlers.dart';
import 'triage_news_style.dart';

/// A área tocável de uma novidade, solta ou dentro da pilha: tocar abre,
/// segurar mostra o menu. Para o leitor de tela é um item só, com as ações dos
/// gestos à parte.
class TriageNewsTarget extends StatelessWidget {
  const TriageNewsTarget({
    super.key,
    required this.item,
    required this.handlers,
    required this.child,
  });

  final TriageItem item;
  final TriageNewsHandlers handlers;

  /// Os textos vêm sob [ExcludeSemantics]; o rótulo daqui já diz tudo.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final onTap = item.hasDestination ? () => handlers.onOpen(item) : null;
    void onLongPress() => unawaited(_openMenu(context));
    return Semantics(
      container: true,
      explicitChildNodes: true,
      button: item.hasDestination,
      label: _label,
      onTap: onTap,
      onLongPress: onLongPress,
      customSemanticsActions: {
        if (item.isUnread)
          CustomSemanticsAction(label: TriageMenuChoice.markRead.label): () =>
              handlers.onMarkRead(item.id),
        CustomSemanticsAction(label: TriageMenuChoice.dismiss.label): () =>
            handlers.onDismiss(item.id),
      },
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          excludeFromSemantics: true,
          onTap: onTap,
          onLongPress: onLongPress,
          child: child,
        ),
      ),
    );
  }

  String get _label => [
    if (item.isUnread) 'Não lida',
    item.title,
    item.body,
    ?item.statusLine,
    item.timeLabel,
  ].where((part) => part.isNotEmpty).map(_withoutFinalDot).join('. ');

  static String _withoutFinalDot(String text) =>
      text.endsWith('.') ? text.substring(0, text.length - 1) : text;

  Future<void> _openMenu(BuildContext context) async {
    unawaited(HapticFeedback.mediumImpact());
    final choice = await showTriageMenu(context, item);
    switch (choice) {
      case TriageMenuChoice.open:
        handlers.onOpen(item);
      case TriageMenuChoice.markRead:
        handlers.onMarkRead(item.id);
      case TriageMenuChoice.dismiss:
        handlers.onDismiss(item.id);
      // Novidade não tem fila para onde ir.
      case TriageMenuChoice.defer || null:
        break;
    }
  }
}

/// O botão da ação da linha ("Pagar", "Entrar"): uma pílula discreta num alvo
/// de 44.
class TriageNewsActionButton extends StatelessWidget {
  const TriageNewsActionButton({
    super.key,
    required this.item,
    required this.label,
    required this.handlers,
  });

  static const double _target = 44;

  final TriageItem item;
  final String label;
  final TriageNewsHandlers handlers;

  @override
  Widget build(BuildContext context) {
    void onTap() => handlers.onAction(item);
    return Semantics(
      container: true,
      button: true,
      label: '$label: ${item.title}',
      onTap: onTap,
      excludeSemantics: true,
      child: GestureDetector(
        key: Key('triage-news-action-${item.id}'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: _target,
            minWidth: _target,
          ),
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: _face(TriageNewsStyle.of(context), onTap),
          ),
        ),
      ),
    );
  }

  Widget _face(TriageNewsStyle style, VoidCallback onTap) => Material(
    color: style.chip,
    borderRadius: BorderRadius.circular(17),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      excludeFromSemantics: true,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Text(
          label,
          style: AppTypography.ui(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: style.colors.onSurface,
            height: 1.3,
          ),
        ),
      ),
    ),
  );
}
