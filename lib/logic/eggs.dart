/// Beast Eggs (0.29.0): the only way to get companions.
///
/// Every boss kill, in Endless or on the Challenge Road, has a small chance
/// to drop an egg. A hidden pity counter makes sure a long dry spell always
/// ends in an egg. The egg is hatched on the spot (tap to crack it), and
/// what comes out is rolled here: Epic or Legendary, then a companion of
/// that rarity. A duplicate levels the companion up instead.
///
/// Vault: 02 Systems/Companions & Pets, Decisions/Beast Eggs and Skill
/// Points.
library;

import 'dart:math';

import 'companions.dart';

class EggRules {
  /// Chance any boss kill drops an egg. Jared asked for the slower pacing
  /// (about one egg a week at 20 minutes a day).
  static const dropChance = 0.02;

  /// The boss kill that comes this many kills after the last egg always
  /// drops one (counting that kill).
  static const pity = 40;

  /// Share of eggs that hatch a Legendary.
  static const legendaryShare = 0.15;

  /// Levels a duplicate adds.
  static const duplicateLevels = 2;

  /// Shards a duplicate pays once its companion is maxed.
  static int maxedShards(CompanionRarity r) => switch (r) {
    CompanionRarity.epic => 100,
    CompanionRarity.legendary => 250,
  };

  /// Taps to crack an egg open. The very first egg of a save takes longer,
  /// so the first hatch feels like an event.
  static const taps = 3;
  static const firstEggTaps = 5;

  /// Chance a boss kill drops an egg with a bonus from skills
  /// (0.5 = 50% more likely).
  static double chanceWith(double bonus) =>
      min(1.0, dropChance * (1 + max(0.0, bonus)));

  /// Rolls the rarity of a hatching egg.
  static CompanionRarity rollRarity(Random random) =>
      random.nextDouble() < legendaryShare
      ? CompanionRarity.legendary
      : CompanionRarity.epic;
}

/// What came out of one egg.
class EggHatch {
  const EggHatch({
    required this.companion,
    required this.levelBefore,
    required this.levelAfter,
    this.shards = 0,
    this.firstEgg = false,
  });

  final CompanionDef companion;

  /// 0 when the companion is new.
  final int levelBefore;
  final int levelAfter;

  /// Shards paid for a duplicate of a maxed companion.
  final int shards;

  /// The first egg this save ever hatched (slower crack).
  final bool firstEgg;

  bool get isNew => levelBefore == 0;
  CompanionRarity get rarity => companion.rarity;

  /// Taps needed to crack this egg.
  int get taps => firstEgg ? EggRules.firstEggTaps : EggRules.taps;
}
