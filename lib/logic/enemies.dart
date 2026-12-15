/// Monster kinds and boss special attacks (0.15.0).
///
/// Every normal stage rolls one monster kind from [EnemyCatalog.normals]
/// (later stages unlock more kinds), each with one trick. Every boss stage
/// uses a boss from [EnemyCatalog.bosses], in order, and each boss has a
/// special attack the player has to react to. The same pool is used in the
/// endless run and on the Challenge Road.
///
/// Plain Dart: [Run] applies the rules, the game only draws them. Every
/// tuning number is in [EnemyTuning].
library;

import 'dart:math';

/// The one trick of a normal monster.
enum EnemyTrait {
  /// Nothing special.
  none,

  /// Its first hits do reduced damage until its shell cracks.
  armored,

  /// Attacks much more often, but each hit is weaker.
  swift,

  /// Heals itself every few seconds.
  regen,

  /// Splits into a smaller copy the first time it dies.
  split,

  /// Steals gold with every hit; killing it gives the gold back.
  thief,
}

/// A boss's special attack.
enum BossMove {
  /// Thorns rise after a warning: every card played while they are up
  /// hurts the hero (0.30.0; taps before). React by holding your cards.
  /// Auto attacks, bubbles and the companion are safe.
  thornBloom,

  /// A big slam winds up: deal enough damage before it lands to stagger
  /// the boss, or take a heavy hit.
  groundSlam,

  /// A glowing weak spot appears: tap it before the fire breath comes for
  /// a big crit, or get burned.
  emberBreath,

  /// A shield goes up and soaks all damage: break it in time or the boss
  /// heals.
  broodShield,
}

/// One monster or boss.
class EnemyDef {
  const EnemyDef({
    required this.id,
    required this.name,
    required this.color,
    required this.looks,
    required this.mechanic,
    required this.counter,
    required this.tag,
    this.trait = EnemyTrait.none,
    this.move,
    this.minStage = 1,
    this.weight = 10,
    this.hpScale = 1,
    this.damageScale = 1,
    this.attackScale = 1,
  });

  final String id;
  final String name;

  /// Body color (ARGB), for the drawn placeholder.
  final int color;

  /// What it looks like (for the vault and future art).
  final String looks;

  /// What it does, in one line (shown on screen when it appears).
  final String mechanic;

  /// How to beat it.
  final String counter;

  /// Its trick in a few words, shown under the stage label.
  final String tag;

  final EnemyTrait trait;

  /// The boss's special attack; null for normal monsters.
  final BossMove? move;

  /// First stage it can show up on.
  final int minStage;

  /// How often it is picked compared with the others that can show up.
  final int weight;

  /// Its HP compared with the stage's normal monster HP.
  final double hpScale;

  /// Its hits compared with the stage's normal monster damage.
  final double damageScale;

  /// Seconds between its attacks compared with normal (0.6 = 40% sooner).
  final double attackScale;

  bool get isBoss => move != null;
}

/// Tuning numbers for monster tricks and boss specials.
abstract final class EnemyTuning {
  /// Shell Beetle: hits that are reduced before the shell cracks.
  static const armorHits = 8;

  /// Shell Beetle: share of damage its shell stops.
  static const armorReduction = 0.6;

  /// Moss Mender: seconds between heals, and the share of max HP healed.
  static const regenSeconds = 2.5;
  static const regenShare = 0.05;

  /// Twin Slime: HP of the copy, as a share of the slime's max HP.
  static const splitShare = 0.6;

  /// Pocket Rat: gold stolen by every hit that lands.
  static const stealGold = 3;

  /// Seconds into a boss fight before its first special.
  static const firstSpecialSeconds = 5.0;

  /// Seconds between the end of one special and the start of the next.
  static const specialCooldown = 11.0;

  /// From the fifth boss on, specials come this much sooner.
  static const lateCooldownScale = 0.8;

  /// Thorn Bloom: warning, then how long the thorns stay up, and the hurt
  /// per tap as a share of the boss's normal hit.
  static const thornWarnSeconds = 1.5;
  static const thornSeconds = 3.5;

  /// Share of a monster hit each card played during Thorn Bloom costs
  /// (0.30.0: per card, was 0.25 per tap).
  static const thornShare = 1.0;

  /// Ground Slam: wind-up, taps needed to stagger, and the slam's damage
  /// as a multiple of the boss's normal hit.
  static const slamSeconds = 3.0;
  static const slamTaps = 10;
  static const slamMultiplier = 2.5;

  /// Ember Breath: how long the weak spot stays, the weak spot hit as a
  /// multiple of tap damage (always a crit), and the breath's damage.
  static const breathSeconds = 2.5;
  static const weakSpotMultiplier = 3.0;
  static const breathMultiplier = 2.0;

  /// Ember Breath: damage (in Powers) that breaks the breath without
  /// touching the weak spot (0.25.0).
  static const breathPower = 8;

