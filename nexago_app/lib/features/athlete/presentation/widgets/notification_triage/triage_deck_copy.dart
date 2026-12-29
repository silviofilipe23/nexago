import 'package:flutter/material.dart';

import '../../../domain/notification_triage/notification_triage.dart';

/// O que um cartão escreve: os textos do servidor arrumados para o lugar de
/// cada um. Só escolhe; não reescreve.
@immutable
class TriageDeckCopy {
  const TriageDeckCopy._({
    required this.frontLabel,
    required this.tabLabel,
    required this.headline,
    required this.body,
    required this.isCountdown,
    this.frontMeta,
    this.tabMeta,
  });

  factory TriageDeckCopy.of(TriageCard card) {
    final item = card.item;
    final countdown = card.countdownLabel;
    if (countdown != null) {
      return TriageDeckCopy._(
        frontLabel: 'Seu jogo começa em',
        tabLabel: item.title,
        headline: countdown,
        body: _withoutOldCountdown(item.body),
        isCountdown: true,
        tabMeta: 'em $countdown',
      );
    }
    return TriageDeckCopy._(
      frontLabel: _kindLabel(card.kind),
      tabLabel: item.title,
      headline: item.title,
      body: item.body.trim(),
      isCountdown: false,
      frontMeta: item.timeLabel,
      tabMeta: item.timeLabel,
    );
  }

  /// À esquerda no cabeçalho do cartão da frente.
  final String frontLabel;

  /// O mesmo lugar quando o cartão é uma aba.
  final String tabLabel;
  final String headline;
  final String body;

  /// [headline] é a contagem, em corpo gigante.
  final bool isCountdown;

  /// À direita no cabeçalho; `null` quando [headline] já diz a hora.
  final String? frontMeta;
  final String? tabMeta;

  /// "1 de 4. Convite. Não lida": o que o leitor de tela diz ao chegar no
  /// cartão. Título, corpo e botões são lidos em seguida.
  String semanticLabel(TriageCard card, int count) => [
    if (count > 1) '${card.position} de $count',
    isCountdown ? '$frontLabel $headline' : '$frontLabel, ${frontMeta ?? ''}',
    if (card.item.isUnread) 'Não lida',
  ].join('. ');

  String tabSemanticLabel(TriageCard card) => [
    'Trazer para a frente: $tabLabel',
    ?tabMeta,
    if (card.item.isUnread) 'não lida',
  ].join(', ');
}

String _kindLabel(TriageCardKind kind) => switch (kind) {
  TriageCardKind.clock => 'Lembrete',
  TriageCardKind.invite => 'Convite',
  TriageCardKind.payment => 'Pagamento',
  TriageCardKind.score => 'Placar',
  TriageCardKind.generic => 'Pendência',
};

/// O corpo do lembrete começa com "Seu jogo começa em 1 hora", que envelhece e
/// contradiz a contagem ao lado. As outras linhas dizem onde e quando.
String _withoutOldCountdown(String body) {
  final lines = body.trim().split('\n');
  if (lines.length > 1 && lines.first.contains('começa em')) lines.removeAt(0);
  return lines.join('\n');
}

IconData triageDeckIconOf(TriageCard card) {
  if (card.outcome != null) return Icons.block_rounded;
  return switch (card.kind) {
    TriageCardKind.clock => Icons.schedule_rounded,
    TriageCardKind.invite => Icons.person_add_alt_1_outlined,
    TriageCardKind.payment => Icons.receipt_long_rounded,
    TriageCardKind.score => Icons.scoreboard_outlined,
    TriageCardKind.generic => card.item.presentation.icon,
  };
}
