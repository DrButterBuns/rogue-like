import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:rogue_like/logic/balance.dart';
import 'package:rogue_like/logic/deck.dart';
import 'package:rogue_like/logic/companions.dart';
import 'package:rogue_like/logic/heroes.dart';
import 'package:rogue_like/logic/meta.dart';
import 'package:rogue_like/logic/run.dart';
import 'package:rogue_like/logic/skills.dart';

/// No spread, crits or auto attacks; monsters hit for 10 every second.
const plain = Balance(
  tapShare: 1,
  bubbleEvery: 0,
  autoAttackSeconds: 0,
  surpriseEvery: 0,
  baseMonsterHp: 1000,
  hpGrowthPerStage: 1,
  bossEvery: 0,
  baseTapDamage: 10,
  damageSpread: 0,
  critChance: 0,
  playerBaseHp: 100,
  baseMonsterDamage: 10,
  monsterDamageGrowthPerStage: 1,
  monsterAttackSeconds: 1,
  enemyTraits: false,
);

void main() {
  group('catalog', () {
    test('four heroes, each with a signature and their own tree', () {
      expect(HeroCatalog.all, hasLength(4));
      final sigs = {for (final h in HeroCatalog.all) h.signature};
      expect(sigs, hasLength(4));
      for (final h in HeroCatalog.all) {
        expect(h.signature.isHeroCard, isTrue);
        expect(h.signature.heroId, h.id);
        expect(DeckCatalog.collectible, isNot(contains(h.signature)));
        expect(h.branches, isNotEmpty);
        for (final b in h.branches) {
          final tiers = [for (final n in SkillCatalog.branch(b)) n.tier];
          expect(tiers, [1, 2, 3, 4, 5, 6]);
        }
        expect(h.nodes.length, h.branches.length * 6);
      }
      expect(HeroCatalog.knight.nodes, SkillCatalog.knight);
      expect(HeroCatalog.knight.unlockStage, 0);
      final ids = {for (final n in SkillCatalog.all) n.id};
      expect(ids, hasLength(SkillCatalog.all.length));
      expect(SkillCatalog.all, hasLength(36 + 3 * 18));
    });
  });

  group('picking and unlocking', () {
    test('saves from 0.25 on load as the Knight with every node kept', () {
      final old = {
        'shards': 5,
        'bestStage': 12,
        'skills': ['sharp_edge', 'tough_skin'],
        'engines': 1,
        'eggs': 1,
      };
      final meta = MetaProgress.fromJson(old);
      expect(meta.hero, HeroCatalog.knight);
      expect(meta.skillsOf(), [SkillCatalog.sharpEdge, SkillCatalog.toughSkin]);
      expect(meta.skillBonuses.damageBonus, closeTo(0.10, 1e-9));
    });

    test('older saves get every skill node refunded once (0.25.0)', () {
      final old = {
        'shards': 5,
        'bestStage': 12,
        'skills': ['sharp_edge', 'tough_skin'],
      };
      final meta = MetaProgress.fromJson(old);
      final refund =
          SkillCatalog.sharpEdge.legacyShards +
          SkillCatalog.toughSkin.legacyShards;
      expect(meta.skills, isEmpty);
      expect(meta.shards, 5 + refund);
      expect(meta.engineRefund, refund);
      // Saved again, it is never refunded twice.
      final again = MetaProgress.fromJson(meta.toJson());
      expect(again.shards, 5 + refund);
      expect(again.engineRefund, 0);
    });

    test('heroes unlock by best stage; picks are saved', () {
      final meta = MetaProgress(bestStage: 19);
      expect(meta.heroUnlocked(HeroCatalog.ranger), isFalse);
      expect(meta.selectHero(HeroCatalog.ranger), isFalse);
      expect(meta.skillState(SkillCatalog.steadyAim), SkillState.heroLocked);
      meta.bestStage = 20;
      expect(meta.selectHero(HeroCatalog.ranger), isTrue);
      final loaded = MetaProgress.fromJson(meta.toJson());
      expect(loaded.hero, HeroCatalog.ranger);
      expect(
        MetaProgress.fromJson({'hero': 'nobody'}).hero,
        HeroCatalog.knight,
      );
    });

    test('only the picked hero tree counts; respec is per hero', () {
      final meta = MetaProgress(stagesCleared: 1000, bestStage: 100);
      expect(meta.buySkill(SkillCatalog.sharpEdge), isTrue);
      expect(meta.buySkill(SkillCatalog.heavyHands), isTrue);
      expect(meta.skillBonuses.damageBonus, closeTo(0.10, 1e-9));
      meta.selectHero(HeroCatalog.berserker);
      // Heavy Hands +12% (the Berserker's own bonus is taps and Rage).
      expect(meta.skillBonuses.damageBonus, closeTo(0.12, 1e-9));
      expect(meta.skillBonuses.engine.bubbleBonus, closeTo(1.25, 1e-9));
      expect(meta.respecSkills(), SkillCatalog.heavyHands.cost);
      expect(meta.skills, [SkillCatalog.sharpEdge]);
      final saved = MetaProgress.fromJson(meta.toJson());
      expect(saved.skills, [SkillCatalog.sharpEdge]);
    });
  });

  group('in a run', () {
    Run runAs(HeroDef hero, {List<SkillNode> skills = const []}) {
      final meta = MetaProgress(bestStage: 99, skills: skills, hero: hero);
      return Run(
        balance: plain,
        meta: meta.bonuses,
        hero: hero,
        random: Random(1),
      );
    }

    test('every hero starts with their own card in hand', () {
      for (final h in HeroCatalog.all) {
        final run = runAs(h);
        expect(run.hand.first, h.signature);
        expect(run.cardReady, isTrue);
      }
      // With a deck, the hero card is added on top of it.
      final run = Run(
        balance: plain,
        hero: HeroCatalog.knight,
        deck: DeckCatalog.starterDeck,
        random: Random(3),
      );
      expect(run.deck, hasLength(DeckRules.deckSize + 1));
      expect(run.hand.first, DeckCatalog.shieldBash);
    });

    test('hero stats: Ranger frail, Berserker hits and gets hit harder', () {
      expect(runAs(HeroCatalog.ranger).playerMaxHp, 90);
      final b = runAs(HeroCatalog.berserker);
      expect(b.playerMaxHp, 120);
      expect(b.power, closeTo(10, 1e-9));
      expect(b.bubbleStrength, closeTo(2, 1e-9));
      expect(b.monsterDamage, 12);
    });

    test('Shield Bash hits and blocks the next hit', () {
      final run = runAs(HeroCatalog.knight)..readyCard();
      final r = run.playCard(0)!;
      expect(r.damage, 20);
      final hp = run.hp;
      run.tick(1.01);
      expect(run.hp, hp);
      run.tick(1.0);
      expect(run.hp, hp - 10);
    });

    test('Volley fires two auto attacks at once', () {
      final run = runAs(HeroCatalog.ranger)..readyCard();
      run.playCard(0);
      final shots = run.takeAutoAttacks();
      expect(shots, hasLength(2));
      expect(run.cardWait, DeckRules.playCooldown);
    });

    test('Rampage doubles taps and heals on every tap', () {
      final run = runAs(HeroCatalog.berserker);
      run.tick(3.01);
      final hurt = run.hp;
      run.readyCard();
      final before = run.tapDamage;
      run.playCard(0);
      expect(run.tap().damage, closeTo(before * 2, 1));
      expect(run.hp, greaterThan(hurt));
    });

    test('Wild Call: companion acts twice, or a wolf bites', () {
      final alone = runAs(HeroCatalog.beastcaller)..readyCard();
      expect(
        alone.playCard(0)!.damage,
        closeTo(alone.power * DeckCatalog.wildCall.spiritBite, 1),
      );
      final meta = MetaProgress(bestStage: 99, hero: HeroCatalog.beastcaller);
      final run = Run(
        balance: plain,
        meta: meta.bonuses,
        hero: HeroCatalog.beastcaller,
        companion: ActiveCompanion(CompanionCatalog.emberFox, 1),
        random: Random(1),
      )..readyCard();
      run.takeCompanionActions();
      run.playCard(0);
      expect(run.takeCompanionActions(), hasLength(2));
    });

    test('card power nodes make every card stronger', () {
      final strong = runAs(
        HeroCatalog.berserker,
        skills: SkillCatalog.branch(SkillBranch.juggernaut).take(4).toList(),
      );
      // Brawler (+15%) and Rage Builds (+20%).
      expect(strong.powerOf(DeckType.attack), closeTo(0.35, 1e-9));
      expect(strong.powerOf(DeckType.gold), closeTo(0.35, 1e-9));
      final one = runAs(HeroCatalog.berserker, skills: [SkillCatalog.brawler]);
      expect(one.powerOf(DeckType.spell), closeTo(0.15, 1e-9));
    });
  });
}
