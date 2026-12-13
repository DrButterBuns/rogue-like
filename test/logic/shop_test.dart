import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:rogue_like/logic/balance.dart';
import 'package:rogue_like/logic/cards.dart';
import 'package:rogue_like/logic/deck.dart';
import 'package:rogue_like/logic/run.dart';

/// No randomness, no bosses: every tap deals 10, every monster has 10 HP and
/// drops 20 gold, and a shop opens after every 2nd stage.
const simple = Balance(
  tapShare: 1,
  spotlightEvery: 0,
  // Plain monsters: these tests count one-tap kills.
  enemyTraits: false,
  autoAttackSeconds: 0,
  surpriseEvery: 0,
  baseMonsterHp: 10,
  hpGrowthPerStage: 1,
  bossEvery: 0,
  baseTapDamage: 10,
  damageSpread: 0,
  critChance: 0,
  baseGold: 20,
  goldGrowthPerStage: 1,
  shopEvery: 2,
);

/// Kills monsters until the shop opens.
Run runAtShop({Balance balance = simple, int seed = 1}) {
  final run = Run(balance: balance, random: Random(seed));
  while (!run.inShop) {
    run.tap();
  }
  return run;
}

void main() {
  group('gold', () {
    test('every kill drops gold', () {
      final run = Run(balance: simple);
      final r = run.tap();
      expect(r.killed, isTrue);
      expect(r.gold, 20);
      expect(run.gold, 20);
      expect(run.goldEarned, 20);
    });

    test('every monster pays the same gold, bosses pay 3x', () {
      const b = Balance.standard;
      expect(b.goldForStage(1), 10);
      expect(b.goldForStage(5), 10);
      expect(b.goldForStage(29), 10);
      expect(b.goldForStage(10), 30);
      expect(b.goldForStage(50), 30);
    });

    test('savings pay 1 per 10 gold carried, up to 10', () {
      const b = Balance.standard;
      expect(b.savingsFor(0), 0);
      expect(b.savingsFor(9), 0);
      expect(b.savingsFor(47), 4);
      expect(b.savingsFor(100), 10);
      expect(b.savingsFor(500), 10);
      expect(b.savingsFor(500, multiplier: 2), 20);
    });

    test('hits that do not kill drop no gold', () {
      final run = Run(
        balance: const Balance(
          tapShare: 1,
          spotlightEvery: 0,
          autoAttackSeconds: 0,
          surpriseEvery: 0,
          baseTapDamage: 1,
          damageSpread: 0,
        ),
      );
      expect(run.tap().gold, 0);
      expect(run.gold, 0);
    });
  });

  group('shop opens', () {
    test('after every Nth stage and pauses the run', () {
      final run = Run(balance: simple);
      expect(run.tap().shopOpened, isFalse);
      final r = run.tap();
      expect(r.shopOpened, isTrue);
      expect(run.inShop, isTrue);
      expect(run.stage, 3);

      // Paused: the monster stops attacking and taps do nothing.
      run.tick(1000);
      expect(run.isOver, isFalse);
      expect(run.hp, run.playerMaxHp);
      expect(run.tap(), same(TapResult.ignored));
      expect(run.monsterHp, 10);
    });

    test('leaving starts the next fight with a fresh attack timer', () {
      final run = runAtShop();
      run.leaveShop();
      expect(run.inShop, isFalse);
      expect(run.attackTimer, run.attackSeconds);
      run.tick(1);
      expect(run.attackTimer, closeTo(run.attackSeconds - 1, 1e-9));
    });

    test('shops can be turned off', () {
      final run = Run(
        balance: const Balance(
          tapShare: 1,
          spotlightEvery: 0,
          autoAttackSeconds: 0,
          surpriseEvery: 0,
          shopEvery: 0,
          baseTapDamage: 1e6,
        ),
      );
      for (var i = 0; i < 20; i++) {
        expect(run.tap().shopOpened, isFalse);
      }
    });

    test('offers the configured number of different upgrades', () {
      for (var seed = 0; seed < 50; seed++) {
        final run = runAtShop(seed: seed);
        final ids = run.shop!.offers.map((o) => o.card.id).toList();
        expect(ids, hasLength(4));
        expect(ids.toSet(), hasLength(4));
        expect(
          run.shop!.offers.every((o) => CardCatalog.basics.contains(o.card)),
          isTrue,
        );
      }
    });
  });

  group('buying', () {
    test('costs gold and gives the card for the rest of the run', () {
      final run = runAtShop();
      // 2 kills x 20, plus 4 savings for carrying 40 into the shop.
      expect(run.lastSavings, 4);
      expect(run.gold, 44);
      expect(run.goldEarned, 44);
      final offer = run.shop!.offers.first;
      expect(run.upgradePrice, 12);
      expect(run.buy(0), isTrue);
      expect(run.gold, 44 - 12);
      expect(offer.sold, isTrue);
      expect(run.upgrades, [offer.card]);
      expect(run.upgradePrice, 14);
      // Can't buy the same offer twice.
      expect(run.buy(0), isFalse);
    });

    test('is refused without enough gold', () {
      final run = runAtShop(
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
          baseGold: 1,
          goldGrowthPerStage: 1,
          shopEvery: 2,
        ),
      );
      expect(run.gold, 2);
      expect(run.buy(0), isFalse);
      expect(run.gold, 2);
      expect(run.upgrades, isEmpty);
    });

    test('is refused when no shop is open', () {
      final run = Run(balance: simple);
      expect(run.buy(0), isFalse);
      expect(run.reroll(), isFalse);
    });

    test('a new run starts with no gold and no cards', () {
      final run = runAtShop();
      run.buy(0);
      final fresh = Run(balance: simple);
      expect(fresh.gold, 0);
      expect(fresh.upgrades, isEmpty);
    });
  });

  group('rerolling', () {
    test('costs more each time and replaces the offers', () {
      final rich = const Balance(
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
        baseGold: 1000,
        goldGrowthPerStage: 1,
        shopEvery: 2,
      );
      final run = runAtShop(balance: rich);
      final start = run.gold;
      expect(run.shop!.rerollCost, 8);
      final before = run.shop!.offers;
      expect(run.reroll(), isTrue);
      expect(run.gold, start - 8);
      expect(run.shop!.offers, isNot(same(before)));
      expect(run.shop!.rerollCost, 12);
      expect(run.reroll(), isTrue);
      expect(run.gold, start - 20);
    });

    test('is refused without enough gold', () {
      final run = runAtShop(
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
          baseGold: 2,
          goldGrowthPerStage: 1,
          shopEvery: 2,
        ),
      );
      expect(run.reroll(), isFalse);
      expect(run.gold, 4);
    });
  });

  group('fits the deck', () {
    test('upgrades for card types in the deck come up more often', () {
      var attack = 0, spell = 0;
      for (var seed = 0; seed < 200; seed++) {
        final run = Run(
          balance: simple,
          deck: const [DeckCatalog.quickJab, DeckCatalog.heavyBlow],
          random: Random(seed),
        );
        while (!run.inShop) {
          run.tap();
        }
        expect(run.shop!.deckTypes, {DeckType.attack});
        for (final o in run.shop!.offers) {
          if (o.card.boostType == DeckType.attack) attack++;
          if (o.card.boostType == DeckType.spell) spell++;
        }
      }
      // 3 attack and 3 spell upgrades exist; attack ones weigh 3x.
      expect(attack, greaterThan(spell * 2));
    });
  });
}
