import 'dart:math';

/// All the tuning numbers for a run, in one place.
///
/// This file is plain Dart (no Flutter or Flame imports) so it can be unit
/// tested on any machine with `flutter test`.
class Balance {
  const Balance({
    this.baseMonsterHp = 45,
    this.hpGrowthPerStage = 1.21,
    this.bossEvery = 10,
    this.surpriseEvery = 10,
    this.surpriseOffset = 5,
    this.bossHpMultiplier = 2.0,
    this.baseTapDamage = 5,
    this.damageSpread = 0.2,
    this.critChance = 0.1,
    this.critMultiplier = 2.0,
    this.baseGold = 10,
    this.goldGrowthPerStage = 1.0,
    this.bossGoldMultiplier = 3,
    this.shopEvery = 0,
    this.basicOfferCount = 4,
    this.basicBasePrice = 12,
    this.basicPriceGrowth = 1.16,
    this.autoAttackSeconds = 2,
    this.autoAttackDamage = 2,
    this.maxAutoAttackSpeed = 3.0,
    this.shopOfferCount = 3,
    this.priceGrowthPerShop = 0.06,
    this.rerollBaseCost = 8,
    this.rerollCostStep = 4,
    this.cardSlots = 6,
    this.sellFraction = 0.5,
    this.savingsPerTenGold = 1,
    this.savingsCap = 10,
    this.playerBaseHp = 100,
    this.baseMonsterDamage = 6,
    this.monsterDamageGrowthPerStage = 1.08,
    this.bossDamageMultiplier = 1.5,
    this.monsterAttackSeconds = 3,
    this.bossAttackSeconds = 3,
    this.shopHealFraction = 0.35,
    this.bossHealFraction = 0.35,
    this.secondWindHealFraction = 0.5,
    this.maxDamageReduction = 0.5,
    this.maxAttackSlow = 0.5,
    this.maxBlocksPerStage = 1,
    this.companionFindChance = 0.35,
    this.monsterHpScale = 1,
    this.monsterDamageScale = 1,
    this.enrageAfterSeconds = 45,
    this.enrageGrowthPerSecond = 0.04,
    this.enemyTraits = true,
    this.stageGrowthScale = 1,
    this.tapShare = 0.12,
    this.rallyTaps = 60,
    this.rallySeconds = 8,
    this.rallyHaste = 1.3,
    this.spotlightEvery = 40,
    this.spotlightSeconds = 4,
  });

  // ---- Build engines and Rally (0.25.0, lib/logic/engines.dart) ----

  /// A tap hits for this share of Power (before tap bonuses). Builds do
  /// the real fighting; taps are a topping.
  final double tapShare;

  /// Taps to fill the Rally meter from empty (before Rally fill bonuses).
  final double rallyTaps;

  /// Seconds a Rally lasts (before bonuses).
  final double rallySeconds;

  /// During a Rally every engine runs this many times as fast (auto
  /// attacks, companions, Coin Barrage, the card timer).
  final double rallyHaste;

  /// Average seconds between spotlight events (a treasure goblin, a rally
  /// star or a power orb to tap). 0 turns them off (rule tests).
  final double spotlightEvery;

  /// Seconds a spotlight event stays before it runs away.
  final double spotlightSeconds;

  /// How much one stage counts toward monster HP and damage growth (1 =
  /// every stage grows by the full [hpGrowthPerStage] and
  /// [monsterDamageGrowthPerStage]). Challenge Road levels use 1/3 so a
  /// 30-level challenge climbs about as steeply as 10 endless stages.
  final double stageGrowthScale;

  /// True: every stage rolls a monster kind with its own trick, and bosses
  /// use special attacks (lib/logic/enemies.dart, 0.15.0). False: the plain
  /// monster of 0.14 on every stage (rule tests use this).
  final bool enemyTraits;

  /// A monster still alive after this many seconds of fighting it gets
  /// enraged: its hits grow stronger every second (0 turns it off). Stops
  /// tanky builds from stalling a run forever (0.13.0).
  final double enrageAfterSeconds;

  /// Once enraged, monster hits deal this much more per extra second
  /// (0.04 = +40% after 10 more seconds).
  final double enrageGrowthPerSecond;

  /// Every monster's HP is multiplied by this (challenges are tougher).
  final double monsterHpScale;

  /// Every monster hit is multiplied by this (challenges hit harder).
  final double monsterDamageScale;

  /// Chance that killing a boss frees a companion the player doesn't own
  /// yet (it is unlocked for good).
  final double companionFindChance;

  /// HP of the stage 1 monster (70 since 0.24.0, was 50: a card every 3
  /// seconds adds more damage).
  final double baseMonsterHp;

