import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_enrolled/album_avatars.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_enrolled/album_people_grid.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_enrolled/album_person_cell.dart';

import 'album_grid_test_support.dart';

void main() {
  setUpAll(loadAlbumFonts);

  Future<List<String>> pumpPeople(
    WidgetTester tester, {
    bool reduceMotion = false,
  }) async {
    final opened = <String>[];
    await tester.pumpWidget(
      albumApp(
        sliverHost(
          AlbumPeopleGrid(
            people: femIniciante.people,
            onOpenPerson: opened.add,
          ),
        ),
        reduceMotion: reduceMotion,
      ),
    );
    if (!reduceMotion) await tester.pump(const Duration(seconds: 1));
    return opened;
  }

  testWidgets('três por linha, com nível e cidade', (tester) async {
    useScreen(tester);
    await pumpPeople(tester);

    final cells = find.byType(AlbumPersonCell);
    final tops = [
      for (var i = 0; i < 4; i++) tester.getTopLeft(cells.at(i)).dy,
    ];
    expect(tops[1], tops[0]);
    expect(tops[2], tops[0]);
    expect(tops[3], greaterThan(tops[0]));
    expect(find.text('Iniciante'), findsWidgets);
    expect(find.text(goiania), findsWidgets);
  });

  testWidgets('só o disco de quem olha é invertido', (tester) async {
    useScreen(tester);
    await pumpPeople(tester);

    final inverted = tester
        .widgetList<AlbumDisc>(find.byType(AlbumDisc))
        .where((disc) => disc.inverted);
    expect(inverted.single.person?.fullName, 'Bia Rocha');
    expect(find.text('Você'), findsOneWidget);
  });

  testWidgets('tocar abre o perfil', (tester) async {
    useScreen(tester);
    final opened = await pumpPeople(tester);

    await tester.tap(find.text('Você'));
    await tester.tap(find.text('Carol Nunes'));

    expect(opened, ['bia-rocha', 'carol-nunes']);
  });

  testWidgets('sem animações já nasce no lugar', (tester) async {
    useScreen(tester);
    await pumpPeople(tester, reduceMotion: true);

    expect(tester.hasRunningAnimations, isFalse);
    expect(entranceOf(tester, 'Você'), 1);
  });

  for (final width in [360.0, 820.0]) {
    testWidgets('não estoura em $width com fonte 130%', (tester) async {
      useScreen(tester, width: width, height: 2400, systemTextScale: 1.3);
      await pumpPeople(tester);

      expect(tester.takeException(), isNull);
    });
  }
}
