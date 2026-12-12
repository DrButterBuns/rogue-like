import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rogue_like/game/tapper_game.dart';
import 'package:rogue_like/logic/armor.dart';
import 'package:rogue_like/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('inventory fits the longest armor names on a small phone', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // The longest name in each slot, worn.
    final longest = {
      for (final s in ArmorSlot.values)
        s: ArmorCatalog.all
            .where((a) => a.slot == s)
            .reduce((a, b) => a.name.length >= b.name.length ? a : b),
    };
    SharedPreferences.setMockInitialValues({
      'meta_progress_v1': jsonEncode({
        'armor': [for (final a in ArmorCatalog.all) a.id],
        'equipped': {for (final e in longest.entries) e.key.name: e.value.id},
        'items': {'energy_potion': 12},
      }),
    });
    await tester.pumpWidget(const RogueLikeApp());
    await tester.pump();
    await tester.pump();
    final game = tester
        .state<RogueLikeAppState>(find.byType(RogueLikeApp))
        .game;
    game.openTab(HomeTab.inventory);
    await tester.pump();
    expect(find.text('50 / 50 found'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
