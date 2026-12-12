import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:rogue_like/logic/armor.dart';
import 'package:rogue_like/logic/challenges.dart';
import 'package:rogue_like/logic/items.dart';
import 'package:rogue_like/logic/meta.dart';

void main() {
  const potion = ItemCatalog.energyPotion;

  test('the Energy Potion is in the catalog and waits for energy', () {
    expect(ItemCatalog.byId('energy_potion'), potion);
    expect(ItemCatalog.byId('nope'), isNull);
    expect(potion.usable, isFalse);
    final meta = MetaProgress()..addItem(potion);
    expect(meta.useItem(potion), isFalse, reason: 'no energy system yet');
    expect(meta.itemCount(potion), 1);
  });

  test('items stack, save and load; junk is ignored', () {
    final meta = MetaProgress()
      ..addItem(potion)
      ..addItem(potion, 2);
    expect(meta.itemCount(potion), 3);
    expect(meta.items, [potion]);
    final loaded = MetaProgress.fromJson(meta.toJson());
    expect(loaded.itemCount(potion), 3);
    final junk = MetaProgress.fromJson({
      'items': {'energy_potion': -2, 'cake': 4},
    });
    expect(junk.items, isEmpty);
    expect(MetaProgress().toJson().containsKey('items'), isFalse);
  });

  test('only Golden and Royal chests can hold a potion, and rarely', () {
    expect(ChestCatalog.wooden.potionChance, 0);
    expect(ChestCatalog.iron.potionChance, 0);
    expect(ChestCatalog.golden.potionChance, inExclusiveRange(0, 0.1));
    expect(
      ChestCatalog.royal.potionChance,
      greaterThan(ChestCatalog.golden.potionChance),
    );
    expect(ChestCatalog.royal.potionChance, lessThanOrEqualTo(0.1));

    final random = Random(7);
    var found = 0;
    final meta = MetaProgress(shards: 1 << 30);
    for (var i = 0; i < 2000; i++) {
      found += meta.openChest(ChestCatalog.royal, random)!.potions;
    }
    expect(meta.itemCount(potion), found);
    expect(found / 2000, closeTo(ChestCatalog.royal.potionChance, 0.03));
    for (var i = 0; i < 200; i++) {
      expect(meta.openChest(ChestCatalog.iron, random)!.potions, 0);
    }
  });

  test('first clear of a gate challenge pays a potion, once', () {
    final meta = MetaProgress();
    final gate = ChallengeCatalog.all[4];
    expect(gate.isGate, isTrue);
    ChallengeOutcome finish() => meta.finishChallenge(
      challenge: gate,
      won: true,
      hpShare: 0.1,
      fightSeconds: 999,
      stageReached: 30,
      bossesKilled: 3,
      random: Random(1),
    );
    final first = finish();
    expect(first.prizePotions, 1);
    expect(meta.itemCount(potion), first.totalPotions);
    final again = finish();
    expect(again.prizePotions, 0);
  });
}
