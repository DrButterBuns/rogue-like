import 'dart:convert';

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rogue_like/logic/meta.dart';
import 'package:rogue_like/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('buy an upgrade with saved shards, it is saved and applies', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({
      'meta_progress_v1': jsonEncode({'shards': 20, 'bestStage': 7}),
    });

    await tester.pumpWidget(const RogueLikeApp());
    await tester.pump();
    await tester.pump();
    expect(find.text('20 Shards'), findsOneWidget);

    await tester.tap(find.text('Upgrades'));
    await tester.pump();
    final edge = UpgradeCatalog.sharpenedEdge;
    await tester.tap(find.text('Buy ${edge.baseCost}').first);
    await tester.pump();
    expect(find.text('Level 1 / ${edge.maxLevel}'), findsOneWidget);
    expect(find.text('${20 - edge.baseCost} Shards'), findsOneWidget);

    // Saved on the device.
    final prefs = await SharedPreferences.getInstance();
    final saved = MetaProgress.fromJson(
      jsonDecode(prefs.getString('meta_progress_v1')!),
    );
    expect(saved.levelOf(edge), 1);
    expect(saved.shards, 20 - edge.baseCost);

    await tester.ensureVisible(find.text('Start run'));
    await tester.tap(find.text('Start run'));
    await tester.pump();
    final game = tester
        .state<RogueLikeAppState>(find.byType(RogueLikeApp))
        .game;
    expect(game.run!.tapDamage, closeTo(5 * 1.05, 1e-9));

    // Lose the run: shards are paid out and saved.
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    expect(find.text('Run over'), findsOneWidget);
    expect(find.text('+1 Shards'), findsOneWidget);
    final after = MetaProgress.fromJson(
      jsonDecode(prefs.getString('meta_progress_v1')!),
    );
    expect(after.shards, 20 - edge.baseCost + 1);
    expect(after.runs, 1);
    expect(after.bestStage, 7);
  });
}
