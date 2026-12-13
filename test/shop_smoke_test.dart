import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rogue_like/logic/shop.dart';
import 'package:rogue_like/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'smoke_helpers.dart';

void main() {
  testWidgets('a run opens with a free upgrade pick, then the fight starts', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    // A phone-sized portrait screen.
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const RogueLikeApp());
    await tester.pump();
    expect(find.text('World 1'), findsOneWidget);
    await tester.tap(find.text('Start run'));
    await tester.pump();

    final game = tester
        .state<RogueLikeAppState>(find.byType(RogueLikeApp))
        .game;
    final run = game.run!;
    expect(run.inShop, isTrue);
    expect(run.shop!.reason, PickReason.worldStart);
    await tester.pump();
    await waitTapGuard(tester);
    expect(find.text('World 1 begins'), findsOneWidget);
    expect(find.text('Take'), findsNWidgets(run.shop!.offers.length));

    // The run is paused while picking.
    final hp = run.hp;
    final attackTimer = run.attackTimer;
    await tester.pump(const Duration(seconds: 30));
    expect(run.hp, hp);
    expect(run.attackTimer, attackTimer);

    await tester.tap(find.text('Take').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(run.upgrades, hasLength(1));
    expect(run.inShop, isFalse);
    expect(find.text('World 1 begins'), findsNothing);
    await tester.pump(const Duration(seconds: 1));
    expect(run.attackTimer, lessThan(run.attackSeconds));
  });
}
