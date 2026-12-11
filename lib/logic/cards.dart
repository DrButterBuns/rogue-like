/// Run cards: bought in the shop, they last until the run ends.
///
/// Plain Dart. Every card is a set of numbers that [CardStats] adds up, so a
/// new card is one entry in [CardCatalog.all].
library;

enum Rarity {
  common('Common', basePrice: 30),
  uncommon('Uncommon', basePrice: 55),
  rare('Rare', basePrice: 85);

  const Rarity(this.label, {required this.basePrice});

  final String label;

  /// Shop price at the first shop, before depth scaling.
  final int basePrice;
}

/// The vault's card types. Only used for labels for now.
enum CardType {
  hero('Hero'),
  weapon('Weapon'),
  armor('Armor'),
  trinket('Trinket');

  const CardType(this.label);
  final String label;
}

class CardDef {
  const CardDef({
    required this.id,
    required this.name,
    required this.description,
    required this.rarity,
    required this.type,
    this.unique = false,
    this.damageBonus = 0,
    this.bossDamageBonus = 0,
    this.critChanceBonus = 0,
    this.critMultiplierBonus = 0,
    this.attackSlow = 0,
    this.goldBonus = 0,
    this.echoEvery = 0,
    this.damageTakenBonus = 0,
    this.damageReduction = 0,
    this.bonusMaxHp = 0,
    this.healOnKill = 0,
    this.blocksPerStage = 0,
    this.blockCounter = 0,
    this.momentumPerKill = 0,
    this.echoAlwaysCrits = false,
    this.damagePerTenGold = 0,
    this.damagePerCardKind = 0,
    this.critHeal = 0,
    this.maxHpScale = 0,
    this.savingsBoost = 0,
  });

  final String id;
  final String name;
  final String description;
  final Rarity rarity;
  final CardType type;

  /// A unique card can only be owned once, so the shop stops offering it.
  final bool unique;

  /// +0.15 means +15% tap damage. Stacks additively.
  final double damageBonus;

  /// Extra damage against bosses only.
  final double bossDamageBonus;

  /// Added to the crit chance (0.05 = +5 percentage points).
  final double critChanceBonus;

  /// Added to the crit damage multiplier (0.5 turns x2 into x2.5).
  final double critMultiplierBonus;

  /// 0.15 means monsters wait 15% longer between attacks.
  final double attackSlow;

  /// +0.25 means +25% gold from kills.
  final double goldBonus;

  /// Every Nth tap hits twice (0 = off).
  final int echoEvery;

  /// +0.15 means the hero takes 15% more damage (a curse).
  final double damageTakenBonus;

  /// 0.15 means monster hits deal 15% less. Stacks additively, capped by
  /// [Balance.maxDamageReduction].
  final double damageReduction;

  /// Extra max HP (also heals that much when bought).
  final double bonusMaxHp;

  /// Share of max HP healed after every kill (0.08 = 8%).
  final double healOnKill;

  /// Monster hits fully blocked at the start of every stage.
  final int blocksPerStage;

  /// A blocked hit strikes back for this many times the tap damage.
  final double blockCounter;

  /// +0.06 means +6% tap damage for every kill in a row without taking a
  /// hit (blocked hits don't count). Up to [CardStats.maxMomentumStacks].
  final double momentumPerKill;

  /// The second hit of an Echo tap is always a crit.
  final bool echoAlwaysCrits;

  /// +0.03 means +3% tap damage for every 10 gold carried (up to 150 gold).
  final double damagePerTenGold;

  /// +0.04 means +4% tap damage for every different card owned.
  final double damagePerCardKind;

  /// Share of max HP healed by every critical tap.
  final double critHeal;

  /// -0.4 means 40% less max HP (before flat bonuses).
  final double maxHpScale;

  /// Each point adds the base savings again (rate and cap).
  final int savingsBoost;

