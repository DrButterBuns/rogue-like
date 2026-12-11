/// Permanent progress between runs: Shards (the meta currency) and the
/// upgrades they buy (vault: 02 Systems/Meta Currency, Permanent Upgrades).
///
/// Plain Dart. Saving to the device is done elsewhere through [toJson] and
/// [MetaProgress.fromJson].
library;

import 'dart:math';

import 'companions.dart';

/// Shards paid out when a run ends.
///
/// Vault formula: floor(stage_reached^1.3 / 4) + 5 x bosses_killed, and
/// always at least 1 so a bad run still buys something small.
int shardsForRun({required int stageReached, required int bossesKilled}) {
  final base = (pow(max(stageReached, 1), 1.3) / 4).floor();
  return max(1, base + 5 * bossesKilled);
}

/// One permanent upgrade. Each level adds the same amount; each level costs
/// [costGrowth] times the one before.
class UpgradeDef {
  const UpgradeDef({
    required this.id,
    required this.name,
    required this.maxLevel,
    required this.baseCost,
    required this.costGrowth,
    required this.describe,
    this.damagePerLevel = 0,
    this.critChancePerLevel = 0,
    this.attackSlowPerLevel = 0,
    this.startingGoldPerLevel = 0,
    this.goldBonusPerLevel = 0,
    this.maxHpPerLevel = 0,
    this.revivesPerLevel = 0,
  });

  final String id;
  final String name;
  final int maxLevel;

  /// Cost of the first level.
  final int baseCost;

  /// Each level costs this many times the previous one.
  final double costGrowth;

  /// Text for the total effect at a given level, e.g. "+15% tap damage".
  final String Function(int level) describe;

  final double damagePerLevel;
  final double critChancePerLevel;

  /// 0.03 means monsters attack 3% slower per level.
  final double attackSlowPerLevel;
  final int startingGoldPerLevel;
  final double goldBonusPerLevel;

  /// +0.05 means +5% max HP per level.
  final double maxHpPerLevel;

  /// Times per run the hero gets back up at 0 HP.
  final int revivesPerLevel;

  /// Shards to go from [level] to [level] + 1.
  int costAt(int level) => (baseCost * pow(costGrowth, level)).round();

  @override
  String toString() => 'UpgradeDef($id)';
}

String _pct(double v) => '${(v * 100).round()}%';

class UpgradeCatalog {
  /// Vault: Sharpened Edge, +5% tap damage per level, max 20.
  static final sharpenedEdge = UpgradeDef(
    id: 'sharpened_edge',
    name: 'Sharpened Edge',
    maxLevel: 20,
    baseCost: 5,
    costGrowth: 1.25,
    damagePerLevel: 0.05,
    describe: (l) => '+${_pct(0.05 * l)} tap damage',
  );

  static final luckyStrike = UpgradeDef(
    id: 'lucky_strike',
    name: 'Lucky Strike',
    maxLevel: 10,
    baseCost: 8,
    costGrowth: 1.35,
    critChancePerLevel: 0.01,
    describe: (l) => '+${_pct(0.01 * l)} crit chance',
  );

  /// Was "+0.5s on the stage timer" until the timer was removed in 0.5.
  /// Same id, so levels already bought carry over with the new effect.
  static final patience = UpgradeDef(
    id: 'patience',
    name: 'Patience',
    maxLevel: 10,
    baseCost: 10,
    costGrowth: 1.4,
    attackSlowPerLevel: 0.03,
    describe: (l) => 'Monsters attack ${_pct(0.03 * l)} slower',
  );

  /// Vault: Head Start, start runs with extra gold, max 10.
  static final headStart = UpgradeDef(
    id: 'head_start',
    name: 'Head Start',
    maxLevel: 10,
    baseCost: 6,
    costGrowth: 1.3,
    startingGoldPerLevel: 15,
    describe: (l) => 'Start runs with ${15 * l} gold',
  );

  /// Vault: Deep Pockets, +5% gold from kills, max 10.
  static final deepPockets = UpgradeDef(
    id: 'deep_pockets',
    name: 'Deep Pockets',
    maxLevel: 10,
    baseCost: 6,
    costGrowth: 1.3,
    goldBonusPerLevel: 0.05,
    describe: (l) => '+${_pct(0.05 * l)} gold from kills',
  );

