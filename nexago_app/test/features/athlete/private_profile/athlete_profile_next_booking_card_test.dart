import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/features/arenas/domain/my_booking_item.dart';
import 'package:nexago_app/features/arenas/domain/my_booking_payment.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/private_profile/athlete_profile_next_booking_card.dart';

import '../../squad/squad_test_support.dart';

MyBookingItem _booking({
  String arenaName = 'Arena Praia Sul',
  String? courtName = 'Quadra 2',
  String dateRaw = '2026-12-26',
  String rawStatus = 'active',
  double? amountReais,
}) => MyBookingItem(
  id: 'b1',
  arenaName: arenaName,
  courtName: courtName,
  dateRaw: dateRaw,
  startTime: '19:00',
  endTime: '20:00',
  rawStatus: rawStatus,
  amountReais: amountReais,
  paymentDisplay: const MyBookingPaymentDisplay(label: 'PIX'),
);

Future<void> _pump(
  WidgetTester tester, {
  required MyBookingItem? booking,
  bool readOnly = false,
  VoidCallback? onTap,
  ThemeData? theme,
  double width = 350,
  double textScale = 1,
}) => tester.pumpWidget(
  MaterialApp(
    theme: theme ?? AppTheme.dark,
    home: MediaQuery(
      data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
      child: Scaffold(
        body: Center(
          child: SizedBox(
            width: width,
            child: AthleteProfileNextBookingCard(
              booking: booking,
              readOnly: readOnly,
              onTap: onTap ?? () {},
            ),
          ),
        ),
      ),
    ),
  ),
);

final _card = find.byType(AthleteProfileNextBookingCard);

void main() {
  setUpAll(loadSquadFonts);

  for (final (name, theme) in [
    ('escuro', AppTheme.dark),
    ('claro', AppTheme.light),
  ]) {
    testWidgets('mostra data, arena, quadra e horário no tema $name', (
      tester,
    ) async {
      await _pump(tester, theme: theme, booking: _booking(amountReais: 80));

      for (final text in [
        'SÁB',
        '26',
        'DEZ',
        'Arena Praia Sul',
        '19:00 – 20:00 · Quadra 2',
        'CONFIRMADA',
        r'R$ 80',
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('estado vazio renderiza no tema $name', (tester) async {
      await _pump(tester, theme: theme, booking: null);

      expect(find.text('Nenhuma reserva próxima'), findsOneWidget);
      expect(
        find.text('Reserve uma quadra e ela aparece aqui.'),
        findsOneWidget,
      );
      expect(find.text('Reserve uma quadra agora'), findsOneWidget);
      expect(find.byIcon(Icons.calendar_today_outlined), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  final toneByStatus = <String, (String, Color Function(AppThemeColors))>{
    'active': ('CONFIRMADA', (c) => c.win),
    'confirmed': ('CONFIRMADA', (c) => c.win),
    'checkin_open': ('CHECK-IN ABERTO', (c) => c.win),
    'pay_at_arena': ('PAGAR NA ARENA', (c) => c.pending),
    'pending_payment': ('PAGAMENTO PENDENTE', (c) => c.pending),
    'pending': ('EM PROCESSAMENTO', (c) => c.pending),
    'desconhecido': ('RESERVADA', (c) => c.onSurfaceMuted),
  };
  for (final MapEntry(key: status, value: (label, tone))
      in toneByStatus.entries) {
    testWidgets('status $status vira $label', (tester) async {
      await _pump(tester, booking: _booking(rawStatus: status));

      final text = tester.widget<Text>(find.text(label));
      expect(text.style?.color, tone(tester.element(_card).themeColors));
    });
  }

  testWidgets('sem quadra mostra só o horário; sem valor não mostra R\$', (
    tester,
  ) async {
    await _pump(tester, booking: _booking(courtName: null));

    expect(find.text('19:00 – 20:00'), findsOneWidget);
    expect(find.textContaining(r'R$'), findsNothing);
  });

  for (final textScale in [1.0, 1.3]) {
    testWidgets('quadra de nome longo corta a quadra, não o horário '
        '(320 pt, texto a ${textScale}x)', (tester) async {
      const time = '19:00 – 20:00';
      await _pump(
        tester,
        width: 280,
        textScale: textScale,
        booking: _booking(courtName: 'Quadra Central Coberta do Fundo'),
      );

      final line = tester.renderObject<RenderParagraph>(
        find.textContaining(time),
      );
      final text = line.text.toPlainText();
      expect(line.didExceedMaxLines, isTrue);
      final start = text.indexOf(time);
      for (var i = start; i < start + time.length; i++) {
        final boxes = line.getBoxesForSelection(
          TextSelection(baseOffset: i, extentOffset: i + 1),
        );
        expect(boxes, isNotEmpty, reason: 'cortou "${text[i]}"');
        expect(boxes.single.right, lessThanOrEqualTo(line.size.width));
      }
    });
  }

  testWidgets('data inválida mostra o bloco neutro', (tester) async {
    await _pump(tester, booking: _booking(dateRaw: 'sem data'));

    expect(find.text('—'), findsNWidgets(2));
    expect(find.text('?'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('toque abre a agenda, com reserva e vazio', (tester) async {
    var taps = 0;
    await _pump(tester, booking: _booking(), onTap: () => taps++);
    await tester.tap(_card);
    expect(taps, 1);

    await _pump(tester, booking: null, onTap: () => taps++);
    await tester.tap(_card);
    expect(taps, 2);
  });

  testWidgets('vazio em leitura não convida a reservar nem reage ao toque', (
    tester,
  ) async {
    var taps = 0;
    await _pump(tester, booking: null, readOnly: true, onTap: () => taps++);

    expect(find.text('Nenhuma reserva próxima'), findsOneWidget);
    expect(find.text('Reserve uma quadra agora'), findsNothing);
    expect(find.byIcon(Icons.chevron_right_rounded), findsNothing);
    await tester.tap(_card, warnIfMissed: false);
    expect(taps, 0);
  });

  testWidgets('não estoura em 320 pt com texto a 1,3x', (tester) async {
    await _pump(
      tester,
      width: 280,
      textScale: 1.3,
      booking: _booking(
        arenaName: 'Arena Praia Sul de Nome Muito Comprido',
        courtName: 'Quadra Central Coberta',
        rawStatus: 'pending_payment',
        amountReais: 1280,
      ),
    );
    expect(tester.takeException(), isNull);

    await _pump(tester, width: 280, textScale: 1.3, booking: null);
    expect(tester.takeException(), isNull);
  });
}
