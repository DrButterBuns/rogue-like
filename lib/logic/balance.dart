import 'dart:math';

/// All the tuning numbers for a run, in one place.
///
/// This file is plain Dart (no Flutter or Flame imports) so it can be unit
/// tested on any machine with `flutter test`.
class Balance {
  const Balance({
    this.baseMonsterHp = 22,
    this.hpGrowthPerStage = 1.041,
    this.bossEvery = 20,
    this.surpriseEvery = 20,
    this.surpriseOffset = 10,
    this.restShop = false,
    this.worldLength = 100,
    this.laterHpGrowthPerStage = 1.0187,
    this.worldHpStep = 2.0,
    this.worldStartDrop = 2.5,
    this.laterDamageGrowthPerStage = 1.006,
    this.worldDamageStep = 1.4,
    this.worldStartDamageDrop = 1.3,
    this.startPicks = 1,
    this.pickOffers = 3,
    this.bossHpMultiplier = 2.0,
    this.baseTapDamage = 5,
    this.damageSpread = 0.2,
    this.critChance = 0.1,
    this.critMultiplier = 2.0,
    this.baseGold = 10,
    this.goldGrowthPerStage = 1.01,
    this.worldPayStep = 0.75,
    this.bossGoldMultiplier = 3,
    this.autoAttackSeconds = 2,
    this.autoAttackDamage = 2.4,
    this.maxAutoAttackSpeed = 3.0,
    this.playerBaseHp = 100,
    this.baseMonsterDamage = 6,
    this.monsterDamageGrowthPerStage = 1.0133,
    this.bossDamageMultiplier = 1.5,
    this.monsterAttackSeconds = 3,
    this.bossAttackSeconds = 3,
    this.shopHealFraction = 0.5,
    this.bossHealFraction = 1.0,
    this.secondWindHealFraction = 0.5,
    this.maxDamageReduction = 0.5,
    this.maxAttackSlow = 0.5,
    this.maxBlocksPerStage = 1,
    this.maxBlockStreak = 2,
    this.autoNextSeconds = 0.6,
    this.monsterHpScale = 1,
    this.monsterDamageScale = 1,
    this.enrageAfterSeconds = 45,
    this.enrageGrowthPerSecond = 0.04,
    this.enemyTraits = true,
    this.stageGrowthScale = 1,
    this.tapShare = 0,
    this.bubbleEvery = 16,
    this.bubbleSeconds = 5,
  });

  // ---- Build engines (0.25.0, lib/logic/engines.dart) ----

  /// [Run.tap] hits for this share of Power. Since 0.30.0 tapping the
  /// monster does nothing in the game (0 here); rule tests still pass
  /// tapShare: 1 to use [Run.tap] as a plain hit of Power.
  final double tapShare;

  /// Average seconds between bubbles (0.30.0, were goblins and orbs): pop
  /// one for a hit, Shards, haste, a heal or power. 0 turns them off
  /// (rule tests).
  final double bubbleEvery;

  /// Seconds a bubble stays before it floats away.
  final double bubbleSeconds;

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

  /// HP of the stage 1 monster (70 since 0.24.0, was 50: a card every 3
  /// seconds adds more damage).
  final double baseMonsterHp;

  /// Monster HP is multiplied by this for every stage cleared (1.185
  /// since 0.24.0, was 1.18).
  final double hpGrowthPerStage;

  /// Every Nth stage is a boss stage (20 since 0.27.0: a checkpoint).
  final int bossEvery;

  // ---- Worlds (0.27.0) ----
  // Endless is a chain of [worldLength]-stage Worlds. Monsters grow by
  // [hpGrowthPerStage] a stage through World 1, which a new player clears
  // in about a week while the meta grows fast. Every later World starts
  // [worldStartDrop] times weaker than the World before it ended (the run
  // upgrades reset) and ends [worldHpStep] times tougher than it, so each
  // World is about one more week of meta growth. Damage works the same
  // way with its own numbers.

  /// Stages in a World. 0 = no Worlds (Challenge Road: plain growth).
  final int worldLength;

  /// Monster HP growth per stage inside World 2 and later.
  final double laterHpGrowthPerStage;

  /// The end of each World is this much tougher than the end of the last.
  final double worldHpStep;

  /// Stage 1 of a World after the first is this much easier than the stage
  /// the last World ended on (before [worldHpStep]).
  final double worldStartDrop;

  /// Monster damage growth per stage inside World 2 and later.
  final double laterDamageGrowthPerStage;

  /// Like [worldHpStep], for monster damage.
  final double worldDamageStep;

  /// Like [worldStartDrop], for monster damage.
  final double worldStartDamageDrop;

  /// Upgrade picks at the start of a World (and of a Road level).
  final int startPicks;

  /// Upgrades offered at every pick.
  final int pickOffers;

