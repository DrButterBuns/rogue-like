/// All the tuning numbers for a run, in one place.
///
/// This file is plain Dart (no Flutter or Flame imports) so it can be unit
/// tested on any machine with `flutter test`.
class Balance {
  const Balance({
    this.baseMonsterHp = 50,
    this.hpGrowthPerStage = 1.18,
    this.bossEvery = 5,
    this.bossHpMultiplier = 2.5,
    this.stageSeconds = 10,
    this.bossStageSeconds = 20,
    this.baseTapDamage = 5,
    this.damageSpread = 0.2,
    this.critChance = 0.1,
    this.critMultiplier = 2.0,
  });

  /// HP of the stage 1 monster.
  final double baseMonsterHp;

  /// Monster HP is multiplied by this for every stage cleared.
  final double hpGrowthPerStage;

  /// Every Nth stage is a boss stage.
  final int bossEvery;

  /// Extra HP multiplier for boss monsters.
  final double bossHpMultiplier;

  /// Seconds the player has to kill a normal monster.
  final double stageSeconds;

  /// Seconds the player has to kill a boss.
  final double bossStageSeconds;

  /// Average damage of one tap.
  final double baseTapDamage;

  /// Taps deal between (1 - spread) and (1 + spread) of the base damage.
  final double damageSpread;

  /// Chance (0..1) that a tap is a critical hit.
  final double critChance;

  /// Damage multiplier on a critical hit.
  final double critMultiplier;

  static const standard = Balance();

  bool isBossStage(int stage) => bossEvery > 0 && stage % bossEvery == 0;

  /// Max HP of the monster on [stage] (stages start at 1).
  int monsterHpForStage(int stage) {
    assert(stage >= 1);
    var hp = baseMonsterHp;
    for (var i = 1; i < stage; i++) {
      hp *= hpGrowthPerStage;
    }
    if (isBossStage(stage)) hp *= bossHpMultiplier;
    return hp.round();
  }

  /// Seconds on the clock for [stage].
  double timeForStage(int stage) =>
      isBossStage(stage) ? bossStageSeconds : stageSeconds;
}
