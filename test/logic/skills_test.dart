import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:rogue_like/logic/balance.dart';
import 'package:rogue_like/logic/companions.dart';
import 'package:rogue_like/logic/heroes.dart';
import 'package:rogue_like/logic/meta.dart';
import 'package:rogue_like/logic/run.dart';
import 'package:rogue_like/logic/skills.dart';

/// No spread or crits; monsters hit for 10 every second; no bosses.
const plain = Balance(
  tapShare: 1,
  spotlightEvery: 0,
  autoAttackSeconds: 0,
  surpriseEvery: 0,
  baseMonsterHp: 30,
  hpGrowthPerStage: 1,
  bossEvery: 0,
  baseTapDamage: 10,
  damageSpread: 0,
  critChance: 0,
  playerBaseHp: 100,
  baseMonsterDamage: 10,
  monsterDamageGrowthPerStage: 1,
  monsterAttackSeconds: 1,
  shopEvery: 0,
);

MetaBonuses withSkills(List<SkillNode> nodes) {
  final meta = MetaProgress(shards: 0, bestStage: 99, skills: nodes);
  return meta.bonuses;
}

void main() {
  group('catalog', () {
    test('six branches of six, in tier order, ids unique', () {
      expect(HeroCatalog.knight.branches, hasLength(6));
      for (final b in SkillBranch.values) {
        final nodes = SkillCatalog.branch(b);
        expect([for (final n in nodes) n.tier], [1, 2, 3, 4, 5, 6]);
        expect(nodes.last.isCapstone, isTrue);
      }
      final ids = {for (final n in SkillCatalog.all) n.id};
      expect(ids.length, SkillCatalog.all.length);
    });
  });

  group('buying', () {
    test('nodes are bought in order and cost Shards', () {
      final meta = MetaProgress(shards: 69);
      expect(
        meta.skillState(SkillCatalog.keenInstinct),
        SkillState.needsPrevious,
      );
      expect(meta.buySkill(SkillCatalog.keenInstinct), isFalse);
      expect(meta.buySkill(SkillCatalog.sharpEdge), isTrue);
      expect(meta.shards, 54);
      expect(meta.skillState(SkillCatalog.sharpEdge), SkillState.owned);
      expect(meta.buySkill(SkillCatalog.keenInstinct), isTrue);
      expect(meta.shards, 14);
      expect(meta.skillState(SkillCatalog.toughSkin), SkillState.tooExpensive);
    });

    test('deep nodes need a best stage', () {
      final meta = MetaProgress(
        shards: 1000,
        bestStage: 9,
        skills: [SkillCatalog.sharpEdge, SkillCatalog.keenInstinct],
      );
      expect(meta.skillState(SkillCatalog.executioner), SkillState.needsStage);
      meta.bestStage = 10;
      expect(meta.buySkill(SkillCatalog.executioner), isTrue);
      expect(meta.skillState(SkillCatalog.overkill), SkillState.needsStage);
      meta.bestStage = 15;
      expect(meta.buySkill(SkillCatalog.overkill), isTrue);
    });

    test('respec gives every Shard back', () {
      final meta = MetaProgress(shards: 55);
      meta.buySkill(SkillCatalog.sharpEdge);
      meta.buySkill(SkillCatalog.keenInstinct);
      expect(meta.shards, 0);
      expect(meta.respecSkills(), 55);
      expect(meta.shards, 55);
      expect(meta.skills, isEmpty);
    });

    test('nodes are saved, and saves without them still load', () {
      final meta = MetaProgress(shards: 30);
      meta.buySkill(SkillCatalog.nestEgg);
      final loaded = MetaProgress.fromJson(meta.toJson());
      expect(loaded.skills, [SkillCatalog.nestEgg]);
      expect(loaded.shards, 15);

      final old = MetaProgress.fromJson({'shards': 12, 'bestStage': 4});
      expect(old.skills, isEmpty);
      expect(old.shards, 12);
      final junk = MetaProgress.fromJson({
        'skills': ['nope', 3, 'haggler'],
        'engines': 1,
      });
      expect(junk.skills, [SkillCatalog.haggler]);
    });

    test('Fortune pays 20% more Shards', () {
      final meta = MetaProgress(skills: [SkillCatalog.fortune]);
      final base = shardsForRun(stageReached: 25, bossesKilled: 4);
      expect(
        meta.finishRun(stageReached: 25, bossesKilled: 4),
        (base * 1.2).round(),
      );
    });
  });

  group('in a run', () {
    test('Sharp Edge and Tough Skin add to damage and HP', () {
      final run = Run(
        balance: plain,
        meta: withSkills([SkillCatalog.sharpEdge, SkillCatalog.toughSkin]),
      );
      expect(run.tapDamage, closeTo(11, 1e-9));
      expect(run.playerMaxHp, 115);
    });

    test('Executioner hits harder under 30% monster HP', () {
      final run = Run(
        balance: const Balance(
          tapShare: 1,
          spotlightEvery: 0,
          autoAttackSeconds: 0,
          surpriseEvery: 0,
          baseMonsterHp: 100,
          hpGrowthPerStage: 1,
          bossEvery: 0,
          baseTapDamage: 10,
          damageSpread: 0,
          critChance: 0,
          shopEvery: 0,
        ),
        meta: withSkills([SkillCatalog.executioner]),
        random: Random(1),
      );
      for (var i = 0; i < 7; i++) {
        expect(run.tap().damage, 10);
      }
      expect(run.monsterHp, 30);
      expect(run.tap().damage, 10); // 30 is not under 30%.
      expect(run.executeActive, isTrue);
      expect(run.tap().damage, 15);
    });

    test('Overkill carries extra damage into the next monster', () {
      final run = Run(
        balance: const Balance(
          tapShare: 1,
          spotlightEvery: 0,
          autoAttackSeconds: 0,
          surpriseEvery: 0,
          baseMonsterHp: 25,
          hpGrowthPerStage: 1,
          bossEvery: 0,
          baseTapDamage: 10,
          damageSpread: 0,
          critChance: 0,
          shopEvery: 0,
        ),
        meta: withSkills([SkillCatalog.overkill]),
        random: Random(1),
      );
      run.tap();
      run.tap();
      expect(run.tap().killed, isTrue); // 30 dealt to a 25 HP monster.
      expect(run.monsterHp, 20);
      expect(run.overkillDamage, 5);
    });

    test('Iron Guard blocks the first hit of every stage', () {
      final run = Run(
        balance: plain,
        meta: withSkills([SkillCatalog.ironGuard]),
      );
      expect(run.blocksLeft, 1);
      final first = run.tick(1.0);
      expect(first.blocked, 1);
      expect(run.hp, 100);
      run.tick(1.0);
      expect(run.hp, 90);
    });

    test('Last Stand cuts damage under 30% HP', () {
      final run = Run(
        balance: plain,
        meta: withSkills([SkillCatalog.lastStand]),
      );
      for (var i = 0; i < 7; i++) {
        run.tick(1.0);
      }
      expect(run.hp, 30);
      expect(run.lastStandActive, isFalse);
      run.tick(1.0);
      expect(run.hp, 20);
      expect(run.lastStandActive, isTrue);
      expect(run.monsterDamage, 6);
    });

    test('Second Helping heals on kills', () {
      final run = Run(
        balance: plain,
        meta: withSkills([SkillCatalog.secondHelping]),
      );
      run.tick(1.0);
      expect(run.hp, 90);
      for (var i = 0; i < 3; i++) {
        run.tap();
      }
      expect(run.kills, 1);
      expect(run.hp, 93);
    });

    test('Merchant skills: gold, discounts, free reroll, 4th card', () {
      const shopping = Balance(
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
        shopEvery: 1,
      );
      final plainRun = Run(balance: shopping, random: Random(2))..tap();
      final run = Run(
        balance: shopping,
        meta: withSkills([
          SkillCatalog.nestEgg,
          SkillCatalog.haggler,
          SkillCatalog.freeReroll,
          SkillCatalog.fortune,
        ]),
        random: Random(2),
      );
      expect(run.gold, 30);
      run.tap();
      final shop = run.shop!;
      expect(shop.offers.length, plainRun.shop!.offers.length + 1);
      final card = shop.offers.first.card;
      expect(card, isNotNull);
      expect(run.upgradePrice, (plainRun.upgradePrice * 0.85).round());
      expect(shop.rerollCost, 0);
      final gold = run.gold;
      expect(run.reroll(), isTrue);
      expect(run.gold, gold);
      expect(shop.rerollCost, plain.rerollBaseCost);
    });

    test('Beastmaster skills make the companion stronger and faster', () {
      final fox = CompanionCatalog.emberFox;
      final base = Run(
        balance: plain,
        companion: ActiveCompanion(fox, fox.maxLevel),
      ).companionStats;
      final run = Run(
        balance: plain,
        companion: ActiveCompanion(fox, fox.maxLevel),
        meta: withSkills([
          SkillCatalog.quickPaws,
          SkillCatalog.kindredBond,
          SkillCatalog.beastLure,
          SkillCatalog.alphaBond,
        ]),
      );
      final s = run.companionStats;
      expect(s.actionSeconds, closeTo(base.actionSeconds * 0.85, 1e-9));
      // 3 levels past the cap (with the level 10 milestones), then 25%
      // stronger.
      expect(
        s.attackShare,
        closeTo(
          (base.attackShare +
                  3 *
                      fox.attackSharePerLevel *
                      CompanionDef.milestoneMultiplier(fox.maxLevel)) *
              1.25,
          1e-9,
        ),
      );
      expect(
        run.companionFindChance,
        closeTo(plain.companionFindChance * 2, 1e-9),
      );
    });
  });
}