  /// Combo cards say what they work well with on the shop tile.
  String? get comboHint => switch (id) {
    'buckler' => 'Combo: Momentum, Iron Guard',
    'momentum' => 'Combo: Spiked Buckler, Hourglass',
    'storm_edge' => 'Combo: Echo Strike, Brutal Edge',
    'hoarders_blade' => 'Combo: Piggy Bank, Coin Purse',
    'piggy_bank' => "Combo: Hoarder's Blade",
    'collectors_charm' => 'Combo: a deck of all different cards',
    'vampiric_fang' => 'Combo: Keen Eye, Glass Cannon',
    'glass_cannon' => 'Combo: Vampiric Fang, Troll Blood',
    _ => null,
  };

  @override
  String toString() => 'CardDef($id)';
}

class CardCatalog {
  /// Vault card: 03 Content/Cards/Whetstone.
  static const whetstone = CardDef(
    id: 'whetstone',
    name: 'Whetstone',
    description: '+15% tap damage.',
    rarity: Rarity.common,
    type: CardType.weapon,
    damageBonus: 0.15,
  );

  static const keenEye = CardDef(
    id: 'keen_eye',
    name: 'Keen Eye',
    description: '+5% crit chance.',
    rarity: Rarity.common,
    type: CardType.hero,
    critChanceBonus: 0.05,
  );

  static const hourglass = CardDef(
    id: 'hourglass',
    name: 'Hourglass',
    description: 'Monsters attack 12% slower (all slow caps at 50%).',
    rarity: Rarity.common,
    type: CardType.trinket,
    attackSlow: 0.12,
  );

  static const coinPurse = CardDef(
    id: 'coin_purse',
    name: 'Coin Purse',
    description: '+25% gold from kills.',
    rarity: Rarity.common,
    type: CardType.trinket,
    goldBonus: 0.25,
  );

  /// Vault card: 03 Content/Cards/Echo Strike.
  static const echoStrike = CardDef(
    id: 'echo_strike',
    name: 'Echo Strike',
    description: 'Every 10th tap hits twice.',
    rarity: Rarity.uncommon,
    type: CardType.weapon,
    unique: true,
    echoEvery: 10,
  );

  static const brutalEdge = CardDef(
    id: 'brutal_edge',
    name: 'Brutal Edge',
    description: 'Crits deal x2.5 instead of x2.',
    rarity: Rarity.uncommon,
    type: CardType.weapon,
    critMultiplierBonus: 0.5,
  );

  static const giantSlayer = CardDef(
    id: 'giant_slayer',
    name: 'Giant Slayer',
    description: '+40% damage against bosses.',
    rarity: Rarity.uncommon,
    type: CardType.weapon,
    bossDamageBonus: 0.4,
  );

  /// Vault card: 03 Content/Cards/Greedy Gauntlet.
  static const greedyGauntlet = CardDef(
    id: 'greedy_gauntlet',
    name: 'Greedy Gauntlet',
    description: '+50% gold from kills, but you take +15% damage.',
    rarity: Rarity.rare,
    type: CardType.trinket,
    unique: true,
    goldBonus: 0.5,
    damageTakenBonus: 0.15,
  );

  static const ironSkin = CardDef(
    id: 'iron_skin',
    name: 'Iron Skin',
    description: 'Take 15% less damage (caps at 50%).',
    rarity: Rarity.common,
    type: CardType.armor,
    damageReduction: 0.15,
  );

  static const trollBlood = CardDef(
    id: 'troll_blood',
    name: 'Troll Blood',
    description: 'Heal 8% of max HP after every kill.',
    rarity: Rarity.common,
    type: CardType.hero,
    healOnKill: 0.08,
  );

  static const vitalCharm = CardDef(
    id: 'vital_charm',
    name: 'Vital Charm',
    description: '+30 max HP.',
    rarity: Rarity.common,
    type: CardType.armor,
    bonusMaxHp: 30,
  );

