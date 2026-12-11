/// Run cards: bought in the shop, they last until the run ends.
///
/// Two kinds (0.10.0):
/// - Deck cards: strong, with special rules (gold engines, combos,
///   abilities). At most [Balance.cardSlots] held, each one only once.
/// - Basic cards: cheap flat stats with no limit, but each one bought makes
///   the next cost more ([Balance.basicPrice]).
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

/// Deck cards take one of the 6 slots; basic cards stack without limit.
enum CardKind {
  deck('Deck'),
  basic('Basic');

  const CardKind(this.label);
  final String label;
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
    this.kind = CardKind.deck,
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
    this.autoAttackSpeed = 0,
    this.autoAttackHits = 0,
    this.doubleGoldEvery = 0,
    this.critCallsCompanion = false,
  });

  final String id;
  final String name;
  final String description;
  final Rarity rarity;
  final CardType type;

  final CardKind kind;

  bool get isBasic => kind == CardKind.basic;

  /// Deck cards can only be owned once, so the shop stops offering them.
  bool get unique => kind == CardKind.deck;

  /// "Uncommon Weapon" for deck cards, "Basic Weapon" for basic ones.
  String get label =>
      isBasic ? 'Basic ${type.label}' : '${rarity.label} ${type.label}';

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

  /// 0.10 means the hero's auto attack comes 10% more often.
  final double autoAttackSpeed;

  /// Extra hits per auto attack (Twin Strikes: 1, so it hits twice).
  final int autoAttackHits;

  /// Every Nth kill of the run pays double gold (0 = off).
  final int doubleGoldEvery;

  /// Critical hits make the companion act at once (Pack Tactics).
  final bool critCallsCompanion;

  /// Combo cards say what they work well with on the shop tile.
  String? get comboHint => switch (id) {
    'buckler' => 'Combo: Momentum, Iron Guard',
    'momentum' => 'Combo: Spiked Buckler, Hourglass',
    'storm_edge' => 'Combo: Echo Strike, Brutal Edge',
    'hoarders_blade' => 'Combo: Piggy Bank, Coin Purse',
    'piggy_bank' => "Combo: Hoarder's Blade",
    'collectors_charm' => 'Combo: a deck of all different cards',
    'vampiric_fang' => 'Combo: Keen Eye, Pack Tactics',
    'glass_cannon' => 'Combo: Vampiric Fang, Troll Blood',
    'twin_strikes' => 'Combo: Quick Hands, Pack Tactics',
    'pack_tactics' => 'Combo: Keen Eye, Twin Strikes',
    'lucky_streak' => 'Combo: Coin Purse, Hoarder\'s Blade',
    'coin_purse' => 'Combo: Lucky Streak, Piggy Bank',
    _ => null,
  };

  @override
  String toString() => 'CardDef($id)';
}

class CardCatalog {
  // Basic cards: flat stats, no slot limit, price rises with each one.

  /// Vault card: 03 Content/Cards/Whetstone.
  static const whetstone = CardDef(
    id: 'whetstone',
    name: 'Whetstone',
    description: '+8% tap damage.',
    rarity: Rarity.common,
    type: CardType.weapon,
    kind: CardKind.basic,
    damageBonus: 0.08,
  );

  static const keenEye = CardDef(
    id: 'keen_eye',
    name: 'Keen Eye',
    description: '+2% crit chance.',
    rarity: Rarity.common,
    type: CardType.hero,
    kind: CardKind.basic,
    critChanceBonus: 0.02,
  );

  static const quickHands = CardDef(
    id: 'quick_hands',
    name: 'Quick Hands',
    description: 'Auto attacks 8% faster (caps at twice as fast).',
    rarity: Rarity.common,
    type: CardType.hero,
    kind: CardKind.basic,
    autoAttackSpeed: 0.08,
  );

