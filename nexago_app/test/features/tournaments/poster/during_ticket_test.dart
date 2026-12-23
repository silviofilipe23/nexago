import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/tournaments/domain/discovery_spotlight_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_poster_models.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_match_live_badge.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_poster/poster_ticket.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_poster/poster_ticket_stub.dart';

import '../../../core/theme/state_tone_contrast.dart';
import 'during_poster_support.dart';

Widget _hero(
  PosterTicket ticket, {
  ValueChanged<String>? onOpenMatch,
  ValueChanged<PosterTicketGroup>? onOpenGroup,
}) => PosterTicketHero(
  header: header,
  ticket: ticket,
  onOpenMatch: onOpenMatch ?? (_) {},
  onOpenGroup: onOpenGroup,
);

void main() {
  setUpAll(loadPosterFonts);

  testWidgets('mostra horário, quadra, adversárias e o canhoto', (
    tester,
  ) async {
    await pumpPiece(tester, _hero(ticketOf(), onOpenGroup: (_) {}));

    for (final text in [
      'Você joga',
      'em 30 min',
      '15:40',
      'Quadra 3',
      'você e Bia Rocha contra',
      'Carol Nunes e Dani Farias',
      'Vitória às 13:20',
      '21 × 17',
      'Grupo B',
      '1º lugar',
      'passam 2 por grupo',
      '17:00',
      'Quadra 2 · Tati Melo e Nina Costa',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
  });

  testWidgets('cada área abre a partida ou o grupo certo', (tester) async {
    final matches = <String>[];
    final groups = <String>[];
    await pumpPiece(
      tester,
      _hero(
        ticketOf(),
        onOpenMatch: matches.add,
        onOpenGroup: (g) => groups.add(g.poolId),
      ),
    );

    await tester.tap(find.text('15:40'));
    await tester.tap(find.text('21 × 17'));
    await tester.tap(find.text('17:00'));
    await tester.tap(find.text('1º lugar'));

    expect(matches, ['m1', 'm0', 'm2']);
    expect(groups, ['b']);
  });

  group('leitor de tela', () {
    Future<void> expectLabel(
      WidgetTester tester,
      PosterTicket ticket,
      String label,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpPiece(tester, _hero(ticket));
      expect(find.bySemanticsLabel(label), findsOneWidget);
      handle.dispose();
    }

    testWidgets('lê o ingresso de uma vez', (tester) async {
      await expectLabel(
        tester,
        ticketOf(),
        'Você joga às 15:40, em 30 min, Quadra 3, '
        'contra Carol Nunes e Dani Farias',
      );
      expect(
        find.bySemanticsLabel(
          'Vitória às 13:20, 21 a 17, contra Rafa Lima e Ju Paes',
        ),
        findsOneWidget,
      );
    });

    testWidgets('em quadra lê o placar', (tester) async {
      await expectLabel(
        tester,
        ticketOf(
          eyebrow: 'Você está em quadra',
          timeLabel: '14 × 12',
          countdown: null,
          isLive: true,
        ),
        'Você está em quadra, placar 14 a 12, Quadra 3, '
        'contra Carol Nunes e Dani Farias',
      );
    });

    testWidgets('sem horário e sem quadra', (tester) async {
      await expectLabel(
        tester,
        ticketOf(timeLabel: 'Hoje', countdown: null, courtLabel: null),
        'Você joga, hoje, contra Carol Nunes e Dani Farias',
      );
    });
  });

  testWidgets('sem resultado, grupo e próximo jogo o canhoto some', (
    tester,
  ) async {
    await pumpPiece(
      tester,
      _hero(ticketOf(result: null, pool: null, following: null)),
    );
    expect(find.byType(PosterTicketStub), findsNothing);
  });

  testWidgets('um lado só do canhoto ocupa a largura toda', (tester) async {
    await pumpPiece(tester, _hero(ticketOf(pool: null, following: null)));
    final column = find
        .ancestor(of: find.text('21 × 17'), matching: find.byType(Expanded))
        .first;
    expect(tester.getSize(column).width, 350);
    expect(find.text('Grupo B'), findsNothing);
  });

  testWidgets('horário em 96; o placar longo encolhe para caber em 320', (
    tester,
  ) async {
    await pumpPiece(tester, _hero(ticketOf()), scale: 1.3);
    expect(tester.getRect(find.text('15:40')).height, 96);

    await pumpPiece(
      tester,
      _hero(ticketOf(timeLabel: '21 × 19', isLive: true)),
      size: const Size(320, 568),
    );
    final rect = tester.getRect(find.text('21 × 19'));
    expect(rect.right, lessThanOrEqualTo(300));
    expect(rect.height, lessThan(96));
  });

  testWidgets('foto tem a altura anunciada para a barra fixa', (tester) async {
    late double height;
    await pumpPiece(
      tester,
      Builder(
        builder: (context) {
          height = PosterTicketHero.coverHeightFor(context);
          return _hero(ticketOf());
        },
      ),
    );
    expect(height, 473);
    expect(tester.getTopLeft(find.byType(PosterTicketStub)).dy, height);
  });

  testWidgets('ponto de ao vivo pulsa só com animação ligada', (tester) async {
    final live = _hero(ticketOf(timeLabel: '14 × 12', isLive: true));
    await pumpPiece(tester, _hero(ticketOf()));
    expect(find.byType(TournamentMatchCardLiveDot), findsNothing);

    await pumpPiece(tester, live);
    expect(find.byType(TournamentMatchCardLiveDot), findsOneWidget);
    await tester.pumpAndSettle();

    await pumpPiece(tester, live, disableAnimations: false);
    expect(tester.hasRunningAnimations, isTrue);
  });

  testWidgets('tons do canhoto legíveis nos dois temas', (tester) async {
    for (final theme in [AppTheme.dark, AppTheme.light]) {
      for (final tone in [SpotlightTone.win, SpotlightTone.live]) {
        final result = PosterTicketResult(
          matchId: 'm0',
          title: 'Resultado às 13:20',
          tone: tone,
          score: '21 × 17',
          opponentsLabel: 'Rafa Lima e Ju Paes',
        );
        await pumpPiece(tester, _hero(ticketOf(result: result)), theme: theme);
        await tester.pumpAndSettle();
        final checked = expectStateTonesLegible(
          tester,
          find.byType(PosterTicketStub),
        );
        expect(checked, contains('Resultado às 13:20'));
      }
    }
  });

  group('nada transborda', () {
    final tickets = {
      'protótipo': ticketOf(),
      'nomes longos': ticketOf(
        eyebrow: 'Você está em quadra',
        courtLabel: 'Quadra central patrocinada do complexo',
        versusLead: 'você e $longName contra',
        opponentsLabel: '$longName e $longName',
        players: const [
          PosterAvatar(initials: 'AA'),
          PosterAvatar(initials: 'BB'),
          PosterAvatar(initials: 'CC'),
          PosterAvatar(initials: 'DD'),
        ],
        result: const PosterTicketResult(
          matchId: 'm0',
          title: 'Vitória às 13:20',
          tone: SpotlightTone.win,
          score: '21 × 17',
          opponentsLabel: '$longName e $longName',
        ),
        following: const PosterTicketNext(
          matchId: 'm2',
          timeLabel: 'Depois',
          detail: 'Quadra 2 · $longName e $longName',
        ),
      ),
      'em quadra': ticketOf(timeLabel: '14 × 12', isLive: true),
      'sem horário nem quadra': ticketOf(
        timeLabel: 'Hoje',
        countdown: null,
        courtLabel: null,
        versusLead: 'contra',
        opponentsLabel: 'A definir',
        players: const [],
        result: null,
      ),
    };
    for (final c in layoutCases) {
      testWidgets(c.name, (tester) async {
        for (final entry in tickets.entries) {
          await pumpPiece(
            tester,
            _hero(entry.value, onOpenGroup: (_) {}),
            size: c.size,
            scale: c.scale,
            theme: c.theme,
          );
          expect(tester.takeException(), isNull, reason: entry.key);
        }
      });
    }
  });
}
