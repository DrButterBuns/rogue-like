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
  common('Common', 3, 25),
  uncommon('Uncommon', 8, 70),
  rare('Rare', 20, 180),
  epic('Epic', 50, 450),
  legendary('Legendary', 120, 1200);

  const ArmorRarity(this.label, this.salvageShards, this.shopPrice);
  final String label;

  /// Shards to buy a piece of this rarity outright in the armor shop.
  final int shopPrice;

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
    this.damageReduction = 0,
    this.healOnKill = 0,
    this.critMultiplierBonus = 0,
    this.bossDamageBonus = 0,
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

  /// 0.05 means monster hits deal 5% less (shares the card cap).
  final double damageReduction;

  /// Share of max HP healed after every kill.
  final double healOnKill;

  /// Added to the crit damage multiplier (0.2 turns x2 into x2.2).
  final double critMultiplierBonus;

  /// Extra damage against bosses.
  final double bossDamageBonus;

  /// Each effect as a short line, e.g. ["+20% tap damage", "+2% crit chance"].
  List<String> get effects => [
    if (damageBonus > 0) '+${_pct(damageBonus)} tap damage',
    if (maxHpBonus > 0) '+${_pct(maxHpBonus)} max HP',
    if (critChanceBonus > 0) '+${_pct(critChanceBonus)} crit chance',
    if (critMultiplierBonus > 0) 'Crits deal +${critMultiplierBonus}x',
    if (bossDamageBonus > 0) '+${_pct(bossDamageBonus)} damage to bosses',
    if (damageReduction > 0) 'Take ${_pct(damageReduction)} less damage',
    if (healOnKill > 0) 'Heal ${_pct(healOnKill)} max HP per kill',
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

/// Every piece of armor. Two lines per slot (0.11.0 added the second), one
/// piece per rarity in each line.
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
    // 0.11.0 second line. Helms: crit damage and bosses.
    ArmorDef(
      id: 'bandana',
      name: 'Bandana',
      slot: ArmorSlot.helm,
      rarity: ArmorRarity.common,
      critMultiplierBonus: 0.1,
    ),
    ArmorDef(
      id: 'horned_helm',
      name: 'Horned Helm',
      slot: ArmorSlot.helm,
      rarity: ArmorRarity.uncommon,
      critMultiplierBonus: 0.2,
      bossDamageBonus: 0.05,
    ),
    ArmorDef(
      id: 'wolf_skull_helm',
      name: 'Wolf Skull Helm',
      slot: ArmorSlot.helm,
      rarity: ArmorRarity.rare,
      critMultiplierBonus: 0.3,
      bossDamageBonus: 0.10,
    ),
    ArmorDef(
      id: 'dread_visage',
      name: 'Dread Visage',
      slot: ArmorSlot.helm,
      rarity: ArmorRarity.epic,
      critMultiplierBonus: 0.45,
      bossDamageBonus: 0.15,
      critChanceBonus: 0.03,
    ),
    ArmorDef(
      id: 'slayers_halo',
      name: "Slayer's Halo",
      slot: ArmorSlot.helm,
      rarity: ArmorRarity.legendary,
      critMultiplierBonus: 0.6,
      bossDamageBonus: 0.25,
      critChanceBonus: 0.05,
    ),
    // Chestplates: damage reduction.
    ArmorDef(
      id: 'hide_jerkin',
      name: 'Hide Jerkin',
      slot: ArmorSlot.chest,
      rarity: ArmorRarity.common,
      damageReduction: 0.03,
    ),
    ArmorDef(
      id: 'scale_vest',
      name: 'Scale Vest',
      slot: ArmorSlot.chest,
      rarity: ArmorRarity.uncommon,
      damageReduction: 0.05,
      maxHpBonus: 0.05,
    ),
    ArmorDef(
      id: 'knights_plate',
      name: "Knight's Plate",
      slot: ArmorSlot.chest,
      rarity: ArmorRarity.rare,
      damageReduction: 0.08,
      maxHpBonus: 0.10,
    ),
    ArmorDef(
      id: 'obsidian_carapace',
      name: 'Obsidian Carapace',
      slot: ArmorSlot.chest,
      rarity: ArmorRarity.epic,
      damageReduction: 0.12,
      maxHpBonus: 0.15,
    ),
    ArmorDef(
      id: 'aegis_of_dawn',
      name: 'Aegis of Dawn',
      slot: ArmorSlot.chest,
      rarity: ArmorRarity.legendary,
      damageReduction: 0.15,
      maxHpBonus: 0.25,
      healOnKill: 0.01,
    ),
    // Gloves: crits.
    ArmorDef(
      id: 'archers_bracers',
      name: "Archer's Bracers",
      slot: ArmorSlot.gloves,
      rarity: ArmorRarity.common,
      autoAttackSpeed: 0.10,
    ),
    ArmorDef(
      id: 'duelist_gloves',
      name: 'Duelist Gloves',
      slot: ArmorSlot.gloves,
      rarity: ArmorRarity.uncommon,
      damageBonus: 0.08,
      critChanceBonus: 0.03,
    ),
    ArmorDef(
      id: 'viper_grips',
      name: 'Viper Grips',
      slot: ArmorSlot.gloves,
      rarity: ArmorRarity.rare,
      damageBonus: 0.15,
      critChanceBonus: 0.05,
      autoAttackSpeed: 0.05,
    ),
    ArmorDef(
      id: 'bloodfist_wraps',
      name: 'Bloodfist Wraps',
      slot: ArmorSlot.gloves,
      rarity: ArmorRarity.epic,
      damageBonus: 0.30,
      critMultiplierBonus: 0.2,
      healOnKill: 0.01,
    ),
    ArmorDef(
      id: 'godhand_gauntlets',
      name: 'Godhand Gauntlets',
      slot: ArmorSlot.gloves,
      rarity: ArmorRarity.legendary,
      damageBonus: 0.50,
      critMultiplierBonus: 0.3,
      autoAttackSpeed: 0.30,
    ),
    // Boots: speed both ways.
    ArmorDef(
      id: 'soft_moccasins',
      name: 'Soft Moccasins',
      slot: ArmorSlot.boots,
      rarity: ArmorRarity.common,
      attackSlow: 0.03,
      autoAttackSpeed: 0.04,
    ),
    ArmorDef(
      id: 'ranger_boots',
      name: 'Ranger Boots',
      slot: ArmorSlot.boots,
      rarity: ArmorRarity.uncommon,
      attackSlow: 0.05,
      autoAttackSpeed: 0.06,
    ),
    ArmorDef(
      id: 'stormstep_boots',
      name: 'Stormstep Boots',
      slot: ArmorSlot.boots,
      rarity: ArmorRarity.rare,
      attackSlow: 0.08,
      autoAttackSpeed: 0.10,
    ),
    ArmorDef(
      id: 'phantom_treads',
      name: 'Phantom Treads',
      slot: ArmorSlot.boots,
      rarity: ArmorRarity.epic,
      attackSlow: 0.12,
      autoAttackSpeed: 0.14,
      damageReduction: 0.03,
    ),
    ArmorDef(
      id: 'comet_boots',
      name: 'Comet Boots',
      slot: ArmorSlot.boots,
      rarity: ArmorRarity.legendary,
      attackSlow: 0.16,
      autoAttackSpeed: 0.20,
      damageBonus: 0.10,
    ),
    // Charms: healing.
    ArmorDef(
      id: 'herb_pendant',
      name: 'Herb Pendant',
      slot: ArmorSlot.charm,
      rarity: ArmorRarity.common,
      healOnKill: 0.01,
    ),
    ArmorDef(
      id: 'bone_totem',
      name: 'Bone Totem',
      slot: ArmorSlot.charm,
      rarity: ArmorRarity.uncommon,
      healOnKill: 0.02,
    ),
    ArmorDef(
      id: 'troll_heart_amulet',
      name: 'Troll Heart Amulet',
      slot: ArmorSlot.charm,
      rarity: ArmorRarity.rare,
      healOnKill: 0.03,
      maxHpBonus: 0.10,
    ),
    ArmorDef(
      id: 'starlight_pendant',
      name: 'Starlight Pendant',
      slot: ArmorSlot.charm,
      rarity: ArmorRarity.epic,
      healOnKill: 0.03,
      critChanceBonus: 0.03,
      goldBonus: 0.20,
    ),
    ArmorDef(
      id: 'heart_of_the_mountain',
      name: 'Heart of the Mountain',
      slot: ArmorSlot.charm,
      rarity: ArmorRarity.legendary,
      healOnKill: 0.04,
      damageReduction: 0.10,
      maxHpBonus: 0.20,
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

/// The armor shop: three pieces for sale outright with Shards. The stock
/// changes every [rotation] on the real clock (at 00:00, 06:00, 12:00 and
/// 18:00 UTC) and is the same for everyone at the same time.
class ArmorShop {
  static const rotation = Duration(hours: 6);

  /// Pieces for sale at once.
  static const offerCount = 3;

  /// How likely each rarity is to be in stock. Legendaries are rare.
  static const rarityWeights = {
    ArmorRarity.common: 30.0,
    ArmorRarity.uncommon: 30.0,
    ArmorRarity.rare: 22.0,
    ArmorRarity.epic: 13.0,
    ArmorRarity.legendary: 5.0,
  };

  /// Which 6-hour window [now] falls in (counted from 1970).
  static int windowOf(DateTime now) =>
      now.millisecondsSinceEpoch ~/ rotation.inMilliseconds;

  /// When the stock changes next.
  static DateTime nextRotation(DateTime now) =>
      DateTime.fromMillisecondsSinceEpoch(
        (windowOf(now) + 1) * rotation.inMilliseconds,
        isUtc: true,
      );

  /// Time left until [nextRotation].
  static Duration timeLeft(DateTime now) =>
      nextRotation(now).difference(now.toUtc());

  /// The pieces for sale at [now]: three different pieces, picked from a
  /// seed made from the window, so the stock only changes on rotation.
  static List<ArmorDef> offersAt(DateTime now) => offersFor(windowOf(now));

  static List<ArmorDef> offersFor(int window) {
    final random = Random(window * 7919 + 104729);
    final pool = [...ArmorCatalog.all];
    final picked = <ArmorDef>[];
    while (picked.length < offerCount && pool.isNotEmpty) {
      final available = {for (final a in pool) a.rarity};
      final total = available.fold(0.0, (s, r) => s + rarityWeights[r]!);
      var roll = random.nextDouble() * total;
      var rarity = available.first;
      for (final r in ArmorRarity.values) {
        if (!available.contains(r)) continue;
        roll -= rarityWeights[r]!;
        if (roll < 0) {
          rarity = r;
          break;
        }
      }
      final ofRarity = [
        for (final a in pool)
          if (a.rarity == rarity) a,
      ];
      final a = ofRarity[random.nextInt(ofRarity.length)];
      picked.add(a);
      pool.remove(a);
    }
    return picked;
  }

  /// Shards to buy [a] outright.
  static int priceOf(ArmorDef a) => a.rarity.shopPrice;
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
    this.potionChance = 0,
  });

  final String id;
  final String name;
  final int cost;

  /// Pieces of armor inside.
  final int items;

  /// Chance of each rarity per item. Rarities not listed can't drop.
  final Map<ArmorRarity, double> odds;

  /// Chance that an Energy Potion is in the chest as well as its armor
  /// (0.16.0). Only the better chests have one.
  final double potionChance;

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
    cost: 20,
    items: 1,
    odds: {ArmorRarity.common: 0.80, ArmorRarity.uncommon: 0.20},
  );

  static const iron = ChestDef(
    id: 'iron',
    name: 'Iron Chest',
    cost: 50,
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
    cost: 130,
    items: 3,
    odds: {
      ArmorRarity.common: 0.35,
      ArmorRarity.uncommon: 0.35,
      ArmorRarity.rare: 0.22,
      ArmorRarity.epic: 0.08,
    },
    potionChance: 0.04,
  );

  static const royal = ChestDef(
    id: 'royal',
    name: 'Royal Chest',
    cost: 320,
    items: 4,
    odds: {
      ArmorRarity.common: 0.20,
      ArmorRarity.uncommon: 0.30,
      ArmorRarity.rare: 0.30,
      ArmorRarity.epic: 0.15,
      ArmorRarity.legendary: 0.05,
    },
    potionChance: 0.10,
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
  const ChestOpening(this.chest, this.drops, {this.potions = 0});

  final ChestDef chest;
  final List<ChestDrop> drops;

  /// Energy Potions found in it (0 or 1).
  final int potions;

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
