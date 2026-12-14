/// Companions: pets that fight alongside the hero (vault: 02 Systems/
/// Companions & Pets, 03 Content/Companions).
///
/// One companion leads a run (more with Pack skills). Since 0.29.0 they
/// only hatch from Beast Eggs that bosses drop (lib/logic/eggs.dart), and a
/// duplicate hatch levels one up. Shards no longer buy or level them.
///
/// Plain Dart. [MetaProgress] keeps which ones are owned and their levels.
library;

import 'dart:math';

/// What a companion mainly does, shown as a tag in the roster.
enum CompanionRole {
  attacker('Attacker'),
  healer('Healer'),
  crit('Crits'),
  gold('Greed'),
  guard('Guard');

  const CompanionRole(this.label);
  final String label;
}

/// How rare a companion is: which share of Beast Eggs hatch it, and the
/// light that leaks from the egg as it cracks.
enum CompanionRarity {
  epic('Epic', 0xFFB26BFF),
  legendary('Legendary', 0xFFFFC93C);

  const CompanionRarity(this.label, this.color);
  final String label;

  /// ARGB colour of the crack light and the roster badge.
  final int color;
}

/// One companion. Every effect is "base + perLevel x (level - 1)", so level 1
/// is what you get right after unlocking.
class CompanionDef {
  const CompanionDef({
    required this.id,
    required this.name,
    required this.role,
    required this.flavor,
    required this.describe,
    this.rarity = CompanionRarity.epic,
    this.maxLevel = 10,
    this.actionSeconds = 0,
    this.attackShare = 0,
    this.attackSharePerLevel = 0,
    this.healShare = 0,
    this.healSharePerLevel = 0,
    this.critChance = 0,
    this.critChancePerLevel = 0,
    this.critMultiplier = 0,
    this.critMultiplierPerLevel = 0,
    this.goldBonus = 0,
    this.goldBonusPerLevel = 0,
    this.damageReduction = 0,
    this.damageReductionPerLevel = 0,
    this.bossDamage = 0,
  });

  final String id;
  final String name;
  final CompanionRole role;

  /// One line about how it looks or behaves.
  final String flavor;

  final CompanionRarity rarity;
  final int maxLevel;

  bool get isLegendary => rarity == CompanionRarity.legendary;

  /// Text for the total effect at a level.
  final String Function(int level) describe;

  /// Seconds between the companion's actions (attack or heal). 0 = passive.
  final double actionSeconds;

  /// Each attack deals this share of the hero's Power.
  final double attackShare;
  final double attackSharePerLevel;

  /// Each heal restores this share of the hero's max HP.
  final double healShare;
  final double healSharePerLevel;

  final double critChance;
  final double critChancePerLevel;
  final double critMultiplier;
  final double critMultiplierPerLevel;
  final double goldBonus;
  final double goldBonusPerLevel;

  /// Share of monster damage blocked while it is in the party.
  final double damageReduction;
  final double damageReductionPerLevel;

  /// Its attacks deal this much more to bosses (1.0 = double). Not scaled
  /// by level.
  final double bossDamage;

  /// Levels that make every effect [milestoneBoost] times stronger on top
  /// of the per-level gain (0.19.0). Linear gains feel smaller each level,
  /// so these keep late levels worth buying (AdVenture Capitalist style x2
  /// milestones; vault: 06 Business/Scaling & Monetization Research).
  static const milestoneLevels = [5, 10];
  static const milestoneBoost = 1.2;

  /// The milestone multiplier at [level] (1, 1.2 or 1.44).
  static double milestoneMultiplier(int level) {
    var m = 1.0;
    for (final l in milestoneLevels) {
      if (level >= l) m *= milestoneBoost;
    }
    return m;
  }