  /// The vault's Armor example: "Block the first hit each stage". Blocks
  /// no longer stack (max 1 per stage), so the card also hits back.
  static const buckler = CardDef(
    id: 'buckler',
    name: 'Spiked Buckler',
    description:
        'Block the first monster hit every stage. Blocks hit back for 3x '
        'tap damage.',
    rarity: Rarity.uncommon,
    type: CardType.armor,
    unique: true,
    blocksPerStage: 1,
    blockCounter: 3,
  );

  // Combo cards (0.9.0): weak alone, strong with the right partners.

  static const momentum = CardDef(
    id: 'momentum',
    name: 'Momentum',
    description:
        '+6% tap damage for every kill in a row without getting hit '
        '(max +60%). Blocked hits keep the streak.',
    rarity: Rarity.rare,
    type: CardType.hero,
    unique: true,
    momentumPerKill: 0.06,
  );

  static const stormEdge = CardDef(
    id: 'storm_edge',
    name: 'Storm Edge',
    description: 'Every 12th tap hits twice, and that second hit always crits.',
    rarity: Rarity.rare,
    type: CardType.weapon,
    unique: true,
    echoEvery: 12,
    echoAlwaysCrits: true,
  );

  static const hoardersBlade = CardDef(
    id: 'hoarders_blade',
    name: "Hoarder's Blade",
    description: '+3% tap damage for every 10 gold you carry (max +45%).',
    rarity: Rarity.uncommon,
    type: CardType.weapon,
    unique: true,
    damagePerTenGold: 0.03,
  );

  static const piggyBank = CardDef(
    id: 'piggy_bank',
    name: 'Piggy Bank',
    description: 'Savings pay double: 2 gold per 10 carried, up to 20.',
    rarity: Rarity.common,
    type: CardType.trinket,
    unique: true,
    savingsBoost: 1,
  );

  static const collectorsCharm = CardDef(
    id: 'collectors_charm',
    name: "Collector's Charm",
    description: '+5% tap damage for every different card you own.',
    rarity: Rarity.uncommon,
    type: CardType.trinket,
    unique: true,
    damagePerCardKind: 0.05,
  );

  static const vampiricFang = CardDef(
    id: 'vampiric_fang',
    name: 'Vampiric Fang',
    description: 'Every crit heals 2% of max HP.',
    rarity: Rarity.uncommon,
    type: CardType.hero,
    unique: true,
    critHeal: 0.02,
  );

  static const glassCannon = CardDef(
    id: 'glass_cannon',
    name: 'Glass Cannon',
    description: '+60% tap damage, but 40% less max HP.',
    rarity: Rarity.rare,
    type: CardType.hero,
    unique: true,
    damageBonus: 0.6,
    maxHpScale: -0.4,
  );

  static const ogreGrip = CardDef(
    id: 'ogre_grip',
    name: 'Ogre Grip',
    description: '+40% tap damage.',
    rarity: Rarity.rare,
    type: CardType.hero,
    damageBonus: 0.4,
  );

  static const all = <CardDef>[
    whetstone,
    keenEye,
    hourglass,
    coinPurse,
    echoStrike,
    brutalEdge,
    giantSlayer,
    greedyGauntlet,
    ogreGrip,
    ironSkin,
    trollBlood,
    vitalCharm,
    buckler,
    momentum,
    stormEdge,
    hoardersBlade,
    piggyBank,
    collectorsCharm,
    vampiricFang,
    glassCannon,
  ];

  static CardDef byId(String id) => all.firstWhere((c) => c.id == id);
}

/// [cards] with duplicates merged, in the order each card was first bought.
/// Used to show "Whetstone x2" instead of the same card twice.
List<({CardDef card, int count})> groupCards(Iterable<CardDef> cards) {
  final counts = <String, int>{};
  final order = <CardDef>[];
  for (final c in cards) {
    if (!counts.containsKey(c.id)) order.add(c);
    counts[c.id] = (counts[c.id] ?? 0) + 1;
  }
  return [for (final c in order) (card: c, count: counts[c.id]!)];
}

