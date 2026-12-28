import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/athlete/domain/sand_rank/sand_rank_providers.dart';
import 'package:nexago_app/features/athlete/presentation/sand_rank/widgets/sand_rank_avatar_frame.dart';
import 'package:nexago_app/features/athlete/presentation/sand_rank/widgets/sand_rank_emblem.dart';

import 'home_pile/athlete_home_page_test_support.dart';
import 'home_pile/home_pile_shelf_test_support.dart';

void main() {
  setUpAll(setUpShelfTests);

  // O escudo de nível saiu da frente do avatar da Início (pedido do dono).
  for (final sandRank in [true, false]) {
    testWidgets('avatar da Início sem escudo de nível '
        '(Sand Rank ${sandRank ? 'ligado' : 'desligado'})', (tester) async {
      await pumpHomePage(
        tester,
        sources: homeCommonDay(),
        inShell: false,
        overrides: [
          sandRankEnabledProvider.overrideWith((ref) => Stream.value(sandRank)),
        ],
      );

      final avatar = find.byKey(const Key('athlete-home-avatar'));
      expect(avatar, findsOneWidget);
      expect(
        find.byType(SandRankAvatarFrame),
        sandRank ? findsOneWidget : findsNothing,
      );
      expect(find.byType(SandRankEmblem), findsNothing);
      expect(
        find.descendant(of: avatar, matching: find.byType(Text)),
        findsOneWidget,
        reason: 'no avatar só sobram as iniciais, sem o número do nível',
      );
    });
  }
}
