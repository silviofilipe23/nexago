import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/notifications/notification_navigation.dart';
import 'package:nexago_app/features/athlete/domain/athlete_inbox_notification.dart';
import 'package:nexago_app/features/athlete/domain/athlete_notifications_logic.dart';

/// Ranking Escada: os pushes `ladder_*` vêm sem `url`; o tipo e os ids
/// (`ladderId`, `groupId`) decidem o destino.
void main() {
  const groupTypes = [
    'ladder_round_published',
    'ladder_date_proposed',
    'ladder_date_fixed',
    'ladder_schedule_reminder',
    'ladder_walkover',
    'ladder_group_walkover',
    'ladder_result_reported',
    'ladder_result_contested',
  ];

  for (final type in groupTypes) {
    test('$type: com groupId, abre o grupo da rodada', () {
      expect(
        resolveNotificationRoute({
          'type': type,
          'ladderId': 'lad1',
          'groupId': '3_m_2',
          'round': '3',
        }),
        '/ranking-escada/lad1/grupos/3_m_2',
      );
    });
  }

  for (final type in [
    'ladder_round_pending',
    'ladder_excluded',
    'ladder_excluded_manager',
  ]) {
    test('$type: só com ladderId, abre o ranking', () {
      expect(
        resolveNotificationRoute({'type': type, 'ladderId': 'lad1'}),
        '/ranking-escada/lad1',
      );
    });
  }

  test('sem ids, abre a lista de rankings', () {
    expect(
      resolveNotificationRoute({'type': 'ladder_walkover'}),
      '/ranking-escada',
    );
  });

  test('no inbox: ícone da escada e a mesma rota do push', () {
    final n = AthleteInboxNotification(
      id: 'n1',
      title: 'Ranking Padel 2027',
      body: 'Nova proposta de data para o jogo do seu grupo.',
      type: 'ladder_date_proposed',
      data: const {'ladderId': 'lad1', 'groupId': '3_m_2'},
      read: false,
      dismissed: false,
      createdAt: DateTime(2027, 2, 2),
    );
    final presentation = notificationPresentation(n);
    expect(presentation.routePath, '/ranking-escada/lad1/grupos/3_m_2');
    expect(presentation.icon, Icons.stairs_outlined);
  });
}
