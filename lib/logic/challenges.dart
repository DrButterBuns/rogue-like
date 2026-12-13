/// Challenge Road: a second mode next to the endless run. 20 hand-made
/// challenges of 30 levels each (0.16.0, was 10): rest stops on levels 5,
/// 15 and 25, bosses on 10, 20 and 30.
/// Each one is clearly harder than the last and pays a one-time prize for
/// the first clear and for the first 3-star clear.
///
/// Plain Dart. Every tuning number is in [ChallengeCatalog] so it can be
/// changed in one place.
library;

import 'dart:math';

import 'armor.dart';
import 'balance.dart';

/// A twist on one challenge's rules.
enum ChallengeModifier {
  swift('Swift Foes', 'Monsters attack 25% faster.'),
  brutal('Brutal', 'Monsters hit 30% harder.'),
  armored('Armored', 'Monsters have 40% more HP.'),
  tyrant('Tyrant', 'The boss has double HP.'),
  leanPurse('Lean Purse', 'Monsters drop half the gold.'),
  fragile('Fragile', 'You have 30% less max HP.'),
  noRest(
    'No Rest',
    'No rest stops: levels 5, 15 and 25 are fights. Shops open only after '
        'bosses.',
  ),
  alone('Alone', 'Only your lead companion comes along.'),
  heavyArms('Heavy Arms', 'Your auto attack is 50% slower.'),
  dullBlades(
    'Dull Blades',
    'No base crit chance (gear and cards still count).',
  );

  const ChallengeModifier(this.label, this.description);
  final String label;
  final String description;

  /// [balance] with this modifier applied.
  Balance apply(Balance balance) => switch (this) {
    swift => balance.copyWith(
      monsterAttackSeconds: balance.monsterAttackSeconds * 0.75,
      bossAttackSeconds: balance.bossAttackSeconds * 0.75,
    ),
    brutal => balance.copyWith(
      monsterDamageScale: balance.monsterDamageScale * 1.3,
    ),
    armored => balance.copyWith(monsterHpScale: balance.monsterHpScale * 1.4),
    tyrant => balance.copyWith(bossHpMultiplier: balance.bossHpMultiplier * 2),
    leanPurse => balance.copyWith(baseGold: balance.baseGold * 0.5),
    fragile => balance.copyWith(playerBaseHp: balance.playerBaseHp * 0.7),
    noRest => balance.copyWith(surpriseEvery: 0, shopEvery: balance.bossEvery),
    alone => balance,
    heavyArms => balance.copyWith(
      autoAttackSeconds: balance.autoAttackSeconds * 1.5,
    ),
    dullBlades => balance.copyWith(critChance: 0),
  };
}

/// One challenge on the road.
class ChallengeDef {
  const ChallengeDef({
    required this.number,
    required this.name,
    required this.stageOffset,
    required this.firstClearChests,
    required this.firstClearShards,
    required this.threeStarShards,
    this.firstClearPotions = 0,
    this.modifiers = const [],
  });

  /// 1 to 20. Also its id in the save.
  final int number;
  final String name;

  /// How many endless-run stages tougher its monsters are: level 1 hits as
  /// hard and has as much HP as stage 1 + [stageOffset] would. Monsters
  /// then grow a third as fast per level as they do per endless stage
  /// ([levelGrowth]), so level 30 is about as tough as stage
  /// [stageOffset] + 11 (and every 10th level is still a boss, levels 5,
  /// 15 and 25 still rest stops).
  final int stageOffset;

  /// Chests opened for free the first time it is beaten.
  final List<ChestDef> firstClearChests;
  final int firstClearShards;

  /// Paid the first time it is beaten with 3 stars.
  final int threeStarShards;

  /// Energy Potions for the first clear (gate challenges).
  final int firstClearPotions;
  final List<ChallengeModifier> modifiers;

  /// Levels in every challenge. The last one is a boss.
  static const levels = 30;

  /// How much one level counts toward monster growth, against one endless
  /// stage (see [Balance.stageGrowthScale]).
  static const levelGrowth = 1 / 3;

  /// The endless stage the last level's monsters are as tough as.
  int get toughestStage =>
      (1 + stageOffset + (levels - 1) * levelGrowth).round();

  /// 2nd star: end the challenge with at least this share of max HP.
  static const hpStarShare = 0.5;

  /// 3rd star: beat it within this many seconds of fighting (shop time
  /// doesn't count). 0.16.0: 3:30 for 30 levels (was 1:30 for 10), checked
  /// with the pacing simulator (tool/road_stars.dart).
  static const parSeconds = 210;

  /// True on gate challenges (every 5th), which pay double chests.
  bool get isGate => number % 5 == 0;

  /// The rules for a run of this challenge.
  Balance get balance {
    var b = Balance.standard.copyWith(
      stageGrowthScale: levelGrowth,
      monsterHpScale: pow(
        Balance.standard.hpGrowthPerStage,
        stageOffset,
      ).toDouble(),
      monsterDamageScale: pow(
        Balance.standard.monsterDamageGrowthPerStage,
        stageOffset,
      ).toDouble(),
    );
    for (final m in modifiers) {
      b = m.apply(b);
    }
    return b;
  }

  /// False if the companion stays home ([ChallengeModifier.alone]).
  /// False with Alone: only the lead companion comes (0.25.0; before,
  /// no companion came at all).
  bool get allowsCompanion => !modifiers.contains(ChallengeModifier.alone);

  /// The companions [party] that come along on this challenge.
  List<T> partyFor<T>(List<T> party) =>
      allowsCompanion ? party : party.take(1).toList();

