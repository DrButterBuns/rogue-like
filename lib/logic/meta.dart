/// Permanent progress between runs: Shards (the meta currency), the armor
/// they buy through chests, and companions (vault: 02 Systems/Meta Currency).
///
/// Plain Dart. Saving to the device is done elsewhere through [toJson] and
/// [MetaProgress.fromJson].
library;

import 'dart:math';

import 'armor.dart';
import 'companions.dart';

/// Shards paid out when a run ends.
///
/// Vault formula: floor(stage_reached^1.3 / 4) + 5 x bosses_killed, and
/// always at least 1 so a bad run still buys something small.
int shardsForRun({required int stageReached, required int bossesKilled}) {
  final base = (pow(max(stageReached, 1), 1.3) / 4).floor();
  return max(1, base + 5 * bossesKilled);
}

/// What the worn armor adds to a run.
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

  /// Revives per run (Phoenix Feather).
  final int revives;
}

/// The player's saved Shards, armor and companions.
class MetaProgress {
  MetaProgress({
    this.shards = 0,
    this.bestStage = 0,
    this.runs = 0,
    Iterable<ArmorDef> armor = const [],
    Iterable<ArmorDef> equipped = const [],
    Map<String, int>? companionLevels,
    String? activeCompanion,
    this.upgradeRefund = 0,
  }) : _armor = {...armor},
       _companionLevels = {...?companionLevels} {
    for (final a in equipped) {
      equip(a);
    }
    selectCompanion(CompanionCatalog.byId(activeCompanion));
  }

  factory MetaProgress.fromJson(Map<String, dynamic> json) {
    // Saves from before 0.7 have upgrade levels instead of armor: give back
    // every Shard spent on them so they can go into chests.
    final rawLevels = json['levels'];
    final refund = rawLevels is Map ? LegacyUpgrade.refundFor(rawLevels) : 0;
    List<ArmorDef> armorList(String key) {
      final raw = json[key];
      if (raw is! List) return const [];
      return [for (final id in raw) ?ArmorCatalog.byId('$id')];
    }

    final equippedRaw = json['equipped'];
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
      shards: max(0, intOf('shards')) + refund,
      bestStage: max(0, intOf('bestStage')),
      runs: max(0, intOf('runs')),
      armor: armorList('armor'),
      equipped: [
        if (equippedRaw is Map)
          for (final id in equippedRaw.values) ?ArmorCatalog.byId('$id'),
      ],
      upgradeRefund: refund,
      companionLevels: companionLevels,
      activeCompanion: active is String ? active : null,
    );
  }

  int shards;

  /// Highest stage ever reached.
  int bestStage;

  /// Runs finished.
  int runs;

  /// Shards given back for old upgrades when this was loaded (0 if the save
  /// had none). Not saved: the next save has no upgrades left.
  final int upgradeRefund;

  /// Armor owned.
  final Set<ArmorDef> _armor;

  /// Armor worn, one per slot.
  final Map<ArmorSlot, ArmorDef> _equipped = {};

  bool ownsArmor(ArmorDef a) => _armor.contains(a);

  /// Armor owned, in catalog order.
  List<ArmorDef> get armor => [
    for (final a in ArmorCatalog.all)
      if (_armor.contains(a)) a,
  ];

  /// What is worn in [slot], or null.
  ArmorDef? equippedIn(ArmorSlot slot) => _equipped[slot];

  bool isEquipped(ArmorDef a) => _equipped[a.slot] == a;

  /// Wears [a] in its slot. Ignored if it isn't owned.
  void equip(ArmorDef a) {
    if (ownsArmor(a)) _equipped[a.slot] = a;
  }

  /// Takes off whatever is in [slot].
  void unequip(ArmorSlot slot) => _equipped.remove(slot);

  bool canBuyChest(ChestDef c) => c.cost <= shards;

  /// Pays for [chest] and opens it. New pieces are kept and worn if their
  /// slot is empty or they are rarer than what is worn; pieces already owned
  /// are salvaged for Shards. Returns null if there aren't enough Shards.
  ChestOpening? openChest(ChestDef chest, Random random) {
    if (!canBuyChest(chest)) return null;
    shards -= chest.cost;
    final drops = <ChestDrop>[];
    for (final a in chest.roll(random)) {
      if (ownsArmor(a)) {
        shards += a.rarity.salvageShards;
        drops.add(
          ChestDrop(
            armor: a,
            isNew: false,
            equipped: false,
            salvage: a.rarity.salvageShards,
          ),
        );
        continue;
      }
      _armor.add(a);
      final worn = _equipped[a.slot];
      final wear = worn == null || a.rarity.index > worn.rarity.index;
      if (wear) _equipped[a.slot] = a;
      drops.add(ChestDrop(armor: a, isNew: true, equipped: false, salvage: 0));
    }
    // A later piece from the same chest may have replaced an earlier one,
    // so mark what is worn once everything is out.
    return ChestOpening(chest, [
      for (final d in drops)
        d.isNew
            ? ChestDrop(
                armor: d.armor,
                isNew: true,
                equipped: isEquipped(d.armor),
                salvage: 0,
              )
            : d,
    ]);
  }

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
    for (final a in _equipped.values) {
      maxHp += a.maxHpBonus;
      revives += a.revives;
      damage += a.damageBonus;
      crit += a.critChanceBonus;
      slow += a.attackSlow;
      startGold += a.startingGold;
      goldBonus += a.goldBonus;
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
    'armor': [for (final a in armor) a.id],
    'equipped': {for (final e in _equipped.entries) e.key.name: e.value.id},
    'companions': {..._companionLevels},
    if (_active != null) 'activeCompanion': _active!.id,
  };
}
