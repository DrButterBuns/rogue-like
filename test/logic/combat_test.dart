import 'dart:math';

import 'package:flutter_test/flutter_test.dart';

import 'legacy_cards.dart';

import 'package:rogue_like/logic/armor.dart';
import 'package:rogue_like/logic/balance.dart';
import 'package:rogue_like/logic/cards.dart';
import 'package:rogue_like/logic/deck.dart';
import 'package:rogue_like/logic/meta.dart';
import 'package:rogue_like/logic/run.dart';

import 'helpers.dart';

import 'package:rogue_like/logic/skills.dart';

/// Monsters hit for exactly 10 every 1 second; the hero has 100 HP.
const combat = Balance(
  tapShare: 1,
  spotlightEvery: 0,
  autoAttackSeconds: 0,
  surpriseEvery: 0,
  baseMonsterHp: 30,
  hpGrowthPerStage: 1,
  bossEvery: 0,
  baseTapDamage: 10,
  damageSpread: 0,
  critChance: 0,
  playerBaseHp: 100,
  baseMonsterDamage: 10,
  monsterDamageGrowthPerStage: 1,
  monsterAttackSeconds: 1,
);

/// A run on stage 1 with [cards] taken in its opening pick (0.27.0).
Run shopRun(List<CardDef> cards, {MetaBonuses meta = MetaBonuses.none}) {
  final run = Run(
    balance: const Balance(
      tapShare: 1,
      spotlightEvery: 0,
      autoAttackSeconds: 0,
      surpriseEvery: 0,
      baseMonsterHp: 10,
      hpGrowthPerStage: 1,
      bossEvery: 0,
      baseTapDamage: 10,
      damageSpread: 0,
      critChance: 0,
      baseGold: 1000000,
      goldGrowthPerStage: 1,
      baseMonsterDamage: 20,
      monsterDamageGrowthPerStage: 1,
      monsterAttackSeconds: 1,
      shopHealFraction: 0,
    ),
    meta: meta,
    random: Random(3),
    draft: true,
  );
  for (final card in cards) {
    expect(buyCard(run, card), true);
  }
  run.leaveShop();
  return run;
}

