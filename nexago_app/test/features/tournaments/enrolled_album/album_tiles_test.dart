import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/enrolled_album/enrolled_album_view.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_enrolled/album_avatars.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_enrolled/album_open_tile.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_enrolled/album_slot_tile.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_enrolled/album_team_tile.dart';

import 'album_grid_test_support.dart';

void main() {
  setUpAll(loadAlbumFonts);

  Future<void> pumpTile(WidgetTester tester, Widget tile) async {
    useScreen(tester);
    await tester.pumpWidget(
      albumApp(Align(alignment: Alignment.topCenter, child: tile)),
    );
    await tester.pump(const Duration(seconds: 1));
  }

  group('bloco fechado', () {
    testWidgets('é um botão recolhido com o rótulo do contrato', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pumpTile(tester, AlbumTeamTile(tile: carolAndDani, onTap: () {}));

      expect(
        tester.getSemantics(find.bySemanticsLabel('Carol Nunes e Dani Farias')),
        matchesSemantics(
          label: 'Carol Nunes e Dani Farias',
          isButton: true,
          hasExpandedState: true,
          hasTapAction: true,
        ),
      );
      // Discos e nomes não são lidos à parte.
      expect(find.bySemanticsLabel('CN'), findsNothing);
      expect(find.bySemanticsLabel('Carol Nunes'), findsNothing);
      semantics.dispose();
    });

    testWidgets('o de quem olha traz o selo', (tester) async {
      await pumpTile(tester, AlbumTeamTile(tile: biaAndLu, onTap: () {}));

      expect(find.text('Sua dupla'), findsOneWidget);
      expect(find.text('Bia\u00A0Rocha e\u00A0Lu\u00A0Prado'), findsOneWidget);
    });

    testWidgets('elenco que já vem numa frase também não parte nomes', (
      tester,
    ) async {
      final tile = quarteto.tiles[1];
      await pumpTile(
        tester,
        SizedBox(
          width: 171,
          child: AlbumTeamTile(
            tile: EnrolledAlbumTile(
              registrationId: tile.registrationId,
              titleLines: tile.titleLines,
              rosterLines: const ['Léo Antunes, Dani Farias e Nina Costa'],
              openTitle: tile.openTitle,
              members: tile.members,
              semanticLabel: tile.semanticLabel,
            ),
            onTap: () {},
          ),
        ),
      );

      expect(
        find.text('Léo\u00A0Antunes, Dani\u00A0Farias e\u00A0Nina\u00A0Costa'),
        findsOneWidget,
      );
    });

    testWidgets('elenco de quatro corre em sequência sem partir nomes', (
      tester,
    ) async {
      await pumpTile(
        tester,
        SizedBox(
          width: 171,
          child: AlbumTeamTile(tile: quarteto.tiles[1], onTap: () {}),
        ),
      );

      expect(
        find.textContaining('Léo\u00A0Antunes, Dani\u00A0Farias'),
        findsOneWidget,
      );
    });
  });

  group('bloco aberto', () {
    Future<List<String>> pumpOpen(
      WidgetTester tester,
      EnrolledAlbumTile tile,
    ) async {
      final calls = <String>[];
      await pumpTile(
        tester,
        AlbumOpenTile(
          tile: tile,
          onClose: () => calls.add('close'),
          onOpenPerson: (uid) => calls.add('person:$uid'),
          onOpenTeam: (id) => calls.add('team:$id'),
        ),
      );
      return calls;
    }

    testWidgets('atleta, perfil e X chamam cada um o seu', (tester) async {
      final calls = await pumpOpen(tester, tatiAndNina);

      await tester.tap(find.text('Nina Costa'));
      await tester.tap(find.text('Ver perfil da dupla'));
      await tester.tap(find.bySemanticsLabel('Fechar'));

      expect(calls, [
        'person:nina-costa',
        'team:${tatiAndNina.teamId}',
        'close',
      ]);
    });

    testWidgets('o X tem 44 de alvo; quem se anuncia aberto é o bloco', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pumpOpen(tester, tatiAndNina);

      final close = tester.getSemantics(find.bySemanticsLabel('Fechar'));
      expect(close.rect.size, const Size(44, 44));
      expect(
        close,
        matchesSemantics(label: 'Fechar', isButton: true, hasTapAction: true),
      );
      expect(
        tester.getSemantics(find.bySemanticsLabel(tatiAndNina.semanticLabel)),
        isSemantics(hasExpandedState: true, isExpanded: true),
      );
      semantics.dispose();
    });

    testWidgets('sem perfil da equipe, sem botão', (tester) async {
      await pumpOpen(tester, sacadasDoCerrado);

      expect(find.textContaining('Ver perfil'), findsNothing);
      expect(find.text('Rafa Lima'), findsOneWidget);
    });

    testWidgets('atleta sem conta é lido, mas não é botão', (tester) async {
      final semantics = tester.ensureSemantics();
      const guest = EnrolledAlbumPerson(
        uid: '',
        name: 'Convidada',
        fullName: 'Convidada',
        initials: 'C',
        semanticLabel: 'Convidada',
      );
      final calls = await pumpOpen(tester, entry([person('Ju Paes'), guest]));

      await tester.tap(find.text('Convidada'), warnIfMissed: false);

      expect(calls, isEmpty);
      final data = tester
          .getSemantics(find.bySemanticsLabel('Convidada'))
          .getSemanticsData();
      expect(data.flagsCollection.isButton, isFalse);
      expect(data.hasAction(SemanticsAction.tap), isFalse);
      semantics.dispose();
    });
  });

  group('vaga', () {
    Future<List<EnrolledAlbumSlot>> pumpSlot(
      WidgetTester tester,
      EnrolledAlbumSlot slot,
    ) async {
      final taps = <EnrolledAlbumSlot>[];
      await pumpTile(
        tester,
        AlbumSlotTile(slot: slot, teamSize: 2, onTap: taps.add),
      );
      return taps;
    }

    for (final tap in [
      EnrolledAlbumSlotTap.invite,
      EnrolledAlbumSlotTap.action,
    ]) {
      testWidgets('com ${tap.name}, o toque chega ao pai', (tester) async {
        final slot = freeSlot(hint: 'Chamar uma dupla', tap: tap);
        final taps = await pumpSlot(tester, slot);

        await tester.tap(find.text('Vaga livre'));

        expect(taps, [slot]);
      });
    }

    for (final slot in [freeSlot(), reservedSlot]) {
      testWidgets('"${slot.title}" sem toque não é botão', (tester) async {
        final semantics = tester.ensureSemantics();
        final taps = await pumpSlot(tester, slot);

        await tester.tap(find.text(slot.title), warnIfMissed: false);

        expect(taps, isEmpty);
        final data = tester
            .getSemantics(find.bySemanticsLabel(slot.semanticLabel))
            .getSemanticsData();
        expect(data.flagsCollection.isButton, isFalse);
        expect(data.hasAction(SemanticsAction.tap), isFalse);
        semantics.dispose();
      });
    }
  });

  group('rostos', () {
    for (final (count, discs) in [(1, 1), (2, 2), (4, 4), (6, 6), (8, 6)]) {
      testWidgets('$count atletas mostram $discs discos', (tester) async {
        await pumpTile(
          tester,
          AlbumCrowd(
            members: [for (var i = 0; i < count; i++) person('Atleta $i')],
            ringColor: Colors.black,
          ),
        );

        expect(find.byType(AlbumDisc), findsNWidgets(discs));
      });
    }
  });
}