  /// Vault: Thick Hide, +5% max HP per level, max 20.
  static final thickHide = UpgradeDef(
    id: 'thick_hide',
    name: 'Thick Hide',
    maxLevel: 20,
    baseCost: 5,
    costGrowth: 1.25,
    maxHpPerLevel: 0.05,
    describe: (l) => '+${_pct(0.05 * l)} max HP',
  );

  /// Vault: Second Wind, 1 revive per run, max 1.
  static final secondWind = UpgradeDef(
    id: 'second_wind',
    name: 'Second Wind',
    maxLevel: 1,
    baseCost: 40,
    costGrowth: 1,
    revivesPerLevel: 1,
    describe: (l) => 'Once per run, get back up at 50% HP',
  );

  static final all = <UpgradeDef>[
    sharpenedEdge,
    thickHide,
    luckyStrike,
    patience,
    secondWind,
    headStart,
    deepPockets,
  ];

  static UpgradeDef? byId(String id) {
    for (final u in all) {
      if (u.id == id) return u;
    }
    return null;
  }
}

/// What all owned upgrades add to a run.
class MetaBonuses {
  const MetaBonuses({
    this.damageBonus = 0,
    this.critChanceBonus = 0,
    this.attackSlow = 0,
    this.startingGold = 0,
    this.goldBonus = 0,
    this.maxHpBonus = 0,
    this.revives = 0,
  });

  static const none = MetaBonuses();

  /// +0.10 means +10% tap damage. Adds to card bonuses.
  final double damageBonus;
  final double critChanceBonus;

  /// 0.06 means monsters wait 6% longer between attacks.
  final double attackSlow;
  final int startingGold;
  final double goldBonus;

  /// +0.10 means +10% max HP.
  final double maxHpBonus;

  /// Revives per run (Second Wind).
  final int revives;
}

/// The player's saved Shards and upgrade levels.
class MetaProgress {
  MetaProgress({
    this.shards = 0,
    this.bestStage = 0,
    this.runs = 0,
    Map<String, int>? levels,
    Map<String, int>? companionLevels,
    String? activeCompanion,
  }) : _levels = {...?levels},
       _companionLevels = {...?companionLevels} {
    selectCompanion(CompanionCatalog.byId(activeCompanion));
  }

  factory MetaProgress.fromJson(Map<String, dynamic> json) {
    final levels = <String, int>{};
    final raw = json['levels'];
    if (raw is Map) {
      raw.forEach((k, v) {
        final def = UpgradeCatalog.byId('$k');
        if (def != null && v is num) {
          levels[def.id] = v.toInt().clamp(0, def.maxLevel);
        }
      });
    }
    final companionLevels = <String, int>{};
    final rawCompanions = json['companions'];
    if (rawCompanions is Map) {
      rawCompanions.forEach((k, v) {
        final def = CompanionCatalog.byId('$k');
        if (def != null && v is num && v >= 1) {
          companionLevels[def.id] = v.toInt().clamp(1, def.maxLevel);
        }
      });
    }
    final active = json['activeCompanion'];
    int intOf(String key) =>
        (json[key] is num) ? (json[key] as num).toInt() : 0;
    return MetaProgress(
      shards: max(0, intOf('shards')),
      bestStage: max(0, intOf('bestStage')),
      runs: max(0, intOf('runs')),
      levels: levels,
      companionLevels: companionLevels,
      activeCompanion: active is String ? active : null,
    );
  }

  int shards;

  /// Highest stage ever reached.
  int bestStage;

  /// Runs finished.
  int runs;

  final Map<String, int> _levels;

  /// Owned companions and their levels (missing = locked).
  final Map<String, int> _companionLevels;
  CompanionDef? _active;

  /// The companion picked for the next run, or null for none.
  CompanionDef? get activeCompanion => _active;

  bool ownsCompanion(CompanionDef c) => _companionLevels.containsKey(c.id);

  /// 0 if locked.
  int companionLevel(CompanionDef c) => _companionLevels[c.id] ?? 0;

  bool isCompanionMaxed(CompanionDef c) => companionLevel(c) >= c.maxLevel;

