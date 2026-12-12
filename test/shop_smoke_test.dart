import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rogue_like/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'smoke_helpers.dart';

void main() {
  testWidgets('clear 4 stages, the rest stop shop opens, buy cards, fight on', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    // A phone-sized portrait screen.
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const RogueLikeApp());
    await tester.pump();
    await tester.tap(find.text('Start run'));
    await tester.pump();

    final game = tester
        .state<RogueLikeAppState>(find.byType(RogueLikeApp))
        .game;
    final run = game.run!;
    final center = tester.getCenter(find.byType(RogueLikeApp));

    // Tap until stage 4 is cleared: stage 5 is a rest stop with a shop.
    while (!run.inShop) {
      if (run.awaitingNext) {
        expect(find.text('Stage ${run.stage} cleared!'), findsOneWidget);
        await pressNextStage(tester);
        continue;
      }
      await tester.tapAt(center);
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pump();
    await waitTapGuard(tester);
    expect(find.text('Shop'), findsOneWidget);
    expect(run.gold, greaterThan(0));
    // The rest stop and its surprise are shown at the top of the shop.
    expect(run.kills, 4);
    final rest = run.shop!.restStop!;
    expect(run.surprises, hasLength(1));
    expect(find.text('Stage 5: Rest stop'), findsOneWidget);
    expect(find.text('Surprise: ${rest.rewards.single.title}'), findsOneWidget);
    expect(find.text('Deck cards'), findsOneWidget);
    expect(find.text('Basic cards'), findsOneWidget);

    // The run is paused while shopping.
    final hp = run.hp;
    final attackTimer = run.attackTimer;
    await tester.pump(const Duration(seconds: 30));
    expect(run.hp, hp);
    expect(run.attackTimer, attackTimer);
    expect(run.isOver, isFalse);

    // Buy a basic card: 12 gold, and the next one costs more.
    final basicsBefore = run.basicCards.length;
    final price = run.basicPrice;
    expect(price, lessThanOrEqualTo(run.gold));
    await tester.ensureVisible(find.text('Buy $price').last);
    await tester.tap(find.text('Buy $price').last);
    await tester.pump();
    expect(run.basicCards, hasLength(basicsBefore + 1));
    expect(find.text('Bought'), findsOneWidget);
    expect(run.basicPrice, greaterThan(price));

    await tester.ensureVisible(find.text('Fight stage 6'));
    await tester.tap(find.text('Fight stage 6'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(find.text('Shop'), findsNothing);
    expect(run.inShop, isFalse);
    await tester.pump(const Duration(seconds: 1));
    expect(run.attackTimer, lessThan(run.attackSeconds));
  });
}
