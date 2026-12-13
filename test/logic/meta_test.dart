import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:rogue_like/logic/armor.dart';
import 'package:rogue_like/logic/balance.dart';
import 'package:rogue_like/logic/heroes.dart';
import 'package:rogue_like/logic/meta.dart';
import 'package:rogue_like/logic/run.dart';

const fixed = Balance(
  tapShare: 1,
  spotlightEvery: 0,
  autoAttackSeconds: 0,
  surpriseEvery: 0,
  baseMonsterHp: 30,
  hpGrowthPerStage: 2,
  bossEvery: 0,
  baseTapDamage: 10,
  damageSpread: 0,
  critChance: 0,
  baseGold: 10,
  goldGrowthPerStage: 1,
);

void main() {
  group('Worlds and checkpoints (0.27.0)', () {
    test('a new save starts World 1 on stage 1', () {
      final meta = MetaProgress();
      expect(meta.checkpoint, 0);
      expect(meta.startStage, 1);
      expect(meta.world, 1);
    });

    test('beating a boss saves a checkpoint and pays its drop once', () {
      final meta = MetaProgress();
      final r = meta.reachCheckpoint(20, Random(1))!;
      expect(meta.checkpoint, 20);
      expect(meta.startStage, 21);
      expect(meta.bestStage, 20);
      expect(r.drop.shards, BossDrop.baseShards[0]);
      expect(meta.shards, r.drop.shards);
      expect(meta.reachCheckpoint(20, Random(1)), isNull);
      expect(meta.reachCheckpoint(19, Random(1)), isNull);
      expect(meta.shards, r.drop.shards);
    });

    test('World 1 bosses drop chests, World 2 bosses drop card packs', () {
      expect(BossDrop.forStage(20).prizeName, isNull);
      expect(BossDrop.forStage(40).chest, ChestCatalog.wooden);
      expect(BossDrop.forStage(60).chest, ChestCatalog.iron);
      expect(BossDrop.forStage(80).chest, ChestCatalog.golden);
      expect(BossDrop.forStage(100).chest, ChestCatalog.royal);
      expect(BossDrop.forStage(140).pack, isNotNull);
      expect(BossDrop.forStage(140).chest, isNull);
      expect(BossDrop.forStage(240).chest, ChestCatalog.wooden);
      expect(
        BossDrop.forStage(120).shards,
        greaterThan(BossDrop.forStage(20).shards),
      );
    });

    test('a chest drop is opened for free', () {
      final meta = MetaProgress()..checkpoint = 20;
      final r = meta.reachCheckpoint(40, Random(3))!;
      expect(r.chest, isNotNull);
      expect(r.chest!.drops, isNotEmpty);
      expect(meta.shards, r.drop.shards + r.chest!.salvage);
    });

    test('dying keeps the checkpoint; best counts stages cleared', () {
      final meta = MetaProgress()..checkpoint = 60;
      meta.finishRun(stageReached: 64);
      expect(meta.checkpoint, 60);
      expect(meta.startStage, 61);
      expect(meta.bestStage, 63);
    });

    test('checkpoints and unlocks are saved', () {
      final meta = MetaProgress();
      meta.reachCheckpoint(20, Random(1));
      final copy = MetaProgress.fromJson(meta.toJson());
      expect(copy.checkpoint, 20);
      expect(copy.heroUnlocked(HeroCatalog.ranger), isTrue);
      expect(copy.heroUnlocked(HeroCatalog.berserker), isFalse);
    });

    test('old saves restart on stage 1 but keep everything else', () {
      final old = MetaProgress(shards: 500)..bestStage = 25;
      final json = old.toJson()
        ..remove('worlds')
        ..remove('checkpoint')
        ..remove('heroUnlocks');
      final meta = MetaProgress.fromJson(json);
      expect(meta.bestStage, 0);
      expect(meta.checkpoint, 0);
      expect(meta.shards, 500);
      // Heroes earned under the old gates (Ranger at 10, Berserker at 20)
      // stay unlocked.
      expect(meta.heroUnlocked(HeroCatalog.ranger), isTrue);
      expect(meta.heroUnlocked(HeroCatalog.berserker), isTrue);
      expect(meta.heroUnlocked(HeroCatalog.beastcaller), isFalse);
    });
  });

  group('armor and chests', () {
    test('ids are unique and every slot has two pieces of every rarity', () {
      final ids = ArmorCatalog.all.map((a) => a.id).toSet();
      expect(ids, hasLength(ArmorCatalog.all.length));
      for (final slot in ArmorSlot.values) {
        for (final r in ArmorRarity.values) {
          expect(
            ArmorCatalog.all.where((a) => a.slot == slot && a.rarity == r),
            hasLength(2),
            reason: '$slot $r',
          );
        }
      }
      for (final a in ArmorCatalog.all) {
        expect(a.effects, isNotEmpty, reason: '$a');
      }
    });

    test('better chests cost more, hold more and reach higher', () {
      final chests = ChestCatalog.all;
      for (var i = 1; i < chests.length; i++) {
        expect(chests[i].cost, greaterThan(chests[i - 1].cost));
        expect(chests[i].items, greaterThan(chests[i - 1].items));
        expect(
          chests[i].bestRarity.index,
          greaterThan(chests[i - 1].bestRarity.index),
        );
      }
      for (final c in chests) {
        final total = c.odds.values.fold(0.0, (a, b) => a + b);
        expect(total, closeTo(1, 1e-9), reason: '$c');
        // Nothing better than common is ever promised.
        expect(c.odds[ArmorRarity.common], greaterThan(0), reason: '$c');
      }
      expect(ChestCatalog.royal.bestRarity, ArmorRarity.legendary);
    });

    test('a chest never drops above its best rarity', () {
      final random = Random(3);
      for (final c in ChestCatalog.all) {
        for (var i = 0; i < 300; i++) {
          for (final a in c.roll(random)) {
            expect(a.rarity.index, lessThanOrEqualTo(c.bestRarity.index));
          }
        }
      }
    });

    test('better chests roll better on average', () {
      double avg(ChestDef c) {
        final random = Random(7);
        var sum = 0;
        for (var i = 0; i < 2000; i++) {
          sum += c.rollRarity(random).index;
        }
        return sum / 2000;
      }

      final avgs = ChestCatalog.all.map(avg).toList();
      for (var i = 1; i < avgs.length; i++) {
        expect(avgs[i], greaterThan(avgs[i - 1]));
      }
    });
  });

  group('MetaProgress', () {
    test('opening a chest spends shards and keeps the armor', () {
      final meta = MetaProgress(shards: 100);
      final opening = meta.openChest(ChestCatalog.iron, Random(1))!;
      expect(opening.drops, hasLength(ChestCatalog.iron.items));
      expect(meta.shards, 100 - ChestCatalog.iron.cost + opening.salvage);
      for (final d in opening.drops) {
        expect(meta.ownsArmor(d.armor), isTrue);
      }
    });

    test('cannot open a chest without enough shards', () {
      final meta = MetaProgress(shards: ChestCatalog.wooden.cost - 1);
      expect(meta.canBuyChest(ChestCatalog.wooden), isFalse);
      expect(meta.openChest(ChestCatalog.wooden, Random(1)), isNull);
      expect(meta.shards, ChestCatalog.wooden.cost - 1);
      expect(meta.armor, isEmpty);
    });

    test('new armor is worn if its slot is empty or it is rarer', () {
      final meta = MetaProgress(shards: 100000);
      final random = Random(5);
      for (var i = 0; i < 60; i++) {
        meta.openChest(ChestCatalog.royal, random);
      }
      // Only the piece actually worn is marked as worn.
      final o = meta.openChest(ChestCatalog.royal, random)!;
      for (final d in o.drops) {
        expect(d.equipped, meta.isEquipped(d.armor));
      }
      for (final slot in ArmorSlot.values) {
        final worn = meta.equippedIn(slot)!;
        for (final a in meta.armor.where((a) => a.slot == slot)) {
          expect(worn.rarity.index, greaterThanOrEqualTo(a.rarity.index));
        }
      }
    });

    test('duplicates are salvaged for shards', () {
      final meta = MetaProgress(shards: 100000);
      final random = Random(9);
      var dupes = 0;
      for (var i = 0; i < 40; i++) {
        final o = meta.openChest(ChestCatalog.wooden, random)!;
        for (final d in o.drops.where((d) => !d.isNew)) {
          dupes++;
          expect(d.salvage, d.armor.rarity.salvageShards);
          expect(d.equipped, isFalse);
        }
      }
      expect(dupes, greaterThan(0));
    });

    test('wear and take off', () {
      final cap = ArmorCatalog.byId('leather_cap')!;
      final helm = ArmorCatalog.byId('iron_helm')!;
      final meta = MetaProgress(armor: [cap, helm]);
      expect(meta.equippedIn(ArmorSlot.helm), isNull);
      meta.equip(cap);
      expect(meta.bonuses.critChanceBonus, closeTo(0.02, 1e-9));
      meta.equip(helm);
      expect(meta.isEquipped(cap), isFalse);
      expect(meta.bonuses.critChanceBonus, closeTo(0.04, 1e-9));
      meta.unequip(ArmorSlot.helm);
      expect(meta.bonuses.critChanceBonus, 0);
    });

    test('cannot wear armor that is not owned', () {
      final meta = MetaProgress();
      meta.equip(ArmorCatalog.byId('titan_fists')!);
      expect(meta.equippedIn(ArmorSlot.gloves), isNull);
    });

    test('finishRun banks the run Shards, counts runs and tracks best', () {
      final meta = MetaProgress();
      expect(meta.finishRun(stageReached: 11, runShards: 22), 22);
      expect(meta.shards, 22);
      expect(meta.bestStage, 10);
      meta.finishRun(stageReached: 4);
      expect(meta.bestStage, 10);
      expect(meta.runs, 2);
    });

    test('Shard Cache Shards are added on top', () {
      final meta = MetaProgress();
      expect(
        meta.finishRun(stageReached: 10, runShards: 22, bonusShards: 8),
        30,
      );
    });

    test('bonuses from every worn piece add up', () {
      final worn = [
        ArmorCatalog.byId('studded_gloves')!, // +20% dmg
        ArmorCatalog.byId('hawkeye_visor')!, // +6% crit, +5% HP
        ArmorCatalog.byId('bramble_plate')!, // +35% HP
        ArmorCatalog.byId('shadowstride_boots')!, // 16% slow, +10% gold
        ArmorCatalog.byId('merchants_ring')!, // kills pay +40% Shards
      ];
      final b = MetaProgress(armor: worn, equipped: worn).bonuses;
      expect(b.damageBonus, closeTo(0.20, 1e-9));
      expect(b.critChanceBonus, closeTo(0.06, 1e-9));
      expect(b.maxHpBonus, closeTo(0.40, 1e-9));
      expect(b.attackSlow, closeTo(0.16, 1e-9));
      expect(b.goldBonus, closeTo(0.50, 1e-9));
      expect(b.startingGold, 0);
    });

    test('survives a JSON round trip', () {
      final meta = MetaProgress(shards: 400, bestStage: 17, runs: 5);
      meta.openChest(ChestCatalog.golden, Random(2));
      final copy = MetaProgress.fromJson(meta.toJson());
      expect(copy.shards, meta.shards);
      expect(copy.bestStage, 17);
      expect(copy.runs, 5);
      expect(copy.armor, meta.armor);
      for (final slot in ArmorSlot.values) {
        expect(copy.equippedIn(slot), meta.equippedIn(slot));
      }
    });

    test('ignores junk in saved data', () {
      final meta = MetaProgress.fromJson({
        'shards': 'lots',
        'levels': {'nonexistent': 3},
        'armor': ['nope', 'chainmail', 7],
        'equipped': {'chest': 'chainmail', 'helm': 'iron_helm', 'x': 'y'},
      });
      expect(meta.shards, 0);
      expect(meta.armor, [ArmorCatalog.byId('chainmail')]);
      expect(meta.equippedIn(ArmorSlot.chest), ArmorCatalog.byId('chainmail'));
      // Not owned, so not worn.
      expect(meta.equippedIn(ArmorSlot.helm), isNull);
    });
  });

  group('Run with armor', () {
    test('damage, crit, attack slow and Shard bonuses apply', () {
      const meta = MetaBonuses(
        damageBonus: 0.5,
        critChanceBonus: 0.1,
        attackSlow: 0.5,
        goldBonus: 0.2,
      );
      final run = Run(balance: fixed, meta: meta, random: Random(1));
      expect(run.tapDamage, 15);
      expect(run.critChance, closeTo(0.1, 1e-9));
      expect(
        run.attackSeconds,
        closeTo(run.balance.monsterAttackSeconds * 1.5, 1e-9),
      );
      expect(run.attackTimer, run.attackSeconds);
      expect(run.dust, 0);
      expect(run.dustEarned, 0);
      expect(run.goldForKill(1), 12);
    });

    test('no armor changes nothing', () {
      final run = Run(balance: fixed);
      expect(run.tapDamage, 10);
      expect(run.dust, 0);
      expect(run.attackSeconds, run.balance.monsterAttackSeconds);
    });

    test('counts bosses killed', () {
      const bossy = Balance(
        tapShare: 1,
        spotlightEvery: 0,
        autoAttackSeconds: 0,
        surpriseEvery: 0,
        baseMonsterHp: 10,
        hpGrowthPerStage: 1,
        bossEvery: 2,
        bossHpMultiplier: 1,
        baseTapDamage: 10,
        damageSpread: 0,
        critChance: 0,
        enemyTraits: false,
      );
      final run = Run(balance: bossy);
      for (var i = 0; i < 4; i++) {
        run.leaveShop(); // every boss opens a pick
        run.tap();
      }
      expect(run.stage, 5);
      expect(run.bossesKilled, 2);
    });
  });
}
