import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/athlete/domain/sand_rank/sand_rank_models.dart';
import 'package:nexago_app/features/athlete/presentation/sand_rank/widgets/sand_rank_emblem.dart';
import 'package:nexago_app/features/friendly_match/domain/hub/invite_ticket_view.dart';
import 'package:nexago_app/features/friendly_match/presentation/widgets/hub_ticket/ticket_card.dart';
import 'package:nexago_app/features/friendly_match/presentation/widgets/hub_ticket/ticket_empty.dart';
import 'package:nexago_app/features/friendly_match/presentation/widgets/hub_ticket/ticket_mini.dart';
import 'package:nexago_app/features/friendly_match/presentation/widgets/hub_ticket/ticket_skeleton.dart';

import 'ticket_test_support.dart';
import 'ticket_view_fixtures.dart';

/// Só gera imagem para olhar. Pasta de saída em `CONVITES_SHOTS`; sem ela,
/// não roda.
void main() {
  final folder = Platform.environment['CONVITES_SHOTS'];
  const ranks = {
    'duda': PublicSandRank(code: 'DESAFIANTE', division: 2, trackIndex: 7),
    'caio': PublicSandRank(code: 'COMPETIDOR', division: 1, trackIndex: 5),
    'leo': PublicSandRank(code: 'ELITE', division: 3, trackIndex: 9),
    'rafa': PublicSandRank(code: 'MESTRE', division: 3, trackIndex: 12),
    'maximiliano': PublicSandRank(code: 'ELITE', division: 3, trackIndex: 9),
  };

  setUpAll(() async {
    await loadScoreboardFonts();
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
  });

  Future<void> save(WidgetTester tester, String name) async {
    // Os emblemas do elo são arquivos: só decodificam fora do relógio falso.
    await tester.runAsync(() async {
      for (final element in find.byType(SandRankEmblem).evaluate()) {
        final image = find.descendant(
          of: find.byWidget(element.widget),
          matching: find.byType(Image),
        );
        await precacheImage(
          tester.widget<Image>(image.first).image,
          element,
        );
      }
    });
    await tester.pump();
    await tester.runAsync(() async {
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byType(RepaintBoundary).first,
      );
      final image = await boundary.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (bytes == null) fail('sem imagem para $name');
      File('$folder/$name.png').writeAsBytesSync(bytes.buffer.asUint8List());
    });
  }

  void shot(
    String name,
    List<Widget> Function(TicketTaps taps) tickets, {
    Future<void> Function(WidgetTester tester)? act,
    double width = 390,
    double height = 844,
    double textScale = 1,
    bool reduceMotion = true,
  }) {
    for (final brightness in Brightness.values) {
      final theme = brightness == Brightness.dark ? 'escuro' : 'claro';
      testWidgets('$name $theme', (tester) async {
        debugDisableShadows = false;
        await pumpTicket(
          tester,
          Column(spacing: 12, children: tickets(TicketTaps())),
          brightness: brightness,
          ranks: ranks,
          width: width,
          height: height,
          textScale: textScale,
          reduceMotion: reduceMotion,
        );
        await tester.pump();
        await act?.call(tester);
        await save(tester, '$name-$theme');
        debugDisableShadows = true;
      }, skip: folder == null);
    }
  }

  const confirmed = InviteTicketPhase.confirmed;

  shot(
    '01-recebidos',
    (taps) => [taps.ticket(dudaTicket), taps.ticket(caioTicket)],
    height: 960,
  );
  shot(
    '02-enviados',
    (taps) => [
      taps.ticket(waitingTicket),
      taps.ticket(openSlotTicket),
      taps.ticket(leoTicket),
    ],
    height: 990,
  );
  shot(
    '03-jogos',
    (taps) => [taps.ticket(checkInTicket), taps.ticket(rafaTicket)],
  );
  shot(
    '04-aceito',
    (taps) => [
      taps.ticket(dudaTicket, phase: confirmed),
      taps.ticket(lastSlotTicket, phase: confirmed),
      taps.ticket(caioTicket, phase: confirmed),
    ],
    height: 1160,
  );
  shot(
    '05-bandeja',
    (taps) => [taps.ticket(dudaTicket), taps.ticket(caioTicket)],
    height: 960,
    act: (tester) async {
      await tester.drag(find.text('Hoje'), const Offset(140, 0));
      await tester.pump();
    },
  );
  shot(
    '06-vazios',
    (_) => [
      for (final group in InviteHubGroup.values)
        InviteEmptyTicket(group: group, onFindAthletes: () {}),
    ],
    height: 1360,
  );
  shot(
    '07-como-funciona',
    (_) => [
      InviteEmptyTicket(group: InviteHubGroup.received, onFindAthletes: () {}),
      const InviteHowItWorks(),
    ],
  );
  shot(
      '08-historico',
      (_) => [
            for (final view in historyTickets)
              InviteMiniTicket(view: view, onOpen: () {}),
          ],
      height: 480);
  shot(
    '09-esqueleto',
    (_) => const [InviteTicketSkeleton(), InviteTicketSkeleton()],
    height: 720,
  );
  shot(
    '10-ocupado-e-destaque',
    (taps) => [
      taps.ticket(dudaTicket, busy: true),
      taps.ticket(checkInTicket, highlighted: true),
    ],
  );
  shot(
    '11-aceitando',
    (taps) => [taps.ticket(dudaTicket, phase: confirmed)],
    height: 520,
    reduceMotion: false,
    act: (tester) async {
      final taps = TicketTaps();
      Future<void> phase(InviteTicketPhase phase) => pumpTicket(
            tester,
            Column(children: [taps.ticket(dudaTicket, phase: phase)]),
            brightness: Theme.of(tester.element(find.text('Duda'))).brightness,
            ranks: ranks,
            height: 520,
          );
      await phase(InviteTicketPhase.idle);
      await settle(tester);
      await phase(confirmed);
      await tester.pump(const Duration(milliseconds: 300));
    },
  );
  shot(
    '12-cheio-320-fonte-1.3',
    (taps) => [
      taps.ticket(crowdedTicket),
      taps.ticket(crowdedOrganizerTicket),
      taps.ticket(dudaTicket),
      taps.ticket(openSlotTicket),
      InviteMiniTicket(view: historyTickets[1], onOpen: () {}),
      const InviteHowItWorks(),
    ],
    width: 320,
    height: 2080,
    textScale: 1.3,
  );
}
