import 'package:flutter/foundation.dart';

import '../athlete_inbox_notification.dart';
import '../athlete_notifications_logic.dart';
import 'notification_triage_rules.dart';
import 'notification_triage_session.dart';

/// Uma notificação pronta para desenhar, no baralho ou em Novidades.
@immutable
class TriageItem {
  const TriageItem({
    required this.notification,
    required this.presentation,
    required this.timeLabel,
  });

  final AthleteInboxNotification notification;

  /// Ícone, cores, ações, rota e link externo: o que a página usa para abrir.
  final AthleteNotificationPresentation presentation;

  /// Há quanto tempo chegou: "Agora", "12 min", "2h", "Ontem", "2d", "14/01".
  final String timeLabel;

  String get id => notification.id;
  String get title => notification.title;
  String get body => notification.body;
  bool get isUnread => notification.isUnread;

  /// "Você aceitou o convite" / "Você recusou o convite".
  String? get statusLine => presentation.statusLine;

  List<AthleteNotificationAction> get actions => presentation.actions;
  AthleteNotificationAction? get primaryAction => actions.firstOrNull;
  AthleteNotificationAction? get secondaryAction => actions.elementAtOrNull(1);

  /// Sem destino, tocar não abre nada.
  bool get hasDestination => hasTriageDestination(presentation);

  /// "Recusar" resolve aqui mesmo (convite de dupla em aberto). Nos outros
  /// convites a ação secundária abre o destino.
  bool get declinesInPlace => canDeclineInPlace(notification);
}

/// Decide o corpo do cartão.
enum TriageCardKind { clock, invite, payment, score, generic }

/// Um cartão do baralho "Pede você".
@immutable
class TriageCard {
  const TriageCard({
    required this.item,
    required this.kind,
    required this.position,
    this.startsAt,
    this.minutesUntilStart,
    this.decline,
  });

  final TriageItem item;
  final TriageCardKind kind;

  /// Lugar na ordem natural, a partir de 1: o "2 de 4" não muda ao adiar.
  final int position;

  /// Início da reserva; `null` quando o dado não traz.
  final DateTime? startsAt;

  /// Minutos até [startsAt], arredondados para cima; `null` sem horário.
  final int? minutesUntilStart;

  final TriageDeclineStage? decline;

  String get id => item.id;

  /// "50 min"; `null` = mostrar título e corpo, sem contagem.
  String? get countdownLabel =>
      minutesUntilStart == null ? null : '$minutesUntilStart min';

  /// Recusa a caminho do servidor: trave as ações.
  bool get isDeclining => decline == TriageDeclineStage.sending;

  /// O desfecho a mostrar no lugar das ações, antes de o cartão sair.
  String? get outcome =>
      decline == TriageDeclineStage.declined ? item.statusLine : null;
}

/// Uma entrada de Novidades: uma linha ou a pilha de um torneio.
@immutable
sealed class TriageNewsEntry {
  const TriageNewsEntry();

  /// Estável enquanto a entrada existir; serve de chave de widget.
  String get key;
}

class TriageNewsRow extends TriageNewsEntry {
  const TriageNewsRow(this.item);

  final TriageItem item;

  @override
  String get key => item.id;
}

class TriageNewsPile extends TriageNewsEntry {
  const TriageNewsPile({
    required this.tournamentId,
    required this.title,
    required this.items,
    required this.isOpen,
  });

  static const int previewCount = 2;

  final String tournamentId;

  /// Nome do torneio, ou "Seu torneio".
  final String title;

  /// Todas, da mais nova para a mais antiga.
  final List<TriageItem> items;
  final bool isOpen;

  int get total => items.length;
  int get unreadCount => items.where((item) => item.isUnread).length;

  /// À vista com a pilha recolhida.
  List<TriageItem> get preview => items.take(previewCount).toList();

  /// As do "Mais n".
  List<TriageItem> get rest => items.skip(previewCount).toList();

  @override
  String get key => 'pile:$tournamentId';
}

/// Tudo o que a tela de notificações desenha, num valor só.
@immutable
class NotificationTriage {
  const NotificationTriage({
    required this.deck,
    required this.news,
    required this.unreadOnly,
    required this.unreadCount,
    required this.readAllTargets,
    required this.isInboxEmpty,
    this.undo,
  });

  /// "Pede você", do cartão da frente para o do fundo.
  final List<TriageCard> deck;

  /// Novidades, já com o filtro aplicado.
  final List<TriageNewsEntry> news;

  final bool unreadOnly;

  /// Não lidas da caixa toda, com ou sem filtro.
  final int unreadCount;

  /// As que "Ler tudo" marca: não inclui o que espera resposta.
  final List<AthleteInboxNotification> readAllTargets;

  /// Nenhuma notificação: "Você não tem notificações.".
  final bool isInboxEmpty;

  /// O aviso com "Desfazer"; `null` sem dispensa em aberto.
  final TriageUndo? undo;

  int get readAllCount => readAllTargets.length;

  /// Com um cartão só, ou com um desfecho na frente, não há o que adiar.
  bool get canDefer => deck.length > 1 && deck.first.decline == null;

  /// "Tudo em dia" no lugar do baralho.
  bool get showsAllClear => deck.isEmpty && !unreadOnly;

  /// Filtro ligado e nada não lido: "Nenhuma notificação não lida.".
  bool get isFilterEmpty => unreadOnly && deck.isEmpty && news.isEmpty;

  /// Tudo lido e baralho vazio: "Ler tudo" vira "Limpar novidades".
  bool get showsClearNews =>
      !unreadOnly && deck.isEmpty && unreadCount == 0 && news.isNotEmpty;
}