  /// Monster HP is multiplied by this for every stage cleared (1.185
  /// since 0.24.0, was 1.18).
  final double hpGrowthPerStage;

  /// Every Nth stage is a boss stage.
  final int bossEvery;

  /// Stages where `stage % surpriseEvery == surpriseOffset` are surprise
  /// rounds (5, 15, 25...): clearing one gives a random reward.
  final int surpriseEvery;
  final int surpriseOffset;

  /// Basic cards (no slot limit) for sale at every shop.
  final int basicOfferCount;

  /// Price of the first basic card of a run...
  final int basicBasePrice;

  /// ...multiplied by this for every basic card already owned, so they
  /// can't be bought forever.
  final double basicPriceGrowth;

  /// Seconds between the hero's own attacks (on top of tapping). 0 turns
  /// auto attacks off (some tests do).
  final double autoAttackSeconds;

  /// An auto attack hits for this many times a tap.
  final double autoAttackDamage;

  /// Auto attack speed from cards, armor, skills and Momentum adds up to at
  /// most this (3.0 = four times as often; 1.0 before 0.25.0).
  final double maxAutoAttackSpeed;

  /// Extra HP multiplier for boss monsters.
  final double bossHpMultiplier;

  /// Average damage of one tap.
  final double baseTapDamage;

  /// Taps deal between (1 - spread) and (1 + spread) of the base damage.
  final double damageSpread;

  /// Chance (0..1) that a tap is a critical hit.
  final double critChance;

  /// Damage multiplier on a critical hit.
  final double critMultiplier;

  /// Gold for killing the stage 1 monster.
  final double baseGold;

  /// Gold per kill is multiplied by this every stage. 1.0 = every monster
  /// pays the same, so gold never snowballs and the shop stays a choice
  /// (0.9.0 economy rework; it used to be 1.10).
  final double goldGrowthPerStage;

  /// Bosses drop this many times the normal gold.
  final double bossGoldMultiplier;

  /// An extra shop opens after every stage that is a multiple of this, on
  /// top of the shop at each rest stop. 0 (the default since 0.26.0) = shops
  /// only at rest stops, none after bosses. Challenges with no rest stops
  /// set it to [bossEvery].
  final int shopEvery;

  /// Cards offered per shop visit.
  final int shopOfferCount;

  /// Card price = rarity base x (1 + this x (shop number - 1)).
  final double priceGrowthPerShop;

  /// Cost of the first reroll in a shop.
  final int rerollBaseCost;

  /// Each further reroll in the same shop costs this much more.
  final int rerollCostStep;

  /// Most run cards the hero can hold. Buying past this needs a sale first.
  final int cardSlots;

  /// Selling a card pays back this share of what it cost.
  final double sellFraction;

  /// Savings: when a shop opens, the hero earns this much gold for every
  /// full 10 gold they carry in...
  final int savingsPerTenGold;

  /// ...but never more than this per shop.
  final int savingsCap;

  /// The hero's max HP before armor and cards.
  final double playerBaseHp;

  /// Damage of one stage 1 monster attack.
  final double baseMonsterDamage;

  /// Monster damage is multiplied by this every stage. Slower than HP
  /// growth (vault: Balance & Formulas, `base_dmg x 1.08^(stage-1)`).
  final double monsterDamageGrowthPerStage;

  /// Bosses hit this many times harder.
  final double bossDamageMultiplier;

  /// Seconds between attacks of a normal monster. The first attack comes
  /// this long after the monster appears.
  final double monsterAttackSeconds;

  /// Seconds between boss attacks.
  final double bossAttackSeconds;

  /// Share of max HP healed when a shop opens (vault: Special Rooms, the
  /// shop "plus maybe a heal").
  final double shopHealFraction;

  /// Share of max HP healed after a boss when no shop opens there (0.26.0:
  /// the boss shop is gone but its heal stays).
  final double bossHealFraction;

  /// A revive (Phoenix Feather) brings the hero back with this share of max HP.
  final double secondWindHealFraction;

  /// Extra gold from kills (upgrades, buffs, armor, skills and companion
  /// added up) never goes above this: +100%, so kills pay at most double
  /// before bounties (0.23.0).
  static const maxGoldBonus = 1.0;

  /// Crit gold (Midas Touch, Philosopher's Stone) pays at most this much
  /// per monster (0.23.0).
  static const maxCritGoldPerMonster = 5;

  /// Damage reduction from cards and skills never goes above this.
  final double maxDamageReduction;

