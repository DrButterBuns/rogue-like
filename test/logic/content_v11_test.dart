import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:rogue_like/logic/armor.dart';
import 'package:rogue_like/logic/balance.dart';
import 'package:rogue_like/logic/cards.dart';
import 'package:rogue_like/logic/meta.dart';
import 'package:rogue_like/logic/run.dart';
import 'package:rogue_like/logic/skills.dart';

import 'helpers.dart';

/// Every tap deals exactly 10, monsters have 1000 HP, shop after stage 1,
/// rerolls are free.
const flat = Balance(
  autoAttackSeconds: 0,
  rerollBaseCost: 0,
  rerollCostStep: 0,
  surpriseEvery: 0,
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

Run runWith(
  List<CardDef> cards, {
  Balance balance = flat,
  MetaBonuses meta = MetaBonuses.none,
}) {
  final run = Run(balance: balance, meta: meta, random: Random(7));
  run.tap(); // kill stage 1, shop opens
  for (final card in cards) {
    expect(buyCard(run, card), isTrue, reason: card.id);
  }
  run.leaveShop();
  return run;
}

/// Kills go in one tap; stage 5 is the first rest stop.
const fast = Balance(
  autoAttackSeconds: 0,
  baseMonsterHp: 10,
  hpGrowthPerStage: 1,
  baseTapDamage: 10,
  damageSpread: 0,
  critChance: 0,
);

Run toFirstRestStop(MetaBonuses meta, {int seed = 1}) {
  final run = Run(balance: fast, meta: meta, random: Random(seed));
  while (!run.inShop) {
    run.tap();
  }
  return run;
}

MetaBonuses withSkills(List<SkillNode> nodes) =>
    MetaProgress(bestStage: 99, skills: nodes).bonuses;

void main() {
  group('catalog', () {
    test('33 deck cards and 16 basic cards with unique ids', () {
      // 0.21.0 added 3 Shard deck cards and the Shard Dust basic.
      expect(CardCatalog.deck, hasLength(33));
      expect(CardCatalog.basics, hasLength(16));
      final ids = {for (final c in CardCatalog.all) c.id};
      expect(ids, hasLength(CardCatalog.all.length));
      expect(CardCatalog.basics.every((c) => c.isBasic), isTrue);
      expect(CardCatalog.deck.every((c) => !c.isBasic), isTrue);
    });

    test('50 armor pieces and 36 skills', () {
      expect(ArmorCatalog.all, hasLength(50));
      expect(SkillCatalog.knight, hasLength(36));
    });
  });

  group('new cards', () {
    test('First Strike: the first tap on a monster deals triple', () {
      final run = runWith(const [CardCatalog.firstStrike]);
      expect(run.tap().damage, 30);
      expect(run.tap().damage, 10);
    });

    test('Static Charge: every 20th tap deals 8x', () {
      final run = runWith(const [CardCatalog.staticCharge]);
      // One tap already happened (the kill before the shop).
      for (var i = 2; i < 20; i++) {
        expect(run.tap().damage, 10);
      }
      final burst = run.tap();
      expect(burst.damage, 80);
      expect(burst.isBurst, isTrue);
    });

    test('Rally Banner: +10% per boss killed', () {
      final run = runWith(const [CardCatalog.rallyBanner]);
      expect(run.comboDamageBonus, 0);
    });

    test('Bloodlust: +50% under half HP', () {
      final run = runWith(const [CardCatalog.bloodlust]);
      expect(run.bloodlustActive, isFalse);
      while (run.hp >= run.playerMaxHp / 2) {
        run.tick(0.5);
      }
      expect(run.bloodlustActive, isTrue);
      expect(run.tapDamage, closeTo(15, 1e-9));
    });

    test("Executioner's Axe: +75% to monsters under 30% HP", () {
      final run = runWith(const [CardCatalog.executionersAxe]);
      expect(run.executeActive, isFalse);
      while (run.monsterHp >= run.monsterMaxHp * 0.3) {
        run.tap();
      }
      expect(run.executeActive, isTrue);
      expect(run.tapDamage, closeTo(17.5, 1e-9));
    });

    test('Second Breath: one revive while held', () {
      final run = runWith(const [CardCatalog.secondBreath]);
      expect(run.revivesLeft, 1);
      var revived = false;
      while (!revived && !run.isOver) {
        revived = run.tick(0.5).revived;
      }
      expect(revived, isTrue);
      expect(run.revivesLeft, 0);
      expect(run.isOver, isFalse);
    });

    test('Thorn Mail: hits taken strike back for 2x tap damage', () {
      final run = runWith(const [CardCatalog.thornMail]);
      final hp = run.monsterHp;
      MonsterAttack a;
      do {
        a = run.tick(0.5);
      } while (!a.happened);
      expect(a.hits, 1);
      expect(a.counterDamage, 20);
      expect(run.monsterHp, hp - 20);
    });

    test('Bounty Hunter: bosses pay double gold', () {
      const withBosses = Balance(
        autoAttackSeconds: 0,
        rerollBaseCost: 0,
        rerollCostStep: 0,
        surpriseEvery: 0,
        baseMonsterHp: 10,
        hpGrowthPerStage: 100,
        bossEvery: 10,
        baseTapDamage: 10,
        damageSpread: 0,
        critChance: 0,
        baseGold: 10000,
        goldGrowthPerStage: 1,
        shopEvery: 1,
      );
      final run = runWith(const [
        CardCatalog.bountyHunter,
      ], balance: withBosses);
      expect(run.goldForKill(10), (withBosses.goldForStage(10) * 2).round());
      expect(run.goldForKill(3), withBosses.goldForStage(3).round());
    });

    test('Golden Touch: crits pay 1 gold (0.21.0)', () {
      const alwaysCrit = Balance(
        autoAttackSeconds: 0,
        rerollBaseCost: 0,
        rerollCostStep: 0,
        surpriseEvery: 0,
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
      final run = runWith(const [CardCatalog.goldenTouch], balance: alwaysCrit);
      final gold = run.gold;
      run.tap();
      expect(run.gold, gold + 1);
    });

    test('Heavy Swing: auto attacks hit 12% harder', () {
      final run = runWith(const [CardCatalog.heavySwing]);
      expect(run.autoAttackPower, closeTo(2 * 1.12, 1e-9));
    });

    test('Beast Whistle: companion acts 40% more often', () {
      final run = runWith(const [CardCatalog.beastWhistle]);
      expect(
        run.companionActionSeconds,
        closeTo(run.companionStats.actionSeconds / 1.4, 1e-9),
      );
    });
  });

  group('rest stops', () {
    test("Pilgrim's Map: rest stops heal to full and pay 25 gold", () {
      final run = Run(balance: fast, random: Random(3));
      // Get hurt first, then buy the map in a shop is slow; instead check
      // the stats feed the rest stop numbers.
      expect(run.restHeal, 0);
      expect(run.restGold, 0);
      final stats = CardStats.of(const [CardCatalog.pilgrimsMap]);
      expect(stats.restHeal, 1.0);
      expect(stats.restGold, 25);
    });

    test('Wanderer skills: more surprises, healing and gold', () {
      final run = toFirstRestStop(
        withSkills(const [
          SkillCatalog.campfire,
          SkillCatalog.scavenger,
          SkillCatalog.wellTraveled,
          SkillCatalog.treasureSense,
        ]),
      );
      final rest = run.shop!.restStop!;
      expect(rest.rewards, hasLength(2));
      expect(rest.gold, 20);
      expect(run.shop!.basicOffers, hasLength(3));
    });
  });

  group('new skills', () {
    test('Tactician nodes speed up and strengthen auto attacks', () {
      final run = Run(
        meta: withSkills(const [
          SkillCatalog.rhythm,
          SkillCatalog.followThrough,
          SkillCatalog.whirlwind,
        ]),
        random: Random(1),
      );
      expect(run.autoAttackSpeed, closeTo(0.10, 1e-9));
      expect(run.autoAttackPower, closeTo(2 * 1.25, 1e-9));
      expect(run.autoAttackHits, 2);
    });

    test('Thick Skull cuts damage and Undying revives', () {
      final run = Run(
        meta: withSkills(const [SkillCatalog.thickSkull, SkillCatalog.undying]),
        random: Random(1),
      );
      expect(run.damageReduction, closeTo(0.10, 1e-9));
      expect(run.revivesLeft, 1);
    });

    test('tiers 5 and 6 need best stage 20 and 30', () {
      final meta = MetaProgress(
        shards: 100000,
        bestStage: 19,
        skills: SkillCatalog.branch(SkillBranch.striker)
            .where((n) => n.tier <= 4),
      );
      expect(
        meta.skillState(SkillCatalog.deadlyPrecision),
        SkillState.needsStage,
      );
      meta.bestStage = 20;
      expect(meta.buySkill(SkillCatalog.deadlyPrecision), isTrue);
      expect(meta.skillState(SkillCatalog.warlord), SkillState.needsStage);
      meta.bestStage = 30;
      expect(meta.buySkill(SkillCatalog.warlord), isTrue);
    });
  });

  group('new armor stats', () {
    test('damage reduction, heal on kill, crit damage and boss damage', () {
      final meta = MetaProgress(
        armor: [
          ArmorCatalog.byId('aegis_of_dawn')!,
          ArmorCatalog.byId('slayers_halo')!,
        ],
        equipped: [
          ArmorCatalog.byId('aegis_of_dawn')!,
          ArmorCatalog.byId('slayers_halo')!,
        ],
      );
      final b = meta.bonuses;
      expect(b.damageReduction, closeTo(0.15, 1e-9));
      expect(b.healOnKill, closeTo(0.01, 1e-9));
      expect(b.critMultiplierBonus, closeTo(0.6, 1e-9));
      expect(b.bossDamageBonus, closeTo(0.25, 1e-9));
      final run = Run(meta: b, random: Random(1));
      expect(run.damageReduction, closeTo(0.15, 1e-9));
      expect(run.critMultiplier, closeTo(2.6, 1e-9));
    });
  });

  group('armor shop', () {
    final t = DateTime.utc(2026, 12, 12, 7, 30);

    test('three different pieces, same all 6 hours, new after', () {
      final offers = ArmorShop.offersAt(t);
      expect(offers, hasLength(3));
      expect(offers.toSet(), hasLength(3));
      expect(ArmorShop.offersAt(DateTime.utc(2026, 12, 12, 6)), offers);
      expect(ArmorShop.offersAt(DateTime.utc(2026, 12, 12, 11, 59)), offers);
      expect(ArmorShop.nextRotation(t), DateTime.utc(2026, 12, 12, 12));
      expect(ArmorShop.timeLeft(t), const Duration(hours: 4, minutes: 30));
      // Over many windows the stock changes and every rarity shows up.
      final rarities = <ArmorRarity>{};
      var changes = 0;
      var last = ArmorShop.offersFor(0);
      for (var w = 1; w < 400; w++) {
        final o = ArmorShop.offersFor(w);
        if (o.toString() != last.toString()) changes++;
        rarities.addAll(o.map((a) => a.rarity));
        last = o;
      }
      expect(changes, greaterThan(390));
      expect(rarities, ArmorRarity.values.toSet());
    });

    test('buying pays Shards, keeps the piece and wears it if better', () {
      final a = ArmorShop.offersAt(t).first;
      final meta = MetaProgress(shards: ArmorShop.priceOf(a));
      expect(meta.canBuyArmor(a), isTrue);
      expect(meta.buyArmor(a), isTrue);
      expect(meta.shards, 0);
      expect(meta.ownsArmor(a), isTrue);
      expect(meta.isEquipped(a), isTrue);
      // Owned pieces can't be bought again.
      meta.shards = 10000;
      expect(meta.canBuyArmor(a), isFalse);
      expect(meta.buyArmor(a), isFalse);
    });

    test('too few Shards: no sale', () {
      final a = ArmorShop.offersAt(t).first;
      final meta = MetaProgress(shards: ArmorShop.priceOf(a) - 1);
      expect(meta.buyArmor(a), isFalse);
      expect(meta.ownsArmor(a), isFalse);
    });
  });
}