  /// What this companion does at [level], for a run.
  ///
  /// [bonusLevels] (Alpha Bond) go on top of the level, past [maxLevel].
  /// [power] scales every effect (+0.25 = 25% stronger) and [speed] makes it
  /// act more often (0.15 = 15% shorter wait).
  CompanionStats statsAt(
    int level, {
    int bonusLevels = 0,
    double power = 0,
    double speed = 0,
  }) {
    final n = (level.clamp(1, maxLevel) - 1 + max(0, bonusLevels)).toDouble();
    final p = (1 + power) * milestoneMultiplier(level.clamp(1, maxLevel));
    return CompanionStats(
      actionSeconds: actionSeconds * (1 - speed.clamp(0.0, 0.9)),
      attackShare: (attackShare + attackSharePerLevel * n) * p,
      healShare: (healShare + healSharePerLevel * n) * p,
      critChance: (critChance + critChancePerLevel * n) * p,
      critMultiplier: (critMultiplier + critMultiplierPerLevel * n) * p,
      goldBonus: (goldBonus + goldBonusPerLevel * n) * p,
      damageReduction: (damageReduction + damageReductionPerLevel * n) * p,
      bossDamage: bossDamage,
    );
  }

  @override
  String toString() => 'CompanionDef($id)';
}

/// A companion's effect at one level.
class CompanionStats {
  const CompanionStats({
    this.actionSeconds = 0,
    this.attackShare = 0,
    this.healShare = 0,
    this.critChance = 0,
    this.critMultiplier = 0,
    this.goldBonus = 0,
    this.damageReduction = 0,
    this.bossDamage = 0,
  });

  final double actionSeconds;
  final double attackShare;
  final double healShare;
  final double critChance;
  final double critMultiplier;
  final double goldBonus;
  final double damageReduction;
  final double bossDamage;

  bool get acts => actionSeconds > 0 && (attackShare > 0 || healShare > 0);
}

/// The companion taken on a run, with its level.
class ActiveCompanion {
  const ActiveCompanion(this.def, this.level);

  final CompanionDef def;
  final int level;

  CompanionStats get stats => def.statsAt(level);

  @override
  String toString() => 'ActiveCompanion(${def.id} L$level)';
}

String _pct(double v) => '${(v * 100).round()}%';

class CompanionCatalog {
  /// Vault: Ember Fox, "deals a % of your Power every second".
  static final CompanionDef emberFox = CompanionDef(
    id: 'ember_fox',
    name: 'Ember Fox',
    role: CompanionRole.attacker,
    flavor: 'A small fox with a flickering flame tail.',
    actionSeconds: 1,
    attackShare: 0.4,
    attackSharePerLevel: 0.1,
    describe: (l) {
      final s = emberFox.statsAt(l);
      return 'Bites for ${_pct(s.attackShare)} of your Power every second';
    },
  );

  static final CompanionDef mossSprite = CompanionDef(
    id: 'moss_sprite',
    name: 'Moss Sprite',
    role: CompanionRole.healer,
    flavor: 'A sleepy bundle of moss that hums while you fight.',
    actionSeconds: 4,
    healShare: 0.04,
    healSharePerLevel: 0.005,
    describe: (l) {
      final s = mossSprite.statsAt(l);
      final pct = (s.healShare * 100).toStringAsFixed(
        s.healShare * 100 == (s.healShare * 100).roundToDouble() ? 0 : 1,
      );
      return 'Heals $pct% of your max HP every 4 seconds';
    },
  );

  static final CompanionDef shadowOwl = CompanionDef(
    id: 'shadow_owl',
    name: 'Shadow Owl',
    role: CompanionRole.crit,
    flavor: 'It spots the weak point before you do.',
    critChance: 0.05,
    critChancePerLevel: 0.01,
    critMultiplier: 0.25,
    critMultiplierPerLevel: 0.05,
    // 0.25.0: it swoops too, so a Pack of three can be all damage.
    actionSeconds: 3,
    attackShare: 0.6,
    attackSharePerLevel: 0.12,
    describe: (l) {
      final s = shadowOwl.statsAt(l);
      return '+${_pct(s.critChance)} crit chance, '
          '+${s.critMultiplier.toStringAsFixed(2)}x crit damage. Swoops '
          'for ${_pct(s.attackShare)} of your Power every 3 seconds';
    },
  );

  static final CompanionDef goldMagpie = CompanionDef(
    id: 'gold_magpie',
    name: 'Gold Magpie',
    role: CompanionRole.gold,
    flavor: 'Steals shiny things. Today, for you.',
    goldBonus: 0.2,
    goldBonusPerLevel: 0.05,
    // 0.25.0: it pecks too.
    actionSeconds: 2,
    attackShare: 0.3,
    attackSharePerLevel: 0.06,
    describe: (l) {
      final s = goldMagpie.statsAt(l);
      return 'Kills pay +${_pct(s.goldBonus)} Shards. Pecks for '
          '${_pct(s.attackShare)} of your Power every 2 seconds';
    },
  );