  /// Attack slow from cards and armor adds up to at most this (0.5 = monsters
  /// wait at most 50% longer).
  final double maxAttackSlow;

  /// Blocks per stage from cards and skills never go above this.
  final int maxBlocksPerStage;

  static const standard = Balance();

  /// A copy with some numbers changed (challenge modifiers).
  Balance copyWith({
    double? baseMonsterHp,
    double? hpGrowthPerStage,
    int? bossEvery,
    int? surpriseEvery,
    int? surpriseOffset,
    double? bossHpMultiplier,
    double? baseTapDamage,
    double? damageSpread,
    double? critChance,
    double? critMultiplier,
    double? baseGold,
    double? goldGrowthPerStage,
    double? bossGoldMultiplier,
    int? shopEvery,
    int? basicOfferCount,
    int? basicBasePrice,
    double? basicPriceGrowth,
    double? autoAttackSeconds,
    double? autoAttackDamage,
    double? maxAutoAttackSpeed,
    int? shopOfferCount,
    double? priceGrowthPerShop,
    int? rerollBaseCost,
    int? rerollCostStep,
    int? cardSlots,
    double? sellFraction,
    int? savingsPerTenGold,
    int? savingsCap,
    double? playerBaseHp,
    double? baseMonsterDamage,
    double? monsterDamageGrowthPerStage,
    double? bossDamageMultiplier,
    double? monsterAttackSeconds,
    double? bossAttackSeconds,
    double? shopHealFraction,
    double? bossHealFraction,
    double? secondWindHealFraction,
    double? maxDamageReduction,
    double? maxAttackSlow,
    int? maxBlocksPerStage,
    double? companionFindChance,
    double? monsterHpScale,
    double? monsterDamageScale,
    double? enrageAfterSeconds,
    double? enrageGrowthPerSecond,
    double? stageGrowthScale,
    bool? enemyTraits,
    double? tapShare,
    double? rallyTaps,
    double? rallySeconds,
    double? rallyHaste,
    double? spotlightEvery,
    double? spotlightSeconds,
  }) => Balance(
    baseMonsterHp: baseMonsterHp ?? this.baseMonsterHp,
    hpGrowthPerStage: hpGrowthPerStage ?? this.hpGrowthPerStage,
    bossEvery: bossEvery ?? this.bossEvery,
    surpriseEvery: surpriseEvery ?? this.surpriseEvery,
    surpriseOffset: surpriseOffset ?? this.surpriseOffset,
    bossHpMultiplier: bossHpMultiplier ?? this.bossHpMultiplier,
    baseTapDamage: baseTapDamage ?? this.baseTapDamage,
    damageSpread: damageSpread ?? this.damageSpread,
    critChance: critChance ?? this.critChance,
    critMultiplier: critMultiplier ?? this.critMultiplier,
    baseGold: baseGold ?? this.baseGold,
    goldGrowthPerStage: goldGrowthPerStage ?? this.goldGrowthPerStage,
    bossGoldMultiplier: bossGoldMultiplier ?? this.bossGoldMultiplier,
    shopEvery: shopEvery ?? this.shopEvery,
    basicOfferCount: basicOfferCount ?? this.basicOfferCount,
    basicBasePrice: basicBasePrice ?? this.basicBasePrice,
    basicPriceGrowth: basicPriceGrowth ?? this.basicPriceGrowth,
    autoAttackSeconds: autoAttackSeconds ?? this.autoAttackSeconds,
    autoAttackDamage: autoAttackDamage ?? this.autoAttackDamage,
    maxAutoAttackSpeed: maxAutoAttackSpeed ?? this.maxAutoAttackSpeed,
    shopOfferCount: shopOfferCount ?? this.shopOfferCount,
    priceGrowthPerShop: priceGrowthPerShop ?? this.priceGrowthPerShop,
    rerollBaseCost: rerollBaseCost ?? this.rerollBaseCost,
    rerollCostStep: rerollCostStep ?? this.rerollCostStep,
    cardSlots: cardSlots ?? this.cardSlots,
    sellFraction: sellFraction ?? this.sellFraction,
    savingsPerTenGold: savingsPerTenGold ?? this.savingsPerTenGold,
    savingsCap: savingsCap ?? this.savingsCap,
    playerBaseHp: playerBaseHp ?? this.playerBaseHp,
    baseMonsterDamage: baseMonsterDamage ?? this.baseMonsterDamage,
    monsterDamageGrowthPerStage:
        monsterDamageGrowthPerStage ?? this.monsterDamageGrowthPerStage,
    bossDamageMultiplier: bossDamageMultiplier ?? this.bossDamageMultiplier,
    monsterAttackSeconds: monsterAttackSeconds ?? this.monsterAttackSeconds,
    bossAttackSeconds: bossAttackSeconds ?? this.bossAttackSeconds,
    shopHealFraction: shopHealFraction ?? this.shopHealFraction,
    bossHealFraction: bossHealFraction ?? this.bossHealFraction,
    secondWindHealFraction:
        secondWindHealFraction ?? this.secondWindHealFraction,
    maxDamageReduction: maxDamageReduction ?? this.maxDamageReduction,
    maxAttackSlow: maxAttackSlow ?? this.maxAttackSlow,
    maxBlocksPerStage: maxBlocksPerStage ?? this.maxBlocksPerStage,
    companionFindChance: companionFindChance ?? this.companionFindChance,
    monsterHpScale: monsterHpScale ?? this.monsterHpScale,
    monsterDamageScale: monsterDamageScale ?? this.monsterDamageScale,
    enrageAfterSeconds: enrageAfterSeconds ?? this.enrageAfterSeconds,
    enrageGrowthPerSecond: enrageGrowthPerSecond ?? this.enrageGrowthPerSecond,
    enemyTraits: enemyTraits ?? this.enemyTraits,
    stageGrowthScale: stageGrowthScale ?? this.stageGrowthScale,
    tapShare: tapShare ?? this.tapShare,
    rallyTaps: rallyTaps ?? this.rallyTaps,
    rallySeconds: rallySeconds ?? this.rallySeconds,
    rallyHaste: rallyHaste ?? this.rallyHaste,
    spotlightEvery: spotlightEvery ?? this.spotlightEvery,
    spotlightSeconds: spotlightSeconds ?? this.spotlightSeconds,
  );

