import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show ChoiceChip;
import 'package:flutter_test/flutter_test.dart';
import 'package:rogue_like/logic/armor.dart';
import 'package:rogue_like/logic/meta.dart';
import 'package:rogue_like/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'smoke_helpers.dart';

void main() {
  testWidgets('an old save is refunded, a chest is opened, armor applies', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // A 0.6 save with one level of Sharpened Edge (5 Shards).
    SharedPreferences.setMockInitialValues({
      'meta_progress_v1': jsonEncode({
        'shards': 20,
        'bestStage': 7,
        'levels': {'sharpened_edge': 1},
      }),
    });

    await tester.pumpWidget(const RogueLikeApp());
    await tester.pump();
    await tester.pump();
    expect(shardsChip(25), findsOneWidget);
    expect(find.textContaining('You got back 5 Shards'), findsOneWidget);

    // The refund is saved straight away.
    final prefs = await SharedPreferences.getInstance();
    Map<String, dynamic> saved() =>
        jsonDecode(prefs.getString('meta_progress_v1')!);
    expect(saved()['shards'], 25);
    expect(saved().containsKey('levels'), isFalse);

    await tester.tap(find.text('Armory'));
    await tester.pump();
    for (final c in ChestCatalog.all) {
      expect(find.text(c.name), findsOneWidget);
    }
    // The armor shop sells 3 pieces outright (too pricey for 25 Shards
    // unless one is common).
    expect(find.text('Armor shop'), findsOneWidget);
    for (final a in ArmorShop.offersAt(DateTime.now())) {
      expect(find.text(a.name), findsWidgets);
      expect(find.text('Buy ${ArmorShop.priceOf(a)}'), findsWidgets);
    }
    final wooden = ChestCatalog.wooden;
    await tester.tap(find.text('Open ${wooden.cost}'));
    await tester.pump();
    expect(find.text('You opened a ${wooden.name}'), findsOneWidget);
    expect(find.text('New!\nWearing'), findsOneWidget);

    final after = MetaProgress.fromJson(saved());
    expect(after.armor, hasLength(1));
    final piece = after.armor.single;
    expect(after.isEquipped(piece), isTrue);
    expect(after.shards, 25 - wooden.cost);

    // The Inventory shows it worn, with Take off; Wear puts it back on.
    await tester.tap(find.text('Inventory'));
    await tester.pump();
    expect(find.text('Equipped'), findsOneWidget);
    expect(find.text('Energy Potion'), findsOneWidget);
    expect(find.text('None yet'), findsOneWidget);
    expect(find.text('1 / 50 found'), findsOneWidget);
    await tester.ensureVisible(find.text('Take off'));
    await tester.tap(find.text('Take off'));
    await tester.pump();
    expect(MetaProgress.fromJson(saved()).isEquipped(piece), isFalse);
    await tester.tap(find.text('Wear'));
    await tester.pump();
    expect(MetaProgress.fromJson(saved()).isEquipped(piece), isTrue);
    // Filtering by another slot hides it.
    final other = ArmorSlot.values.firstWhere((s) => s != piece.slot);
    await tester.ensureVisible(find.widgetWithText(ChoiceChip, other.label));
    await tester.tap(find.widgetWithText(ChoiceChip, other.label));
    await tester.pump();
    expect(find.text('Take off'), findsNothing);

    // Back to the Play tab to start.
    await tester.tap(find.text('Play'));
    await tester.pump();
    await tester.ensureVisible(find.text('Start run'));
    await tester.tap(find.text('Start run'));
    await tester.pump();
    final game = tester
        .state<RogueLikeAppState>(find.byType(RogueLikeApp))
        .game;
    expect(
      game.run!.playerMaxHp,
      (game.run!.balance.playerBaseHp * (1 + piece.maxHpBonus)).round(),
    );
    expect(
      game.run!.tapDamage,
      closeTo(game.run!.balance.baseTapDamage * (1 + piece.damageBonus), 1e-9),
    );

    // Lose the run: shards are paid out and saved.
    for (var i = 0; i < 200 && !game.run!.isOver; i++) {
      await tester.pump(const Duration(seconds: 1));
      await pressNextStage(tester);
      if (game.run!.inShop) game.leaveShop();
    }
    expect(find.text('Run over'), findsOneWidget);
    expect(MetaProgress.fromJson(saved()).runs, 1);
  });
}

/// The Shards balance in the main menu's top bar.
Finder shardsChip(int shards) => find.descendant(
  of: find.byKey(const Key('shards')),
  matching: find.text('$shards'),
);
