import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile.dart';
import 'package:nexago_app/features/athlete/domain/sand_rank/sand_rank_models.dart';
import 'package:nexago_app/features/athlete/domain/sand_rank/sand_rank_providers.dart';
import 'package:nexago_app/features/athlete/presentation/public_profile/widgets/profile_photo_viewer.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/athlete_profile_avatar.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/private_profile/athlete_profile_hero.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/private_profile/athlete_profile_hero_cover.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/private_profile/athlete_profile_hero_identity.dart';

const _photo = 'https://example.com/foto.jpg';

AthleteProfile _profile({
  String name = 'Marina Duarte',
  String? nickname,
  String city = 'Goiânia',
  String sport = 'Vôlei de praia',
  String? cover,
  String? avatar,
}) => AthleteProfile(
  id: 'u1',
  name: name,
  nickname: nickname,
  sport: sport,
  primarySportFirestoreId: 'VOLEI_PRAIA',
  level: 'Intermediário',
  city: city,
  state: 'GO',
  coverPhotoUrl: cover,
  avatarUrl: avatar,
);

/// Razão de contraste WCAG entre duas cores opacas.
double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

void main() {
  late List<String> calls;
  setUp(() => calls = []);

  Future<void> pumpHero(
    WidgetTester tester, {
    AthleteProfile? profile,
    int xp = 820,
    bool elo = true,
    bool embedded = true,
    bool readOnly = false,
    bool badge = false,
    ThemeData? theme,
    Size size = const Size(390, 844),
    double textScale = 1,
    String? frameId,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sandRankEnabledProvider.overrideWith((ref) => Stream.value(elo)),
          sandRankCosmeticsProvider.overrideWith(
            (ref) => Stream.value(SandRankCosmetics(frameId: frameId)),
          ),
        ],
        child: MaterialApp(
          theme: theme ?? AppTheme.dark,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              padding: const EdgeInsets.only(top: 59),
              textScaler: TextScaler.linear(textScale),
            ),
            child: child ?? const SizedBox.shrink(),
          ),
          home: Scaffold(
            body: SingleChildScrollView(
              child: AthleteProfileHero(
                profile: profile ?? _profile(),
                xp: xp,
                embedded: embedded,
                readOnly: readOnly,
                showSettingsBadge: badge,
                onShare: () => calls.add('share'),
                onEdit: () => calls.add('edit'),
                onBack: () => calls.add('back'),
                onOpenSettings: () => calls.add('settings'),
                onOpenLevels: () => calls.add('levels'),
                onInvite: () => calls.add('invite'),
                onOpenElo: () => calls.add('elo'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  for (final (label, theme) in [
    ('escuro', AppTheme.dark),
    ('claro', AppTheme.light),
  ]) {
    testWidgets('tema $label mostra identidade, elo e XP', (tester) async {
      await pumpHero(tester, theme: theme, badge: true);

      expect(tester.takeException(), isNull);
      expect(find.text('Marina Duarte'), findsOneWidget);
      expect(find.text('Goiânia · GO · Vôlei de praia'), findsOneWidget);
      expect(find.text('COMPETIDOR II'), findsOneWidget);
      expect(
        find.text('820 XP · faltam 180 pra Competidor I', findRichText: true),
        findsOneWidget,
      );
      expect(
        tester
            .widget<AthleteProfileHeroAvatar>(
              find.byType(AthleteProfileHeroAvatar),
            )
            .progress,
        closeTo(0.4, 0.001),
      );
    });
  }

  for (final (label, theme) in [
    ('escuro', AppTheme.dark),
    ('claro', AppTheme.light),
  ]) {
    testWidgets('tema $label: sem foto, iniciais legíveis em disco suave', (
      tester,
    ) async {
      await pumpHero(tester, theme: theme);

      expect(find.byType(AthleteProfileAvatar), findsNothing);
      final initials = find.text('MD');
      expect(initials, findsOneWidget);
      final disc = tester.widget<ColoredBox>(
        find.ancestor(of: initials, matching: find.byType(ColoredBox)).first,
      );
      final ink = tester.widget<Text>(initials).style?.color;
      expect(ink, isNotNull);
      expect(
        _contrast(ink ?? disc.color, disc.color),
        greaterThanOrEqualTo(4.5),
      );
    });
  }

  testWidgets('elo desligado: só o XP, sem chip nem progresso no anel', (
    tester,
  ) async {
    await pumpHero(tester, elo: false, xp: 340);

    expect(find.text('340 XP', findRichText: true), findsOneWidget);
    expect(find.byType(AthleteProfileHeroEloChip), findsNothing);
    expect(
      tester
          .widget<AthleteProfileHeroAvatar>(
            find.byType(AthleteProfileHeroAvatar),
          )
          .progress,
      isNull,
    );
  });

  testWidgets('no topo da trilha não promete próximo elo', (tester) async {
    await pumpHero(tester, xp: 12500);

    expect(find.text('LENDA'), findsOneWidget);
    expect(
      find.text('12.500 XP · Topo da trilha', findRichText: true),
      findsOneWidget,
    );
  });

  testWidgets('cidade vazia mostra só o esporte; esporte vazio tem rótulo', (
    tester,
  ) async {
    await pumpHero(tester, profile: _profile(city: ''));
    expect(find.text('Vôlei de praia'), findsOneWidget);

    await pumpHero(
      tester,
      profile: _profile(city: '', sport: ''),
    );
    expect(find.text('Esporte não informado'), findsOneWidget);
  });

  testWidgets('com apelido, o nome completo vai na linha de baixo', (
    tester,
  ) async {
    await pumpHero(tester, profile: _profile(nickname: 'Mari'));

    expect(find.text('Mari'), findsOneWidget);
    expect(find.text('Marina Duarte'), findsOneWidget);
  });

  testWidgets('botões e ações disparam os callbacks', (tester) async {
    await pumpHero(tester, embedded: false);

    await tester.tap(find.byTooltip('Voltar'));
    await tester.tap(find.byTooltip('Compartilhar perfil'));
    await tester.tap(find.byTooltip('Ajustes'));
    await tester.tap(find.text('Editar'));
    await tester.tap(find.byIcon(Icons.layers_outlined));
    await tester.tap(find.text('Convidar'));
    await tester.tap(find.text('COMPETIDOR II'));
    await tester.tap(find.byType(AthleteProfileHeroXpLine));

    expect(calls, [
      'back',
      'share',
      'settings',
      'edit',
      'levels',
      'invite',
      'elo',
      'elo',
    ]);
  });

  testWidgets('compartilhar fica à esquerda na aba e à direita fora dela', (
    tester,
  ) async {
    await pumpHero(tester);
    expect(find.byTooltip('Voltar'), findsNothing);
    expect(tester.getCenter(find.byTooltip('Compartilhar perfil')).dx, 42);

    await pumpHero(tester, embedded: false);
    final share = tester.getCenter(find.byTooltip('Compartilhar perfil')).dx;
    final settings = tester.getCenter(find.byTooltip('Ajustes')).dx;
    expect(share, greaterThan(195));
    expect(share, lessThan(settings));
  });

  testWidgets('readOnly esconde ações, compartilhar e ajustes', (tester) async {
    await pumpHero(tester, readOnly: true, embedded: false);

    expect(find.byTooltip('Voltar'), findsOneWidget);
    expect(find.byTooltip('Compartilhar perfil'), findsNothing);
    expect(find.byTooltip('Ajustes'), findsNothing);
    for (final label in ['Editar', 'Níveis', 'Convidar']) {
      expect(find.text(label), findsNothing);
    }

    await tester.tap(find.text('COMPETIDOR II'), warnIfMissed: false);
    await tester.tap(
      find.byType(AthleteProfileHeroXpLine),
      warnIfMissed: false,
    );
    expect(calls, isEmpty);
  });

  testWidgets('sem foto, capa e avatar não ampliam', (tester) async {
    await pumpHero(tester);

    expect(find.bySemanticsLabel('Ampliar foto de capa'), findsNothing);
    expect(find.bySemanticsLabel('Ampliar foto de perfil'), findsNothing);
    await tester.tapAt(const Offset(40, 200));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(ProfilePhotoViewer), findsNothing);
  });

  testWidgets('capa com foto amplia, mesmo ao lado do avatar', (tester) async {
    await pumpHero(tester, profile: _profile(cover: _photo));
    expect(find.byType(CachedNetworkImage), findsOneWidget);

    // Ajustes está sobre a foto e fica com o toque dele.
    await tester.tap(find.byTooltip('Ajustes'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(calls, ['settings']);
    expect(find.byType(ProfilePhotoViewer), findsNothing);

    // Altura em que o bloco do avatar já sobrepõe a capa.
    await tester.tapAt(const Offset(40, 260));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(ProfilePhotoViewer), findsOneWidget);
  });

  testWidgets('avatar com foto amplia', (tester) async {
    await pumpHero(tester, profile: _profile(avatar: _photo));
    expect(find.byType(CachedNetworkImage), findsOneWidget);
    expect(find.byType(AthleteProfileAvatar), findsNothing);

    await tester.tap(find.bySemanticsLabel('Ampliar foto de perfil'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(ProfilePhotoViewer), findsOneWidget);
  });

  testWidgets('capa 4:3, avatar 30 pt acima do pé e alvos de 44', (
    tester,
  ) async {
    await pumpHero(tester);

    final cover = tester.getRect(find.byType(AthleteProfileHeroCover));
    expect(cover.top, 0);
    expect(cover.width, 390);
    expect(cover.height, closeTo(292.5, 0.01));
    final avatar = tester.getRect(find.byType(AthleteProfileHeroAvatar));
    expect(avatar.center.dx, 195);
    expect(cover.bottom - avatar.center.dy, closeTo(30, 0.01));

    for (final target in [
      find.byTooltip('Ajustes'),
      find.byType(AthleteProfileHeroEloChip),
      find.byType(AthleteProfileHeroXpLine),
    ]) {
      expect(tester.getSize(target).height, greaterThanOrEqualTo(44));
    }
  });

  testWidgets('no tablet a altura da capa para na largura de leitura', (
    tester,
  ) async {
    await pumpHero(tester, size: const Size(1024, 1366));

    final cover = tester.getSize(find.byType(AthleteProfileHeroCover));
    expect(cover, const Size(1024, 540));
  });

  testWidgets('320 pt com texto a 1,3x não estoura', (tester) async {
    await pumpHero(
      tester,
      size: const Size(320, 640),
      textScale: 1.3,
      embedded: false,
      xp: 12300,
      frameId: 'FRAME_MESTRE_GOLD',
      profile: _profile(
        name: 'Marina Aparecida Duarte de Albuquerque Vasconcelos',
        nickname: 'Marina Albuquerque Vasconcelos Duarte',
        city: 'São José do Vale do Rio Preto',
      ),
    );

    expect(tester.takeException(), isNull);
  });

  testWidgets('nome é cabeçalho e cada ação é um botão só', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpHero(tester);

    expect(
      tester.getSemantics(find.text('Marina Duarte')),
      isSemantics(label: 'Marina Duarte', isHeader: true),
    );
    expect(
      tester.getSemantics(find.text('Editar')),
      isSemantics(label: 'Editar', isButton: true, hasTapAction: true),
    );
    expect(
      tester.getSemantics(find.text('COMPETIDOR II')),
      isSemantics(
        label: 'Elo Competidor II',
        isButton: true,
        hasTapAction: true,
      ),
    );
    handle.dispose();
  });
}