  /// 0.25.0: a second attacker, so the Pack engine has a choice.
  static final CompanionDef thunderPup = CompanionDef(
    id: 'thunder_pup',
    name: 'Thunder Pup',
    role: CompanionRole.attacker,
    flavor: 'A fuzzy pup that crackles when it is excited. Always.',
    actionSeconds: 2,
    attackShare: 0.8,
    attackSharePerLevel: 0.2,
    describe: (l) {
      final s = thunderPup.statsAt(l);
      return 'Zaps for ${_pct(s.attackShare)} of your Power every 2 '
          'seconds';
    },
  );

  // 0.29.0: Legendary pets, rarer than the rest (a gold egg).

  static final CompanionDef stoneGuardian = CompanionDef(
    id: 'stone_guardian',
    name: 'Stone Guardian',
    role: CompanionRole.guard,
    rarity: CompanionRarity.legendary,
    flavor: 'A mossy little golem that steps in front of every hit.',
    damageReduction: 0.10,
    damageReductionPerLevel: 0.01,
    actionSeconds: 3,
    attackShare: 0.6,
    attackSharePerLevel: 0.12,
    describe: (l) {
      final s = stoneGuardian.statsAt(l);
      return 'Blocks ${_pct(s.damageReduction)} of monster damage. Slams '
          'for ${_pct(s.attackShare)} of your Power every 3 seconds';
    },
  );

  static final CompanionDef starWisp = CompanionDef(
    id: 'star_wisp',
    name: 'Star Wisp',
    role: CompanionRole.crit,
    rarity: CompanionRarity.legendary,
    flavor: 'A spark of starlight that giggles when you crit.',
    critChance: 0.08,
    critChancePerLevel: 0.012,
    critMultiplier: 0.5,
    critMultiplierPerLevel: 0.08,
    actionSeconds: 2,
    attackShare: 0.6,
    attackSharePerLevel: 0.12,
    describe: (l) {
      final s = starWisp.statsAt(l);
      return '+${_pct(s.critChance)} crit chance, '
          '+${s.critMultiplier.toStringAsFixed(2)}x crit damage. Zips '
          'for ${_pct(s.attackShare)} of your Power every 2 seconds';
    },
  );

  static final CompanionDef sunDrake = CompanionDef(
    id: 'sun_drake',
    name: 'Sun Drake',
    role: CompanionRole.attacker,
    rarity: CompanionRarity.legendary,
    flavor: 'A pocket dragon with a big, warm breath.',
    actionSeconds: 2,
    attackShare: 1.2,
    attackSharePerLevel: 0.25,
    bossDamage: 1.0,
    describe: (l) {
      final s = sunDrake.statsAt(l);
      return 'Breathes for ${_pct(s.attackShare)} of your Power every 2 '
          'seconds, double on bosses';
    },
  );

  static final all = <CompanionDef>[
    emberFox,
    mossSprite,
    shadowOwl,
    goldMagpie,
    thunderPup,
    stoneGuardian,
    starWisp,
    sunDrake,
  ];

  /// Companions of [rarity], in roster order.
  static List<CompanionDef> ofRarity(CompanionRarity rarity) => [
    for (final c in all)
      if (c.rarity == rarity) c,
  ];

  static CompanionDef? byId(String? id) {
    for (final c in all) {
      if (c.id == id) return c;
    }
    return null;
  }
}

/// Something the active companion did during [Run.tick], for the screen.
class CompanionAction {
  const CompanionAction.attack({
    required this.amount,
    this.killed = false,
    this.gold = 0,
    this.shopOpened = false,
    this.slot = 0,
  }) : isHeal = false;

  const CompanionAction.heal(this.amount, {this.slot = 0})
    : isHeal = true,
      killed = false,
      gold = 0,
      shopOpened = false;

  /// Which companion of the party acted (0 = the lead).
  final int slot;

  final bool isHeal;

  /// Damage dealt or HP restored.
  final int amount;

  /// The attack killed the monster (the run moved to the next stage).
  final bool killed;
  final int gold;
  final bool shopOpened;
}