  /// Stars for a finished attempt: 0 if lost, else 1 + one per goal met.
  static int starsFor({
    required bool won,
    required double hpShare,
    required double fightSeconds,
  }) {
    if (!won) return 0;
    var stars = 1;
    if (hpShare >= hpStarShare) stars++;
    if (fightSeconds <= parSeconds) stars++;
    return stars;
  }

  @override
  String toString() => 'ChallengeDef($number)';
}

/// A reward for reaching a total number of stars across the road.
class StarMilestone {
  const StarMilestone(this.stars, this.chests, {this.potions = 0});
  final int stars;
  final List<ChestDef> chests;

  /// Energy Potions paid with it.
  final int potions;
}

class ChallengeCatalog {
  /// Stage offset of each challenge (refitted in 0.25.0 for engines). Fitted with the pacing
  /// simulator (tool/fit_road.dart) so a model player who plays 45 minutes
  /// a day first beats challenge n around day [targetDays][n - 1]: three
  /// on day 1, ten in the first week and a half, the last one after about
  /// five weeks. Modifiers are part of the fit, so the offset can dip on a
  /// challenge with harsh twists (No Rest, Alone).
  static const offsets = [
    0,
    1,
    3,
    4,
    5,
    9,
    9,
    10,
    13,
    11,
    17,
    16,
    16,
    19,
    19,
    21,
    21,
    21,
    24,
    21,
  ];

  /// The day a 45-minute-a-day model player should first beat each
  /// challenge (what [offsets] were fitted to).
  static const targetDays = [
    1,
    1,
    1,
    2,
    3,
    4,
    5,
    6,
    8,
    10,
    12,
    14,
    16,
    18,
    21,
    24,
    27,
    30,
    33,
    37,
  ];

  static int offsetFor(int n) => offsets[n - 1];

  /// Chest tier for a first clear of challenge [n].
  static ChestDef chestFor(int n) => n <= 5
      ? ChestCatalog.wooden
      : n <= 10
      ? ChestCatalog.iron
      : n <= 16
      ? ChestCatalog.golden
      : ChestCatalog.royal;

  static const _names = [
    'Old Mill Road',
    'Muddy Ford',
    'Toll Bridge',
    'Wolf Hollow',
    'Bandit Keep',
    'Glass Marsh',
    'Lonely Pass',
    'Ogre Steps',
    'Sunken Chapel',
    'Iron Gate',
    'Fogwood',
    "Miser's Vault",
    'Thin Ice',
    'Howling Crags',
    "Tyrant's Hall",
    'Stone Legion',
    'Viper Trail',
    'Endless Stair',
    'Ashen Wastes',
    'Crown of Thorns',
  ];

  static final _modifiers = <List<ChallengeModifier>>[
    [],
    [],
    [ChallengeModifier.leanPurse],
    [ChallengeModifier.swift],
    [ChallengeModifier.armored, ChallengeModifier.tyrant],
    [ChallengeModifier.fragile],
    [ChallengeModifier.alone],
    [ChallengeModifier.brutal],
    [ChallengeModifier.heavyArms],
    [ChallengeModifier.noRest, ChallengeModifier.swift],
    [ChallengeModifier.dullBlades],
    [ChallengeModifier.leanPurse, ChallengeModifier.armored],
    [ChallengeModifier.fragile, ChallengeModifier.swift],
    [ChallengeModifier.alone, ChallengeModifier.fragile],
    [ChallengeModifier.tyrant, ChallengeModifier.brutal],
    [ChallengeModifier.armored, ChallengeModifier.dullBlades],
    [ChallengeModifier.swift, ChallengeModifier.leanPurse],
    [ChallengeModifier.noRest, ChallengeModifier.fragile],
    [ChallengeModifier.brutal, ChallengeModifier.alone],
    [
      ChallengeModifier.armored,
      ChallengeModifier.swift,
      ChallengeModifier.tyrant,
    ],
  ];

  static final all = <ChallengeDef>[
    for (var n = 1; n <= _names.length; n++)
      ChallengeDef(
        number: n,
        name: _names[n - 1],
        stageOffset: offsetFor(n),
        firstClearChests: [chestFor(n), if (n % 5 == 0) chestFor(n)],
        firstClearShards: 30 + 8 * (n - 1),
        threeStarShards: 10 + 4 * (n - 1),
        firstClearPotions: n % 5 == 0 ? 1 : 0,
        modifiers: _modifiers[n - 1],
      ),
  ];

  /// Every modifier is used somewhere on the road.
  static Set<ChallengeModifier> get usedModifiers => {
    for (final c in all) ...c.modifiers,
  };

  static ChallengeDef? byNumber(int n) =>
      n >= 1 && n <= all.length ? all[n - 1] : null;

  static int get maxStars => all.length * 3;

  /// Chests for reaching star totals (claimed automatically).
  static const milestones = <StarMilestone>[
    StarMilestone(10, [ChestCatalog.iron]),
    StarMilestone(20, [ChestCatalog.golden]),
    StarMilestone(30, [ChestCatalog.golden], potions: 1),
    StarMilestone(40, [ChestCatalog.royal]),
    StarMilestone(50, [ChestCatalog.royal]),
    StarMilestone(60, [ChestCatalog.royal, ChestCatalog.royal], potions: 1),
  ];

  /// The next milestone above [stars], or null if all are reached.
  static StarMilestone? nextMilestone(int stars) {
    for (final m in milestones) {
      if (m.stars > stars) return m;
    }
    return null;
  }
}
