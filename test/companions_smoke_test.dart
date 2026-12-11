import 'dart:convert';

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rogue_like/logic/companions.dart';
import 'package:rogue_like/logic/meta.dart';
import 'package:rogue_like/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('unlock Ember Fox, it is saved, picked and bites in a run', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // An old save from before companions existed.
    SharedPreferences.setMockInitialValues({
      'meta_progress_v1': jsonEncode({
        'shards': 40,
        'bestStage': 7,
        'levels': {'sharpened_edge': 1},
      }),
    });

    await tester.pumpWidget(const RogueLikeApp());
    await tester.pump();
    await tester.pump();
    // The old Sharpened Edge level was refunded: +5.
    expect(find.text('45 Shards'), findsOneWidget);

    await tester.ensureVisible(find.text('Companions'));
    await tester.tap(find.text('Companions'));
    await tester.pump();
    final fox = CompanionCatalog.emberFox;
    await tester.tap(find.text('Unlock ${fox.unlockCost}'));
    await tester.pump();
    expect(find.text('Level 1 / ${fox.maxLevel}'), findsOneWidget);
    expect(find.text('Taking along'), findsOneWidget);
    expect(find.text('${45 - fox.unlockCost} Shards'), findsOneWidget);

    final prefs = await SharedPreferences.getInstance();
    final saved = MetaProgress.fromJson(
      jsonDecode(prefs.getString('meta_progress_v1')!),
    );
    expect(saved.companionLevel(fox), 1);
    expect(saved.activeCompanion, fox);
    expect(saved.shards, 45 - fox.unlockCost);

    await tester.ensureVisible(find.text('Start run'));
    await tester.tap(find.text('Start run'));
    await tester.pump();
    final game = tester
        .state<RogueLikeAppState>(find.byType(RogueLikeApp))
        .game;
    final run = game.run!;
    expect(run.companion?.def, fox);
    final hp = run.monsterHp;
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600));
    expect(run.monsterHp, lessThan(hp));
    expect(run.companionDamage, greaterThan(0));

    // Back on the start of the next session, the pick is still there.
    for (var i = 0; i < 120 && !run.isOver; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
  });
}