/// The combined effect of every card the player owns.
class CardStats {
  const CardStats({
    this.damageBonus = 0,
    this.bossDamageBonus = 0,
    this.critChanceBonus = 0,
    this.critMultiplierBonus = 0,
    this.attackSlow = 0,
    this.goldBonus = 0,
    this.echoEvery = 0,
    this.damageTakenBonus = 0,
    this.damageReduction = 0,
    this.bonusMaxHp = 0,
    this.healOnKill = 0,
    this.blocksPerStage = 0,
    this.blockCounter = 0,
    this.momentumPerKill = 0,
    this.echoAlwaysCrits = false,
    this.damagePerTenGold = 0,
    this.damagePerCardKind = 0,
    this.cardKinds = 0,
    this.critHeal = 0,
    this.maxHpScale = 0,
    this.savingsBoost = 0,
  });

  /// Momentum stops growing after this many kills in a row.
  static const maxMomentumStacks = 10;

  /// Hoarder's Blade counts at most this many tens of gold.
  static const maxHoardSteps = 15;

  factory CardStats.of(Iterable<CardDef> cards) {
    var damage = 0.0, boss = 0.0, crit = 0.0, critMult = 0.0;
    var slow = 0.0, gold = 0.0;
    var echo = 0;
    var taken = 0.0, reduction = 0.0, maxHp = 0.0, heal = 0.0;
    var blocks = 0;
    var counter = 0.0, momentum = 0.0, perGold = 0.0, perKind = 0.0;
    var critHeal = 0.0, hpScale = 0.0;
    var echoCrits = false;
    var savings = 0;
    final kinds = <String>{};
    for (final c in cards) {
      kinds.add(c.id);
      counter += c.blockCounter;
      momentum += c.momentumPerKill;
      perGold += c.damagePerTenGold;
      perKind += c.damagePerCardKind;
      critHeal += c.critHeal;
      hpScale += c.maxHpScale;
      savings += c.savingsBoost;
      echoCrits = echoCrits || c.echoAlwaysCrits;
      taken += c.damageTakenBonus;
      reduction += c.damageReduction;
      maxHp += c.bonusMaxHp;
      heal += c.healOnKill;
      blocks += c.blocksPerStage;
      damage += c.damageBonus;
      boss += c.bossDamageBonus;
      crit += c.critChanceBonus;
      critMult += c.critMultiplierBonus;
      slow += c.attackSlow;
      gold += c.goldBonus;
      if (c.echoEvery > 0 && (echo == 0 || c.echoEvery < echo)) {
        echo = c.echoEvery;
      }
    }
    return CardStats(
      damageBonus: damage,
      bossDamageBonus: boss,
      critChanceBonus: crit,
      critMultiplierBonus: critMult,
      attackSlow: slow,
      goldBonus: gold,
      echoEvery: echo,
      damageTakenBonus: taken,
      damageReduction: reduction,
      bonusMaxHp: maxHp,
      healOnKill: heal,
      blocksPerStage: blocks,
      blockCounter: counter,
      momentumPerKill: momentum,
      echoAlwaysCrits: echoCrits,
      damagePerTenGold: perGold,
      damagePerCardKind: perKind,
      cardKinds: kinds.length,
      critHeal: critHeal,
      maxHpScale: hpScale,
      savingsBoost: savings,
    );
  }

  static const none = CardStats();

  final double damageBonus;
  final double bossDamageBonus;
  final double critChanceBonus;
  final double critMultiplierBonus;
  final double attackSlow;
  final double goldBonus;
  final int echoEvery;
  final double damageTakenBonus;
  final double damageReduction;
  final double bonusMaxHp;
  final double healOnKill;
  final int blocksPerStage;
  final double blockCounter;
  final double momentumPerKill;
  final bool echoAlwaysCrits;
  final double damagePerTenGold;
  final double damagePerCardKind;

  /// Different cards owned (duplicates count once).
  final int cardKinds;
  final double critHeal;
  final double maxHpScale;
  final int savingsBoost;
}
