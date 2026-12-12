import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:rogue_like/logic/armor.dart';
import 'package:rogue_like/logic/balance.dart';
import 'package:rogue_like/logic/challenges.dart';
import 'package:rogue_like/logic/meta.dart';
import 'package:rogue_like/logic/run.dart';

/// Taps (and leaves shops) until the run is over, without the monster ever
/// getting a turn. Returns the run.
Run tapThrough(Run run) {
  var guard = 0;
  while (!run.isOver) {
    if (run.inShop) {
      run.leaveShop();
    } else {
      run.tap();
    }
    if (++guard > 100000) fail('run never ended');
  }
  return run;
}

/// A hero strong enough to one-shot early challenges.
const strong = MetaBonuses(damageBonus: 200);

ChallengeOutcome finish(
  MetaProgress meta,
  ChallengeDef c, {
  bool won = true,
  double hp = 1,
  double secs = 10,
}) => meta.finishChallenge(
  challenge: c,
  won: won,
  hpShare: hp,
  fightSeconds: secs,
  stageReached: won ? 10 : 4,
  bossesKilled: won ? 1 : 0,
  random: Random(1),
);

void main() {
  final all = ChallengeCatalog.all;

  group('catalog', () {
    test('20 challenges of 10 levels, numbered in order', () {
      expect(all, hasLength(20));
      expect(ChallengeDef.levels, 10);
      for (final (i, c) in all.indexed) {
        expect(c.number, i + 1);
        expect(ChallengeCatalog.byNumber(c.number), c);
      }
      expect(all.map((c) => c.name).toSet(), hasLength(20));
      expect(ChallengeCatalog.maxStars, 60);
    });

    test('challenge 1 plays like the first 10 stages, no twists', () {
      final c = all.first;
      expect(c.stageOffset, 0);
      expect(c.modifiers, isEmpty);
      for (var s = 1; s <= 10; s++) {
        expect(
          c.balance.monsterHpForStage(s),
          Balance.standard.monsterHpForStage(s),
        );
      }
    });

    test('every challenge is clearly harder than the one before', () {
      double threat(Balance b, int level) =>
          b.monsterHpForStage(level) *
          b.monsterDamageForStage(level) /
          b.attackSecondsForStage(level);
      for (var i = 1; i < all.length; i++) {
        // Before modifiers, monsters always get tougher...
        expect(all[i].stageOffset, greaterThan(all[i - 1].stageOffset));
        // ...and gates (every 5th) spike above the challenge before them.
        if (all[i].isGate) {
          for (final level in [1, 9, 10]) {
            expect(
              threat(all[i].balance, level),
              greaterThan(threat(all[i - 1].balance, level) * 1.3),
              reason: 'gate ${i + 1} level $level',
            );
          }
        }
      }
      // Twists and all, every challenge is harder than the one 2 before
      // (gates excepted: their spike can outlast the next one or two).
      for (var i = 2; i < all.length; i++) {
        if (all[i - 2].isGate || all[i - 1].isGate) continue;
        expect(
          threat(all[i].balance, 10),
          greaterThan(threat(all[i - 2].balance, 10)),
          reason: 'challenge ${i + 1}',
        );
      }
      // The last boss is far beyond the first one.
      expect(
        all.last.balance.monsterHpForStage(10),
        greaterThan(all.first.balance.monsterHpForStage(10) * 50),
      );
    });

    test('level 5 is a rest stop and level 10 a boss', () {
      final b = all[1].balance;
      expect(b.isSurpriseStage(5), isTrue);
      expect(b.isBossStage(10), isTrue);
    });

    test('prizes grow modestly and chests get better', () {
      for (var i = 1; i < all.length; i++) {
        final a = all[i - 1], b = all[i];
        expect(b.firstClearShards, greaterThan(a.firstClearShards));
        expect(b.threeStarShards, greaterThan(a.threeStarShards));
        expect(b.firstClearShards, lessThan(a.firstClearShards * 1.5));
        expect(
          b.firstClearChests.first.cost,
          greaterThanOrEqualTo(a.firstClearChests.first.cost),
        );
      }
      expect(all.first.firstClearChests, [ChestCatalog.wooden]);
      expect(all.last.firstClearChests, [
        ChestCatalog.royal,
        ChestCatalog.royal,
      ]);
      for (final c in all) {
        expect(c.firstClearChests, hasLength(c.isGate ? 2 : 1));
      }
    });

    test('every modifier shows up on the road', () {
      expect(ChallengeCatalog.usedModifiers, ChallengeModifier.values.toSet());
    });

    test('modifiers change the rules', () {
      final b = Balance.standard;
      expect(
        ChallengeModifier.swift.apply(b).monsterAttackSeconds,
        lessThan(b.monsterAttackSeconds),
      );
      expect(
        ChallengeModifier.brutal.apply(b).monsterDamageForStage(3),
        greaterThan(b.monsterDamageForStage(3)),
      );
      expect(
        ChallengeModifier.armored.apply(b).monsterHpForStage(3),
        greaterThan(b.monsterHpForStage(3)),
      );
      expect(
        ChallengeModifier.tyrant.apply(b).monsterHpForStage(10),
        closeTo(b.monsterHpForStage(10) * 2, 1),
      );
      expect(
        ChallengeModifier.tyrant.apply(b).monsterHpForStage(9),
        b.monsterHpForStage(9),
      );
      expect(ChallengeModifier.leanPurse.apply(b).goldForStage(1), 5);
      expect(ChallengeModifier.fragile.apply(b).playerBaseHp, 70);
      expect(ChallengeModifier.noRest.apply(b).isSurpriseStage(5), isFalse);
      expect(ChallengeModifier.noRest.apply(b).shopAfterStage(10), isFalse);
      expect(ChallengeModifier.heavyArms.apply(b).autoAttackSeconds, 4.5);
      expect(ChallengeModifier.dullBlades.apply(b).critChance, 0);
      expect(all[6].allowsCompanion, isFalse);
      expect(all[0].allowsCompanion, isTrue);
    });
  });

  group('stars', () {
    test('1 for a win, +1 for half HP, +1 for par time', () {
      expect(ChallengeDef.starsFor(won: false, hpShare: 1, fightSeconds: 1), 0);
      expect(
        ChallengeDef.starsFor(won: true, hpShare: 0.1, fightSeconds: 999),
        1,
      );
      expect(
        ChallengeDef.starsFor(won: true, hpShare: 0.5, fightSeconds: 999),
        2,
      );
      expect(
        ChallengeDef.starsFor(won: true, hpShare: 0.1, fightSeconds: 90),
        2,
      );
      expect(
        ChallengeDef.starsFor(won: true, hpShare: 0.9, fightSeconds: 30),
        3,
      );
    });
  });

  group('challenge run', () {
    test('killing the level 10 boss wins and ends the run', () {
      final c = all.first;
      final run = tapThrough(
        Run(
          balance: c.balance,
          meta: strong,
          finalStage: ChallengeDef.levels,
          random: Random(3),
        ),
      );
      expect(run.won, isTrue);
      expect(run.stage, 10);
      expect(run.bossesKilled, 1);
      expect(run.restStops, 1);
      expect(run.inShop, isFalse);
    });

    test('dying loses', () {
      final run = Run(
        balance: all.last.balance,
        finalStage: ChallengeDef.levels,
        random: Random(3),
      );
      for (var i = 0; i < 1000 && !run.isOver; i++) {
        run.tick(1);
      }
      expect(run.isOver, isTrue);
      expect(run.won, isFalse);
      expect(run.fightSeconds, greaterThan(0));
    });

    test('fight time skips the shop', () {
      final run = Run(
        balance: all.first.balance,
        meta: strong,
        finalStage: 10,
        random: Random(3),
      );
      while (!run.inShop) {
        run.tap();
      }
      final before = run.fightSeconds;
      run.tick(5);
      expect(run.fightSeconds, before);
      run.leaveShop();
      run.tick(0.5);
      expect(run.fightSeconds, before + 0.5);
    });

    test('No Rest: ten fights and no shop', () {
      final c = all[9];
      expect(c.modifiers, contains(ChallengeModifier.noRest));
      var shops = 0;
      final run = Run(
        balance: c.balance,
        meta: const MetaBonuses(damageBonus: 100000),
        finalStage: 10,
        random: Random(3),
      );
      while (!run.isOver) {
        if (run.inShop) {
          shops++;
          run.leaveShop();
        }
        run.tap();
      }
      expect(shops, 0);
      expect(run.kills, 10);
      expect(run.won, isTrue);
    });

    test('the endless run never wins', () {
      final run = Run(meta: strong, random: Random(3));
      for (var i = 0; i < 3000; i++) {
        if (run.inShop) run.leaveShop();
        run.tap();
      }
      expect(run.stage, greaterThan(10));
      expect(run.won, isFalse);
      expect(run.isOver, isFalse);
    });
  });

  group('progress and prizes', () {
    test('only challenge 1 is open at first, each clear opens the next', () {
      final meta = MetaProgress();
      expect(meta.challengeUnlocked(all[0]), isTrue);
      expect(meta.challengeUnlocked(all[1]), isFalse);
      finish(meta, all[0], won: false);
      expect(meta.challengeUnlocked(all[1]), isFalse);
      finish(meta, all[0], hp: 0.1, secs: 500);
      expect(meta.challengeUnlocked(all[1]), isTrue);
      expect(meta.challengeUnlocked(all[2]), isFalse);
    });

    test('first clear pays its chest and Shards once', () {
      final meta = MetaProgress();
      final c = all[0];
      final first = finish(meta, c, hp: 0.1, secs: 500);
      expect(first.stars, 1);
      expect(first.firstClear, isTrue);
      expect(first.prizeShards, c.firstClearShards);
      expect(first.openings.map((o) => o.chest), [ChestCatalog.wooden]);
      expect(meta.armor, isNotEmpty);
      expect(meta.shards, first.totalShards);

      final again = finish(meta, c, hp: 0.1, secs: 500);
      expect(again.firstClear, isFalse);
      expect(again.prizeShards, 0);
      expect(again.openings, isEmpty);
      expect(again.runShards, greaterThan(0));
    });

    test('3 stars pays its Shards once, even if it is the first clear', () {
      final meta = MetaProgress();
      final c = all[0];
      final out = finish(meta, c);
      expect(out.stars, 3);
      expect(out.firstClear, isTrue);
      expect(out.firstThreeStars, isTrue);
      expect(out.prizeShards, c.firstClearShards + c.threeStarShards);
      final again = finish(meta, c);
      expect(again.prizeShards, 0);
      expect(meta.challengeStars(c), 3);
    });

    test('2 stars then 3 stars pays the 3-star prize later', () {
      final meta = MetaProgress();
      final c = all[0];
      expect(finish(meta, c, secs: 500).stars, 2);
      final later = finish(meta, c);
      expect(later.firstClear, isFalse);
      expect(later.prizeShards, c.threeStarShards);
      // A worse run never lowers the best.
      finish(meta, c, hp: 0, secs: 999);
      expect(meta.challengeStars(c), 3);
    });

    test('a loss pays only the small run payout', () {
      final meta = MetaProgress();
      final out = finish(meta, all[0], won: false);
      expect(out.stars, 0);
      expect(out.prizeShards, 0);
      expect(out.openings, isEmpty);
      expect(meta.challengeStars(all[0]), 0);
      expect(meta.bestStage, 0, reason: 'challenges skip the best stage');
    });

    test('star milestones hand out chests when reached', () {
      final meta = MetaProgress();
      for (final c in all.take(3)) {
        finish(meta, c);
      }
      expect(meta.totalStars, 9);
      final out = finish(meta, all[3], hp: 0, secs: 999);
      expect(meta.totalStars, 10);
      expect(out.milestones.map((m) => m.stars), [10]);
      expect(out.openings.map((o) => o.chest), [
        ChestCatalog.iron, // challenge 4's first clear
        ChestCatalog.iron, // the 10-star milestone
      ]);
      expect(ChallengeCatalog.nextMilestone(10)!.stars, 20);
      expect(ChallengeCatalog.nextMilestone(60), isNull);
    });

    test('stars are saved and loaded', () {
      final meta = MetaProgress();
      finish(meta, all[0]);
      finish(meta, all[1], secs: 500);
      final loaded = MetaProgress.fromJson(meta.toJson());
      expect(loaded.challengeStars(all[0]), 3);
      expect(loaded.challengeStars(all[1]), 2);
      expect(loaded.totalStars, 5);
      expect(loaded.challengeUnlocked(all[2]), isTrue);
      // Junk in the save is ignored.
      final junk = MetaProgress.fromJson({
        'challenges': {'0': 3, '99': 3, '2': 7, 'x': 1, '3': 'a'},
      });
      expect(junk.totalStars, 3);
      expect(junk.challengeStars(all[1]), 3);
    });
  });
}
