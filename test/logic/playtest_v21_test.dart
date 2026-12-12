import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:rogue_like/logic/balance.dart';
import 'package:rogue_like/logic/cards.dart';
import 'package:rogue_like/logic/challenges.dart';
import 'package:rogue_like/logic/meta.dart';
import 'package:rogue_like/logic/run.dart';

/// 10 damage a tap, no crits, 1000 HP monsters, no shops.
const plain = Balance(
  autoAttackSeconds: 0,
  surpriseEvery: 0,
  shopEvery: 0,
  baseMonsterHp: 1000,
  hpGrowthPerStage: 1,
  baseTapDamage: 10,
  damageSpread: 0,
  critChance: 0,
  baseMonsterDamage: 10,
  monsterDamageGrowthPerStage: 1,
  enrageAfterSeconds: 0,
  enemyTraits: false,
);

void main() {
  group('abilities can not be chained (0.21.0)', () {
    for (final card in [
      CardCatalog.frostNova,
      CardCatalog.frenzy,
      CardCatalog.aegis,
      CardCatalog.shieldBash,
      CardCatalog.rampage,
    ]) {
      test('${card.name}: no charge while its effect is going', () {
        final run = Run(
          balance: plain.copyWith(baseMonsterHp: 100000),
          random: Random(1),
        )..grantCard(card);
        run.fillAbility();
        expect(run.useAbility(), isNotNull);
        expect(run.abilityEffectActive, isTrue);
        for (var i = 0; i < 50; i++) {
          run.tap();
        }
        expect(run.abilityCharge, 0);
        expect(run.abilityReady, isFalse);
      });
    }

    test('Frost Nova charges again once the monster thaws', () {
      final run = Run(balance: plain, random: Random(1))
        ..grantCard(CardCatalog.frostNova);
      run.fillAbility();
      run.useAbility();
      run.tick(AbilityTuning.frostSeconds + 0.1);
      expect(run.isFrozen, isFalse);
      run.tap();
      expect(run.abilityCharge, 1);
    });

    test('Meteor and Shatter still charge right away', () {
      final run = Run(balance: plain, random: Random(1))
        ..grantCard(CardCatalog.meteor);
      run.fillAbility();
      run.useAbility();
      run.tap();
      expect(run.abilityCharge, 1);
    });
  });

  group('Next stage (0.21.0)', () {
    test('the run waits on a cleared stage until nextStage', () {
      final run = Run(
        balance: plain.copyWith(baseMonsterHp: 10),
        autoAdvance: false,
        random: Random(1),
      );
      final kill = run.tap();
      expect(kill.killed, isTrue);
      expect(run.awaitingNext, isTrue);
      expect(run.stage, 1);
      // Nothing happens while waiting: taps, attacks, time.
      expect(run.tap(), TapResult.ignored);
      expect(run.tick(30).happened, isFalse);
      expect(run.hp, run.playerMaxHp);
      expect(run.nextStage(), isFalse);
      expect(run.awaitingNext, isFalse);
      expect(run.stage, 2);
      expect(run.tap().damage, greaterThan(0));
    });

    test('the shop opens only when Next is pressed', () {
      final run = Run(
        balance: plain.copyWith(baseMonsterHp: 10, shopEvery: 1),
        autoAdvance: false,
        random: Random(1),
      );
      run.tap();
      expect(run.inShop, isFalse);
      expect(run.nextOpensShop, isTrue);
      expect(run.nextStage(), isTrue);
      expect(run.inShop, isTrue);
    });

    test('a challenge is still won on its last kill', () {
      final run = Run(
        balance: plain.copyWith(baseMonsterHp: 10),
        autoAdvance: false,
        finalStage: 1,
        random: Random(1),
      );
      run.tap();
      expect(run.won, isTrue);
      expect(run.isOver, isTrue);
    });
  });

  group('gold (0.21.0)', () {
    test('extra gold from kills is capped at +100%', () {
      final run = Run(balance: plain, random: Random(1));
      for (var i = 0; i < 30; i++) {
        run.grantCard(CardCatalog.luckyCoin);
      }
      run
        ..grantCard(CardCatalog.coinPurse)
        ..grantCard(CardCatalog.greedyGauntlet);
      expect(run.goldBonus, Balance.maxGoldBonus);
      expect(run.goldForKill(1), plain.goldForStage(1) * 2);
    });

    test('Golden Touch pays at most 5 gold per monster', () {
      final run = Run(balance: plain.copyWith(critChance: 1), random: Random(1))
        ..grantCard(CardCatalog.goldenTouch);
      for (var i = 0; i < 20; i++) {
        run.tap();
      }
      expect(run.gold, CardStats.maxCritGoldPerMonster);
    });
  });

  group('Shard cards (0.21.0)', () {
    test('they pay Shards when the run ends', () {
      final run = Run(
        balance: plain.copyWith(baseMonsterHp: 10),
        random: Random(1),
      )..grantCard(CardCatalog.shardPouch);
      for (var i = 0; i < 9; i++) {
        run.tap();
      }
      expect(run.kills, 9);
      expect(run.cardShards, 3);
      expect(run.bonusShards, 3);
    });

    test("Philosopher's Stone: more Shards, less gold", () {
      final run = Run(balance: plain, random: Random(1))
        ..grantCard(CardCatalog.philosophersStone);
      expect(run.goldBonus, closeTo(-0.25, 1e-9));
      expect(run.goldForKill(1), lessThan(plain.goldForStage(1)));
    });

    test('Road runs never offer them or pay them', () {
      final c = ChallengeCatalog.all.first;
      final run = Run(
        balance: c.balance.copyWith(baseMonsterHp: 1, shopEvery: 1),
        finalStage: ChallengeDef.levels,
        random: Random(2),
      )..grantCard(CardCatalog.soulLantern);
      expect(run.cardShards, 0);
      for (var i = 0; i < 5; i++) {
        run.tap();
        expect(run.inShop, isTrue);
        for (var r = 0; r < 20; r++) {
          final shop = run.shop!;
          expect(shop.offers.any((o) => o.card.paysShards), isFalse);
          expect(shop.basicOffers.any((o) => o.card.paysShards), isFalse);
          shop.reroll(run.cards);
        }
        run.leaveShop();
      }
    });
  });

  test('Road replays pay no Shards (0.21.0)', () {
    final meta = MetaProgress();
    final c = ChallengeCatalog.all.first;
    ChallengeOutcome play() => meta.finishChallenge(
      challenge: c,
      won: true,
      hpShare: 1,
      fightSeconds: 60,
      stageReached: ChallengeDef.levels,
      bossesKilled: 3,
      bonusShards: 8,
      random: Random(1),
    );
    final first = play();
    expect(first.prizeShards, c.firstClearShards + c.threeStarShards);
    final before = meta.shards;
    final again = play();
    expect(again.totalShards, 0);
    expect(meta.shards, before);
  });
}