  /// Brood Shield: how long it lasts, its HP in tap-damages, and the
  /// share of max HP the boss heals if it holds.
  static const shieldSeconds = 5.0;
  static const shieldTaps = 8.0;
  static const shieldHeal = 0.15;
}

abstract final class EnemyCatalog {
  static const pebbleGrub = EnemyDef(
    id: 'pebble_grub',
    name: 'Pebble Grub',
    color: 0xFF8D9E6B,
    looks: 'A round grub wearing a pebble like a helmet.',
    mechanic: 'No tricks. Just tap it.',
    counter: 'Tap.',
    tag: 'Plain',
    weight: 12,
  );

  static const shellBeetle = EnemyDef(
    id: 'shell_beetle',
    name: 'Shell Beetle',
    color: 0xFF5C7A99,
    looks: 'A squat beetle with a thick blue shell.',
    mechanic:
        'Its shell cuts the damage of the first ${EnemyTuning.armorHits} '
        'hits by 60%, then cracks.',
    counter:
        'Many fast hits crack the shell sooner: auto attacks and the '
        'companion count too.',
    tag: 'Shell: first hits cut 60%',
    trait: EnemyTrait.armored,
    minStage: 10,
    hpScale: 0.95,
  );

  static const needleWasp = EnemyDef(
    id: 'needle_wasp',
    name: 'Needle Wasp',
    color: 0xFFE0B13A,
    looks: 'A striped wasp with a long needle.',
    mechanic: 'Stings much more often, but each sting is weaker.',
    counter: 'Kill it fast. Blocks and attack slow help less; armor helps.',
    tag: 'Fast, weak stings',
    trait: EnemyTrait.swift,
    minStage: 25,
    hpScale: 0.9,
    damageScale: 0.6,
    attackScale: 0.6,
  );

  static const mossMender = EnemyDef(
    id: 'moss_mender',
    name: 'Moss Mender',
    color: 0xFF4CAF7A,
    looks: 'A fuzzy moss ball with a leaf on its head.',
    mechanic: 'Heals 5% of its HP every 2.5 seconds.',
    counter: 'Burst it down; slow damage lets it heal back.',
    tag: 'Heals over time',
    trait: EnemyTrait.regen,
    minStage: 40,
    hpScale: 0.9,
  );

  static const twinSlime = EnemyDef(
    id: 'twin_slime',
    name: 'Twin Slime',
    color: 0xFF9C6ADE,
    looks: 'A wobbly purple slime with two cores inside.',
    mechanic: 'Splits into a smaller slime the first time it dies.',
    counter: 'Save something for the second half. Overkill carries over.',
    tag: 'Splits once',
    trait: EnemyTrait.split,
    minStage: 55,
    hpScale: 0.7,
  );

  static const pocketRat = EnemyDef(
    id: 'pocket_rat',
    name: 'Pocket Rat',
    color: 0xFF9E8170,
    looks: 'A rat with a bulging coin sack.',
    mechanic:
        'Steals banked Shards with every hit. Kill it to '
        'get it all back.',
    counter: 'Kill it before it empties your purse. Blocks stop thefts.',
    tag: 'Steals Shards',
    trait: EnemyTrait.thief,
    minStage: 70,
    hpScale: 1.0,
  );

  static const brambleKnight = EnemyDef(
    id: 'bramble_knight',
    name: 'Bramble Knight',
    color: 0xFF5D8A3A,
    looks: 'A knight made of thorny vines.',
    mechanic:
        'Thorn Bloom: thorns rise after a warning, and every card you play '
        'while they are up hurts you.',
    counter:
        'Hold your cards while the thorns are up. Auto attacks and the '
        'companion are safe.',
    tag: 'Thorn Bloom: hold your cards',
    move: BossMove.thornBloom,
  );

  static const stoneColossus = EnemyDef(
    id: 'stone_colossus',
    name: 'Stone Colossus',
    color: 0xFF8A8079,
    looks: 'A hulking golem of cracked grey stone.',
    mechanic:
        'Ground Slam: winds up a huge slam. Hit it for '
        '${EnemyTuning.slamTaps}x Power before it lands to stagger it.',
    counter: 'Burst it during the wind-up with cards and bubbles.',
    tag: 'Ground Slam: burst it',
    move: BossMove.groundSlam,
  );

  static const emberWyrm = EnemyDef(
    id: 'ember_wyrm',
    name: 'Ember Wyrm',
    color: 0xFFD8572A,
    looks: 'A coiled red wyrm with glowing scales.',
    mechanic:
        'Ember Breath: a weak spot glows before it breathes fire. Tap the '
        'spot for a big crit and to stop the breath, or hit it for '
        '${EnemyTuning.breathPower}x Power to break it.',
    counter: 'Tap the glowing spot, or burst the boss down.',
    tag: 'Ember Breath: tap the weak spot',
    move: BossMove.emberBreath,
  );

