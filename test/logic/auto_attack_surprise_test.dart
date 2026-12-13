import 'dart:math';

import 'package:flutter_test/flutter_test.dart';

import 'legacy_cards.dart';

import 'package:rogue_like/logic/armor.dart';
import 'package:rogue_like/logic/balance.dart';
import 'package:rogue_like/logic/cards.dart';
import 'package:rogue_like/logic/companions.dart';
import 'package:rogue_like/logic/meta.dart';
import 'package:rogue_like/logic/run.dart';
import 'package:rogue_like/logic/skills.dart';
import 'package:rogue_like/logic/surprise.dart';

import 'helpers.dart';

/// Taps deal exactly 10, auto attacks every 3s for 2x, monsters have 1000
/// HP and never attack.
const idle = Balance(
  tapShare: 1,
  spotlightEvery: 0,
  autoAttackSeconds: 3,
  baseMonsterHp: 1000,
  hpGrowthPerStage: 1,
  bossEvery: 0,
  surpriseEvery: 0,
  baseTapDamage: 10,
  damageSpread: 0,
  critChance: 0,
  monsterAttackSeconds: 1000,
  shopEvery: 0,
);

void main() {
  group('auto attack', () {
    test('the hero attacks on its own every 3 seconds for 2x tap damage', () {
      final run = Run(balance: idle);
      expect(run.autoAttackSeconds, 3);
      run.tick(2.9);
      expect(run.takeAutoAttacks(), isEmpty);
      run.tick(0.2);
      final hits = run.takeAutoAttacks();
      expect(hits, hasLength(1));
      expect(hits.single.damage, 20);
      expect(run.monsterHp, 980);
      expect(run.autoDamage, 20);
      expect(run.taps, 0);
    });

    test('auto attacks can kill and pay gold', () {
      final run = Run(
        balance: const Balance(
          tapShare: 1,
          spotlightEvery: 0,
          baseMonsterHp: 20,
          hpGrowthPerStage: 1,
          bossEvery: 0,
          surpriseEvery: 0,
          baseTapDamage: 10,
          damageSpread: 0,
          critChance: 0,
          monsterAttackSeconds: 1000,
          shopEvery: 0,
        ),
      );
      run.tick(3.01);
      final hit = run.takeAutoAttacks().single;
      expect(hit.killed, isTrue);
      expect(hit.gold, 10);
      expect(run.stage, 2);
    });

    test('auto attack speed comes from cards, gloves and Sharp Edge', () {
      final gloves = ArmorCatalog.byId('studded_gloves')!;
      final meta = MetaProgress(
        armor: [gloves],
        equipped: [gloves],
        skills: [SkillCatalog.sharpEdge],
      ).bonuses;
      expect(meta.autoAttackSpeed, closeTo(0.08 + 0.15, 1e-9));
      final run = Run(balance: idle, meta: meta);
      expect(run.autoAttackSeconds, closeTo(3 / 1.23, 1e-9));
    });

    test('auto attack speed is capped at four times as fast', () {
      final run = Run(
        balance: idle,
        meta: const MetaBonuses(autoAttackSpeed: 5),
      );
      expect(run.autoAttackSpeed, 3.0);
      expect(run.autoAttackSeconds, 0.75);
    });

    test('Quick Hands speeds up auto attacks', () {
      final s = CardStats.of(const [
        CardCatalog.quickHands,
        CardCatalog.quickHands,
      ]);
      expect(s.autoAttackSpeed, closeTo(0.16, 1e-9));
    });

    test('auto attacks pause in the shop', () {
      final run = Run(
        balance: const Balance(
          tapShare: 1,
          spotlightEvery: 0,
          baseMonsterHp: 10,
          hpGrowthPerStage: 1,
          bossEvery: 0,
          surpriseEvery: 0,
          baseTapDamage: 10,
          damageSpread: 0,
          critChance: 0,
          shopEvery: 1,
        ),
      );
      run.tap();
      expect(run.inShop, isTrue);
      run.tick(30);
      expect(run.takeAutoAttacks(), isEmpty);
      expect(run.autoDamage, 0);
    });
  });

  group('new deck cards', () {
    Run shopping() {
      final run = Run(
        balance: const Balance(
          tapShare: 1,
          spotlightEvery: 0,
          autoAttackSeconds: 3,
          baseMonsterHp: 10,
          hpGrowthPerStage: 1,
          bossEvery: 0,
          surpriseEvery: 0,
          baseTapDamage: 10,
          damageSpread: 0,
          critChance: 0,
          baseGold: 1000000,
          shopEvery: 1,
          monsterAttackSeconds: 1000,
          // Plain monsters, so every tap is one kill whatever the dice.
          enemyTraits: false,
        ),
        random: Random(4),
      );
      run.tap();
      return run;
    }

    test('Twin Strikes: the auto attack hits twice and comes faster', () {
      final run = shopping();
      buyCard(run, Legacy.twinStrikes);
      expect(run.autoAttackHits, 2);
      expect(run.autoAttackSeconds, closeTo(3 / 1.2, 1e-9));
    });

    test('Lucky Streak: every 5th kill pays double gold', () {
      final run = shopping(); // 1 kill so far
      buyCard(run, Legacy.luckyStreak);
      final golds = <int>[];
      for (var i = 0; i < 9; i++) {
        run.leaveShop();
        golds.add(run.tap().gold);
      }
      // Kills 2..10: the 5th and 10th pay double.
      expect(golds[3], 2 * golds[0]);
      expect(golds[8], 2 * golds[0]);
      expect(golds[4], golds[0]);
    });

    test('Pack Tactics: crits call the companion', () {
      final run = Run(
        balance: const Balance(
          tapShare: 1,
          spotlightEvery: 0,
          autoAttackSeconds: 0,
          baseMonsterHp: 10,
          hpGrowthPerStage: 1000,
          bossEvery: 0,
          surpriseEvery: 0,
          baseTapDamage: 10,
          damageSpread: 0,
          critChance: 1,
          baseGold: 1000000,
          shopEvery: 1,
        ),
        companion: ActiveCompanion(CompanionCatalog.emberFox, 1),
        random: Random(4),
      );
      run.tap();
      buyCard(run, Legacy.packTactics);
      run.leaveShop();
      run.takeCompanionActions();
      run.tap(); // a crit
      final actions = run.takeCompanionActions();
      expect(actions, hasLength(1));
      expect(actions.single.isHeal, isFalse);
    });
  });

  group('rest stops', () {
    /// Kills go fast; stage 5 is the first rest stop and opens a shop.
    Run toFirstSurprise(int seed) {
      final run = Run(
        balance: const Balance(
          tapShare: 1,
          spotlightEvery: 0,
          autoAttackSeconds: 0,
          baseMonsterHp: 10,
          hpGrowthPerStage: 1,
          baseTapDamage: 10,
          damageSpread: 0,
          critChance: 0,
        ),
        random: Random(seed),
      );
      while (run.stage <= 5) {
        run.leaveShop();
        run.tap();
      }
      return run;
    }

    test('stage 5 has no monster: clearing 4 walks through it to the shop', () {
      final run = toFirstSurprise(1);
      expect(run.kills, 4);
      expect(run.stage, 6);
      expect(run.stagesCleared, 5);
      expect(run.restStops, 1);
      expect(run.inShop, isTrue);
      expect(run.shop!.restStop, isNotNull);
      expect(run.shop!.restStop!.stage, 5);
      expect(run.shop!.restStop!.rewards, hasLength(1));
      expect(run.surprises, hasLength(1));
    });

    test('no shop after a boss (0.26.0): the hero heals and fights on', () {
      final run = toFirstSurprise(1);
      while (run.stage < 10) {
        run.leaveShop();
        run.tap();
      }
      expect(run.balance.isBossStage(run.stage), isTrue);
      // Let the boss land a hit before it dies.
      run.tick(run.balance.bossAttackSeconds + 0.1);
      final hurt = run.hp;
      expect(hurt, lessThan(run.playerMaxHp));
      while (run.stage == 10) {
        run.tap();
      }
      expect(run.inShop, isFalse);
      expect(run.stage, 11);
      expect(run.hp, greaterThan(hurt));
      // The next shop is the rest stop at 15.
      while (!run.inShop) {
        run.tap();
      }
      expect(run.shop!.restStop!.stage, 15);
      expect(run.surprises, hasLength(2));
    });

    test('the Next button after a boss leads on, with a heal, not a shop', () {
      final run = Run(
        balance: const Balance(
          tapShare: 1,
          spotlightEvery: 0,
          autoAttackSeconds: 0,
          baseMonsterHp: 10,
          hpGrowthPerStage: 1,
          baseTapDamage: 10,
          damageSpread: 0,
          critChance: 0,
        ),
        random: Random(1),
        firstStage: 10,
        autoAdvance: false,
      );
      while (!run.awaitingNext) {
        run.tap();
      }
      expect(run.nextOpensShop, isFalse);
      expect(run.nextHealsAfterBoss, isTrue);
      expect(run.nextStage(), isFalse);
      expect(run.stage, 11);
      // Before the rest stop at 15 the button still goes to the shop.
      while (!(run.awaitingNext && run.stage == 14)) {
        if (run.awaitingNext) run.nextStage();
        run.tap();
      }
      expect(run.nextOpensShop, isTrue);
      expect(run.nextHealsAfterBoss, isFalse);
    });

    test('every kind of surprise shows up, and each one helps', () {
      final seen = <Surprise>{};
      for (var seed = 0; seed < 200; seed++) {
        final base = Run(
          balance: const Balance(
            tapShare: 1,
            spotlightEvery: 0,
            autoAttackSeconds: 0,
            baseMonsterHp: 10,
            hpGrowthPerStage: 1,
            baseTapDamage: 10,
            damageSpread: 0,
            critChance: 0,
          ),
          random: Random(seed),
        );
        final run = toFirstSurprise(seed);
        final s = run.shop!.restStop!.rewards.single;
        seen.add(s.kind);
        switch (s.kind) {
          case Surprise.treasure:
            expect(run.goldEarned, greaterThanOrEqualTo(80));
          case Surprise.smith:
            expect(run.upgrades, hasLength(1));
          case Surprise.tinker:
            expect(run.upgrades, hasLength(SurpriseTuning.tinkerCards));
          case Surprise.spring:
            expect(run.playerMaxHp, 110);
            expect(run.hp, 110);
          case Surprise.warDrum:
            expect(run.tapDamage, closeTo(base.tapDamage * 1.15, 1e-9));
          case Surprise.hasteShrine:
            expect(run.autoAttackSpeed, closeTo(0.25, 1e-9));
          case Surprise.shardCache:
            expect(run.bonusShards, SurpriseTuning.shardCache);
        }
      }
      expect(seen, Surprise.values.toSet());
    });
  });
}
