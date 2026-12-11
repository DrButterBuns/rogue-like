/// Armor: permanent gear found in chests bought with Shards. Replaces the
/// old permanent upgrades (0.7).
///
/// The hero wears one piece per [ArmorSlot]. Better chests hold more pieces
/// and better odds, and only better chests can hold the best rarities, but
/// no chest guarantees anything above its lowest rarity.
///
/// Plain Dart. [MetaProgress] keeps what is owned and worn.
library;

import 'dart:math';

/// Where a piece is worn. One piece per slot.
enum ArmorSlot {
  helm('Helm'),
  chest('Chestplate'),
  gloves('Gloves'),
  boots('Boots'),
  charm('Charm');

  const ArmorSlot(this.label);
  final String label;
}

/// How good a piece is. Higher rarities only drop from better chests.
enum ArmorRarity {
  common('Common', 3),
  uncommon('Uncommon', 8),
  rare('Rare', 20),
  epic('Epic', 50),
  legendary('Legendary', 120);

  const ArmorRarity(this.label, this.salvageShards);
  final String label;

  /// Shards given back when a chest drops a piece you already own.
  final int salvageShards;
}

/// One piece of armor. All effects add to every run while it is worn.
class ArmorDef {
  const ArmorDef({
    required this.id,
    required this.name,
    required this.slot,
    required this.rarity,
    this.damageBonus = 0,
    this.critChanceBonus = 0,
    this.attackSlow = 0,
    this.startingGold = 0,
    this.goldBonus = 0,
    this.maxHpBonus = 0,
    this.revives = 0,
    this.autoAttackSpeed = 0,
  });

  final String id;
  final String name;
  final ArmorSlot slot;
  final ArmorRarity rarity;

  /// +0.10 means +10% tap damage.
  final double damageBonus;
  final double critChanceBonus;

  /// 0.05 means monsters wait 5% longer between attacks.
  final double attackSlow;
  final int startingGold;
  final double goldBonus;

  /// +0.10 means +10% max HP.
  final double maxHpBonus;

  /// Times per run the hero gets back up at 0 HP.
  final int revives;

  /// 0.10 means the hero's auto attack comes 10% more often.
  final double autoAttackSpeed;

  /// Each effect as a short line, e.g. ["+20% tap damage", "+2% crit chance"].
  List<String> get effects => [
    if (damageBonus > 0) '+${_pct(damageBonus)} tap damage',
    if (maxHpBonus > 0) '+${_pct(maxHpBonus)} max HP',
    if (critChanceBonus > 0) '+${_pct(critChanceBonus)} crit chance',
    if (autoAttackSpeed > 0) 'Auto attacks ${_pct(autoAttackSpeed)} faster',
    if (attackSlow > 0) 'Monsters attack ${_pct(attackSlow)} slower',
    if (goldBonus > 0) '+${_pct(goldBonus)} gold from kills',
    if (startingGold > 0) 'Start runs with $startingGold gold',
    if (revives > 0) 'Once per run, get back up at 50% HP',
  ];

  String get description => effects.join(', ');

  @override
  String toString() => 'ArmorDef($id)';
}

String _pct(double v) => '${(v * 100).round()}%';

