import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/notifications/notification_navigation.dart';
import 'package:nexago_app/features/athlete/domain/athlete_inbox_notification.dart';
import 'package:nexago_app/features/athlete/domain/athlete_notifications_logic.dart';

/// Sorteio de brindes: `prize_draw_started` e `prize_draw_won` levam
/// `url: /torneios/{id}/brindes`.
void main() {
  for (final type in ['prize_draw_started', 'prize_draw_won']) {
    test('$type: o url abre a lista de brindes', () {
      expect(
        resolveNotificationRoute({
          'type': type,
          'tournamentId': 't1',
          'url': '/torneios/t1/brindes',
        }),
        '/torneios/t1/brindes',
      );
    });

    test('$type: sem url, monta pelo tournamentId', () {
      expect(
        resolveNotificationRoute({'type': type, 'tournamentId': 't1'}),
        '/torneios/t1/brindes',
      );
      expect(resolveNotificationRoute({'type': type}), isNull);
    });

    test('$type: no inbox, ícone de presente e a mesma rota', () {
      final n = AthleteInboxNotification(
        id: 'n1',
        title: 'Você ganhou!',
        body: 'Kit viseira',
        type: type,
        data: const {'tournamentId': 't1', 'url': '/torneios/t1/brindes'},
        read: false,
        dismissed: false,
        createdAt: DateTime(2026, 12, 5),
      );
      final presentation = notificationPresentation(n);
      expect(presentation.routePath, '/torneios/t1/brindes');
      expect(presentation.icon, Icons.card_giftcard_rounded);
    });
  }
}
