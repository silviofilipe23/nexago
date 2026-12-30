import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../athlete/class_ticket/class_ticket_test_support.dart'
    show setUpClassTicketTests;
import 'wallet_fixtures.dart';
import 'wallet_test_support.dart';

/// `WALLET_SHOTS=/caminho flutter test test/features/athlete_training/wallet/wallet_shots_test.dart`
void main() {
  setUpAll(setUpClassTicketTests);

  void shot(String name, Future<void> Function(WidgetTester tester) body) =>
      testWidgets(name, (tester) async {
        await body(tester);
        await saveWalletShot(tester, name);
        await tester.pumpWidget(const SizedBox());
      }, skip: walletShotsDir == null);

  Future<void> full(
    WidgetTester tester, {
    Brightness brightness = Brightness.dark,
    Size size = walletPhone,
    EdgeInsets safeArea = walletPhoneSafe,
    double textScale = 1,
    DateTime? now,
  }) => pumpWallet(
    tester,
    server: FakeWalletServer.full(),
    brightness: brightness,
    size: size,
    safeArea: safeArea,
    textScale: textScale,
    clock: now == null ? null : () => now,
  );

  const small = Size(320, 568);
  const smallSafe = EdgeInsets.only(top: 20);
  const tablet = Size(1024, 1366);

  shot('01-pilha', full);
  shot('02-checkin', (t) => full(t, now: walletCheckInNow));
  shot('03-respondida', (t) async {
    await full(t);
    await tapWallet(t, 'training-row-going-a-2026-12-28');
  });
  shot('04-lista', (t) async {
    await full(t);
    await tapWallet(t, 'training-classes-toggle');
  });
  shot('05-historico', (t) async {
    await full(t);
    await tapWallet(t, 'training-classes-tab-history');
  });
  shot('06-filtro', (t) async {
    await full(t);
    await tapWallet(t, 'training-classes-filter');
  });
  shot('07-paula', (t) async {
    await full(t);
    await tapWallet(t, 'training-classes-filter');
    await tapWallet(t, 'training-filter-Paula');
  });
  shot('08-centro', (t) async {
    await full(t);
    await tapWallet(t, 'training-classes-edge-c-2027-01-02');
  });
  shot('09-credito', (t) async {
    await full(t);
    await tapWallet(t, 'training-classes-edge-a-2027-01-04');
  });
  shot(
    '10-vazio',
    (t) => pumpWallet(t, server: FakeWalletServer(history: walletHistory())),
  );
  shot('11-novo', (t) => pumpWallet(t, server: FakeWalletServer()));
  shot(
    '12-carregando',
    (t) => pumpWallet(t, server: FakeWalletServer(), isLoading: true),
  );
  shot('13-historico-vazio', (t) async {
    await pumpWallet(t, server: FakeWalletServer());
    await tapWallet(t, 'training-classes-tab-history');
  });
  shot('14-claro', (t) => full(t, brightness: Brightness.light));
  shot('15-claro-lista', (t) async {
    await full(t, brightness: Brightness.light);
    await tapWallet(t, 'training-classes-toggle');
  });
  shot('16-claro-historico', (t) async {
    await full(t, brightness: Brightness.light);
    await tapWallet(t, 'training-classes-tab-history');
  });
  shot('17-pequeno', (t) => full(t, size: small, safeArea: smallSafe));
  shot('18-pequeno-historico', (t) async {
    await full(t, size: small, safeArea: smallSafe);
    await tapWallet(t, 'training-classes-tab-history');
  });
  shot('19-fonte-13', (t) => full(t, textScale: 1.3));
  shot('20-fonte-2', (t) => full(t, textScale: 2));
  shot('21-fonte-2-lista', (t) async {
    await full(t, textScale: 2);
    await tapWallet(t, 'training-classes-toggle');
  });
  shot('22-fonte-2-historico', (t) async {
    await full(t, textScale: 2);
    await tapWallet(t, 'training-classes-tab-history');
  });
  shot('23-tablet', (t) => full(t, size: tablet));
  shot('24-ultima', (t) async {
    await pumpWallet(
      t,
      server: FakeWalletServer(
        classes: [walletClass('2026-12-28'), walletClass('2026-12-30')],
      ),
    );
    await tapWallet(t, 'training-classes-edge-a-2026-12-30');
  });
  shot('25-arrasto', (t) async {
    await full(t);
    final hand = await t.startGesture(const Offset(300, 450));
    await hand.moveBy(const Offset(-30, 0));
    await hand.moveBy(const Offset(-110, 0));
    await t.pump();
  });
}
