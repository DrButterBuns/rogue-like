import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:rogue_like/logic/balance.dart';
import 'package:rogue_like/logic/cards.dart';
import 'package:rogue_like/logic/run.dart';

import 'helpers.dart';

/// Taps deal exactly 10, monsters have 10 HP and pay [gold], shop after
/// every stage.
Balance shopEveryStage({double gold = 1000000, double hpGrowth = 1}) => Balance(
  // Plain monsters: these tests count one-tap kills.
  enemyTraits: false,
  autoAttackSeconds: 0,
  surpriseEvery: 0,
  baseMonsterHp: 10,
  hpGrowthPerStage: hpGrowth,
  bossEvery: 0,
  baseTapDamage: 10,
  damageSpread: 0,
  critChance: 0,
  baseGold: gold,
  shopEvery: 1,
);

void main() {
  group('card slots', () {
    test('buying deck cards stops at 6 until one is sold', () {
      final run = Run(balance: shopEveryStage(), random: Random(2));
      run.tap();
      for (final c in const [
        CardCatalog.coinPurse,
        CardCatalog.piggyBank,
        CardCatalog.luckyStreak,
        CardCatalog.echoStrike,
        CardCatalog.buckler,
        CardCatalog.hoardersBlade,
      ]) {
        expect(buyCard(run, c), isTrue);
      }
      expect(run.slotsFull, isTrue);
      expect(buyCard(run, CardCatalog.vampiricFang), isFalse);
      expect(run.cards, hasLength(6));

      final gold = run.gold;
      final value = run.sellValue(0);
      expect(value, 15); // half of 30
      expect(run.sell(0), isTrue);
      expect(run.gold, gold + value);
      expect(run.cards, hasLength(5));
      expect(buyCard(run, CardCatalog.vampiricFang), isTrue);
    });

    test('basic cards never take a deck slot', () {
      final run = Run(balance: shopEveryStage(), random: Random(2));
      run.tap();
      for (var i = 0; i < 10; i++) {
        expect(buyCard(run, CardCatalog.whetstone), isTrue);
      }
      expect(run.basicCards, hasLength(10));
      expect(run.cards, isEmpty);
      expect(run.slotsFull, isFalse);
      expect(run.tapDamage, closeTo(10 * 1.8, 1e-9));
    });

    test('each basic card costs more than the last', () {
      final run = Run(balance: shopEveryStage(), random: Random(2));
      run.tap();
      final prices = <int>[];
      for (var i = 0; i < 6; i++) {
        prices.add(run.basicPrice);
        final before = run.gold;
        buyCard(run, CardCatalog.keenEye);
        // Rerolls cost gold too, so only check the price was paid.
        expect(run.gold, lessThanOrEqualTo(before - prices.last));
      }
      expect(prices, [12, 15, 19, 23, 29, 37]);
    });

    test('a deck card can only be owned once', () {
      final run = Run(balance: shopEveryStage(), random: Random(2));
      run.tap();
      buyCard(run, CardCatalog.momentum);
      for (var i = 0; i < 50; i++) {
        run.reroll();
        expect(
          run.shop!.offers.any((o) => o.card == CardCatalog.momentum),
          isFalse,
        );
      }
    });

    test('selling only works in the shop', () {
      final run = Run(balance: shopEveryStage(), random: Random(2));
      run.tap();
      buyCard(run, CardCatalog.coinPurse);
      run.leaveShop();
      expect(run.sell(0), isFalse);
      expect(run.cards, hasLength(1));
    });

    test('selling Glass Cannon gives back max HP, not HP', () {
      final run = Run(balance: shopEveryStage(), random: Random(2));
      run.tap();
      buyCard(run, CardCatalog.glassCannon);
      expect(run.playerMaxHp, 60);
      expect(run.hp, 60);
      run.sell(0);
      expect(run.playerMaxHp, 100);
      expect(run.hp, 60);
    });
  });

  group('combo cards', () {
    test('Hoarder\'s Blade: +3% damage per 10 gold, max +45%', () {
      final rich = Run(balance: shopEveryStage(), random: Random(2));
      rich.tap();
      buyCard(rich, CardCatalog.hoardersBlade);
      expect(rich.comboDamageBonus, closeTo(0.45, 1e-9));

      // Every deck card on offer, so no rerolls are needed.
      final poor = Run(
        balance: Balance(
          autoAttackSeconds: 0,
          surpriseEvery: 0,
          baseMonsterHp: 10,
          bossEvery: 0,
          baseTapDamage: 10,
          damageSpread: 0,
          critChance: 0,
          baseGold: 100,
          shopEvery: 1,
          shopOfferCount: CardCatalog.deck.length,
        ),
        random: Random(2),
      );
      poor.tap();
      expect(buyCard(poor, CardCatalog.hoardersBlade), isTrue);
      expect(poor.gold, lessThan(60));
      expect(poor.comboDamageBonus, closeTo(0.03 * (poor.gold ~/ 10), 1e-9));
    });

    test('Collector\'s Charm: +5% per different card, dupes count once', () {
      final run = Run(balance: shopEveryStage(), random: Random(2));
      run.tap();
      buyCard(run, CardCatalog.collectorsCharm);
      buyCard(run, CardCatalog.whetstone);
      buyCard(run, CardCatalog.whetstone);
      expect(run.stats.cardKinds, 2);
      expect(run.comboDamageBonus, closeTo(0.10, 1e-9));
    });

    test('Momentum grows with kills and caps at +60%', () {
      final run = Run(balance: shopEveryStage(), random: Random(2));
      run.tap();
      buyCard(run, CardCatalog.momentum);
      run.leaveShop();
      for (var i = 0; i < 15; i++) {
        run.tap();
        run.leaveShop();
      }
      expect(run.streak, 16);
      expect(run.comboDamageBonus, closeTo(0.6, 1e-9));
    });

    test('Storm Edge: every 12th tap echoes and the echo always crits', () {
      final run = Run(
        balance: shopEveryStage(hpGrowth: 1000),
        random: Random(2),
      );
      run.tap();
      buyCard(run, CardCatalog.stormEdge);
      run.leaveShop();
      TapResult? echo;
      for (var i = 0; i < 12; i++) {
        final r = run.tap();
        if (r.isEcho) echo = r;
      }
      expect(echo, isNotNull);
      expect(echo!.isCrit, isTrue);
      expect(echo.damage, 10 + 20);
    });

    test('Vampiric Fang heals on crits', () {
      final run = Run(
        balance: Balance(
          autoAttackSeconds: 0,
          surpriseEvery: 0,
          baseMonsterHp: 10,
          hpGrowthPerStage: 1000,
          bossEvery: 0,
          baseTapDamage: 10,
          damageSpread: 0,
          critChance: 1,
          baseGold: 10000,
          shopEvery: 1,
          baseMonsterDamage: 50,
          monsterDamageGrowthPerStage: 1,
          monsterAttackSeconds: 1,
          shopHealFraction: 0,
        ),
        random: Random(2),
      );
      run.tap();
      buyCard(run, CardCatalog.vampiricFang);
      run.leaveShop();
      run.tick(1.01);
      expect(run.hp, 50);
      run.tap();
      expect(run.hp, 52);
    });

    test('Glass Cannon: +60% damage, 40% less max HP', () {
      final run = Run(balance: shopEveryStage(), random: Random(2));
      run.tap();
      buyCard(run, CardCatalog.glassCannon);
      expect(run.playerMaxHp, 60);
      expect(run.hp, 60);
      expect(run.tapDamage, closeTo(16, 1e-9));
    });

    test('Piggy Bank doubles savings at the next shop', () {
      final run = Run(balance: shopEveryStage(), random: Random(2));
      run.tap();
      expect(run.lastSavings, 10);
      buyCard(run, CardCatalog.piggyBank);
      run.leaveShop();
      run.tap();
      expect(run.lastSavings, 20);
    });

    test('every combo card names its partners', () {
      for (final c in [
        CardCatalog.buckler,
        CardCatalog.momentum,
        CardCatalog.stormEdge,
        CardCatalog.hoardersBlade,
        CardCatalog.piggyBank,
        CardCatalog.collectorsCharm,
        CardCatalog.vampiricFang,
        CardCatalog.glassCannon,
      ]) {
        expect(c.comboHint, isNotNull, reason: c.id);
      }
    });
  });
}
