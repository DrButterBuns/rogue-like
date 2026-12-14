import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rogue_like/logic/meta.dart';
import 'package:rogue_like/logic/skills.dart';
import 'package:rogue_like/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('buy a skill with a Skill Point, it is saved and used in a run', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // A save with one Hero Level up (one Skill Point), no skills yet.
    SharedPreferences.setMockInitialValues({
      'meta_progress_v1': jsonEncode({
        'eggs': 1,
        'stagesCleared': SkillPoints.stagesPerLevel,
        'shards': 100,
        'bestStage': 7,
        'runs': 3,
        'armor': <String>[],
        'equipped': <String, String>{},
        'companions': {'ember_fox': 2},
        'activeCompanion': 'ember_fox',
      }),
    });

    await tester.pumpWidget(const RogueLikeApp());
    await tester.pump();
    await tester.pump();
    expect(shardsChip(100), findsOneWidget);

    await tester.tap(find.text('Heroes'));
    await tester.pump();
    expect(find.text('Striker'), findsOneWidget);
    expect(find.text('Stage 10'), findsNothing);

    // Tough Skin is the first Survivor node.
    final toughSkin = find.text(SkillCatalog.toughSkin.name);
    await tester.ensureVisible(toughSkin);
    final buy = find.descendant(
      of: find.ancestor(of: toughSkin, matching: find.byType(Row)).first,
      matching: find.text('${SkillCatalog.toughSkin.cost}'),
    );
    await tester.tap(buy);
    await tester.pump();
    // Points, not Shards.
    expect(shardsChip(100), findsOneWidget);

    final prefs = await SharedPreferences.getInstance();
    final saved = MetaProgress.fromJson(
      jsonDecode(prefs.getString('meta_progress_v1')!),
    );
    expect(saved.skills, [SkillCatalog.toughSkin]);
    expect(saved.companionLevel(saved.activeCompanion!), 2);

    // Back to the Play tab to start.
    await tester.tap(find.text('Play'));
    await tester.pump();
    await tester.ensureVisible(find.text('Start run'));
    await tester.tap(find.text('Start run'));
    await tester.pump();
    final game = tester
        .state<RogueLikeAppState>(find.byType(RogueLikeApp))
        .game;
    expect(game.run!.playerMaxHp, 115);

    for (var i = 0; i < 200 && !game.run!.isOver; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
  });
}

/// The Shards balance in the main menu's top bar.
Finder shardsChip(int shards) => find.descendant(
  of: find.byKey(const Key('shards')),
  matching: find.text('$shards'),
);