  static const hourglass = CardDef(
    id: 'hourglass',
    name: 'Hourglass',
    description: 'Monsters attack 5% slower (all slow caps at 50%).',
    rarity: Rarity.common,
    type: CardType.trinket,
    kind: CardKind.basic,
    attackSlow: 0.05,
  );

  static const brutalEdge = CardDef(
    id: 'brutal_edge',
    name: 'Brutal Edge',
    description: 'Crits deal +0.2x more damage.',
    rarity: Rarity.common,
    type: CardType.weapon,
    kind: CardKind.basic,
    critMultiplierBonus: 0.2,
  );

  static const giantSlayer = CardDef(
    id: 'giant_slayer',
    name: 'Giant Slayer',
    description: '+15% damage against bosses.',
    rarity: Rarity.common,
    type: CardType.weapon,
    kind: CardKind.basic,
    bossDamageBonus: 0.15,
  );

  static const ironSkin = CardDef(
    id: 'iron_skin',
    name: 'Iron Skin',
    description: 'Take 5% less damage (caps at 50%).',
    rarity: Rarity.common,
    type: CardType.armor,
    kind: CardKind.basic,
    damageReduction: 0.05,
  );

  static const trollBlood = CardDef(
    id: 'troll_blood',
    name: 'Troll Blood',
    description: 'Heal 3% of max HP after every kill.',
    rarity: Rarity.common,
    type: CardType.hero,
    kind: CardKind.basic,
    healOnKill: 0.03,
  );

  static const vitalCharm = CardDef(
    id: 'vital_charm',
    name: 'Vital Charm',
    description: '+12 max HP.',
    rarity: Rarity.common,
    type: CardType.armor,
    kind: CardKind.basic,
    bonusMaxHp: 12,
  );

  // Deck cards: one of each, 6 slots, special rules.

  static const coinPurse = CardDef(
    id: 'coin_purse',
    name: 'Coin Purse',
    description: '+25% gold from kills.',
    rarity: Rarity.common,
    type: CardType.trinket,
    goldBonus: 0.25,
  );

  static const piggyBank = CardDef(
    id: 'piggy_bank',
    name: 'Piggy Bank',
    description: 'Savings pay double: 2 gold per 10 carried, up to 20.',
    rarity: Rarity.common,
    type: CardType.trinket,
    savingsBoost: 1,
  );

  static const luckyStreak = CardDef(
    id: 'lucky_streak',
    name: 'Lucky Streak',
    description: 'Every 5th kill pays double gold.',
    rarity: Rarity.common,
    type: CardType.trinket,
    doubleGoldEvery: 5,
  );

  /// Vault card: 03 Content/Cards/Echo Strike.
  static const echoStrike = CardDef(
    id: 'echo_strike',
    name: 'Echo Strike',
    description: 'Every 10th tap hits twice.',
    rarity: Rarity.uncommon,
    type: CardType.weapon,
    echoEvery: 10,
  );

  /// The vault's Armor example: "Block the first hit each stage". Blocks
  /// don't stack (max 1 per stage), so the card also hits back.
  static const buckler = CardDef(
    id: 'buckler',
    name: 'Spiked Buckler',
    description:
        'Block the first monster hit every stage. Blocks hit back for 3x '
        'tap damage.',
    rarity: Rarity.uncommon,
    type: CardType.armor,
    blocksPerStage: 1,
    blockCounter: 3,
  );

  static const hoardersBlade = CardDef(
    id: 'hoarders_blade',
    name: "Hoarder's Blade",
    description: '+3% tap damage for every 10 gold you carry (max +45%).',
    rarity: Rarity.uncommon,
    type: CardType.weapon,
    damagePerTenGold: 0.03,
  );

  static const collectorsCharm = CardDef(
    id: 'collectors_charm',
    name: "Collector's Charm",
    description: '+5% tap damage for every different card you own.',
    rarity: Rarity.uncommon,
    type: CardType.trinket,
    damagePerCardKind: 0.05,
  );

