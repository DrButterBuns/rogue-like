import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:rogue_like/logic/balance.dart';
import 'package:rogue_like/logic/companions.dart';
import 'package:rogue_like/logic/meta.dart';
import 'package:rogue_like/logic/run.dart';

/// Always rolls [value] (so crits and finds are predictable).
class _FixedRandom implements Random {
  _FixedRandom(this.value);
  final double value;
  @override
  double nextDouble() => value;
  @override
  int nextInt(int max) => 0;
  @override
  bool nextBool() => false;
}

void main() {
  final fox = CompanionCatalog.emberFox;
  final sprite = CompanionCatalog.mossSprite;
  final owl = CompanionCatalog.shadowOwl;
  final magpie = CompanionCatalog.goldMagpie;

  group('catalog', () {
    test('five companions, four roles, unique ids', () {
      expect(CompanionCatalog.all, hasLength(5));
      expect(CompanionCatalog.all.map((c) => c.role).toSet(), hasLength(4));
      expect(CompanionCatalog.all.map((c) => c.id).toSet(), hasLength(5));
    });

    test('effects grow with level', () {
      expect(fox.statsAt(1).attackShare, closeTo(0.4, 1e-9));
      expect(fox.statsAt(3).attackShare, closeTo(0.6, 1e-9));
      expect(owl.statsAt(1).critChance, closeTo(0.05, 1e-9));
      // Level 10 passes both milestones (x1.2 at 5 and 10, 0.19.0).
      expect(magpie.statsAt(10).goldBonus, closeTo(0.65 * 1.44, 1e-9));
      expect(fox.statsAt(4).attackShare, closeTo(0.7, 1e-9));
      expect(fox.statsAt(5).attackShare, closeTo(0.8 * 1.2, 1e-9));
      expect(CompanionDef.milestoneMultiplier(4), 1);
      expect(CompanionDef.milestoneMultiplier(9), closeTo(1.2, 1e-9));
      // Clamped to max level.
      expect(
        fox.statsAt(99).attackShare,
        fox.statsAt(fox.maxLevel).attackShare,
      );
    });

    test('level-up cost grows', () {
      expect(fox.levelUpCost(1), fox.levelBaseCost);
      expect(fox.levelUpCost(2), greaterThan(fox.levelUpCost(1)));
    });

    test('every description renders at every level', () {
      for (final c in CompanionCatalog.all) {
        for (var l = 1; l <= c.maxLevel; l++) {
          expect(c.describe(l), isNotEmpty);
        }
      }
    });
  });

  group('MetaProgress companions', () {
    test('unlock with shards, picks the first one, then level up', () {
      final meta = MetaProgress(shards: 100);
      expect(meta.companionNextCost(fox), fox.unlockCost);
      expect(meta.buyCompanion(fox), isTrue);
      expect(meta.shards, 100 - fox.unlockCost);
      expect(meta.companionLevel(fox), 1);
      expect(meta.activeCompanion, fox);

      final before = meta.shards;
      expect(meta.buyCompanion(fox), isTrue);
      expect(meta.companionLevel(fox), 2);
      expect(meta.shards, before - fox.levelUpCost(1));

      // A second unlock does not change the pick.
      meta.buyCompanion(owl);
      expect(meta.activeCompanion, fox);
      meta.selectCompanion(owl);
      expect(meta.activeCompanion, owl);
      expect(meta.companionForRun!.level, 1);
    });

    test('cannot buy without shards or past max level', () {
      final meta = MetaProgress(shards: fox.unlockCost - 1);
      expect(meta.buyCompanion(fox), isFalse);
      expect(meta.ownsCompanion(fox), isFalse);

      final maxed = MetaProgress(
        shards: 9999,
        companionLevels: {fox.id: fox.maxLevel},
      );
      expect(maxed.companionNextCost(fox), isNull);
      expect(maxed.buyCompanion(fox), isFalse);
    });

    test('cannot pick a locked companion', () {
      final meta = MetaProgress();
      meta.selectCompanion(fox);
      expect(meta.activeCompanion, isNull);
    });

    test('saves and loads unlocks, levels and the pick', () {
      final meta = MetaProgress(shards: 200);
      meta.buyCompanion(fox);
      meta.buyCompanion(sprite);
      meta.buyCompanion(sprite);
      meta.selectCompanion(sprite);
      final loaded = MetaProgress.fromJson(meta.toJson());
      expect(loaded.companionLevel(fox), 1);
      expect(loaded.companionLevel(sprite), 2);
      expect(loaded.ownsCompanion(owl), isFalse);
      expect(loaded.activeCompanion, sprite);
      expect(loaded.shards, meta.shards);
    });

    test('old saves without companions still load', () {
      final loaded = MetaProgress.fromJson({
        'shards': 12,
        'bestStage': 9,
        'runs': 3,
        'levels': {'sharpened_edge': 2},
      });
      expect(loaded.shards, 12 + 5 + 6);
      expect(loaded.activeCompanion, isNull);
      expect(loaded.lockedCompanions, hasLength(5));
    });

    test('junk companion data is ignored', () {
      final loaded = MetaProgress.fromJson({
        'companions': {'nope': 3, fox.id: 99, owl.id: 0, sprite.id: 'x'},
        'activeCompanion': 'shadow_owl',
      });
      expect(loaded.companionLevel(fox), fox.maxLevel);
      expect(loaded.ownsCompanion(owl), isFalse);
      expect(loaded.ownsCompanion(sprite), isFalse);
      expect(loaded.activeCompanion, isNull);
    });
  });

  group('Run with a companion', () {
    test('Ember Fox bites every second for a share of tap damage', () {
      final run = Run(
        companion: ActiveCompanion(fox, 1),
        random: _FixedRandom(0.5),
      );
      final hp = run.monsterHp;
      run.tick(0.99);
      expect(run.monsterHp, hp);
      run.tick(0.02);
      expect(run.monsterHp, hp - 2); // 40% of 5
      final actions = run.takeCompanionActions();
      expect(actions, hasLength(1));
      expect(actions.single.isHeal, isFalse);
      expect(actions.single.amount, 2);
      expect(run.takeCompanionActions(), isEmpty);
      expect(run.companionDamage, 2);
    });

    test('a companion kill moves to the next stage and pays gold', () {
      final run = Run(
        balance: const Balance(
          tapShare: 1,
          spotlightEvery: 0,
          autoAttackSeconds: 0,
          surpriseEvery: 0,
          baseMonsterHp: 2,
        ),
        companion: ActiveCompanion(fox, 1),
        random: _FixedRandom(0.5),
      );
      run.tick(1.0);
      expect(run.stage, 2);
      expect(run.kills, 1);
      final action = run.takeCompanionActions().single;
      expect(action.killed, isTrue);
      expect(action.gold, greaterThan(0));
      expect(run.dust, action.gold);
    });

    test('a companion boss kill opens a pick, which pauses everything', () {
      final run = Run(
        balance: const Balance(
          tapShare: 1,
          spotlightEvery: 0,
          autoAttackSeconds: 0,
          surpriseEvery: 0,
          baseMonsterHp: 1,
          bossEvery: 1,
          bossHpMultiplier: 1,
        ),
        companion: ActiveCompanion(fox, 1),
        random: _FixedRandom(0.5),
      );
      final attack = run.tick(10);
      expect(run.inShop, isTrue);
      expect(run.stage, 2);
      expect(attack.happened, isFalse);
      expect(run.takeCompanionActions().single.shopOpened, isTrue);
    });

    test('Moss Sprite heals every 4 seconds, never above max', () {
      final run = Run(
        balance: const Balance(
          tapShare: 1,
          spotlightEvery: 0,
          autoAttackSeconds: 0,
          surpriseEvery: 0,
          baseMonsterDamage: 20,
        ),
        companion: ActiveCompanion(sprite, 1),
        random: _FixedRandom(0.5),
      );
      run.tick(3.0); // monster hits for 20
      expect(run.hp, 80);
      run.tick(1.0); // sprite heals 4
      expect(run.hp, 84);
      expect(run.takeCompanionActions().single.isHeal, isTrue);

      final full = Run(
        balance: const Balance(
          tapShare: 1,
          spotlightEvery: 0,
          autoAttackSeconds: 0,
          surpriseEvery: 0,
          monsterAttackSeconds: 100,
        ),
        companion: ActiveCompanion(sprite, 1),
        random: _FixedRandom(0.5),
      );
      full.tick(4.0);
      expect(full.hp, full.playerMaxHp);
      expect(full.takeCompanionActions(), isEmpty);
    });

    test('Shadow Owl adds crit chance and crit damage', () {
      final base = Run(random: _FixedRandom(0.5));
      final run = Run(
        companion: ActiveCompanion(owl, 3),
        random: _FixedRandom(0.5),
      );
      expect(run.critChance, closeTo(base.critChance + 0.07, 1e-9));
      expect(run.critMultiplier, closeTo(base.critMultiplier + 0.35, 1e-9));
    });

    test('Gold Magpie adds gold from kills', () {
      final base = Run(random: _FixedRandom(0.5));
      final run = Run(
        companion: ActiveCompanion(magpie, 1),
        random: _FixedRandom(0.5),
      );
      final g = const Balance(tapShare: 1, spotlightEvery: 0).goldForStage(4);
      expect(base.goldForKill(4), g.round());
      expect(run.goldForKill(4), (g * 1.2).round());
    });

    test('the healer never deals damage', () {
      final run = Run(
        balance: const Balance(autoAttackSeconds: 0, spotlightEvery: 0),
        companion: ActiveCompanion(sprite, 1),
        random: _FixedRandom(0.5),
      );
      final hp = run.monsterHp;
      run.tick(2.5);
      expect(run.monsterHp, hp);
    });

    test('owl and magpie now attack too', () {
      for (final c in [owl, magpie]) {
        final run = Run(
          balance: const Balance(autoAttackSeconds: 0, spotlightEvery: 0),
          companion: ActiveCompanion(c, 1),
          random: _FixedRandom(0.5),
        );
        final hp = run.monsterHp;
        run.tick(3.01);
        expect(run.monsterHp, lessThan(hp), reason: c.id);
      }
    });
  });

  group('boss finds', () {
    Run bossRun(double roll, List<CompanionDef> findable) {
      final run = Run(
        balance: const Balance(
          tapShare: 1,
          spotlightEvery: 0,
          autoAttackSeconds: 0,
          surpriseEvery: 0,
          bossEvery: 1,
          baseMonsterHp: 1,
        ),
        findableCompanions: findable,
        random: _FixedRandom(roll),
      );
      return run;
    }

    test('a lucky boss kill frees a locked companion', () {
      final run = bossRun(0.1, [owl, magpie]);
      final result = run.tap();
      expect(result.killed, isTrue);
      expect(result.companionFound, owl);
      expect(run.companionsFound, [owl]);
      // Each companion is only found once. Every boss opens a pick.
      run.leaveShop();
      run.tap();
      run.leaveShop();
      run.tap();
      expect(run.companionsFound, [owl, magpie]);
      run.leaveShop();
      expect(run.tap().companionFound, isNull);
    });

    test('an unlucky roll finds nothing', () {
      final run = bossRun(0.5, [owl]);
      expect(run.tap().companionFound, isNull);
      expect(run.companionsFound, isEmpty);
    });

    test('found companions unlock for free', () {
      final meta = MetaProgress();
      expect(meta.unlockCompanion(owl), isTrue);
      expect(meta.unlockCompanion(owl), isFalse);
      expect(meta.companionLevel(owl), 1);
      expect(meta.activeCompanion, owl);
      expect(meta.shards, 0);
    });
  });
}
