import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rogue_like/logic/deck.dart';
import 'package:rogue_like/logic/heroes.dart';
import 'package:rogue_like/logic/meta.dart';
import 'package:rogue_like/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('pick the Ranger, it is saved and starts runs with Volley', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({
      'meta_progress_v1': jsonEncode({
        'shards': 100,
        'bestStage': 12,
        'runs': 3,
        'skills': ['sharp_edge'],
        'engines': 1,
        'eggs': 1,
        'stagesCleared': 24,
      }),
    });

    await tester.pumpWidget(const RogueLikeApp());
    await tester.pump();
    await tester.pump();

    await tester.tap(find.text('Heroes'));
    await tester.pump();
    // The Knight is picked and shows his tree.
    expect(find.text('Striker'), findsOneWidget);
    expect(find.text('Playing'), findsOneWidget);

    // The Berserker is still locked: his tree shows, but he isn't picked.
    await tester.tap(find.text('Berserker'));
    await tester.pump();
    expect(find.text('Fury'), findsOneWidget);
    expect(find.text('Unlocks at stage 100'), findsOneWidget);

    await tester.tap(find.text('Ranger'));
    await tester.pump();
    expect(find.text('Marksman'), findsOneWidget);
    expect(find.text('Striker'), findsNothing);

    final prefs = await SharedPreferences.getInstance();
    final saved = MetaProgress.fromJson(
      jsonDecode(prefs.getString('meta_progress_v1')!),
    );
    expect(saved.hero, HeroCatalog.ranger);
    expect(saved.skills.map((n) => n.id), ['sharp_edge']);

    await tester.tap(find.text('Play'));
    await tester.pump();
    await tester.ensureVisible(find.text('Start run'));
    await tester.tap(find.text('Start run'));
    await tester.pump();
    final game = tester
        .state<RogueLikeAppState>(find.byType(RogueLikeApp))
        .game;
    expect(game.run!.hand.first, DeckCatalog.volley);
    expect(game.run!.playerMaxHp, 90);

    for (var i = 0; i < 200 && !game.run!.isOver; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
  });
}
