import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/athlete/domain/sand_rank/sand_rank_models.dart';
import 'package:nexago_app/features/athlete/domain/sand_rank/sand_rank_providers.dart';
import 'package:nexago_app/features/friendly_match/domain/hub/invite_ticket_view.dart';
import 'package:nexago_app/features/friendly_match/presentation/widgets/hub_ticket/ticket_card.dart';

import '../../tournaments/category_scoreboard/sheet_test_support.dart';

export '../../tournaments/category_scoreboard/sheet_test_support.dart'
    show loadScoreboardFonts;

/// Margem lateral da lista na tela.
const listMargin = 14.0;

/// Deixa qualquer animação do bilhete terminar. Um quadro para ela começar e
/// outro bem depois do fim: `pumpAndSettle` não serve com o esqueleto pulsando.
Future<void> settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 1600));
}

/// Monta [child] como a lista da tela monta: rolagem vertical com a margem do
/// desenho. [ranks] liga o elo e diz o de cada pessoa.
Future<void> pumpTicket(
  WidgetTester tester,
  Widget child, {
  Brightness brightness = Brightness.dark,
  bool reduceMotion = false,
  double width = 390,
  double height = 844,
  double textScale = 1,
  Map<String, PublicSandRank> ranks = const {},
}) async {
  useScreen(tester, width: width, height: height, textScale: textScale);
  await tester.pumpWidget(
    ticketScope(
      ranks: ranks,
      child: scoreboardApp(
        ListView(
          padding: const EdgeInsets.fromLTRB(listMargin, 60, listMargin, 46),
          children: [child],
        ),
        brightness: brightness,
        reduceMotion: reduceMotion,
      ),
    ),
  );
  await tester.pump();
}

/// Elo sem Firestore: ligado só quando há [ranks].
Widget ticketScope({
  required Widget child,
  Map<String, PublicSandRank> ranks = const {},
}) =>
    ProviderScope(
      overrides: [
        sandRankEnabledProvider.overrideWith(
          (ref) => Stream.value(ranks.isNotEmpty),
        ),
        publicSandRankByUserIdProvider.overrideWith(
          (ref, uid) => Stream.value((
            rank: ranks[uid],
            cosmetics: const SandRankCosmetics(),
          )),
        ),
      ],
      child: child,
    );

/// Conta os toques de cada parte do bilhete.
class TicketTaps {
  int open = 0;
  int accept = 0;
  int decline = 0;
  int alternative = 0;
  int action = 0;

  InviteTicket ticket(
    InviteTicketView view, {
    bool busy = false,
    InviteTicketPhase phase = InviteTicketPhase.idle,
    bool highlighted = false,
  }) =>
      InviteTicket(
        view: view,
        onOpen: () => open++,
        onAccept: () => accept++,
        onDecline: () => decline++,
        onAlternative: () => alternative++,
        onAction: () => action++,
        busy: busy,
        phase: phase,
        highlighted: highlighted,
      );
}
