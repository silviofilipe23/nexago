import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/core/auth/app_mobile_role.dart';
import 'package:nexago_app/core/biometric/biometric_app_gate.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/ui/toast/app_toast_controller.dart';
import 'package:nexago_app/features/athlete/domain/athlete_notifications_providers.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile.dart';
import 'package:nexago_app/features/athlete/domain/gamification_models.dart';
import 'package:nexago_app/features/athlete/domain/gamification_providers.dart';
import 'package:nexago_app/features/athlete/domain/sand_rank/sand_rank_providers.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/booking_details/booking_details_team_providers.dart';
import 'package:nexago_app/features/messages/application/messages_providers.dart';

import '../athlete/home_pile/athlete_home_page_test_support.dart';
import '../athlete/home_pile/home_pile_body_test_support.dart';
import '../athlete/home_pile/home_pile_shelf_test_support.dart';
import 'auth_loading_test_support.dart';

/// Só gera imagem, para comparar com o desenho a olho:
///
/// `LOADER_SHOTS=/caminho flutter test <este arquivo>`
void main() {
  final outDir = Platform.environment['LOADER_SHOTS'];

  setUpAll(() async {
    await loadLoadingFonts();
    await initializeDateFormatting('pt_BR');
  });

  Future<void> save(WidgetTester tester, String name) async {
    final layer = tester.binding.rootElement?.renderObject?.debugLayer;
    final size = tester.binding.renderViews.first.size;
    if (layer is! OffsetLayer) return;
    await tester.runAsync(() async {
      final image = await layer.toImage(Offset.zero & size, pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (bytes == null) return;
      await File('$outDir/$name.png').writeAsBytes(bytes.buffer.asUint8List());
    });
  }

  /// Uma foto por instante (ms) de [at], com o nome do arquivo.
  void shots(
    String description,
    Map<int, String> at,
    Future<void> Function(WidgetTester tester) pump, {
    TargetPlatform platform = TargetPlatform.iOS,
  }) {
    testWidgets(description, skip: outDir == null, (tester) async {
      debugDisableShadows = false;
      await pump(tester);
      var now = 0;
      for (final MapEntry(key: time, value: name) in at.entries) {
        await advance(tester, time - now);
        now = time;
        await save(tester, name);
      }
      debugDisableShadows = true;
      AppToastController.instance.dismissAll();
      await tester.pump(const Duration(seconds: 2));
      await unmountLoadingPage(tester);
    }, variant: TargetPlatformVariant.only(platform));
  }

  const stuckInAccess = LoadingScript(account: 350);

  shots(
      'cada passo',
      const {
        0: 'abrindo',
        100: 'abrindo-100',
        300: 'passo-1-conta',
        700: 'passo-2-acesso',
        1200: 'passo-3-perfil',
        1530: 'pronto',
      },
      pumpLoadingPage);

  shots('lento', const {6000: 'lento'}, (tester) async {
    await pumpLoadingPage(tester, scripts: const [stuckInAccess]);
  });

  for (final (name, script) in const [
    ('falhou-conta', LoadingScript(failsAt: 1700)),
    ('falhou-acesso', LoadingScript(account: 350, failsAt: 1700)),
    ('falhou-perfil', LoadingScript(account: 350, access: 800, failsAt: 1700)),
  ]) {
    shots(name, {3000: name}, (tester) async {
      await pumpLoadingPage(tester, scripts: [script]);
    });
  }

  shots('novo', const {500: 'novo', 1530: 'novo-pronto'}, (tester) async {
    await pumpLoadingPage(
      tester,
      accountName: null,
      profile: null,
      destination: () async => AppRoutes.athleteOnboardingWelcome,
    );
  });

  shots('nome longo', const {500: 'nome-longo'}, (tester) async {
    await pumpLoadingPage(
      tester,
      accountName: 'Maximiliano José de Albuquerque Vasconcellos',
      scripts: const [stuckInAccess],
    );
  });

  shots('organizador', const {1530: 'organizador-pronto'}, (tester) async {
    await pumpLoadingPage(
      tester,
      role: AppMobileRole.organizer,
      profile: null,
      destination: () async => AppRoutes.organizerHome,
    );
  });

  shots(
      'claro',
      const {
        700: 'claro-carregando',
        1530: 'claro-pronto',
      },
      (tester) => pumpLoadingPage(tester, mode: ThemeMode.light));

  shots('claro falhou', const {3000: 'claro-falhou'}, (tester) async {
    await pumpLoadingPage(
      tester,
      mode: ThemeMode.light,
      scripts: const [LoadingScript(account: 350, failsAt: 1700)],
    );
  });

  shots(
      'reduzir movimento',
      const {
        500: 'reduzir-carregando',
      },
      (tester) => pumpLoadingPage(tester, reduceMotion: true));

  shots('reduzir movimento falhou', const {3000: 'reduzir-falhou'}, (
    tester,
  ) async {
    await pumpLoadingPage(
      tester,
      reduceMotion: true,
      scripts: const [LoadingScript(account: 350, failsAt: 1700)],
    );
  });

  for (final (name, size) in const [
    ('360x640', Size(360, 640)),
    ('430x932', Size(430, 932)),
    ('deitado', Size(844, 390)),
    ('ipad', Size(1024, 1366)),
  ]) {
    shots(name, {500: '$name-carregando', 3000: '$name-falhou'}, (
      tester,
    ) async {
      await pumpLoadingPage(
        tester,
        size: size,
        safeArea: name == '360x640'
            ? const FakeViewPadding(top: 24)
            : const FakeViewPadding(top: 47, bottom: 34),
        scripts: const [LoadingScript(account: 350, failsAt: 1700)],
      );
    });
  }

  shots('letra grande', const {3000: 'letra-200-falhou'}, (tester) async {
    await pumpLoadingPage(
      tester,
      textScale: 2,
      scripts: const [LoadingScript(account: 350, failsAt: 1700)],
    );
  });

  // Os três passos terminam em 1300; a peça sai em 1540.
  const handoff = {
    1500: 'entrega-0',
    1610: 'entrega-1',
    1660: 'entrega-2',
    1720: 'entrega-3',
    1800: 'entrega-4',
    1880: 'entrega-5',
    2200: 'entrega-destino',
  };

  Future<void> pumpHome(WidgetTester tester, ThemeMode mode) => pumpLoadingPage(
        tester,
        mode: mode,
        home: const HomeTestShell(),
        overrides: [
          ...ShelfScenario().overrides,
          ...homeCommonDay().overrides,
          gamificationSummaryProvider.overrideWith(
            (ref) => Stream.value(
              const GamificationSummary(
                xp: 30,
                level: 1,
                streak: 0,
                totalGames: 0,
                lastGameDate: null,
                updatedAt: null,
              ),
            ),
          ),
          sandRankEnabledProvider.overrideWith((ref) => Stream.value(false)),
          sandRankCosmeticsProvider.overrideWith((ref) => const Stream.empty()),
          athleteUnreadNotificationsCountProvider.overrideWithValue(0),
          unreadMessagesCountProvider.overrideWithValue(0),
          bookingDetailsTeamProvider.overrideWith(
            (ref, id) async => pileTeam(viewer: ('Bia Martins', 'BM')),
          ),
        ],
      );

  shots('entrega na Início', handoff, (tester) async {
    await pumpHome(tester, ThemeMode.dark);
  });

  shots(
      'entrega na Início clara',
      {
        for (final MapEntry(:key, :value) in handoff.entries)
          key: 'claro-$value',
      },
      (tester) => pumpHome(tester, ThemeMode.light));

  shots(
    'entrega na Início no Android',
    {
      for (final MapEntry(:key, :value) in handoff.entries)
        key: 'android-$value',
    },
    (tester) => pumpHome(tester, ThemeMode.dark),
    platform: TargetPlatform.android,
  );

  shots('entrega no cadastro', const {
    1640: 'entrega-cadastro-1',
    1740: 'entrega-cadastro-2',
    1900: 'entrega-cadastro-3',
  }, (tester) async {
    await pumpLoadingPage(
      tester,
      accountName: null,
      profile: null,
      destination: () async => AppRoutes.athleteOnboardingWelcome,
    );
  });

  for (final mode in [ThemeMode.dark, ThemeMode.light]) {
    shots('entrega nas boas-vindas ${mode.name}', {
      for (final at in [1530, 1620, 1700, 1780, 1840, 1900, 2100, 2400, 3400])
        at: 'boas-vindas-${mode.name}-$at',
    }, (tester) async {
      await pumpLoadingPage(
        tester,
        mode: mode,
        safeArea: const FakeViewPadding(top: 59, bottom: 34),
        profile: null,
        realWelcome: true,
        destination: () async => AppRoutes.athleteOnboardingWelcome,
      );
    });
  }

  shots('portão de biometria', const {
    500: 'portao',
  }, (tester) async {
    await pumpLoadingPage(
      tester,
      scripts: const [stuckInAccess],
      profileStream: StreamController<AthleteProfile?>().stream,
      wrap: (app) => BiometricAppGate(child: app),
    );
  });
}