  static const hiveMother = EnemyDef(
    id: 'hive_mother',
    name: 'Hive Mother',
    color: 0xFFC9A227,
    looks: 'A huge queen bee wrapped in waxy comb.',
    mechanic:
        'Brood Shield: a wax shield soaks all damage. Break it within 5 '
        'seconds or she heals 15%.',
    counter: 'Go all out on the shield: every hit counts.',
    tag: 'Brood Shield: break it fast',
    move: BossMove.broodShield,
  );

  /// Normal monsters, in the order they unlock.
  static const normals = [
    pebbleGrub,
    shellBeetle,
    needleWasp,
    mossMender,
    twinSlime,
    pocketRat,
  ];

  /// Bosses, in the order they appear (then they repeat).
  static const bosses = [brambleKnight, stoneColossus, emberWyrm, hiveMother];

  static const all = [...normals, ...bosses];

  /// The boss of the [number]th boss stage (1 = the first boss of a World: stage 20, 120...).
  static EnemyDef bossNumber(int number) =>
      bosses[(max(1, number) - 1) % bosses.length];

  /// Normal monsters that can show up on [stage].
  static List<EnemyDef> poolFor(int stage) => [
    for (final e in normals)
      if (e.minStage <= stage) e,
  ];

  /// Picks a normal monster for [stage], by weight.
  static EnemyDef roll(int stage, Random random) {
    final pool = poolFor(stage);
    final total = pool.fold<int>(0, (s, e) => s + e.weight);
    var pick = random.nextInt(total);
    for (final e in pool) {
      pick -= e.weight;
      if (pick < 0) return e;
    }
    return pool.last;
  }

  static EnemyDef? byId(String id) {
    for (final e in all) {
      if (e.id == id) return e;
    }
    return null;
  }
}

/// A boss special in progress. Read by the screen; changed only by [Run].
class BossSpecial {
  BossSpecial({
    required this.move,
    required this.warnSeconds,
    required this.activeSeconds,
    this.tapsNeeded = 0,
    this.shieldMax = 0,
    this.weakX = 0,
    this.weakY = 0,
  }) : timeLeft = warnSeconds + activeSeconds,
       shieldHp = shieldMax;

  final BossMove move;

  /// Seconds of warning before it takes effect (Thorn Bloom only).
  final double warnSeconds;

  /// Seconds it is in effect.
  final double activeSeconds;

  /// Seconds left in the whole special (warning + effect).
  double timeLeft;

  /// Ground Slam: taps needed and taps so far.
  final int tapsNeeded;
  int taps = 0;

  /// Ground Slam: damage dealt to the boss while it lasts (any source
  /// staggers it, 0.25.0).
  int damage = 0;

  /// Brood Shield: shield HP.
  final int shieldMax;
  int shieldHp;

  /// Ember Breath: where the weak spot is, from -1 to 1 across the boss.
  final double weakX;
  final double weakY;

  /// True during the warning (nothing has happened yet).
  bool get warning => timeLeft > activeSeconds;

  /// True once the warning is over.
  bool get active => !warning;

  /// 0..1, how much of the effect time has passed.
  double get progress =>
      activeSeconds <= 0 ? 1 : (1 - timeLeft / activeSeconds).clamp(0, 1);

  /// What to tell the player, for the HUD.
  String get prompt => switch (move) {
    BossMove.thornBloom => warning ? 'Thorns rising...' : 'HOLD YOUR CARDS!',
    BossMove.groundSlam => 'STAGGER IT!',
    BossMove.emberBreath => 'TAP THE WEAK SPOT!',
    BossMove.broodShield => 'BREAK THE SHIELD!',
  };
}

/// Something a monster or boss did, for the screen (floating text).
enum EnemyEventKind {
  /// Shell Beetle's shell cracked.
  armorBroken,

  /// Moss Mender or Hive Mother healed [EnemyEvent.amount].
  healed,

  /// Twin Slime split.
  split,

  /// Pocket Rat stole [EnemyEvent.amount] gold.
  stole,

  /// Pocket Rat died and gave back [EnemyEvent.amount] gold.
  refund,

  /// A boss special started (or its warning did).
  special,

  /// The player beat a special (stagger, weak spot, shield broken).
  countered,

  /// A special hurt the hero for [EnemyEvent.amount].
  hurt,
}

class EnemyEvent {
  const EnemyEvent(
    this.kind,
    this.text, {
    this.amount = 0,
    this.revived = false,
  });

  final EnemyEventKind kind;

  /// Short text to float on screen.
  final String text;
  final int amount;

  /// True if a revive (Phoenix Feather) saved the hero from this.
  final bool revived;

  @override
  String toString() => 'EnemyEvent($kind, $text, $amount)';
}
