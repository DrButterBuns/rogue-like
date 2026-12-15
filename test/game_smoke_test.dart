import 'package:flutter_test/flutter_test.dart';
import 'package:rogue_like/game/damage_number.dart';
import 'package:rogue_like/game/tapper_game.dart';
import 'package:rogue_like/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'smoke_helpers.dart';

void main() {
  testWidgets('start a run, tapping the monster does nothing, get defeated', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const RogueLikeApp());
    await tester.pump();
    expect(find.text('Start run'), findsOneWidget);

    await tester.ensureVisible(find.text('Start run'));
    await tester.tap(find.text('Start run'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(find.text('Start run'), findsNothing);

    final game = tester
        .state<RogueLikeAppState>(find.byType(RogueLikeApp))
        .game;
    expect(game.run!.stage, 1);
    // The run opens with a free upgrade pick (0.27.0).
    expect(game.run!.inShop, isTrue);
    game.autoPick();
    await tester.pump();

    // Tap the middle of the screen, where the monster stands: no damage
    // since 0.30.0 (bubbles and cards are what the player taps).
    final hpBefore = game.run!.monsterHp;
    await tester.tapAt(tester.getCenter(find.byType(RogueLikeApp)));
    await tester.pump(const Duration(milliseconds: 16));
    expect(game.run!.monsterHp, hpBefore);
    expect(game.children.whereType<DamageNumber>(), isEmpty);

    // Stand still until the monster wins (100 HP, 6 damage every 3s). The
    // hero's auto attack clears a few stages on its own first.
    for (var i = 0; i < 300 && !game.run!.isOver; i++) {
      await tester.pump(const Duration(seconds: 1));
      await pressNextStage(tester);
      // The build can carry the hero past a boss: skip its pick.
      if (game.run!.inShop) {
        game.leaveShop();
        await tester.pump();
      }
    }
    expect(game.run!.isOver, isTrue);
    expect(find.text('Run over'), findsOneWidget);
    expect(find.textContaining('You reached stage'), findsOneWidget);
    expect(game.run!.autoDamage, greaterThan(0));
    expect(find.text('Run over'), findsOneWidget);
    expect(game.run!.hp, 0);

    await waitTapGuard(tester);
    await tester.ensureVisible(find.text('Try again'));
    await tester.tap(find.text('Try again'));
    await tester.pump();
    expect(find.text('Run over'), findsNothing);
    expect(game.run!.isOver, isFalse);
    expect(game, isA<TapperGame>());
  });
}
