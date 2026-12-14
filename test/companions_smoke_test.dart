import 'dart:convert';
import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rogue_like/game/tapper_game.dart';
import 'package:rogue_like/logic/companions.dart';
import 'package:rogue_like/logic/meta.dart';
import 'package:rogue_like/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('a hatched Ember Fox is saved, picked and bites in a run', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // A save that already hatched an Ember Fox (0.29.0: eggs only).
    SharedPreferences.setMockInitialValues({
      'meta_progress_v1': jsonEncode({
        'eggs': 1,
        'worlds': 1,
        'shards': 40,
        'companions': {'ember_fox': 1},
      }),
    });

    await tester.pumpWidget(const RogueLikeApp());
    await tester.pump();
    await tester.pump();

    await tester.tap(find.text('Allies'));
    await tester.pump();
    final fox = CompanionCatalog.emberFox;
    expect(find.text('Lv 1 / ${fox.maxLevel}'), findsOneWidget);
    // Not found yet: silhouettes with hidden names.
    expect(find.text('???'), findsNWidgets(CompanionCatalog.all.length - 1));
    await tester.tap(find.text('Take along'));
    await tester.pump();
    expect(find.text('Leading'), findsOneWidget);
    expect(shardsChip(40), findsOneWidget);

    final prefs = await SharedPreferences.getInstance();
    final saved = MetaProgress.fromJson(
      jsonDecode(prefs.getString('meta_progress_v1')!),
    );
    expect(saved.companionLevel(fox), 1);
    expect(saved.activeCompanion, fox);

    // Back to the Play tab to start.
    await tester.tap(find.text('Play'));
    await tester.pump();
    await tester.ensureVisible(find.text('Start run'));
    await tester.tap(find.text('Start run'));
    await tester.pump();
    final game = tester
        .state<RogueLikeAppState>(find.byType(RogueLikeApp))
        .game;
    final run = game.run!;
    expect(run.companion?.def, fox);
    game.autoPick(); // the free pick every run opens with (0.27.0)
    await tester.pump();
    final hp = run.monsterHp;
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600));
    expect(run.monsterHp, lessThan(hp));
    expect(run.companionDamage, greaterThan(0));

    for (var i = 0; i < 120 && !run.isOver; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
  });

  testWidgets('an egg cracks open after 3 taps and the pet joins', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({
      'meta_progress_v1': jsonEncode({
        'eggs': 1,
        'worlds': 1,
        'eggsHatched': 1,
      }),
    });
    await tester.pumpWidget(const RogueLikeApp());
    await tester.pump();
    await tester.pump();
    final game = tester
        .state<RogueLikeAppState>(find.byType(RogueLikeApp))
        .game;
    final hatch = game.meta.hatchEgg(Random(3));
    game.pendingHatches.add(hatch);
    game.overlays.add(TapperGame.eggOverlay);
    await tester.pump();
    expect(find.byKey(const Key('egg')), findsOneWidget);
    expect(find.text(hatch.companion.name), findsNothing);
    for (var i = 0; i < hatch.taps; i++) {
      await tester.tap(find.byKey(const Key('egg')));
      await tester.pump(const Duration(milliseconds: 400));
    }
    await tester.pump(const Duration(seconds: 2));
    expect(find.text(hatch.companion.name), findsOneWidget);
    expect(find.text('NEW'), findsOneWidget);
    await tester.tap(find.text('Take along'));
    await tester.pump();
    expect(game.meta.inParty(hatch.companion), isTrue);
    expect(game.overlays.isActive(TapperGame.eggOverlay), isFalse);
  });
}

/// The Shards balance in the main menu's top bar.
Finder shardsChip(int shards) => find.descendant(
  of: find.byKey(const Key('shards')),
  matching: find.text('$shards'),
);
