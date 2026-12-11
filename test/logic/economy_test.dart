import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:rogue_like/logic/balance.dart';
import 'package:rogue_like/logic/cards.dart';
import 'package:rogue_like/logic/run.dart';

/// Taps deal exactly 10, monsters have 10 HP and pay [gold], shop after
/// every stage.
Balance shopEveryStage({double gold = 10000, double hpGrowth = 1}) => Balance(
  baseMonsterHp: 10,
  hpGrowthPerStage: hpGrowth,
  bossEvery: 0,
  baseTapDamage: 10,
  damageSpread: 0,
  critChance: 0,
  baseGold: gold,
  shopEvery: 1,
);

/// Rerolls until [card] is offered, then buys it.
bool buyCard(Run run, CardDef card) {
  var guard = 0;
  while (!run.shop!.offers.any((o) => o.card == card && !o.sold)) {
    run.reroll();
    if (++guard > 500) fail('never offered ${card.id}');
  }
  return run.buy(run.shop!.offers.indexWhere((o) => o.card == card && !o.sold));
}

void main() {
  group('card slots', () {
    test('buying stops at 6 cards until one is sold', () {
      final run = Run(balance: shopEveryStage(), random: Random(2));
      run.tap();
      for (var i = 0; i < 6; i++) {
        expect(buyCard(run, CardCatalog.whetstone), isTrue);
      }
      expect(run.slotsFull, isTrue);
      expect(buyCard(run, CardCatalog.keenEye), isFalse);
      expect(run.cards, hasLength(6));

      final gold = run.gold;
      final value = run.sellValue(0);
      expect(value, 15); // half of 30
      expect(run.sell(0), isTrue);
      expect(run.gold, gold + value);
      expect(run.cards, hasLength(5));
      expect(buyCard(run, CardCatalog.keenEye), isTrue);
    });

    test('selling only works in the shop', () {
      final run = Run(balance: shopEveryStage(), random: Random(2));
      run.tap();
      buyCard(run, CardCatalog.whetstone);
      run.leaveShop();
      expect(run.sell(0), isFalse);
      expect(run.cards, hasLength(1));
    });

    test('selling a max HP card lowers HP to the new max', () {
      final run = Run(balance: shopEveryStage(), random: Random(2));
      run.tap();
      buyCard(run, CardCatalog.vitalCharm);
      expect(run.hp, 130);
      run.sell(0);
      expect(run.hp, 100);
    });
  });

  group('combo cards', () {
    test('Hoarder\'s Blade: +3% damage per 10 gold, max +45%', () {
      final rich = Run(balance: shopEveryStage(), random: Random(2));
      rich.tap();
      buyCard(rich, CardCatalog.hoardersBlade);
      expect(rich.comboDamageBonus, closeTo(0.45, 1e-9));

      final poor = Run(balance: shopEveryStage(gold: 100), random: Random(2));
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
