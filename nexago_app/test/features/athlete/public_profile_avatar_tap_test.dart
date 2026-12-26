import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/athlete/presentation/public_profile/widgets/profile_photo_viewer.dart';

import 'public_profile/public_profile_test_support.dart';

void main() {
  setUpAll(setUpPublicProfileTests);

  Future<PublicProfileHarness> open(
    WidgetTester tester,
    String? avatarUrl, {
    String? coverPhotoUrl,
    List<String> highlightPhotoUrls = const [],
  }) async {
    usePublicProfileScreen(tester);
    final harness = PublicProfileHarness(tester);
    await harness.open(
      profile: testProfile(
        avatarUrl: avatarUrl,
        coverPhotoUrl: coverPhotoUrl,
        highlights: highlightPhotoUrls,
      ),
    );
    return harness;
  }

  List<String> fotosDoVisualizador(WidgetTester tester) => tester
      .widget<ProfilePhotoViewer>(find.byType(ProfilePhotoViewer))
      .photoUrls;

  testWidgets('tocar no avatar com foto amplia', (tester) async {
    final harness = await open(tester, 'https://x/a.jpg');
    await tester.tap(find.bySemanticsLabel(RegExp('Ampliar foto de perfil')));
    await harness.settle();

    expect(find.byType(ProfilePhotoViewer), findsOneWidget);
  });

  testWidgets('tocar no avatar sem foto não abre nada', (tester) async {
    final harness = await open(tester, null);
    await tester.tap(find.bySemanticsLabel(RegExp('Ampliar foto de perfil')));
    await harness.settle();

    expect(find.byType(ProfilePhotoViewer), findsNothing);
  });

  testWidgets('do avatar o swipe segue para os destaques', (tester) async {
    final harness = await open(tester, 'https://x/a.jpg',
      highlightPhotoUrls: const ['https://x/d1.jpg', 'https://x/d2.jpg'],);
    await tester.tap(find.bySemanticsLabel(RegExp('Ampliar foto de perfil')));
    await harness.settle();

    // A foto de perfil abre primeiro; os destaques vêm depois, na ordem
    // da galeria.
    expect(
      fotosDoVisualizador(tester),
      ['https://x/a.jpg', 'https://x/d1.jpg', 'https://x/d2.jpg'],
    );
  });

  testWidgets('sem foto de perfil o avatar não abre os destaques',
      (tester) async {
    // Tocar nas iniciais não pode cair no primeiro destaque como se fosse a
    // foto do atleta.
    final harness = await open(tester, null,
      highlightPhotoUrls: const ['https://x/d1.jpg'],);
    await tester.tap(find.bySemanticsLabel(RegExp('Ampliar foto de perfil')));
    await harness.settle();

    expect(find.byType(ProfilePhotoViewer), findsNothing);
  });

  testWidgets('tocar na capa amplia só a capa', (tester) async {
    final harness = await open(tester, 'https://x/a.jpg',
      coverPhotoUrl: 'https://x/capa.jpg',
      highlightPhotoUrls: const ['https://x/d1.jpg'],);
    await tester.tap(find.bySemanticsLabel(RegExp('Ampliar foto de capa')));
    await harness.settle();

    expect(fotosDoVisualizador(tester), ['https://x/capa.jpg']);
  });

  testWidgets('com a folha aberta, a capa e o avatar voltam ao topo',
      (tester) async {
    final harness = await open(
      tester,
      'https://x/a.jpg',
      coverPhotoUrl: 'https://x/capa.jpg',
    );
    await harness.toggleSheet();
    expect(
      find.bySemanticsLabel(RegExp('Ampliar foto de')),
      findsNothing,
    );

    await tester.tap(find.bySemanticsLabel('Voltar ao topo do perfil'));
    await harness.settle();
    expect(find.byType(ProfilePhotoViewer), findsNothing);
    expect(harness.sheet.progress, 0);

    // A faixa da capa à vista acima da folha.
    await harness.toggleSheet();
    await tester.tapAt(const Offset(250, 30));
    await harness.settle();
    expect(find.byType(ProfilePhotoViewer), findsNothing);
    expect(harness.sheet.progress, 0);
  });

  testWidgets('destaque abre no índice tocado', (tester) async {
    final harness = await open(
      tester,
      null,
      highlightPhotoUrls: const ['https://x/d1.jpg', 'https://x/d2.jpg'],
    );
    await harness.toggleSheet();
    await harness.tapInSheet(find.bySemanticsLabel('Abrir foto 2 de 2'));

    final viewer = tester
        .widget<ProfilePhotoViewer>(find.byType(ProfilePhotoViewer));
    expect(viewer.photoUrls, ['https://x/d1.jpg', 'https://x/d2.jpg']);
    expect(viewer.initialIndex, 1);
  });

  testWidgets('capa de esporte não é tocável', (tester) async {
    // Sem capa própria entra a arte do esporte, que é asset local: não há
    // foto do atleta para ampliar.
    await open(tester, 'https://x/a.jpg');

    expect(
      find.bySemanticsLabel(RegExp('Ampliar foto de capa')),
      findsNothing,
    );
  });
}
