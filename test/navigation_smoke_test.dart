import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rogue_like/game/tapper_game.dart';
import 'package:rogue_like/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'smoke_helpers.dart';

void main() {
  testWidgets('bottom nav switches tabs; pause, resume, give up, go home', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({
      'meta_progress_v1': jsonEncode({'shards': 30, 'bestStage': 4}),
    });

    await tester.pumpWidget(const RogueLikeApp());
    await tester.pump();
    await tester.pump();
    final game = tester
        .state<RogueLikeAppState>(find.byType(RogueLikeApp))
        .game;

    // Opens on Play, with every tab in the bar.
    expect(game.homeTab.value, HomeTab.play);
    expect(find.text('Start run'), findsOneWidget);
    for (final label in [
      'Armory',
      'Items',
      'Deck',
      'Play',
      'Allies',
      'Heroes',
    ]) {
      expect(find.text(label), findsWidgets);
    }
    expect(find.text('Road'), findsNothing);

    await tester.tap(find.text('Heroes'));
    await tester.pump();
    expect(game.homeTab.value, HomeTab.skills);
    expect(find.text('Heroes'), findsNWidgets(2));
    expect(find.text('Start run'), findsNothing);

    // The Road is the second mode on Play; the bar keeps Play selected.
    await tester.tap(find.text('Play').last);
    await tester.pump();
    await tester.tap(find.text('Challenge Road').first);
    await tester.pump();
    await tester.pump();
    expect(game.homeTab.value, HomeTab.road);
    expect(find.text('0 / 60 stars'), findsOneWidget);
    await tester.tap(find.text('Endless'));
    await tester.pump();
    expect(game.homeTab.value, HomeTab.play);

    await tester.tap(find.text('Items'));
    await tester.pump();
    expect(game.homeTab.value, HomeTab.inventory);
    expect(find.text('Equipped'), findsOneWidget);

    // The loadout tile on Play jumps to the Companions tab.
    await tester.tap(find.text('Play').last);
    await tester.pump();
    await tester.ensureVisible(find.text('No companion'));
    await tester.tap(find.text('No companion'));
    await tester.pump();
    expect(game.homeTab.value, HomeTab.companions);

    // Start a run: the menu goes, the pause button comes.
    await tester.tap(find.text('Play').last);
    await tester.pump();
    await tester.ensureVisible(find.text('Start run'));
    await tester.tap(find.text('Start run'));
    await tester.pump();
    // Every run opens with a free upgrade pick (0.27.0).
    expect(game.run!.inShop, isTrue);
    game.autoPick();
    await tester.pump();
    expect(game.overlays.isActive(TapperGame.homeOverlay), isFalse);
    expect(find.byTooltip('Pause'), findsOneWidget);

    await tester.tap(find.byTooltip('Pause'));
    await tester.pump();
    expect(find.text('Paused'), findsOneWidget);
    expect(game.paused, isTrue);

    await tester.tap(find.text('Resume'));
    await tester.pump();
    expect(find.text('Paused'), findsNothing);
    expect(game.paused, isFalse);

    // Giving up pays out like a defeat.
    await tester.tap(find.byTooltip('Pause'));
    await tester.pump();
    await tester.tap(find.text('Give up'));
    await tester.pump();
    expect(find.text('Run over'), findsOneWidget);
    expect(find.byTooltip('Pause'), findsNothing);
    expect(game.meta.runs, 1);

    await waitTapGuard(tester);
    await tester.ensureVisible(find.text('Home'));
    await tester.tap(find.text('Home'));
    await tester.pump();
    expect(find.text('Run over'), findsNothing);
    expect(game.homeTab.value, HomeTab.play);
    expect(game.run, isNull);
    expect(find.text('Start run'), findsOneWidget);
  });
}
