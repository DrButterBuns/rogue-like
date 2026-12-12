import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:rogue_like/logic/balance.dart';
import 'package:rogue_like/logic/cards.dart';
import 'package:rogue_like/logic/enemies.dart';
import 'package:rogue_like/logic/meta.dart';
import 'package:rogue_like/logic/run.dart';

/// Plain numbers: 10 damage a tap, no crits or spread, no auto attack,
/// 1000 HP monsters hitting for 10 every 3 s, no shops or rest stops.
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

Run runWith(CardDef card, {Balance balance = plain, EnemyDef? enemy}) =>
    Run(balance: balance, onlyEnemy: enemy, random: Random(1))..grantCard(card);

void main() {
  group('catalog', () {
    test('five abilities, all deck cards with their own charge', () {
      expect(CardCatalog.abilities, hasLength(5));
      expect(CardCatalog.abilities.map((c) => c.ability).toSet(), {
        for (final a in Ability.values)
          if (!a.isSignature) a,
      });
      for (final c in CardCatalog.abilities) {
        expect(c.isBasic, isFalse);
        expect(c.type, CardType.ability);
        expect(c.ability!.charge, greaterThan(0));
        expect(CardCatalog.byId(c.id), c);
      }
      // Kept out of the normal deck pool and the Smith's gifts.
      expect(CardCatalog.deck.any((c) => c.isAbility), isFalse);
    });
  });

  group('charging', () {
    test('taps charge the meter, and it fires only when full', () {
      final run = runWith(CardCatalog.aegis);
      expect(run.ability, Ability.aegis);
      expect(run.abilityReady, isFalse);
      expect(run.useAbility(), isNull);
      for (var i = 0; i < AbilityTuning.aegisCharge - 1; i++) {
        run.tap();
      }
      expect(run.abilityReady, isFalse);
      expect(run.abilityProgress, closeTo(0.98, 0.001));
      run.tap();
      expect(run.abilityReady, isTrue);
      // Never fires by itself: more taps just keep it full.
      run.tap();
      expect(run.abilityCharge, AbilityTuning.aegisCharge);
      expect(run.useAbility(), isNotNull);
      expect(run.abilityCharge, 0);
      expect(run.abilitiesUsed, 1);
    });

    test('auto attacks charge it too', () {
      final run = runWith(
        CardCatalog.meteor,
        balance: plain.copyWith(autoAttackSeconds: 3),
      );
      run.tick(3.01);
      expect(run.abilityCharge, AbilityTuning.autoCharge);
    });

    test('no ability, no charge', () {
      final run = Run(balance: plain, random: Random(1));
      run.tap();
      expect(run.abilityCharge, 0);
      expect(run.ability, isNull);
    });
  });

  group('effects', () {
    test('Meteor hits for many taps at once', () {
      final run = runWith(CardCatalog.meteor)..fillAbility();
      final hp = run.monsterHp;
      final r = run.useAbility()!;
      expect(r.damage, 10 * AbilityTuning.meteorDamage);
      expect(run.monsterHp, hp - r.damage);
    });

    test('Meteor can kill and pays gold', () {
      final run = runWith(
        CardCatalog.meteor,
        balance: plain.copyWith(baseMonsterHp: 100),
      )..fillAbility();
      final r = run.useAbility()!;
      expect(r.killed, isTrue);
      expect(r.gold, greaterThan(0));
      expect(run.stage, 2);
    });

    test('Frost Nova stops attacks until it thaws', () {
      final run = runWith(CardCatalog.frostNova)..fillAbility();
      run.useAbility();
      expect(run.isFrozen, isTrue);
      final hp = run.hp;
      run.tick(AbilityTuning.frostSeconds - 0.1);
      expect(run.hp, hp);
      run.tick(0.2);
      expect(run.isFrozen, isFalse);
      run.tick(3.1);
      expect(run.hp, lessThan(hp));
    });

    test('Frost Nova snuffs out a boss special and pauses it', () {
      final run = runWith(
        CardCatalog.frostNova,
        enemy: EnemyCatalog.stoneColossus,
      );
      run.tick(EnemyTuning.firstSpecialSeconds + 0.01);
      expect(run.special, isNotNull);
      run.fillAbility();
      run.useAbility();
      expect(run.special, isNull);
      final timer = run.specialTimer;
      run.tick(2);
      expect(run.specialTimer, timer);
    });

    test('Frost Nova thaws on a new monster', () {
      final run = runWith(
        CardCatalog.frostNova,
        balance: plain.copyWith(baseMonsterHp: 5),
      )..fillAbility();
      run.useAbility();
      run.tap();
      expect(run.stage, 2);
      expect(run.isFrozen, isFalse);
    });

    test('Aegis heals and blocks the next hits', () {
      final run = runWith(CardCatalog.aegis);
      run.tick(3.01);
      expect(run.hp, 90);
      run.fillAbility();
      final r = run.useAbility()!;
      expect(r.healed, 10);
      expect(run.aegisLeft, AbilityTuning.aegisBlocks);
      for (var i = 0; i < AbilityTuning.aegisBlocks; i++) {
        final a = run.tick(3.01);
        expect(a.blocked, 1);
      }
      expect(run.hp, 100);
      run.tick(3.01);
      expect(run.hp, 90);
    });

    test('Aegis also stops a Ground Slam', () {
      final run = runWith(CardCatalog.aegis, enemy: EnemyCatalog.stoneColossus);
      run.fillAbility();
      run.useAbility();
      run.tick(EnemyTuning.firstSpecialSeconds + 0.01);
      expect(run.special?.move, BossMove.groundSlam);
      final hp = run.hp;
      run.tick(EnemyTuning.slamSeconds + 0.01);
      expect(run.special, isNull);
      expect(run.hp, hp);
      expect(run.aegisLeft, AbilityTuning.aegisBlocks - 1);
    });

    test('Frenzy multiplies tap damage for a while', () {
      final run = runWith(CardCatalog.frenzy)..fillAbility();
      run.useAbility();
      expect(run.tapDamage, 10 * AbilityTuning.frenzyDamage);
      run.tick(AbilityTuning.frenzySeconds + 0.1);
      expect(run.frenzyActive, isFalse);
      expect(run.tapDamage, 10);
    });

    test('Frenzy doubles auto attack speed', () {
      final run = runWith(
        CardCatalog.frenzy,
        balance: plain.copyWith(autoAttackSeconds: 3),
      )..fillAbility();
      final before = run.autoAttackSeconds;
      run.useAbility();
      expect(run.autoAttackSeconds, closeTo(before / 2, 1e-9));
    });

    test('Shatter cracks a shell and hits in full', () {
      final run = runWith(
        CardCatalog.shatter,
        balance: plain.copyWith(enemyTraits: true),
        enemy: EnemyCatalog.shellBeetle,
      );
      expect(run.armorLeft, greaterThan(0));
      run.fillAbility();
      final r = run.useAbility()!;
      expect(run.armorLeft, 0);
      expect(r.damage, (run.tapDamage * AbilityTuning.shatterDamage).round());
    });

    test('Shatter breaks a Brood Shield and stuns the boss', () {
      final run = runWith(CardCatalog.shatter, enemy: EnemyCatalog.hiveMother);
      run.tick(EnemyTuning.firstSpecialSeconds + 0.01);
      expect(run.special?.move, BossMove.broodShield);
      final hp = run.monsterHp;
      run.fillAbility();
      final r = run.useAbility()!;
      expect(run.special, isNull);
      expect(run.monsterHp, hp - r.damage);
      expect(run.attackTimer, closeTo(run.attackSeconds, 1e-9));
    });
  });

  group('shop', () {
    const shopping = Balance(
      autoAttackSeconds: 0,
      surpriseEvery: 0,
      shopEvery: 1,
      baseMonsterHp: 1,
      baseTapDamage: 10,
      enemyTraits: false,
    );

    Run shopRun() {
      final run = Run(
        balance: shopping,
        meta: const MetaBonuses(startingGold: 1000),
        random: Random(2),
      );
      run.tap();
      expect(run.inShop, isTrue);
      return run;
    }

    test('every shop offers one ability', () {
      final run = shopRun();
      expect(run.shop!.abilityOffer, isNotNull);
      expect(run.shop!.abilityOffer!.card.isAbility, isTrue);
    });

    test('buying a second ability swaps out the first', () {
      final run = shopRun();
      final first = run.shop!.abilityOffer!.card;
      expect(run.buyAbility(), isTrue);
      expect(run.abilityCard, first);
      run.leaveShop();
      for (var i = 0; i < 5; i++) {
        run.tap();
      }
      run.tap();
      expect(run.inShop, isTrue);
      final second = run.shop!.abilityOffer!.card;
      expect(second, isNot(first));
      final gold = run.gold;
      final refund = run.sellValue(run.cards.indexOf(first));
      expect(run.buyAbility(), isTrue);
      expect(run.abilityCard, second);
      expect(run.cards.where((c) => c.isAbility), hasLength(1));
      expect(run.gold, gold + refund - run.shop!.abilityOffer!.price);
      expect(run.abilityCharge, 0);
    });

    test('a full deck needs a sale before the first ability', () {
      final run = shopRun();
      for (final c in CardCatalog.deck.take(run.cardSlots)) {
        run.grantCard(c);
      }
      expect(run.slotsFull, isTrue);
      expect(run.buyAbility(), isFalse);
      run.sell(0);
      expect(run.buyAbility(), isTrue);
    });
  });
}
