import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/auth/auth_providers.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_text_scaler.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/arenas/domain/my_bookings_providers.dart';
import 'package:nexago_app/features/athlete/data/arena_review_service.dart';
import 'package:nexago_app/features/athlete/domain/arena_review.dart';
import 'package:nexago_app/features/athlete/domain/arena_review_providers.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile_providers.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/arena_review/arena_review_widgets.dart';

/// Guarda o que a tela mandou gravar; com [error], o envio falha.
class FakeReviewService implements ArenaReviewService {
  FakeReviewService({this.error});

  final Object? error;
  final calls = <Map<String, Object?>>[];

  @override
  Future<void> submitArenaReview({
    required String arenaId,
    required String bookingId,
    required String userId,
    required int rating,
    String? comment,
    List<String> tags = const [],
    bool? onTime,
  }) async {
    if (error case final error?) throw error;
    calls.add({
      'arenaId': arenaId,
      'bookingId': bookingId,
      'userId': userId,
      'rating': rating,
      'comment': comment,
      'tags': tags,
      'onTime': onTime,
    });
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

const reviewTarget = PendingArenaReview(
  bookingId: 'b1',
  arenaId: 'a1',
  arenaName: 'Arena CFC',
  courtName: 'Quadra 4',
  courtId: 'c4',
  sport: 'beach_tennis',
  dateRaw: '2026-11-10',
  startTime: '19:00',
  endTime: '20:00',
);

const _author = AthleteProfile(
  id: 'uid1',
  name: 'Bia Martins',
  sport: '',
  level: '',
  city: '',
);

GoRouter reviewRouter(Widget review) => GoRouter(
      initialLocation: '/review',
      routes: [
        GoRoute(path: '/review', builder: (_, _) => review),
        GoRoute(
          path: AppRoutes.discover,
          name: AppRouteNames.discover,
          builder: (_, state) =>
              Text('agenda ${state.uri.queryParameters['tab']}'),
        ),
        GoRoute(
          path: AppRoutes.bookingArenaReview,
          name: AppRouteNames.bookingArenaReview,
          builder: (_, state) => Text(
            'review ${state.pathParameters['bookingId']} '
            '${parseArenaReviewRatingQuery(state.uri.queryParameters[arenaReviewRatingQuery])}',
          ),
        ),
        GoRoute(
          path: AppRoutes.arenaSlots,
          name: AppRouteNames.arenaSlots,
          builder: (_, state) => Text(
            'slots ${state.pathParameters['arenaId']} '
            '${state.uri.queryParameters['courtId']} '
            '${state.uri.queryParameters['startTime']} '
            '${state.uri.queryParameters['esporte']}',
          ),
        ),
      ],
    );

/// Teclado simulado: a engine zera a folga de baixo enquanto ele está aberto.
void setReviewKeyboard(WidgetTester tester, double height) {
  tester.view.viewInsets = FakeViewPadding(bottom: height);
  final viewPadding = tester.view.viewPadding;
  tester.view.padding = FakeViewPadding(
    top: viewPadding.top,
    bottom: height > 0 ? 0 : viewPadding.bottom,
  );
}

/// Abre [review] como no aparelho: 390×844, com a escala de texto do app.
Future<ProviderContainer> pumpReview(
  WidgetTester tester, {
  required Widget review,
  FakeReviewService? service,
  List<Override> overrides = const [],
  Size size = const Size(390, 844),
  EdgeInsets safeArea = const EdgeInsets.only(top: 59, bottom: 34),
  double textScale = 1,
  bool still = false,
  Brightness brightness = Brightness.dark,
}) async {
  final insets = FakeViewPadding(top: safeArea.top, bottom: safeArea.bottom);
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = size
    ..padding = insets
    ..viewPadding = insets;
  tester.platformDispatcher
    ..textScaleFactorTestValue = textScale
    ..accessibilityFeaturesTestValue =
        FakeAccessibilityFeatures(disableAnimations: still);
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);

  final container = ProviderContainer(
    overrides: [
      authProvider.overrideWith((ref) => Stream.value(MockUser(uid: 'uid1'))),
      athleteProfileProvider.overrideWith((ref) => Stream.value(_author)),
      arenaReviewServiceProvider
          .overrideWithValue(service ?? FakeReviewService()),
      myBookingsStreamProvider.overrideWith((ref) => Stream.value(const [])),
      ...overrides,
    ],
  );
  addTearDown(container.dispose);
  final router = reviewRouter(review);
  addTearDown(router.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(
        debugShowCheckedModeBanner: false,
        theme: brightness == Brightness.dark ? AppTheme.dark : AppTheme.light,
        routerConfig: router,
        builder: (_, child) => AppTextScale(child: child!),
      ),
    ),
  );
  await settleReview(tester);
  return container;
}

/// Deixa as chegadas terminarem sem esperar o convite da abertura inteiro.
Future<void> settleReview(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 80));
  }
}

Finder reviewStar(int star) => find.byKey(ValueKey('arena-review-star-$star'));

Future<void> tapReviewKey(WidgetTester tester, String key) async {
  await tester.tap(find.byKey(ValueKey(key)));
  await settleReview(tester);
}

Future<void> tapReviewStar(WidgetTester tester, int star) =>
    tapReviewKey(tester, 'arena-review-star-$star');
