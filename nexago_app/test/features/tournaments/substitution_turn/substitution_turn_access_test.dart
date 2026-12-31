import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/tournaments/domain/substitution_turn/substitution_turn_copy.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_partner_invite.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/partner_invite_seat/partner_invite_look.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/registration_partner_seat/partner_seat_look.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/registration_spot/spot_look.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/substitution_turn/substitution_turn_look.dart';

import '../../../core/theme/state_tone_contrast.dart';
import '../registration_spot/registration_terms_test_support.dart'
    show loadSpotFonts;
import 'substitution_turn_page_test_support.dart';
import 'substitution_turn_test_support.dart';

const _text = 4.5;
const _graphic = 3.0;

/// O que o leitor de tela lê, na ordem.
List<String> _read(WidgetTester tester) => [
  for (final node in tester.semantics.simulatedAccessibilityTraversal())
    if (node.label.isNotEmpty) node.label.replaceAll('\n', ' '),
];

void main() {
  setUpAll(loadSpotFonts);

  group('leitor de tela', () {
    testWidgets('a espera, na ordem', (tester) async {
      await pumpTurn(tester);
      final read = _read(tester);
      final wanted = [
        RegExp('^Voltar. O convite continua valendo'),
        RegExp('^Mari viu. ontem às 19:45 sem resposta ainda'),
        RegExp('^Você fica na'),
        RegExp('^Ana sai da dupla'),
        RegExp('^Mari entra, se aceitar'),
        RegExp('^Prazo do convite: 30 horas para responder'),
        RegExp('^Prévia: ver Bia e Mari'),
        RegExp('^Ana segue na dupla até Mari aceitar'),
        RegExp('^Cancelar troca'),
        RegExp('^Lembrar Mari'),
      ];
      var from = 0;
      for (final label in wanted) {
        final at = read.indexWhere(label.hasMatch, from);
        expect(at, isNonNegative, reason: '${label.pattern} em $read');
        from = at + 1;
      }
    });

    for (final (status, label) in [
      ('pending', 'Mari viu'),
      ('accepted', 'A troca está valendo'),
      ('declined', 'Mari não vai entrar'),
    ]) {
      testWidgets('$status é anunciado', (tester) async {
        await pumpTurn(tester, invite: turnInvite(status: status));
        final node = tester.getSemantics(
          find.bySemanticsLabel(RegExp('^$label')).first,
        );
        expect(node.flagsCollection.isLiveRegion, isTrue);
      });
    }

    testWidgets('com o painel aberto, a tela de trás se cala', (tester) async {
      await pumpTurn(tester);
      await tapTurn(tester, turnAskCancel);
      final read = _read(tester);
      expect(read.any((label) => label.startsWith('Lembrar')), isFalse);
      expect(read.any((label) => label.startsWith('Mari viu')), isFalse);
      expect(read, contains('Manter troca'));
    });
  });

  group('alvos de 48', () {
    final scenes = <String, TournamentPartnerInvite>{
      'espera': turnInvite(),
      'aceitou': turnInvite(status: 'accepted'),
      'recusou': turnInvite(status: 'declined'),
    };
    for (final MapEntry(key: name, value: invite) in scenes.entries) {
      for (final size in [turnPhone, const Size(360, 640)]) {
        testWidgets('$name em ${size.width.toInt()}', (tester) async {
          await pumpTurn(
            tester,
            invite: invite,
            size: size,
            registration: turnRegistration(isPaid: false),
            snapshot: turnSnapshot(isPaid: false),
          );
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        });
      }
    }
  });

  group('cabe', () {
    for (final (name, size, textScale) in [
      ('360×640', const Size(360, 640), 1.0),
      ('360×640 com fonte 130%', const Size(360, 640), 1.3),
      ('fonte 130%', turnPhone, 1.3),
      ('iPad', const Size(820, 1180), 1.0),
    ]) {
      for (final status in ['pending', 'accepted', 'declined']) {
        testWidgets('$name, $status: nada estoura e a ação fica à vista', (
          tester,
        ) async {
          await pumpTurn(
            tester,
            invite: turnInvite(
              status: status,
              inviteeName: 'Maximiliana Albuquerque de Vasconcelos',
              replacedName: 'Wanderleia Nascimento dos Santos',
            ),
            size: size,
            textScale: textScale,
          );
          expect(tester.takeException(), isNull);
          final action = tester.getRect(find.byKey(turnPrimary));
          expect(action.bottom, lessThanOrEqualTo(size.height));
          expect(action.height, greaterThanOrEqualTo(48));
          expect(action.width, lessThanOrEqualTo(520));
        });
      }
    }

    // Rolando, a peça só gira no arraste para o lado.
    for (final isPaid in [true, false]) {
      testWidgets('na tela do desenho nada rola, paga: $isPaid', (
        tester,
      ) async {
        await pumpTurn(
          tester,
          registration: turnRegistration(isPaid: isPaid),
          snapshot: turnSnapshot(isPaid: isPaid),
        );
        final scroll = tester.state<ScrollableState>(find.byType(Scrollable));
        expect(scroll.position.maxScrollExtent, 0);
      });
    }

    testWidgets('o painel de cancelar também', (tester) async {
      await pumpTurn(tester, size: const Size(360, 640), textScale: 1.3);
      await tapTurn(tester, turnAskCancel);
      expect(tester.takeException(), isNull);
    });
  });

  for (final brightness in Brightness.values) {
    testWidgets('a troca é legível no tema ${brightness.name}', (tester) async {
      late SpotPalette palette;
      await tester.pumpWidget(
        MaterialApp(
          theme: brightness == Brightness.dark ? AppTheme.dark : AppTheme.light,
          home: Builder(
            builder: (context) {
              palette = SpotPalette.of(context);
              return const SizedBox();
            },
          ),
        ),
      );
      final fills = PartnerInviteLook.table(palette);
      // O pior caso: o texto bem no meio da luz.
      final table = [
        ...fills,
        for (final stage in SubstitutionTurnStage.values)
          for (final fill in fills)
            Color.alphaBlend(
              SubstitutionTurnLook.light(palette, stage).color,
              fill,
            ),
      ];
      final note = SubstitutionTurnLook.note(palette);
      final sheet = PartnerInviteLook.sheet(palette);
      final cases = <String, (Color, List<Color>, double)>{
        'título': (palette.text, table, _text),
        'apoio': (note, table, _text),
        'erro': (palette.error, fills, _text),
        'título no encaixe': (palette.text, [palette.recess], _text),
        'apoio no encaixe': (note, [palette.recess], _text),
        'prazo no encaixe': (palette.pending, [palette.recess], _text),
        'nome na fita': (palette.text, [palette.recess], _text),
        'fita da troca feita': (
          SubstitutionTurnLook.doneLabel(palette),
          [palette.recess],
          _text,
        ),
        'plaquinha': (
          SubstitutionTurnLook.onTag(palette),
          [SubstitutionTurnLook.tag(palette)],
          _text,
        ),
        'plaquinha de quem entra': (
          PartnerSeatLook.onAmber,
          [PartnerSeatLook.amber],
          _text,
        ),
        'eixo': (palette.text, SubstitutionTurnLook.axis(palette), _graphic),
        'selo': (
          SubstitutionTurnLook.onGreen,
          [SubstitutionTurnLook.green],
          _graphic,
        ),
        'lugar aberto': (
          PartnerSeatLook.ring(palette),
          [SubstitutionTurnLook.well(palette)],
          _graphic,
        ),
        'painel': (PartnerInviteLook.reading(palette), sheet, _text),
        'erro do painel': (palette.error, sheet, _text),
        'cancelar': (
          palette.error,
          [Color.alphaBlend(palette.error.withValues(alpha: 0.12), sheet.last)],
          _text,
        ),
        'ação': (SpotLook.ink, PartnerSeatLook.action.colors, _text),
      };
      for (final MapEntry(key: name, value: (ink, grounds, minimum))
          in cases.entries) {
        for (final ground in grounds) {
          expect(
            contrastRatio(ink, ground),
            greaterThanOrEqualTo(minimum),
            reason: '$name sobre $ground',
          );
        }
      }
    });
  }
}
