import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/auth/role_route_guard.dart';
import 'package:nexago_app/core/deep_link/app_deep_link_logic.dart';
import 'package:nexago_app/core/deep_link/app_domains.dart';
import 'package:nexago_app/core/notifications/notification_navigation.dart';
import 'package:nexago_app/features/athlete/domain/athlete_inbox_notification.dart';
import 'package:nexago_app/features/athlete/domain/athlete_notifications_logic.dart';

/// Sorteio nexaGO: link público/indicação, deep link e push `raffle_won`.
void main() {
  group('AppShareLinks.raffle', () {
    test('link público e link pessoal com ref', () {
      expect(
        AppShareLinks.raffle('r7Kq2AbCdE'),
        'https://atleta.nexago.com.br/sorteios/r7Kq2AbCdE',
      );
      expect(
        AppShareLinks.raffle('r7Kq2AbCdE', refCode: 'MARI7Q'),
        'https://atleta.nexago.com.br/sorteios/r7Kq2AbCdE?ref=MARI7Q',
      );
      expect(
        AppShareLinks.raffle('r7Kq2AbCdE', refCode: '  '),
        'https://atleta.nexago.com.br/sorteios/r7Kq2AbCdE',
      );
    });
  });

  group('resolveAppDeepLinkPath', () {
    test('portal: detalhe preserva o ref da indicação', () {
      expect(
        resolveAppDeepLinkPath(
          Uri.parse(
            'https://atleta.nexago.com.br/sorteios/r7Kq2AbCdE?ref=MARI7Q',
          ),
        ),
        '/sorteios/r7Kq2AbCdE?ref=MARI7Q',
      );
      expect(
        resolveAppDeepLinkPath(
          Uri.parse('https://atleta.nexago.com.br/sorteios/r7Kq2AbCdE'),
        ),
        '/sorteios/r7Kq2AbCdE',
      );
    });

    test('portal: sem id, a lista', () {
      expect(
        resolveAppDeepLinkPath(
          Uri.parse('https://atleta.nexago.com.br/sorteios'),
        ),
        '/sorteios',
      );
    });

    test('esquema do app', () {
      expect(
        resolveAppDeepLinkPath(
          Uri.parse('nexago://sorteios/r7Kq2AbCdE?ref=X1'),
        ),
        '/sorteios/r7Kq2AbCdE?ref=X1',
      );
    });

    test('outro host não vira link do app', () {
      expect(
        resolveAppDeepLinkPath(Uri.parse('https://example.com/sorteios/abc')),
        isNull,
      );
    });
  });

  group('push raffle_won', () {
    test('o url abre o sorteio', () {
      expect(
        resolveNotificationRoute({
          'type': 'raffle_won',
          'raffleId': 'r1',
          'url': '/sorteios/r1',
        }),
        '/sorteios/r1',
      );
    });

    test('sem url, monta pelo raffleId; sem os dois, a lista', () {
      expect(
        resolveNotificationRoute({'type': 'raffle_won', 'raffleId': 'r1'}),
        '/sorteios/r1',
      );
      expect(resolveNotificationRoute({'type': 'raffle_won'}), '/sorteios');
    });

    test('no inbox, ícone de presente e a mesma rota', () {
      final n = AthleteInboxNotification(
        id: 'n1',
        title: 'Você ganhou!',
        body: 'Raquete Conqueror',
        type: 'raffle_won',
        data: const {'raffleId': 'r1', 'url': '/sorteios/r1'},
        read: false,
        dismissed: false,
        createdAt: DateTime(2026, 12, 21),
      );
      final presentation = notificationPresentation(n);
      expect(presentation.routePath, '/sorteios/r1');
      expect(presentation.icon, Icons.card_giftcard_rounded);
    });
  });

  test('/sorteios é rota do modo Atleta', () {
    expect(isAthleteExperiencePath('/sorteios'), isTrue);
    expect(isAthleteExperiencePath('/sorteios/r1'), isTrue);
    expect(isAthleteExperiencePath('/sorteiosx'), isFalse);
  });
}