  /// Stages where `stage % surpriseEvery == surpriseOffset` are rest stops
  /// (10, 30, 50, 70, 90 since 0.27.0): no fight, a heal and a surprise.
  final int surpriseEvery;
  final int surpriseOffset;

  /// Rest stops open a Card Shop (0.32.0): pick a card for this run's
  /// deck. On in [standard] and [road]; off by default so plain test
  /// balances walk through rest stops.
  final bool restShop;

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

  /// Shard dust for killing the stage 1 monster ([dustPerShard] dust = 1
  /// Shard). Gold until 0.27.0, when gold left the game; the name stays.
  final double baseGold;

  /// Dust per kill is multiplied by this every stage, so deeper stages pay
  /// more inside a World (1.01: x2.7 from its first stage to its last), so
  /// a run stuck near its checkpoint still pays well.
  final double goldGrowthPerStage;

  /// Every World after the first pays this much more dust per kill (0.5:
  /// World 2 pays x1.5, World 3 x2...).
  final double worldPayStep;

  /// Bosses drop this many times the normal dust.
  final double bossGoldMultiplier;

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

  /// Share of max HP healed at a rest stop (0.27.0: shops left rest stops,
  /// the heal stayed; the name stays for old tests).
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

  /// Guard break (0.31.0): after this many blocked hits in a row the next
  /// monster hit always lands, and the block waits for the one after. Stops
  /// Guard cards from blocking forever.
  final int maxBlockStreak;

  /// Without the Next stage button (0.31.0: between normal monsters), the
  /// next monster comes this many seconds after a kill.
  final double autoNextSeconds;

  static const standard = Balance(restShop: true);

  /// Challenge Road's rules (0.27.0): the old endless curve, no Worlds,
  /// a boss every 10 levels and rest stops on 5, 15 and 25.
  static const road = Balance(
    restShop: true,
    hpGrowthPerStage: 1.21,
    monsterDamageGrowthPerStage: 1.08,
    bossEvery: 10,
    surpriseEvery: 10,
    surpriseOffset: 5,
    worldLength: 0,
  );

  /// Shard dust: kills and Gold cards bank dust during a run (the old gold
  /// numbers), and every this much dust pays 1 Shard when the run ends.
  static const dustPerShard = 20;

  /// The Elite boss that ends a World has this much more HP.
  static const eliteHpMultiplier = 1.2;