void main() {
  group('Balance', () {
    test('Road monster damage grows 8% a stage, bosses hit harder', () {
      const b = Balance.road;
      expect(b.monsterDamageForStage(1), 6);
      expect(b.monsterDamageForStage(2), closeTo(6 * 1.08, 1e-9));
      expect(b.monsterDamageForStage(9), lessThan(b.monsterDamageForStage(10)));
      expect(
        b.monsterDamageForStage(10),
        closeTo(6 * pow(1.08, 9) * b.bossDamageMultiplier, 1e-9),
      );
      expect(b.bossDamageMultiplier, greaterThan(1));
    });

    test('monster damage grows slower than monster HP', () {
      const b = Balance.standard;
      expect(b.monsterDamageGrowthPerStage, lessThan(b.hpGrowthPerStage));
    });
  });

  group('monster attacks', () {
    test('the hero starts at full HP', () {
      final run = Run(balance: combat);
      expect(run.hp, 100);
      expect(run.playerMaxHp, 100);
    });

    test('the monster attacks on its interval', () {
      final run = Run(balance: combat);
      expect(run.tick(0.9).happened, isFalse);
      expect(run.hp, 100);
      final hit = run.tick(0.2);
      expect(hit.hits, 1);
      expect(hit.damage, 10);
      expect(run.hp, 90);
      expect(run.damageTaken, 10);
    });

    test('a long frame can hold more than one attack', () {
      final run = Run(balance: combat);
      final hit = run.tick(3.5);
      expect(hit.hits, 3);
      expect(run.hp, 70);
    });

    test('HP 0 ends the run as a defeat', () {
      final run = Run(balance: combat);
      run.tick(9.99);
      expect(run.isOver, isFalse);
      expect(run.hp, 10);
      run.tick(0.02);
      expect(run.isOver, isTrue);
      expect(run.hp, 0);
      expect(run.tap(), TapResult.ignored);
    });

    test('standard monsters attack every 3 seconds', () {
      final run = Run();
      expect(run.attackSeconds, 3);
      expect(run.tick(2.9).happened, isFalse);
      expect(run.tick(0.2).hits, 1);
    });

    test('there is no stage timer: an idle hero lasts until HP runs out', () {
      final run = Run(balance: combat);
      run.tick(9.5);
      expect(run.isOver, isFalse);
      expect(run.stage, 1);
    });

    test('killing the monster resets its attack timer', () {
      final run = Run(balance: combat);
      run.tick(0.9);
      run.tap();
      run.tap();
      expect(run.tap().killed, isTrue);
      expect(run.attackTimer, 1);
      expect(run.tick(0.5).happened, isFalse);
    });

    test('no attacks while an upgrade pick is open', () {
      final run = shopRun(const []);
      final r = Run(balance: run.balance, random: Random(1), draft: true);
      expect(r.inShop, isTrue);
      expect(r.tick(10).happened, isFalse);
      expect(r.hp, r.playerMaxHp);
    });

    test('bosses hit harder than the stage before', () {
      const b = Balance(
        tapShare: 1,
        spotlightEvery: 0,
        autoAttackSeconds: 0,
        surpriseEvery: 0,
        baseMonsterHp: 10,
        hpGrowthPerStage: 1,
        bossEvery: 2,
        baseTapDamage: 10,
        damageSpread: 0,
        critChance: 0,
        bossHpMultiplier: 1,
      );
      final run = Run(balance: b);
      final normal = run.monsterDamage;
      run.tap();
      expect(run.isBoss, isTrue);
      expect(run.monsterDamage, greaterThan(normal * 1.4));
    });
  });

  group('rest stop heal', () {
    test('walking through a rest stop heals part of max HP', () {
      final run = Run(
        balance: const Balance(
          tapShare: 1,
          spotlightEvery: 0,
          autoAttackSeconds: 0,
          surpriseEvery: 3,
          surpriseOffset: 0,
          baseMonsterHp: 10,
          hpGrowthPerStage: 1,
          bossEvery: 0,
          baseTapDamage: 10,
          damageSpread: 0,
          critChance: 0,
          baseMonsterDamage: 30,
          monsterDamageGrowthPerStage: 1,
          monsterAttackSeconds: 1,
          shopHealFraction: 0.25,
        ),
      );
      run.tick(1.5); // 100 -> 70
      run.tap();
      run.tick(1.5); // 70 -> 40
      run.tap(); // walks through the rest stop on 3, +25
      expect(run.restStops, 1);
      expect(run.stage, 4);
      // At least the 25% rest heal (its surprise may heal more).
      expect(run.hp, greaterThanOrEqualTo(65));
    });
  });

  group('armor', () {
    MetaProgress wearing(String id) {
      final a = ArmorCatalog.byId(id)!;
      return MetaProgress(armor: [a], equipped: [a]);
    }

    test('Chainmail adds 20% max HP', () {
      final run = Run(balance: combat, meta: wearing('chainmail').bonuses);
      expect(run.playerMaxHp, 120);
      expect(run.hp, 120);
    });

    test('Phoenix Feather revives once at half HP', () {
      final run = Run(
        balance: combat,
        meta: wearing('phoenix_feather').bonuses,
      );
      expect(run.revivesLeft, 1);
      final hit = run.tick(10.01);
      expect(hit.revived, isTrue);
      expect(run.isOver, isFalse);
      expect(run.hp, 50);
      expect(run.revivesLeft, 0);
      run.tick(5.01);
      expect(run.isOver, isTrue);
    });

    test('owned but not worn does nothing', () {
      final p = MetaProgress(armor: [ArmorCatalog.byId('chainmail')!]);
      expect(Run(balance: combat, meta: p.bonuses).playerMaxHp, 100);
    });
  });

  group('defensive cards', () {
    test('Iron Skin: 15% less damage', () {
      expect(shopRun(const []).monsterDamage, 20);
      expect(shopRun(const [CardCatalog.ironSkin]).monsterDamage, 17);
    });

    test('damage reduction is capped', () {
      final run = shopRun(List.filled(11, CardCatalog.ironSkin));
      expect(run.damageReduction, run.balance.maxDamageReduction);
      expect(run.balance.maxDamageReduction, 0.5);
      expect(run.monsterDamage, 10);
    });

    test('Greedy Gauntlet and Iron Skin both apply', () {
      final run = shopRun(const [Legacy.greedyGauntlet, CardCatalog.ironSkin]);
      expect(run.monsterDamage, (20 * 1.15 * 0.85).round());
    });

    test('Vital Charm: +36 max HP, and heals that much', () {
      final run = shopRun(const []);
      run.tick(1.01); // 100 -> 80
      expect(run.hp, 80);
      final charmed = shopRun(const [CardCatalog.vitalCharm]);
      expect(charmed.playerMaxHp, 136);
      expect(charmed.hp, 136);
    });

    test('Troll Blood heals 9% of max HP after a kill', () {
      final run = shopRun(const [CardCatalog.trollBlood]);
      run.tick(1.01); // 100 -> 80
      run.tap(); // kill -> +9
      expect(run.hp, 89);
      expect(run.healed, 9);
    });

    test('Spiked Buckler blocks the first hit and hits back', () {
      final run = shopRun(const [Legacy.buckler]);
      expect(run.blocksLeft, 1);
      final first = run.tick(1.01);
      expect(first.blocked, 1);
      expect(first.hits, 0);
      expect(run.hp, 100);
      // 3x tap damage (30) kills the 10 HP monster.
      expect(first.counterDamage, 30);
      expect(first.counterKilled, isTrue);
      expect(first.gold, greaterThan(0));
      expect(first.shopOpened, isFalse);
      expect(run.stage, 2);
    });

    test('blocks never stack past one per stage', () {
      final run = shopRun(const [
        Legacy.buckler,
      ], meta: const MetaBonuses(skills: SkillBonuses(blocksPerStage: 1)));
      expect(run.blocksPerStage, 1);
      expect(run.blocksLeft, 1);
    });

    test('a hit that lands resets Momentum, a block does not', () {
      final run = Run(balance: combat, random: Random(1));
      expect(run.streak, 0);
      run.tap();
      run.tap();
      run.tap(); // kill
      expect(run.streak, 1);
      run.tick(1.01);
      expect(run.streak, 0);
    });

    test('there are defensive cards and upgrades', () {
      expect(
        CardCatalog.all.where((c) => c.type == CardType.armor).length,
        greaterThanOrEqualTo(2),
      );
      expect(CardCatalog.all.any((c) => c.healOnKill > 0), isTrue);
      expect(
        DeckCatalog.ofType(DeckType.guard).length,
        greaterThanOrEqualTo(8),
      );
      expect(DeckCatalog.collectible.any((c) => c.blocks > 0), isTrue);
    });
  });

  group('saves', () {
    test('a save from 0.3 to 0.6 gets its upgrade Shards back', () {
      final p = MetaProgress.fromJson({
        'shards': 42,
        'bestStage': 11,
        'runs': 6,
        'levels': {'sharpened_edge': 3, 'patience': 2, 'second_wind': 1},
      });
      // Sharpened Edge 5+6+8, Patience 10+14, Second Wind 40.
      expect(p.upgradeRefund, 19 + 24 + 40);
      expect(p.shards, 42 + 83);
      // 0.27.0: old saves restart on stage 1.
      expect(p.bestStage, 0);
      expect(p.armor, isEmpty);
      expect(p.bonuses.revives, 0);
      expect(Run(meta: p.bonuses).hp, 100);
    });

    test('the refund is paid only once', () {
      final p = MetaProgress.fromJson({
        'shards': 5,
        'levels': {'thick_hide': 1},
      });
      expect(p.shards, 10);
      final again = MetaProgress.fromJson(p.toJson());
      expect(again.shards, 10);
      expect(again.upgradeRefund, 0);
    });
  });
}
