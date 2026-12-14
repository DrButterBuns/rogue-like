import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:rogue_like/logic/companions.dart';
import 'package:rogue_like/logic/eggs.dart';
import 'package:rogue_like/logic/heroes.dart';
import 'package:rogue_like/logic/meta.dart';
import 'package:rogue_like/logic/skills.dart';

/// Always rolls [value] and picks index [index].
class _FixedRandom implements Random {
  _FixedRandom(this.value, [this.index = 0]);
  final double value;
  final int index;
  @override
  double nextDouble() => value;
  @override
  int nextInt(int max) => index % max;
  @override
  bool nextBool() => false;
}

void main() {
  final fox = CompanionCatalog.emberFox;

  group('Beast Eggs', () {
    test('an unlucky boss drops nothing; pity guarantees one', () {
      final meta = MetaProgress();
      final miss = _FixedRandom(0.99);
      for (var i = 1; i < EggRules.pity; i++) {
        expect(meta.rollEgg(miss), isNull);
        expect(meta.bossesSinceEgg, i);
      }
      final hatch = meta.rollEgg(miss);
      expect(hatch, isNotNull);
      expect(meta.bossesSinceEgg, 0);
      expect(meta.eggsHatched, 1);
      expect(hatch!.firstEgg, isTrue);
      expect(hatch.taps, EggRules.firstEggTaps);
    });

    test('a lucky boss drops an egg', () {
      final meta = MetaProgress(eggsHatched: 2);
      final hatch = meta.rollEgg(_FixedRandom(0.001));
      expect(hatch, isNotNull);
      expect(hatch!.taps, EggRules.taps);
    });

    test('Legendary eggs are rarer and hatch Legendary pets', () {
      final legendary = MetaProgress().hatchEgg(_FixedRandom(0.01));
      expect(legendary.rarity, CompanionRarity.legendary);
      final epic = MetaProgress().hatchEgg(_FixedRandom(0.9));
      expect(epic.rarity, CompanionRarity.epic);
      // Over many eggs, about 15% are Legendary.
      final r = Random(7);
      var n = 0;
      for (var i = 0; i < 4000; i++) {
        if (EggRules.rollRarity(r) == CompanionRarity.legendary) n++;
      }
      expect(n / 4000, closeTo(EggRules.legendaryShare, 0.02));
    });

    test('a new companion starts at level 1 and waits for Take along', () {
      final meta = MetaProgress();
      final hatch = meta.hatchEgg(_FixedRandom(0.9));
      expect(hatch.companion, fox);
      expect(hatch.isNew, isTrue);
      expect(meta.companionLevel(fox), 1);
      expect(meta.inParty(fox), isFalse);
      expect(meta.hasRoomFor(fox), isTrue);
    });

    test('duplicates add 2 levels, then Shards once maxed', () {
      final meta = MetaProgress(companionLevels: {fox.id: 1});
      final dup = meta.hatchEgg(_FixedRandom(0.9));
      expect(dup.isNew, isFalse);
      expect(dup.levelBefore, 1);
      expect(dup.levelAfter, 3);
      expect(meta.companionLevel(fox), 3);

      final maxed = MetaProgress(companionLevels: {fox.id: fox.maxLevel});
      final pay = maxed.hatchEgg(_FixedRandom(0.9));
      expect(pay.shards, EggRules.maxedShards(CompanionRarity.epic));
      expect(maxed.shards, pay.shards);
      expect(maxed.companionLevel(fox), fox.maxLevel);
    });

    test('the pity counter and egg count are saved', () {
      final meta = MetaProgress(bossesSinceEgg: 12, eggsHatched: 3);
      final loaded = MetaProgress.fromJson(meta.toJson());
      expect(loaded.bossesSinceEgg, 12);
      expect(loaded.eggsHatched, 3);
    });
  });

  group('Skill Points', () {
    test('Hero Level rises every stagesPerLevel stages', () {
      final meta = MetaProgress();
      expect(meta.heroLevel, 1);
      expect(meta.skillPoints, 0);
      expect(meta.addStagesCleared(SkillPoints.stagesPerLevel - 1), 0);
      expect(meta.addStagesCleared(1), 1);
      expect(meta.heroLevel, 2);
      expect(meta.skillPoints, 1);
      expect(meta.addStagesCleared(SkillPoints.stagesPerLevel * 3), 3);
      expect(meta.skillPoints, 4);
    });

    test('nodes cost points by tier, never Shards', () {
      expect(
        SkillCatalog.knight.map((n) => n.cost).reduce((a, b) => a + b),
        120,
      );
      final meta = MetaProgress(
        shards: 500,
        stagesCleared: SkillPoints.stagesPerLevel * 2,
      );
      final edge = SkillCatalog.sharpEdge;
      expect(meta.skillState(edge), SkillState.available);
      expect(meta.buySkill(edge), isTrue);
      expect(meta.shards, 500);
      expect(meta.skillPoints, 2 - edge.cost);
    });

    test('Respec returns points to the shared pool, not Shards', () {
      final meta = MetaProgress(
        shards: 10,
        stagesCleared: SkillPoints.stagesPerLevel * 2,
      );
      meta.buySkill(SkillCatalog.sharpEdge);
      meta.buySkill(SkillCatalog.keenInstinct);
      expect(meta.skillPoints, 0);
      expect(meta.respecSkills(HeroCatalog.knight), 2);
      expect(meta.skillPoints, 2);
      expect(meta.shards, 10);
      expect(meta.skills, isEmpty);
    });

    test('stages cleared are saved', () {
      final meta = MetaProgress(stagesCleared: 77);
      expect(MetaProgress.fromJson(meta.toJson()).stagesCleared, 77);
    });
  });

  group('old saves (reset and refund)', () {
    test('companions and skills are taken back and refunded in Shards', () {
      final edge = SkillCatalog.sharpEdge;
      final loaded = MetaProgress.fromJson({
        'worlds': 1,
        'engines': 1,
        'shards': 100,
        'bestStage': 60,
        'companions': {fox.id: 3, 'shadow_owl': 1},
        'activeCompanion': fox.id,
        'party': [fox.id],
        'skills': [edge.id],
      });
      // Fox: 10 + 15 + 22; Owl: 25; Sharp Edge: 15 Shards.
      expect(loaded.eggRefund, 10 + 15 + 22 + 25 + 15);
      expect(loaded.shards, 100 + loaded.eggRefund);
      expect(loaded.ownsCompanion(fox), isFalse);
      expect(loaded.activeCompanion, isNull);
      expect(loaded.skills, isEmpty);
      // Hero Level starts from the best stage.
      expect(loaded.stagesCleared, 60);
      // Saved again, nothing is refunded twice.
      final again = MetaProgress.fromJson(loaded.toJson());
      expect(again.eggRefund, 0);
      expect(again.shards, loaded.shards);
    });
  });
}
