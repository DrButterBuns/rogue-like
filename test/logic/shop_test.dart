import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:rogue_like/logic/balance.dart';
import 'package:rogue_like/logic/cards.dart';
import 'package:rogue_like/logic/run.dart';
import 'package:rogue_like/logic/shop.dart';

/// No randomness, no bosses: every tap deals 10, every monster has 10 HP and
/// drops 20 gold, and a shop opens after every 2nd stage.
const simple = Balance(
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

    test('offers the configured number of different cards', () {
      for (var seed = 0; seed < 50; seed++) {
        final run = runAtShop(seed: seed);
        final ids = run.shop!.offers.map((o) => o.card.id).toList();
        expect(ids, hasLength(3));
        expect(ids.toSet(), hasLength(3));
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
      final offer = run.shop!.offers.firstWhere((o) => o.price <= 44);
      final index = run.shop!.offers.indexOf(offer);
      expect(run.buy(index), isTrue);
      expect(run.gold, 44 - offer.price);
      expect(offer.sold, isTrue);
      expect(run.cards, [offer.card]);
      // Can't buy the same offer twice.
      expect(run.buy(index), isFalse);
    });

    test('is refused without enough gold', () {
      final run = runAtShop(
        balance: const Balance(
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
      expect(run.cards, isEmpty);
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
      expect(fresh.cards, isEmpty);
    });
  });

  group('rerolling', () {
    test('costs more each time and replaces the offers', () {
      final rich = const Balance(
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

  group('prices and rarity', () {
    test('first shop uses the base price, later shops cost more', () {
      const b = Balance.standard;
      expect(b.cardPrice(30, 1), 30);
      expect(b.cardPrice(30, 2), 32);
      expect(b.cardPrice(85, 5), 105);
    });

    test('offers carry the price for this shop', () {
      final shop = Shop(
        number: 3,
        balance: Balance.standard,
        random: Random(3),
        owned: const [],
      );
      for (final o in shop.offers) {
        expect(o.price, Balance.standard.cardPrice(o.card.rarity.basePrice, 3));
      }
    });

    test('rare cards get more likely deeper in the run', () {
      Shop at(int n) => Shop(
        number: n,
        balance: Balance.standard,
        random: Random(0),
        owned: const [],
      );
      final first = at(1).rarityWeights;
      final later = at(5).rarityWeights;
      expect(later[Rarity.rare]!, greaterThan(first[Rarity.rare]!));
      expect(later[Rarity.common]!, lessThan(first[Rarity.common]!));
      expect(first.values.reduce((a, b) => a + b), closeTo(100, 1e-9));
      expect(at(50).rarityWeights[Rarity.common]!, greaterThan(0));
    });

    test('every shop offers deck cards and basic cards', () {
      for (var seed = 0; seed < 200; seed++) {
        final shop = Shop(
          number: 1,
          balance: Balance.standard,
          random: Random(seed),
          owned: const [],
        );
        expect(shop.offers, hasLength(3));
        expect(shop.offers.every((o) => !o.card.isBasic), isTrue);
        expect(shop.basicOffers, hasLength(2));
        expect(shop.basicOffers.every((o) => o.card.isBasic), isTrue);
      }
    });

    test('the first shop always has a card the player can afford', () {
      // Since 0.11.0 the first shop is at the stage 5 rest stop, after 4
      // kills (about 44 gold), so a basic card is what is always affordable.
      for (var seed = 0; seed < 200; seed++) {
        final run = Run(random: Random(seed));
        while (!run.inShop) {
          run.tap();
        }
        expect(
          run.shop!.offers.any((o) => o.price <= run.gold) ||
              run.basicPrice <= run.gold,
          isTrue,
          reason: 'seed $seed, gold ${run.gold}',
        );
      }
    });

    test('unique cards the player owns are not offered again', () {
      for (var seed = 0; seed < 100; seed++) {
        final shop = Shop(
          number: 1,
          balance: Balance.standard,
          random: Random(seed),
          owned: const [CardCatalog.echoStrike],
        );
        expect(
          shop.offers.map((o) => o.card),
          isNot(contains(CardCatalog.echoStrike)),
        );
      }
    });

    test('a tiny catalog offers what it has', () {
      final shop = Shop(
        number: 1,
        balance: Balance.standard,
        random: Random(0),
        owned: const [],
        catalog: const [CardCatalog.whetstone],
      );
      expect(shop.offers.single.card, CardCatalog.whetstone);
    });
  });
}
