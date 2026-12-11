import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:rogue_like/logic/balance.dart';
import 'package:rogue_like/logic/meta.dart';
import 'package:rogue_like/logic/run.dart';

const fixed = Balance(
  baseMonsterHp: 30,
  hpGrowthPerStage: 2,
  bossEvery: 0,
  baseTapDamage: 10,
  damageSpread: 0,
  critChance: 0,
  baseGold: 10,
  goldGrowthPerStage: 1,
  shopEvery: 0,
);

void main() {
  group('shardsForRun', () {
    test('follows the vault formula', () {
      // floor(10^1.3 / 4) = floor(19.95 / 4) = 4, plus 5 per boss.
      expect(shardsForRun(stageReached: 10, bossesKilled: 0), 4);
      expect(shardsForRun(stageReached: 10, bossesKilled: 1), 9);
      // floor(25^1.3 / 4) = floor(65.66 / 4) = 16, plus 5 x 4 bosses.
      expect(shardsForRun(stageReached: 25, bossesKilled: 4), 36);
    });

    test('a bad run still pays at least 1', () {
      expect(shardsForRun(stageReached: 1, bossesKilled: 0), 1);
      expect(shardsForRun(stageReached: 0, bossesKilled: 0), 1);
    });

    test('going deeper always pays at least as much', () {
      var last = 0;
      for (var s = 1; s <= 60; s++) {
        final n = shardsForRun(stageReached: s, bossesKilled: 0);
        expect(n, greaterThanOrEqualTo(last));
        last = n;
      }
    });
  });

  group('upgrade costs', () {
    test('rise every level', () {
      for (final u in UpgradeCatalog.all) {
        expect(u.costAt(0), u.baseCost);
        for (var l = 1; l < u.maxLevel; l++) {
          expect(
            u.costAt(l),
            greaterThanOrEqualTo(u.costAt(l - 1)),
            reason: '$u level $l',
          );
        }
        if (u.maxLevel > 1) {
          expect(u.costAt(u.maxLevel - 1), greaterThan(u.costAt(0)));
        }
      }
    });

    test('ids are unique', () {
      final ids = UpgradeCatalog.all.map((u) => u.id).toSet();
      expect(ids, hasLength(UpgradeCatalog.all.length));
    });
  });

  group('MetaProgress', () {
    test('buying spends shards and raises the level', () {
      final edge = UpgradeCatalog.sharpenedEdge;
      final meta = MetaProgress(shards: 100);
      expect(meta.buy(edge), isTrue);
      expect(meta.levelOf(edge), 1);
      expect(meta.shards, 100 - edge.costAt(0));
      expect(meta.nextCost(edge), edge.costAt(1));
    });

    test('cannot buy without enough shards', () {
      final edge = UpgradeCatalog.sharpenedEdge;
      final meta = MetaProgress(shards: edge.baseCost - 1);
      expect(meta.canBuy(edge), isFalse);
      expect(meta.buy(edge), isFalse);
      expect(meta.levelOf(edge), 0);
      expect(meta.shards, edge.baseCost - 1);
    });

    test('stops at the max level', () {
      final patience = UpgradeCatalog.patience;
      final meta = MetaProgress(shards: 1000000);
      for (var i = 0; i < patience.maxLevel; i++) {
        expect(meta.buy(patience), isTrue);
      }
      expect(meta.isMaxed(patience), isTrue);
      expect(meta.nextCost(patience), isNull);
      final left = meta.shards;
      expect(meta.buy(patience), isFalse);
      expect(meta.shards, left);
    });

    test('finishRun pays shards, counts runs and tracks best stage', () {
      final meta = MetaProgress();
      expect(meta.finishRun(stageReached: 10, bossesKilled: 1), 9);
      expect(meta.shards, 9);
      expect(meta.bestStage, 10);
      meta.finishRun(stageReached: 4, bossesKilled: 0);
      expect(meta.bestStage, 10);
      expect(meta.runs, 2);
    });

    test('bonuses add up per level', () {
      final meta = MetaProgress(
        levels: {
          'sharpened_edge': 3,
          'lucky_strike': 2,
          'patience': 4,
          'head_start': 2,
          'deep_pockets': 1,
        },
      );
      final b = meta.bonuses;
      expect(b.damageBonus, closeTo(0.15, 1e-9));
      expect(b.critChanceBonus, closeTo(0.02, 1e-9));
      expect(b.attackSlow, closeTo(0.12, 1e-9));
      expect(b.startingGold, 30);
      expect(b.goldBonus, closeTo(0.05, 1e-9));
    });

    test('survives a JSON round trip', () {
      final meta = MetaProgress(shards: 42, bestStage: 17, runs: 5);
      meta.buy(UpgradeCatalog.sharpenedEdge);
      final copy = MetaProgress.fromJson(meta.toJson());
      expect(copy.shards, meta.shards);
      expect(copy.bestStage, 17);
      expect(copy.runs, 5);
      expect(copy.levelOf(UpgradeCatalog.sharpenedEdge), 1);
    });

    test('ignores junk in saved data', () {
      final meta = MetaProgress.fromJson({
        'shards': 'lots',
        'levels': {'nonexistent': 3, 'patience': 999},
      });
      expect(meta.shards, 0);
      expect(
        meta.levelOf(UpgradeCatalog.patience),
        UpgradeCatalog.patience.maxLevel,
      );
    });
  });

  group('Run with upgrades', () {
    test('damage, crit, attack slow and gold bonuses apply', () {
      const meta = MetaBonuses(
        damageBonus: 0.5,
        critChanceBonus: 0.1,
        attackSlow: 0.5,
        startingGold: 30,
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
      expect(run.gold, 30);
      expect(run.goldEarned, 0);
      expect(run.goldForKill(1), 12);
    });

    test('no upgrades changes nothing', () {
      final run = Run(balance: fixed);
      expect(run.tapDamage, 10);
      expect(run.gold, 0);
      expect(run.attackSeconds, run.balance.monsterAttackSeconds);
    });

    test('counts bosses killed', () {
      const bossy = Balance(
        baseMonsterHp: 10,
        hpGrowthPerStage: 1,
        bossEvery: 2,
        bossHpMultiplier: 1,
        baseTapDamage: 10,
        damageSpread: 0,
        critChance: 0,
        shopEvery: 0,
      );
      final run = Run(balance: bossy);
      for (var i = 0; i < 4; i++) {
        run.tap();
      }
      expect(run.stage, 5);
      expect(run.bossesKilled, 2);
    });
  });
}