/// Every piece of armor. Five per slot, one per rarity.
class ArmorCatalog {
  static const all = <ArmorDef>[
    // Helms: crit chance, with HP at the top.
    ArmorDef(
      id: 'leather_cap',
      name: 'Leather Cap',
      slot: ArmorSlot.helm,
      rarity: ArmorRarity.common,
      critChanceBonus: 0.02,
    ),
    ArmorDef(
      id: 'iron_helm',
      name: 'Iron Helm',
      slot: ArmorSlot.helm,
      rarity: ArmorRarity.uncommon,
      critChanceBonus: 0.04,
    ),
    ArmorDef(
      id: 'hawkeye_visor',
      name: 'Hawkeye Visor',
      slot: ArmorSlot.helm,
      rarity: ArmorRarity.rare,
      critChanceBonus: 0.06,
      maxHpBonus: 0.05,
    ),
    ArmorDef(
      id: 'stormcaller_helm',
      name: 'Stormcaller Helm',
      slot: ArmorSlot.helm,
      rarity: ArmorRarity.epic,
      critChanceBonus: 0.09,
      maxHpBonus: 0.10,
    ),
    ArmorDef(
      id: 'crown_of_embers',
      name: 'Crown of Embers',
      slot: ArmorSlot.helm,
      rarity: ArmorRarity.legendary,
      critChanceBonus: 0.12,
      maxHpBonus: 0.15,
      damageBonus: 0.10,
    ),
    // Chestplates: max HP.
    ArmorDef(
      id: 'padded_vest',
      name: 'Padded Vest',
      slot: ArmorSlot.chest,
      rarity: ArmorRarity.common,
      maxHpBonus: 0.10,
    ),
    ArmorDef(
      id: 'chainmail',
      name: 'Chainmail',
      slot: ArmorSlot.chest,
      rarity: ArmorRarity.uncommon,
      maxHpBonus: 0.20,
    ),
    ArmorDef(
      id: 'bramble_plate',
      name: 'Bramble Plate',
      slot: ArmorSlot.chest,
      rarity: ArmorRarity.rare,
      maxHpBonus: 0.35,
    ),
    ArmorDef(
      id: 'wardens_bulwark',
      name: "Warden's Bulwark",
      slot: ArmorSlot.chest,
      rarity: ArmorRarity.epic,
      maxHpBonus: 0.50,
      attackSlow: 0.05,
    ),
    ArmorDef(
      id: 'dragonscale_cuirass',
      name: 'Dragonscale Cuirass',
      slot: ArmorSlot.chest,
      rarity: ArmorRarity.legendary,
      maxHpBonus: 0.75,
      attackSlow: 0.08,
    ),
    // Gloves: tap damage and auto attack speed.
    ArmorDef(
      id: 'cloth_wraps',
      name: 'Cloth Wraps',
      slot: ArmorSlot.gloves,
      rarity: ArmorRarity.common,
      damageBonus: 0.10,
      autoAttackSpeed: 0.05,
    ),
    ArmorDef(
      id: 'studded_gloves',
      name: 'Studded Gloves',
      slot: ArmorSlot.gloves,
      rarity: ArmorRarity.uncommon,
      damageBonus: 0.20,
      autoAttackSpeed: 0.08,
    ),
    ArmorDef(
      id: 'iron_knuckles',
      name: 'Iron Knuckles',
      slot: ArmorSlot.gloves,
      rarity: ArmorRarity.rare,
      damageBonus: 0.35,
      autoAttackSpeed: 0.12,
    ),
    ArmorDef(
      id: 'thunder_gauntlets',
      name: 'Thunder Gauntlets',
      slot: ArmorSlot.gloves,
      rarity: ArmorRarity.epic,
      damageBonus: 0.55,
      critChanceBonus: 0.03,
      autoAttackSpeed: 0.16,
    ),
    ArmorDef(
      id: 'titan_fists',
      name: 'Titan Fists',
      slot: ArmorSlot.gloves,
      rarity: ArmorRarity.legendary,
      damageBonus: 0.80,
      critChanceBonus: 0.05,
      autoAttackSpeed: 0.22,
    ),
    // Boots: slower monster attacks.
    ArmorDef(
      id: 'worn_sandals',
      name: 'Worn Sandals',
      slot: ArmorSlot.boots,
      rarity: ArmorRarity.common,
      attackSlow: 0.05,
    ),
    ArmorDef(
      id: 'leather_boots',
      name: 'Leather Boots',
      slot: ArmorSlot.boots,
      rarity: ArmorRarity.uncommon,
      attackSlow: 0.08,
    ),
    ArmorDef(
      id: 'quickstep_boots',
      name: 'Quickstep Boots',
      slot: ArmorSlot.boots,
      rarity: ArmorRarity.rare,
      attackSlow: 0.12,
    ),
    ArmorDef(
      id: 'shadowstride_boots',
      name: 'Shadowstride Boots',
      slot: ArmorSlot.boots,
      rarity: ArmorRarity.epic,
      attackSlow: 0.16,
      goldBonus: 0.10,
    ),
    ArmorDef(
      id: 'windwalker_greaves',
      name: 'Windwalker Greaves',
      slot: ArmorSlot.boots,
      rarity: ArmorRarity.legendary,
      attackSlow: 0.22,
      goldBonus: 0.15,
    ),
    // Charms: gold, and the only revive.
    ArmorDef(
      id: 'copper_coin',
      name: 'Copper Coin',
      slot: ArmorSlot.charm,
      rarity: ArmorRarity.common,
      goldBonus: 0.10,
    ),
    ArmorDef(
      id: 'silver_locket',
      name: 'Silver Locket',
      slot: ArmorSlot.charm,
      rarity: ArmorRarity.uncommon,
      goldBonus: 0.20,
    ),
    ArmorDef(
      id: 'merchants_ring',
      name: "Merchant's Ring",
      slot: ArmorSlot.charm,
      rarity: ArmorRarity.rare,
      goldBonus: 0.30,
      startingGold: 50,
    ),
    ArmorDef(
      id: 'gilded_idol',
      name: 'Gilded Idol',
      slot: ArmorSlot.charm,
      rarity: ArmorRarity.epic,
      goldBonus: 0.45,
      startingGold: 100,
    ),
    ArmorDef(
      id: 'phoenix_feather',
      name: 'Phoenix Feather',
      slot: ArmorSlot.charm,
      rarity: ArmorRarity.legendary,
      goldBonus: 0.30,
      revives: 1,
    ),
  ];

  static ArmorDef? byId(String? id) {
    for (final a in all) {
      if (a.id == id) return a;
    }
    return null;
  }

  static List<ArmorDef> ofRarity(ArmorRarity r) => [
    for (final a in all)
      if (a.rarity == r) a,
  ];
}