  static const vampiricFang = CardDef(
    id: 'vampiric_fang',
    name: 'Vampiric Fang',
    description: 'Every crit heals 2% of max HP.',
    rarity: Rarity.uncommon,
    type: CardType.hero,
    critHeal: 0.02,
  );

  static const packTactics = CardDef(
    id: 'pack_tactics',
    name: 'Pack Tactics',
    description: 'Every crit makes your companion attack or heal at once.',
    rarity: Rarity.uncommon,
    type: CardType.hero,
    critCallsCompanion: true,
  );

  /// Vault card: 03 Content/Cards/Greedy Gauntlet.
  static const greedyGauntlet = CardDef(
    id: 'greedy_gauntlet',
    name: 'Greedy Gauntlet',
    description: '+50% gold from kills, but you take +15% damage.',
    rarity: Rarity.rare,
    type: CardType.trinket,
    goldBonus: 0.5,
    damageTakenBonus: 0.15,
  );

  static const momentum = CardDef(
    id: 'momentum',
    name: 'Momentum',
    description:
        '+6% tap damage for every kill in a row without getting hit '
        '(max +60%). Blocked hits keep the streak.',
    rarity: Rarity.rare,
    type: CardType.hero,
    momentumPerKill: 0.06,
  );

  static const stormEdge = CardDef(
    id: 'storm_edge',
    name: 'Storm Edge',
    description: 'Every 12th tap hits twice, and that second hit always crits.',
    rarity: Rarity.rare,
    type: CardType.weapon,
    echoEvery: 12,
    echoAlwaysCrits: true,
  );

  static const glassCannon = CardDef(
    id: 'glass_cannon',
    name: 'Glass Cannon',
    description: '+60% tap damage, but 40% less max HP.',
    rarity: Rarity.rare,
    type: CardType.hero,
    damageBonus: 0.6,
    maxHpScale: -0.4,
  );

  static const twinStrikes = CardDef(
    id: 'twin_strikes',
    name: 'Twin Strikes',
    description: 'Your auto attack hits twice, and comes 20% faster.',
    rarity: Rarity.rare,
    type: CardType.weapon,
    autoAttackHits: 1,
    autoAttackSpeed: 0.2,
  );

  /// Flat stats, no limit, rising price.
  static const basics = <CardDef>[
    whetstone,
    keenEye,
    quickHands,
    hourglass,
    brutalEdge,
    giantSlayer,
    ironSkin,
    trollBlood,
    vitalCharm,
  ];

  /// Special rules, 6 slots, one of each.
  static const deck = <CardDef>[
    coinPurse,
    piggyBank,
    luckyStreak,
    echoStrike,
    buckler,
    hoardersBlade,
    collectorsCharm,
    vampiricFang,
    packTactics,
    greedyGauntlet,
    momentum,
    stormEdge,
    glassCannon,
    twinStrikes,
  ];

  static const all = <CardDef>[...basics, ...deck];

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
    this.autoAttackSpeed = 0,
    this.autoAttackHits = 0,
    this.doubleGoldEvery = 0,
    this.critCallsCompanion = false,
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
    var autoSpeed = 0.0, autoHits = 0, doubleGold = 0;
    var critCompanion = false;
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
      autoSpeed += c.autoAttackSpeed;
      autoHits += c.autoAttackHits;
      critCompanion = critCompanion || c.critCallsCompanion;
      if (c.doubleGoldEvery > 0 &&
          (doubleGold == 0 || c.doubleGoldEvery < doubleGold)) {
        doubleGold = c.doubleGoldEvery;
      }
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
      autoAttackSpeed: autoSpeed,
      autoAttackHits: autoHits,
      doubleGoldEvery: doubleGold,
      critCallsCompanion: critCompanion,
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
  final double autoAttackSpeed;
  final int autoAttackHits;
  final int doubleGoldEvery;
  final bool critCallsCompanion;
}