  /// Shards to unlock [c] or level it up, or null if it is maxed.
  int? companionNextCost(CompanionDef c) {
    if (!ownsCompanion(c)) return c.unlockCost;
    if (isCompanionMaxed(c)) return null;
    return c.levelUpCost(companionLevel(c));
  }

  bool canBuyCompanion(CompanionDef c) {
    final cost = companionNextCost(c);
    return cost != null && cost <= shards;
  }

  /// Unlocks [c] (picking it if no companion is picked yet) or buys its next
  /// level. Returns false if maxed or too expensive.
  bool buyCompanion(CompanionDef c) {
    final cost = companionNextCost(c);
    if (cost == null || cost > shards) return false;
    shards -= cost;
    if (ownsCompanion(c)) {
      _companionLevels[c.id] = companionLevel(c) + 1;
    } else {
      unlockCompanion(c);
    }
    return true;
  }

  /// Unlocks [c] at level 1 for free (found after a boss). Picks it if no
  /// companion is picked yet. Returns false if it was already owned.
  bool unlockCompanion(CompanionDef c) {
    if (ownsCompanion(c)) return false;
    _companionLevels[c.id] = 1;
    _active ??= c;
    return true;
  }

  /// Picks the companion for the next run. null leaves the slot empty.
  /// Ignored for a companion that isn't owned.
  void selectCompanion(CompanionDef? c) {
    if (c == null || ownsCompanion(c)) _active = c;
  }

  /// Companions not owned yet (a boss can free one of these).
  List<CompanionDef> get lockedCompanions => [
    for (final c in CompanionCatalog.all)
      if (!ownsCompanion(c)) c,
  ];

  /// The picked companion at its level, to hand to a new run.
  ActiveCompanion? get companionForRun {
    final c = _active;
    return c == null ? null : ActiveCompanion(c, companionLevel(c));
  }

  int levelOf(UpgradeDef u) => _levels[u.id] ?? 0;
  bool isMaxed(UpgradeDef u) => levelOf(u) >= u.maxLevel;

  /// Cost of the next level, or null if maxed.
  int? nextCost(UpgradeDef u) => isMaxed(u) ? null : u.costAt(levelOf(u));

  bool canBuy(UpgradeDef u) {
    final cost = nextCost(u);
    return cost != null && cost <= shards;
  }

  /// Buys the next level of [u]. Returns false if maxed or too expensive.
  bool buy(UpgradeDef u) {
    final cost = nextCost(u);
    if (cost == null || cost > shards) return false;
    shards -= cost;
    _levels[u.id] = levelOf(u) + 1;
    return true;
  }

  /// Records a finished run and pays out its Shards. Returns the payout.
  int finishRun({required int stageReached, required int bossesKilled}) {
    final earned = shardsForRun(
      stageReached: stageReached,
      bossesKilled: bossesKilled,
    );
    shards += earned;
    runs++;
    if (stageReached > bestStage) bestStage = stageReached;
    return earned;
  }

  MetaBonuses get bonuses {
    var damage = 0.0, crit = 0.0, slow = 0.0, goldBonus = 0.0;
    var startGold = 0, revives = 0;
    var maxHp = 0.0;
    for (final u in UpgradeCatalog.all) {
      final l = levelOf(u);
      maxHp += u.maxHpPerLevel * l;
      revives += u.revivesPerLevel * l;
      damage += u.damagePerLevel * l;
      crit += u.critChancePerLevel * l;
      slow += u.attackSlowPerLevel * l;
      startGold += u.startingGoldPerLevel * l;
      goldBonus += u.goldBonusPerLevel * l;
    }
    return MetaBonuses(
      damageBonus: damage,
      critChanceBonus: crit,
      attackSlow: slow,
      startingGold: startGold,
      goldBonus: goldBonus,
      maxHpBonus: maxHp,
      revives: revives,
    );
  }

  Map<String, dynamic> toJson() => {
    'shards': shards,
    'bestStage': bestStage,
    'runs': runs,
    'levels': {
      for (final e in _levels.entries)
        if (e.value > 0) e.key: e.value,
    },
    'companions': {..._companionLevels},
    if (_active != null) 'activeCompanion': _active!.id,
  };
}