/// A chest bought with Shards. Each item in it rolls its rarity on [odds]
/// on its own, then a random piece of that rarity.
class ChestDef {
  const ChestDef({
    required this.id,
    required this.name,
    required this.cost,
    required this.items,
    required this.odds,
  });

  final String id;
  final String name;
  final int cost;

  /// Pieces of armor inside.
  final int items;

  /// Chance of each rarity per item. Rarities not listed can't drop.
  final Map<ArmorRarity, double> odds;

  /// Best rarity this chest can hold.
  ArmorRarity get bestRarity =>
      odds.keys.reduce((a, b) => a.index > b.index ? a : b);

  /// Rolls one rarity.
  ArmorRarity rollRarity(Random random) {
    final total = odds.values.fold(0.0, (a, b) => a + b);
    var r = random.nextDouble() * total;
    for (final e in odds.entries) {
      r -= e.value;
      if (r < 0) return e.key;
    }
    return odds.keys.last;
  }

  /// Rolls every item in the chest.
  List<ArmorDef> roll(Random random) => [
    for (var i = 0; i < items; i++) _pick(random, rollRarity(random)),
  ];

  ArmorDef _pick(Random random, ArmorRarity rarity) {
    final pool = ArmorCatalog.ofRarity(rarity);
    return pool[random.nextInt(pool.length)];
  }

  @override
  String toString() => 'ChestDef($id)';
}

class ChestCatalog {
  static const wooden = ChestDef(
    id: 'wooden',
    name: 'Wooden Chest',
    cost: 15,
    items: 1,
    odds: {ArmorRarity.common: 0.80, ArmorRarity.uncommon: 0.20},
  );

  static const iron = ChestDef(
    id: 'iron',
    name: 'Iron Chest',
    cost: 40,
    items: 2,
    odds: {
      ArmorRarity.common: 0.55,
      ArmorRarity.uncommon: 0.35,
      ArmorRarity.rare: 0.10,
    },
  );

  static const golden = ChestDef(
    id: 'golden',
    name: 'Golden Chest',
    cost: 100,
    items: 3,
    odds: {
      ArmorRarity.common: 0.35,
      ArmorRarity.uncommon: 0.35,
      ArmorRarity.rare: 0.22,
      ArmorRarity.epic: 0.08,
    },
  );

  static const royal = ChestDef(
    id: 'royal',
    name: 'Royal Chest',
    cost: 250,
    items: 4,
    odds: {
      ArmorRarity.common: 0.20,
      ArmorRarity.uncommon: 0.30,
      ArmorRarity.rare: 0.30,
      ArmorRarity.epic: 0.15,
      ArmorRarity.legendary: 0.05,
    },
  );

  static const all = <ChestDef>[wooden, iron, golden, royal];
}

/// One item out of an opened chest.
class ChestDrop {
  const ChestDrop({
    required this.armor,
    required this.isNew,
    required this.equipped,
    required this.salvage,
  });

  final ArmorDef armor;

  /// False if it was already owned (then it was turned into [salvage]).
  final bool isNew;

  /// True if it is being worn after the chest was opened (its slot was
  /// empty or it beat what was worn).
  final bool equipped;

  /// Shards given back for a duplicate (0 for a new piece).
  final int salvage;
}

/// What came out of a chest.
class ChestOpening {
  const ChestOpening(this.chest, this.drops);

  final ChestDef chest;
  final List<ChestDrop> drops;

  int get salvage => drops.fold(0, (s, d) => s + d.salvage);
}

/// The old permanent upgrades (0.3 to 0.6), kept only to refund the Shards
/// spent on them when an old save loads.
class LegacyUpgrade {
  const LegacyUpgrade(this.id, this.maxLevel, this.baseCost, this.costGrowth);

  final String id;
  final int maxLevel;
  final int baseCost;
  final double costGrowth;

  /// Shards spent to reach [level].
  int spentFor(int level) {
    var total = 0;
    for (var l = 0; l < min(level, maxLevel); l++) {
      total += (baseCost * pow(costGrowth, l)).round();
    }
    return total;
  }

  static const all = <LegacyUpgrade>[
    LegacyUpgrade('sharpened_edge', 20, 5, 1.25),
    LegacyUpgrade('thick_hide', 20, 5, 1.25),
    LegacyUpgrade('lucky_strike', 10, 8, 1.35),
    LegacyUpgrade('patience', 10, 10, 1.4),
    LegacyUpgrade('second_wind', 1, 40, 1),
    LegacyUpgrade('head_start', 10, 6, 1.3),
    LegacyUpgrade('deep_pockets', 10, 6, 1.3),
  ];

  /// Shards to refund for an old save's `levels` map.
  static int refundFor(Map<dynamic, dynamic> levels) {
    var total = 0;
    for (final u in all) {
      final v = levels[u.id];
      if (v is num && v > 0) total += u.spentFor(v.toInt());
    }
    return total;
  }
}