  /// A copy with some numbers changed (challenge modifiers).
  Balance copyWith({
    double? baseMonsterHp,
    double? hpGrowthPerStage,
    int? bossEvery,
    int? surpriseEvery,
    int? surpriseOffset,
    bool? restShop,
    int? worldLength,
    double? laterHpGrowthPerStage,
    double? worldHpStep,
    double? worldStartDrop,
    double? laterDamageGrowthPerStage,
    double? worldDamageStep,
    double? worldStartDamageDrop,
    int? startPicks,
    int? pickOffers,
    double? bossHpMultiplier,
    double? baseTapDamage,
    double? damageSpread,
    double? critChance,
    double? critMultiplier,
    double? baseGold,
    double? goldGrowthPerStage,
    double? worldPayStep,
    double? bossGoldMultiplier,
    double? autoAttackSeconds,
    double? autoAttackDamage,
    double? maxAutoAttackSpeed,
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
    int? maxBlockStreak,
    double? autoNextSeconds,
    double? monsterHpScale,
    double? monsterDamageScale,
    double? enrageAfterSeconds,
    double? enrageGrowthPerSecond,
    double? stageGrowthScale,
    bool? enemyTraits,
    double? tapShare,
    double? bubbleEvery,
    double? bubbleSeconds,
  }) => Balance(
    baseMonsterHp: baseMonsterHp ?? this.baseMonsterHp,
    hpGrowthPerStage: hpGrowthPerStage ?? this.hpGrowthPerStage,
    bossEvery: bossEvery ?? this.bossEvery,
    surpriseEvery: surpriseEvery ?? this.surpriseEvery,
    surpriseOffset: surpriseOffset ?? this.surpriseOffset,
    restShop: restShop ?? this.restShop,
    worldLength: worldLength ?? this.worldLength,
    laterHpGrowthPerStage: laterHpGrowthPerStage ?? this.laterHpGrowthPerStage,
    worldHpStep: worldHpStep ?? this.worldHpStep,
    worldStartDrop: worldStartDrop ?? this.worldStartDrop,
    laterDamageGrowthPerStage:
        laterDamageGrowthPerStage ?? this.laterDamageGrowthPerStage,
    worldDamageStep: worldDamageStep ?? this.worldDamageStep,
    worldStartDamageDrop: worldStartDamageDrop ?? this.worldStartDamageDrop,
    startPicks: startPicks ?? this.startPicks,
    pickOffers: pickOffers ?? this.pickOffers,
    bossHpMultiplier: bossHpMultiplier ?? this.bossHpMultiplier,
    baseTapDamage: baseTapDamage ?? this.baseTapDamage,
    damageSpread: damageSpread ?? this.damageSpread,
    critChance: critChance ?? this.critChance,
    critMultiplier: critMultiplier ?? this.critMultiplier,
    baseGold: baseGold ?? this.baseGold,
    goldGrowthPerStage: goldGrowthPerStage ?? this.goldGrowthPerStage,
    worldPayStep: worldPayStep ?? this.worldPayStep,
    bossGoldMultiplier: bossGoldMultiplier ?? this.bossGoldMultiplier,
    autoAttackSeconds: autoAttackSeconds ?? this.autoAttackSeconds,
    autoAttackDamage: autoAttackDamage ?? this.autoAttackDamage,
    maxAutoAttackSpeed: maxAutoAttackSpeed ?? this.maxAutoAttackSpeed,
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
    maxBlockStreak: maxBlockStreak ?? this.maxBlockStreak,
    autoNextSeconds: autoNextSeconds ?? this.autoNextSeconds,
    monsterHpScale: monsterHpScale ?? this.monsterHpScale,
    monsterDamageScale: monsterDamageScale ?? this.monsterDamageScale,
    enrageAfterSeconds: enrageAfterSeconds ?? this.enrageAfterSeconds,
    enrageGrowthPerSecond: enrageGrowthPerSecond ?? this.enrageGrowthPerSecond,
    enemyTraits: enemyTraits ?? this.enemyTraits,
    stageGrowthScale: stageGrowthScale ?? this.stageGrowthScale,
    tapShare: tapShare ?? this.tapShare,
    bubbleEvery: bubbleEvery ?? this.bubbleEvery,
    bubbleSeconds: bubbleSeconds ?? this.bubbleSeconds,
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

  /// Max HP of the monster on [stage] (stages start at 1).
  int monsterHpForStage(int stage) {
    assert(stage >= 1);
    var hp =
        baseMonsterHp *
        _growth(
          stage,
          hpGrowthPerStage,
          laterHpGrowthPerStage,
          worldHpStep,
          worldStartDrop,
        );
    if (isBossStage(stage)) hp *= bossHpMultiplier;
    return (hp * monsterHpScale).round();
  }

  /// The World [stage] is in (0 = World 1). Always 0 without Worlds.
  int worldOf(int stage) => worldLength <= 0 ? 0 : (stage - 1) ~/ worldLength;

  /// First stage of the World [stage] is in.
  int worldStart(int stage) =>
      worldLength <= 0 ? 1 : worldOf(stage) * worldLength + 1;

  /// True on the boss that ends a World (100, 200...).
  bool isWorldBoss(int stage) => worldLength > 0 && stage % worldLength == 0;

  /// Bosses already behind a run that starts on [stage] in its World (the
  /// restart draft gets one pick for each, plus [startPicks]).
  int bossesBefore(int stage) =>
      bossEvery <= 0 ? 0 : (stage - worldStart(stage)) ~/ bossEvery;

  /// Growth of a monster stat on [stage] against stage 1.
  double _growth(
    int stage,
    double first,
    double later,
    double step,
    double drop,
  ) {
    if (worldLength <= 0) {
      return pow(first, (stage - 1) * stageGrowthScale).toDouble();
    }
    final w = worldOf(stage);
    final pos = (stage - 1) % worldLength;
    if (w == 0) return pow(first, pos).toDouble();
    final firstEnd = pow(first, worldLength - 1).toDouble();
    final start = firstEnd * pow(step, w - 1) / drop;
    return start * pow(later, pos).toDouble();
  }

  /// Shard dust for a kill on [stage] (0.27.0: was gold).
  double goldForStage(int stage) {
    assert(stage >= 1);
    final pos = worldLength <= 0 ? stage - 1 : (stage - 1) % worldLength;
    var gold =
        baseGold *
        (1 + worldPayStep * worldOf(stage)) *
        pow(goldGrowthPerStage, pos).toDouble();
    if (isBossStage(stage)) gold *= bossGoldMultiplier;
    return gold;
  }

  double monsterDamageForStage(int stage) {
    assert(stage >= 1);
    var dmg =
        baseMonsterDamage *
        _growth(
          stage,
          monsterDamageGrowthPerStage,
          laterDamageGrowthPerStage,
          worldDamageStep,
          worldStartDamageDrop,
        );
    if (isBossStage(stage)) dmg *= bossDamageMultiplier;
    return dmg * monsterDamageScale;
  }

  double attackSecondsForStage(int stage) =>
      isBossStage(stage) ? bossAttackSeconds : monsterAttackSeconds;
}
