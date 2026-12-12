import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rogue_like/logic/challenges.dart';
import 'package:rogue_like/logic/meta.dart';
import 'package:rogue_like/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('open the road, beat challenge 1, get the prize, go next', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(const RogueLikeApp());
    await tester.pump();
    await tester.pump();
    final game = tester
        .state<RogueLikeAppState>(find.byType(RogueLikeApp))
        .game;

    final roadButton = find.textContaining('Challenge Road  ★');
    await tester.ensureVisible(roadButton);
    await tester.tap(roadButton);
    await tester.pump();
    await tester.pump();
    expect(find.text('0 / 60 stars'), findsOneWidget);
    expect(find.text('1. Old Mill Road'), findsOneWidget);
    expect(find.text('Play'), findsOneWidget);

    await tester.ensureVisible(find.text('Play'));
    await tester.tap(find.text('Play'));
    await tester.pump();
    expect(game.challenge, ChallengeCatalog.all.first);
    expect(game.run!.finalStage, 10);

    // Win fast: tap through every level, skipping the rest stop shop.
    final run = game.run!;
    var guard = 0;
    while (!run.isOver && guard++ < 20000) {
      if (run.inShop) {
        game.leaveShop();
      } else {
        run.tap();
      }
    }
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump();
    expect(run.won, isTrue);
    expect(find.text('Challenge cleared!'), findsOneWidget);
    expect(find.text('You opened a Wooden Chest'), findsOneWidget);
    expect(find.text('First clear prize'), findsOneWidget);

    final prefs = await SharedPreferences.getInstance();
    final saved = MetaProgress.fromJson(
      jsonDecode(prefs.getString('meta_progress_v1')!),
    );
    expect(saved.challengeStars(ChallengeCatalog.all.first), greaterThan(0));
    expect(saved.armor, isNotEmpty);

    await tester.ensureVisible(find.text('Next: Muddy Ford'));
    await tester.tap(find.text('Next: Muddy Ford'));
    await tester.pump();
    expect(game.challenge!.number, 2);
    expect(find.text('Challenge cleared!'), findsNothing);
  });
}
