import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/core/theme/app_typography.dart';
import 'package:nexago_app/features/athlete/domain/agenda/agenda_pendencies.dart';
import 'package:nexago_app/features/athlete/domain/agenda/athlete_agenda_logic.dart';
import 'package:nexago_app/features/athlete/domain/agenda/athlete_agenda_models.dart';
import 'package:nexago_app/features/athlete/domain/arena_review.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/agenda_pass/agenda_pass_actions_bar.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/agenda_pass/agenda_pendency_stack.dart';

import 'agenda_pass_test_support.dart';
import 'agenda_pendency_test_support.dart';

/// Capturas da pilha e da barra de ações, para comparar com o desenho:
/// `AGENDA_PASS_SHOTS=/pasta flutter test <este arquivo>`.

/// A Agenda em volta da pilha, só o bastante para ver o desfoque: título,
/// um passe de mentira e a barra de ações.
class _Backdrop extends StatelessWidget {
  const _Backdrop();

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(16, 56, 16, 0),
    physics: const NeverScrollableScrollPhysics(),
    children: [
      SizedBox(
        height: 49,
        child: Text(
          'Agenda',
          style: AppTypography.soraRegular(
            fontSize: 34,
            fontWeight: FontWeight.w800,
            color: context.themeColors.onSurface,
          ),
        ),
      ),
      const AgendaPendencyStack(),
      const SizedBox(height: 10),
      Container(
        height: 366,
        decoration: BoxDecoration(
          color: athleteAgendaRentalAccent,
          borderRadius: BorderRadius.circular(30),
        ),
      ),
      const SizedBox(height: 40),
      AgendaPassActionsBar(
        item: agendaPassRental('reserva-12', DateTime(2027, 1, 12, 19)),
        now: agendaPassTestNow,
      ),
    ],
  );
}

final _duringEvent = DateTime(2027, 1, 16, 9, 25);
final _afterGame = DateTime(2027, 1, 12, 20, 10);

final _bars = <(String, AthleteAgendaItem, DateTime)>[
  (
    'Reserva hoje',
    agendaPassRental('reserva-12', DateTime(2027, 1, 12, 19)),
    agendaPassTestNow,
  ),
  (
    'Clubinho com Pix',
    agendaPassClub('c13', DateTime(2027, 1, 13, 18, 30)),
    agendaPassTestNow,
  ),
  (
    'Torneio ao vivo',
    agendaPassTournament(
      't1',
      DateTime(2027, 1, 16),
      DateTime(2027, 1, 17),
      isLive: true,
    ),
    _duringEvent,
  ),
  (
    'Reserva encerrada',
    agendaPassRental('reserva-12', DateTime(2027, 1, 12, 19), now: _afterGame),
    _afterGame,
  ),
  (
    'Aula futura',
    agendaPassClass('a20', DateTime(2027, 1, 20, 7)),
    agendaPassTestNow,
  ),
  (
    'Reserva a pagar',
    agendaPassRental(
      'reserva-12',
      DateTime(2027, 1, 12, 19),
      rawStatus: 'pending_payment',
      needsPayment: true,
      amountReais: 120,
    ),
    agendaPassTestNow,
  ),
];

class _AllBars extends StatelessWidget {
  const _AllBars();

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(16, 60, 16, 0),
    children: [
      for (final (name, item, now) in _bars) ...[
        Text(
          name,
          style: AppTypography.mono(
            fontSize: 12,
            color: context.themeColors.onSurfaceMuted,
          ),
        ),
        const SizedBox(height: 6),
        AgendaPassActionsBar(item: item, now: now),
        const SizedBox(height: 18),
      ],
    ],
  );
}

Future<void> _pumpStack(
  WidgetTester tester,
  Brightness brightness, {
  List<AgendaPendency> pendencies = const [],
  bool offers = false,
  PendingArenaReview? review,
}) => pumpAgendaRouterHost(
  tester,
  const _Backdrop(),
  overrides: [
    ...agendaPendencyOverrides(
      pendencies: pendencies,
      scheduleOffers: offers ? 1 : 0,
      waitlistOffer: offers,
      review: review,
    ),
    ...agendaActionOverrides(),
  ],
  brightness: brightness,
);

Future<void> _openFan(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('agenda-pendency-stack')));
  await pumpAgendaTransition(tester);
}

void main() {
  setUpAll(setUpAgendaPassTests);

  final skip = agendaPassShotsDir == null;
  const small = Size(320, 568);

  for (final brightness in Brightness.values) {
    final theme = brightness == Brightness.dark ? 'escuro' : 'claro';

    testWidgets('pilha fechada ($theme)', skip: skip, (tester) async {
      setAgendaPassSurface(tester);
      await _pumpStack(
        tester,
        brightness,
        pendencies: agendaThreePendencies,
        review: agendaPendingReview,
      );
      await saveAgendaPassShot(tester, 'pilha-fechada-$theme');
    });

    testWidgets('pilha com uma ($theme)', skip: skip, (tester) async {
      setAgendaPassSurface(tester);
      await _pumpStack(
        tester,
        brightness,
        pendencies: [agendaThreePendencies.last],
      );
      await saveAgendaPassShot(tester, 'pilha-uma-$theme');
    });

    testWidgets('só avaliação ($theme)', skip: skip, (tester) async {
      setAgendaPassSurface(tester);
      await _pumpStack(tester, brightness, review: agendaPendingReview);
      await saveAgendaPassShot(tester, 'pilha-avaliacao-$theme');
    });

    testWidgets('leque ($theme)', skip: skip, (tester) async {
      setAgendaPassSurface(tester);
      await _pumpStack(
        tester,
        brightness,
        pendencies: agendaThreePendencies,
        review: agendaPendingReview,
      );
      await _openFan(tester);
      await saveAgendaPassShot(tester, 'leque-$theme');
    });

    testWidgets('leque com vagas ($theme)', skip: skip, (tester) async {
      setAgendaPassSurface(tester);
      await _pumpStack(
        tester,
        brightness,
        pendencies: agendaThreePendencies,
        offers: true,
        review: agendaPendingReview,
      );
      await _openFan(tester);
      await saveAgendaPassShot(tester, 'leque-vagas-$theme');
    });

    testWidgets('barras ($theme)', skip: skip, (tester) async {
      setAgendaPassSurface(tester);
      await pumpAgendaRouterHost(
        tester,
        const _AllBars(),
        overrides: agendaActionOverrides(),
        brightness: brightness,
      );
      await saveAgendaPassShot(tester, 'barras-$theme');
    });

    testWidgets('tela pequena, fonte grande ($theme)', skip: skip, (
      tester,
    ) async {
      setAgendaPassSurface(tester, size: small, textScale: 1.3);
      await _pumpStack(
        tester,
        brightness,
        pendencies: agendaThreePendencies,
        review: agendaPendingReview,
      );
      await saveAgendaPassShot(tester, '320-pilha-$theme');
      await _openFan(tester);
      await saveAgendaPassShot(tester, '320-leque-$theme');
    });

    testWidgets('barras em 320 ($theme)', skip: skip, (tester) async {
      setAgendaPassSurface(tester, size: small);
      await pumpAgendaRouterHost(
        tester,
        const _AllBars(),
        overrides: agendaActionOverrides(),
        brightness: brightness,
      );
      await saveAgendaPassShot(tester, '320-barras-$theme');
    });
  }
}
