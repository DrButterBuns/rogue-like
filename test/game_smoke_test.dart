import 'package:flutter_test/flutter_test.dart';
import 'package:rogue_like/game/damage_number.dart';
import 'package:rogue_like/game/tapper_game.dart';
import 'package:rogue_like/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('start a run, tap the monster, run out of time', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const RogueLikeApp());
    await tester.pump();
    expect(find.text('Start run'), findsOneWidget);

    await tester.tap(find.text('Start run'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(find.text('Start run'), findsNothing);

    final game = tester
        .state<RogueLikeAppState>(find.byType(RogueLikeApp))
        .game;
    expect(game.run!.stage, 1);

    // Tap the middle of the screen, where the monster stands.
    final hpBefore = game.run!.monsterHp;
    await tester.tapAt(tester.getCenter(find.byType(RogueLikeApp)));
    await tester.pump(const Duration(milliseconds: 16));
    expect(game.run!.monsterHp, lessThan(hpBefore));
    expect(game.children.whereType<DamageNumber>(), isNotEmpty);

    // Wait out the stage timer.
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    expect(game.run!.isOver, isTrue);
    expect(find.text('Run over'), findsOneWidget);
    expect(find.text('You reached stage 1'), findsOneWidget);
    expect(find.text('Out of time'), findsOneWidget);
    expect(game.run!.damageTaken, greaterThan(0));

    await tester.tap(find.text('Try again'));
    await tester.pump();
    expect(find.text('Run over'), findsNothing);
    expect(game.run!.isOver, isFalse);
    expect(game, isA<TapperGame>());
  });
}
