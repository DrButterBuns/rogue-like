import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:rogue_like/logic/balance.dart';
import 'package:rogue_like/logic/cards.dart';
import 'package:rogue_like/logic/meta.dart';
import 'package:rogue_like/logic/run.dart';

/// Every tap deals exactly 10, monsters have 1000 HP, shop after stage 1.
const flat = Balance(
  baseMonsterHp: 10,
  hpGrowthPerStage: 100,
  bossEvery: 0,
  baseTapDamage: 10,
  damageSpread: 0,
  critChance: 0,
  baseGold: 10000,
  goldGrowthPerStage: 1,
  shopEvery: 1,
);

/// A run sitting in its first shop with [card] (and only it) bought.
Run runWith(List<CardDef> cards, {Balance balance = flat}) {
  final run = Run(balance: balance, random: Random(7));
  run.tap(); // kill stage 1, shop opens
  for (final card in cards) {
    // Put the card on offer by rerolling until it shows up.
    var guard = 0;
    while (!run.shop!.offers.any((o) => o.card == card && !o.sold)) {
      run.reroll();
      if (++guard > 500) fail('never offered ${card.id}');
    }
    final i = run.shop!.offers.indexWhere((o) => o.card == card && !o.sold);
    expect(run.buy(i), isTrue);
  }
  run.leaveShop();
  return run;
}

void main() {
  test(
    'the catalog has unique ids and covers damage, crit, attack slow and gold',
    () {
      final ids = CardCatalog.all.map((c) => c.id).toSet();
      expect(ids, hasLength(CardCatalog.all.length));
      expect(CardCatalog.all.length, greaterThanOrEqualTo(8));
      expect(CardCatalog.all.any((c) => c.damageBonus > 0), isTrue);
      expect(CardCatalog.all.any((c) => c.critChanceBonus > 0), isTrue);
      expect(CardCatalog.all.any((c) => c.attackSlow > 0), isTrue);
      expect(CardCatalog.all.any((c) => c.goldBonus > 0), isTrue);
      expect(CardCatalog.byId('whetstone'), CardCatalog.whetstone);
    },
  );

  test('stats add up, duplicates stack', () {
    final s = CardStats.of(const [
      CardCatalog.whetstone,
      CardCatalog.whetstone,
      CardCatalog.ogreGrip,
      CardCatalog.hourglass,
      CardCatalog.greedyGauntlet,
    ]);
    expect(s.damageBonus, closeTo(0.7, 1e-9));
    expect(s.attackSlow, closeTo(0.12, 1e-9));
    expect(s.goldBonus, 0.5);
    expect(s.damageTakenBonus, 0.15);
  });

  test('Whetstone: +15% tap damage', () {
    final run = runWith(const [CardCatalog.whetstone]);
    expect(run.tap().damage, 12); // 11.5 rounds up
    final two = runWith(const [CardCatalog.whetstone, CardCatalog.whetstone]);
    expect(two.tap().damage, 13);
  });

  test('Ogre Grip: +40% tap damage', () {
    expect(runWith(const [CardCatalog.ogreGrip]).tap().damage, 14);
  });

  test('Keen Eye: +5% crit chance', () {
    final run = runWith(const [CardCatalog.keenEye]);
    expect(run.critChance, closeTo(0.05, 1e-9));
  });

  test('Brutal Edge: crits deal x2.5', () {
    const alwaysCrit = Balance(
      baseMonsterHp: 10,
      hpGrowthPerStage: 100,
      bossEvery: 0,
      baseTapDamage: 10,
      damageSpread: 0,
      critChance: 1,
      baseGold: 10000,
      goldGrowthPerStage: 1,
      shopEvery: 1,
    );
    final run = runWith(const [CardCatalog.brutalEdge], balance: alwaysCrit);
    final r = run.tap();
    expect(r.isCrit, isTrue);
    expect(r.damage, 25);
  });

  test('Giant Slayer: +40% damage, bosses only', () {
    const bossy = Balance(
      baseMonsterHp: 10,
      hpGrowthPerStage: 100,
      bossEvery: 3,
      baseTapDamage: 10,
      damageSpread: 0,
      critChance: 0,
      baseGold: 10000,
      goldGrowthPerStage: 1,
      shopEvery: 1,
    );
    final run = runWith(const [CardCatalog.giantSlayer], balance: bossy);
    expect(run.stage, 2);
    expect(run.tap().damage, 10);
    expect(run.tapDamage, 10);
    while (run.stage < 3) {
      run.tap();
    }
    run.leaveShop();
    expect(run.isBoss, isTrue);
    expect(run.tap().damage, 14);
  });

  test(
    'Hourglass: monsters attack 12% slower, from the fight after the shop',
    () {
      final run = runWith(const [CardCatalog.hourglass]);
      final base = run.balance.monsterAttackSeconds;
      expect(run.attackSeconds, closeTo(base * 1.12, 1e-9));
      expect(run.attackTimer, closeTo(base * 1.12, 1e-9));
    },
  );

  test('attack slow from cards and armor is capped at 50%', () {
    final run = Run(
      balance: flat,
      meta: const MetaBonuses(attackSlow: 0.3),
      random: Random(7),
    );
    run.tap();
    for (var i = 0; i < 3; i++) {
      while (!run.shop!.offers.any(
        (o) => o.card == CardCatalog.hourglass && !o.sold,
      )) {
        run.reroll();
      }
      run.buy(
        run.shop!.offers.indexWhere(
          (o) => o.card == CardCatalog.hourglass && !o.sold,
        ),
      );
    }
    expect(run.attackSlow, 0.5);
    expect(
      run.attackSeconds,
      closeTo(run.balance.monsterAttackSeconds * 1.5, 1e-9),
    );
  });

  test('Greedy Gauntlet: more gold, but monsters hit 15% harder', () {
    final run = runWith(const [CardCatalog.greedyGauntlet]);
    expect(run.goldForKill(2), 15000);
    expect(run.attackSeconds, run.balance.monsterAttackSeconds);
    final plain = runWith(const []);
    expect(
      run.monsterDamage,
      (plain.balance.monsterDamageForStage(run.stage) * 1.15).round(),
    );
  });

  test('Coin Purse: +25% gold', () {
    expect(runWith(const [CardCatalog.coinPurse]).goldForKill(2), 12500);
  });

  test('Echo Strike: every 10th tap hits twice', () {
    final run = runWith(const [CardCatalog.echoStrike]);
    final results = [for (var i = 0; i < 20; i++) run.tap()];
    // 1 tap was spent killing stage 1, so taps 10 and 20 are results 8, 18.
    for (var i = 0; i < 20; i++) {
      final echo = i == 8 || i == 18;
      expect(results[i].isEcho, echo, reason: 'tap ${i + 2}');
      expect(results[i].damage, echo ? 20 : 10);
    }
  });
}
