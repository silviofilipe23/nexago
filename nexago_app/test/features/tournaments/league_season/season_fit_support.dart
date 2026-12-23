import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_text_scaler.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/tournaments/domain/league_season/league_season_providers.dart';
import 'package:nexago_app/features/tournaments/domain/league_season/league_season_view.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/league_season/league_season_body.dart';

import 'league_detail_page_support.dart' show settle;
import 'season_stage_fixtures.dart' show viewerOffer;

/// Um aparelho: tamanho e áreas seguras.
typedef SeasonDevice = ({Size size, double top, double bottom});

const SeasonDevice phone390 = (size: Size(390, 844), top: 47, bottom: 34);
const SeasonDevice phone393 = (size: Size(393, 852), top: 59, bottom: 34);
const SeasonDevice phone375 = (size: Size(375, 667), top: 20, bottom: 0);
const SeasonDevice phone360 = (size: Size(360, 640), top: 24, bottom: 0);
const SeasonDevice phone430 = (size: Size(430, 932), top: 59, bottom: 34);
const SeasonDevice tablet = (size: Size(1024, 1366), top: 24, bottom: 20);

/// A tela inteira da liga na página [index], com a escala de letra do app por
/// cima da do sistema ([systemScale]).
Future<void> pumpSeasonScreen(
  WidgetTester tester, {
  required LeagueSeasonView view,
  required SeasonDevice device,
  required int index,
  Brightness brightness = Brightness.dark,
  double systemScale = 1,
  double pixelRatio = 1,
}) async {
  tester.view.devicePixelRatio = pixelRatio;
  tester.view.physicalSize = device.size * pixelRatio;
  addTearDown(tester.view.reset);
  final insets = EdgeInsets.only(top: device.top, bottom: device.bottom);
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: [
        leagueStageOfferProvider.overrideWith(
          (ref, key) => AsyncData(viewerOffer),
        ),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        themeAnimationDuration: Duration.zero,
        theme: brightness == Brightness.dark ? AppTheme.dark : AppTheme.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            padding: insets,
            viewPadding: insets,
            textScaler: TextScaler.linear(systemScale),
            disableAnimations: true,
          ),
          child: AppTextScale(child: child ?? const SizedBox.shrink()),
        ),
        home: Scaffold(
          body: LeagueSeasonBody(view: view, callbacks: _callbacks),
        ),
      ),
    ),
  );
  await settle(tester);
  final pages = tester.widget<PageView>(find.byType(PageView)).controller;
  pages?.jumpToPage(index);
  await settle(tester);
}

final _callbacks = LeagueSeasonBodyCallbacks(
  onBack: () {},
  onShare: () {},
  onStageAction: (_, _) {},
  onOpenTournament: (_) {},
  onOpenPodium: (_) {},
  onOpenTeam: (_) {},
  onOpenProfile: (_) {},
  onOpenOrganizer: (_) {},
);
