import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/data/tournament_partner_invite_service.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_detail_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_partner_invite.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_registration_logic.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/registration_spot/spot_atoms.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/registration_spot/spot_well.dart';

import 'registration_terms_test_support.dart';

const _error = 'Não foi possível reservar a vaga. Tente novamente.';

final _main = find.byKey(const Key('spot-main-action'));
final _hold = find.byKey(const Key('spot-hold-action'));
final _opening = find.byKey(const Key('spot-opening'));
final _seat = find.byKey(const Key('spot-seat'));

Finder _in(Finder parent, Finder child) =>
    find.descendant(of: parent, matching: child);

/// Tudo o que está escrito na tela.
String _allText(WidgetTester tester) => tester
    .widgetList<RichText>(find.byType(RichText))
    .map((t) => t.text.toPlainText())
    .join('\n');

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await settleSpot(tester);
}

void main() {
  setUpAll(loadSpotFonts);

  group('a vaga', () {
    testWidgets('dupla: quem já está, o lugar aberto e as partes', (
      tester,
    ) async {
      await pumpSpot(
        tester,
        tournament: spotTournament(),
        athlete: spotAthlete(),
      );

      expect(find.text('BM'), findsOneWidget);
      expect(find.text('Bia'), findsOneWidget);
      expect(find.text('Lugar aberto'), findsOneWidget);
      expect(find.byType(SpotWell), findsOneWidget);
      expect(find.text('5 de 16 vagas livres'), findsOneWidget);
      expect(find.text('A OUTRA METADE'), findsOneWidget);
      expect(find.text(formatRegistrationMoney(90)), findsNWidgets(2));
      expect(find.text('15 dias'), findsOneWidget);
    });

    testWidgets('equipe de 4: três lugares abertos, sem falar em dupla', (
      tester,
    ) async {
      await pumpSpot(
        tester,
        tournament: spotTournament(category: teamCategory),
        athlete: spotAthlete(),
      );

      expect(find.byType(SpotWell), findsNWidgets(3));
      expect(find.text('3 lugares abertos'), findsOneWidget);
      expect(
        find.text('Nada é cobrado enquanto o elenco não estiver completo'),
        findsOneWidget,
      );
      final text = _allText(tester).toLowerCase();
      expect(text, isNot(contains('dupla')));
      expect(text, isNot(contains('os dois')));
      expect(text, isNot(contains('parceiro')));
    });

    testWidgets('individual: um lugar só, sem divisão', (tester) async {
      await pumpSpot(
        tester,
        tournament: spotTournament(category: soloCategory),
        athlete: spotAthlete(),
      );

      expect(_opening, findsNothing);
      expect(find.byType(SpotWell), findsNothing);
      expect(find.byKey(const Key('spot-whole-toggle')), findsNothing);
      expect(find.text(formatRegistrationMoney(90)), findsOneWidget);
    });

    testWidgets('convite: quem convidou já está e o lugar é o do atleta', (
      tester,
    ) async {
      await pumpSpot(
        tester,
        tournament: spotTournament(),
        athlete: spotAthlete(),
        invite: SpotInvite(),
      );

      expect(_in(_seat, find.text('CD')), findsOneWidget);
      expect(_in(_opening, find.text('BM')), findsOneWidget);
      expect(find.text('Seu lugar'), findsOneWidget);
      expect(find.text('CAROL PAGA'), findsOneWidget);
      // A validade do convite em destaque, com o prazo das inscrições junto.
      expect(find.text('31 dez'), findsOneWidget);
      expect(find.textContaining('Inscrições até qua, 13 jan'), findsOneWidget);
    });

    testWidgets('sem perfil: neutro e sem linha de nível', (tester) async {
      await pumpSpot(tester, tournament: spotTournament());

      expect(find.text('Você'), findsOneWidget);
      expect(find.text('AT'), findsOneWidget);
      expect(find.textContaining('Nível'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('sem prazo: nem contagem nem data', (tester) async {
      await pumpSpot(
        tester,
        tournament: spotTournament(hasDeadline: false),
        athlete: spotAthlete(),
      );

      expect(find.textContaining('Inscrições até'), findsNothing);
      expect(find.text('FALTAM'), findsNothing);
      expect(
        find.text('Convide depois, com as inscrições abertas'),
        findsOneWidget,
      );
    });
  });

  group('toques', () {
    testWidgets('o lugar aberto faz o mesmo que o botão principal', (
      tester,
    ) async {
      await pumpSpot(tester, tournament: spotTournament());

      await _tap(tester, _opening);

      expect(find.text('rota: parceiro'), findsOneWidget);
    });

    testWidgets('no convite, os dois lugares abrem o convite', (tester) async {
      for (final place in [_opening, _seat]) {
        await pumpSpot(
          tester,
          tournament: spotTournament(),
          invite: SpotInvite(),
        );
        await _tap(tester, place);
        expect(find.text('rota: convite'), findsOneWidget);
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('o próprio disco explica a regra do nível', (tester) async {
      await pumpSpot(
        tester,
        tournament: spotTournament(),
        athlete: spotAthlete(),
      );

      await _tap(tester, _seat);

      expect(
        find.text('Nível compatível com Dupla Feminina Intermediário'),
        findsOneWidget,
      );
      await tester.pump(const Duration(seconds: 10));
      await tester.pumpAndSettle();
    });

    testWidgets('"Ver tudo por você" junta as partes e desfaz', (tester) async {
      await pumpSpot(tester, tournament: spotTournament());
      final toggle = find.byKey(const Key('spot-whole-toggle'));

      await _tap(tester, toggle);
      expect(find.text('TUDO POR VOCÊ'), findsOneWidget);
      expect(find.text(formatRegistrationMoney(180)), findsOneWidget);
      expect(find.text('Só para ver. Você escolhe ao pagar'), findsOneWidget);

      await _tap(tester, toggle);
      expect(find.text('TUDO POR VOCÊ'), findsNothing);
      expect(find.text(formatRegistrationMoney(90)), findsNWidgets(2));
    });

    testWidgets('arrastar a calha também junta as partes', (tester) async {
      await pumpSpot(tester, tournament: spotTournament());

      await tester.drag(find.text('VOCÊ PAGA'), const Offset(170, 0));
      await settleSpot(tester);

      expect(find.text('TUDO POR VOCÊ'), findsOneWidget);
    });
  });

  group('enquanto a inscrição está a caminho', () {
    testWidgets('o arco gira no botão tocado e no lugar; o resto trava', (
      tester,
    ) async {
      final server = FakeSpotServer()..pending = Completer<String>();
      await pumpSpot(tester, tournament: spotTournament(), server: server);

      await _tap(tester, _hold);

      expect(_in(_hold, find.byType(SpotSpinner)), findsOneWidget);
      expect(_in(_opening, find.byType(SpotSpinner)), findsOneWidget);
      expect(_in(_main, find.byType(SpotSpinner)), findsNothing);
      expect(find.text('Guardando seu lugar'), findsOneWidget);

      for (final locked in [
        _hold,
        _main,
        _opening,
        find.byKey(const Key('spot-other-categories')),
        find.byKey(const Key('spot-back')),
      ]) {
        await tester.tap(locked, warnIfMissed: false);
        await tester.pump();
      }
      expect(server.calls, 1);
      expect(_hold, findsOneWidget);

      server.pending!.complete('reg');
      await settleSpot(tester);
      expect(find.text('rota: inscrição'), findsOneWidget);
      await tester.pump(const Duration(seconds: 10));
      await tester.pumpAndSettle();
    });

    testWidgets('individual: o arco vai no botão principal', (tester) async {
      final server = FakeSpotServer()..pending = Completer<String>();
      await pumpSpot(
        tester,
        tournament: spotTournament(category: soloCategory),
        server: server,
      );

      await _tap(tester, _main);

      expect(_in(_main, find.byType(SpotSpinner)), findsOneWidget);
      expect(find.byType(SpotSpinner), findsNWidgets(2));
    });
  });

  group('quando falha', () {
    testWidgets('o erro mora no botão que falhou, e tocar tenta de novo', (
      tester,
    ) async {
      final server = FakeSpotServer()..failure = Exception('rede');
      await pumpSpot(tester, tournament: spotTournament(), server: server);

      await _tap(tester, _hold);
      expect(_in(_hold, find.text(_error)), findsOneWidget);
      expect(find.text(_error), findsOneWidget);
      expect(find.byType(SnackBar), findsNothing);

      server.failure = null;
      await _tap(tester, _hold);
      expect(server.calls, 2);
      expect(find.text('rota: inscrição'), findsOneWidget);
      await tester.pump(const Duration(seconds: 10));
      await tester.pumpAndSettle();
    });

    testWidgets('individual: o erro mora no botão principal', (tester) async {
      await pumpSpot(
        tester,
        tournament: spotTournament(category: soloCategory),
        server: FakeSpotServer()..failure = Exception('rede'),
      );

      await _tap(tester, _main);

      expect(_in(_main, find.text(_error)), findsOneWidget);
    });

    testWidgets('a recusa do servidor segue no aviso próprio dela', (
      tester,
    ) async {
      await pumpSpot(
        tester,
        tournament: spotTournament(),
        server: FakeSpotServer()
          ..failure = TournamentPartnerInviteException('Vagas esgotadas'),
      );

      await _tap(tester, _hold);

      expect(find.text(_error), findsNothing);
      expect(find.textContaining('Vagas esgotadas'), findsWidgets);
      expect(find.byType(SpotSpinner), findsNothing);
    });
  });

  group('acessibilidade', () {
    testWidgets('lugares e saídas são botões com frase própria', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpSpot(
        tester,
        tournament: spotTournament(),
        athlete: spotAthlete(),
      );

      for (final label in [
        'Bia. Nível Intermediário 1',
        'Escolher meu parceiro: lugar aberto. O nível precisa caber',
        'Escolher meu parceiro. Convide agora e pague após o aceite',
        'Ver outras categorias',
        'Ver tudo por você',
        'Voltar',
      ]) {
        expect(
          tester.getSemantics(find.bySemanticsLabel(label)),
          isSemantics(label: label, isButton: true, hasTapAction: true),
          reason: label,
        );
      }
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      handle.dispose();
    });
  });

  group('cabe', () {
    final variants = <String, (TournamentDetail, TournamentPartnerInvite?)>{
      'dupla': (spotTournament(), null),
      'convite': (spotTournament(), SpotInvite()),
      'individual': (spotTournament(category: soloCategory), null),
      'equipe': (spotTournament(category: teamCategory), null),
      'longo': (longSpotTournament, null),
    };
    const small = Size(320, 568);
    const cases = <String, (Size, double)>{
      '320×568': (small, 1),
      'fonte 1,3': (spotPhone, 1.3),
      '320×568 com fonte 1,3': (small, 1.3),
      'tablet': (Size(834, 1194), 1),
      'deitado': (Size(844, 390), 1),
    };
    for (final MapEntry(key: variant, value: (tournament, invite))
        in variants.entries) {
      for (final MapEntry(key: name, value: (size, scale)) in cases.entries) {
        for (final brightness in Brightness.values) {
          testWidgets('$variant em $name, ${brightness.name}', (tester) async {
            await pumpSpot(
              tester,
              tournament: tournament,
              athlete: spotAthlete(),
              invite: invite,
              size: size,
              safeArea: const EdgeInsets.only(top: 20),
              textScale: scale,
              brightness: brightness,
            );

            expect(tester.takeException(), isNull);
            // As saídas ficam à vista mesmo quando o resto rola.
            final bottom = tester.getBottomLeft(_main).dy;
            expect(bottom, lessThanOrEqualTo(size.height));
          });
        }
      }
    }
  });
}