  /// Monster damage multiplier after [seconds] spent fighting one monster.
  double enrageFor(double seconds) =>
      enrageAfterSeconds <= 0 || seconds <= enrageAfterSeconds
      ? 1
      : 1 + (seconds - enrageAfterSeconds) * enrageGrowthPerSecond;

  bool isBossStage(int stage) => bossEvery > 0 && stage % bossEvery == 0;

  /// True for surprise rounds (stages ending in 5).
  bool isSurpriseStage(int stage) =>
      surpriseEvery > 0 &&
      stage % surpriseEvery == surpriseOffset &&
      !isBossStage(stage);

  /// Price of a basic card when [owned] basic cards are already owned.
  int basicPrice(int owned) =>
      (basicBasePrice * pow(basicPriceGrowth, owned)).round();

  /// Max HP of the monster on [stage] (stages start at 1).
  int monsterHpForStage(int stage) {
    assert(stage >= 1);
    var hp =
        baseMonsterHp *
        pow(hpGrowthPerStage, (stage - 1) * stageGrowthScale).toDouble();
    if (isBossStage(stage)) hp *= bossHpMultiplier;
    return (hp * monsterHpScale).round();
  }

  /// Gold dropped by the monster on [stage], before card bonuses.
  double goldForStage(int stage) {
    assert(stage >= 1);
    var gold = baseGold;
    for (var i = 1; i < stage; i++) {
      gold *= goldGrowthPerStage;
    }
    if (isBossStage(stage)) gold *= bossGoldMultiplier;
    return gold;
  }

  /// Savings paid when a shop opens with [gold] in the hero's pocket.
  /// [multiplier] is 2 with Piggy Bank (doubles the rate and the cap).
  int savingsFor(int gold, {int multiplier = 1}) => gold <= 0
      ? 0
      : min(
          savingsCap * multiplier,
          (gold ~/ 10) * savingsPerTenGold * multiplier,
        );

  /// True if an extra (non rest stop) shop opens after clearing [stage].
  bool shopAfterStage(int stage) => shopEvery > 0 && stage % shopEvery == 0;

  /// Price of a card with [basePrice] at the [shopNumber]th shop (from 1).
  int cardPrice(int basePrice, int shopNumber) =>
      (basePrice * (1 + priceGrowthPerShop * (shopNumber - 1))).round();

  /// Damage of one monster attack on [stage], before card effects.
  double monsterDamageForStage(int stage) {
    assert(stage >= 1);
    var dmg =
        baseMonsterDamage *
        pow(
          monsterDamageGrowthPerStage,
          (stage - 1) * stageGrowthScale,
        ).toDouble();
    if (isBossStage(stage)) dmg *= bossDamageMultiplier;
    return dmg * monsterDamageScale;
  }

  /// Seconds between monster attacks on [stage].
  double attackSecondsForStage(int stage) =>
      isBossStage(stage) ? bossAttackSeconds : monsterAttackSeconds;
}
