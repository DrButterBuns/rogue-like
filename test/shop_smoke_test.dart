import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rogue_like/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('kill 3 monsters, the shop opens, buy a card, fight on', (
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

    // Tap until stage 3 is cleared.
    while (!run.inShop) {
      await tester.tapAt(center);
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pump();
    expect(find.text('Shop'), findsOneWidget);
    expect(run.gold, greaterThan(0));

    // The run is paused while shopping.
    final hp = run.hp;
    final attackTimer = run.attackTimer;
    await tester.pump(const Duration(seconds: 30));
    expect(run.hp, hp);
    expect(run.attackTimer, attackTimer);
    expect(run.isOver, isFalse);

    // Buy the cheapest offer (every shop has a common, and 3 kills pay for one).
    final cheapest = run.shop!.offers.reduce(
      (a, b) => a.price <= b.price ? a : b,
    );
    expect(cheapest.price, lessThanOrEqualTo(run.gold));
    await tester.ensureVisible(find.text('Buy ${cheapest.price}').first);
    await tester.tap(find.text('Buy ${cheapest.price}').first);
    await tester.pump();
    expect(run.cards, hasLength(1));
    expect(find.text('Bought'), findsOneWidget);

    await tester.ensureVisible(find.text('Fight stage 4'));
    await tester.tap(find.text('Fight stage 4'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(find.text('Shop'), findsNothing);
    expect(run.inShop, isFalse);
    await tester.pump(const Duration(seconds: 1));
    expect(run.attackTimer, lessThan(run.attackSeconds));
  });
}
