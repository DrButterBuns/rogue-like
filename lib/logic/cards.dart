/// Run cards: bought in the shop, they last until the run ends.
///
/// Plain Dart. Every card is a set of numbers that [CardStats] adds up, so a
/// new card is one entry in [CardCatalog.all].
library;

enum Rarity {
  common('Common', basePrice: 40),
  uncommon('Uncommon', basePrice: 90),
  rare('Rare', basePrice: 150);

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
    this.bonusSeconds = 0,
    this.goldBonus = 0,
    this.echoEvery = 0,
    this.damageTakenBonus = 0,
    this.damageReduction = 0,
    this.bonusMaxHp = 0,
    this.healOnKill = 0,
    this.blocksPerStage = 0,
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

  /// Seconds added to (or, if negative, taken from) every stage timer.
  final double bonusSeconds;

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
    description: '+2 seconds on every stage timer.',
    rarity: Rarity.common,
    type: CardType.trinket,
    bonusSeconds: 2,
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
    description: 'Take 15% less damage.',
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

  /// The vault's Armor example: "Block the first hit each stage".
  static const buckler = CardDef(
    id: 'buckler',
    name: 'Buckler',
    description: 'Block the first monster hit every stage.',
    rarity: Rarity.uncommon,
    type: CardType.armor,
    unique: true,
    blocksPerStage: 1,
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
    this.bonusSeconds = 0,
    this.goldBonus = 0,
    this.echoEvery = 0,
    this.damageTakenBonus = 0,
    this.damageReduction = 0,
    this.bonusMaxHp = 0,
    this.healOnKill = 0,
    this.blocksPerStage = 0,
  });

  factory CardStats.of(Iterable<CardDef> cards) {
    var damage = 0.0, boss = 0.0, crit = 0.0, critMult = 0.0;
    var seconds = 0.0, gold = 0.0;
    var echo = 0;
    var taken = 0.0, reduction = 0.0, maxHp = 0.0, heal = 0.0;
    var blocks = 0;
    for (final c in cards) {
      taken += c.damageTakenBonus;
      reduction += c.damageReduction;
      maxHp += c.bonusMaxHp;
      heal += c.healOnKill;
      blocks += c.blocksPerStage;
      damage += c.damageBonus;
      boss += c.bossDamageBonus;
      crit += c.critChanceBonus;
      critMult += c.critMultiplierBonus;
      seconds += c.bonusSeconds;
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
      bonusSeconds: seconds,
      goldBonus: gold,
      echoEvery: echo,
      damageTakenBonus: taken,
      damageReduction: reduction,
      bonusMaxHp: maxHp,
      healOnKill: heal,
      blocksPerStage: blocks,
    );
  }

  static const none = CardStats();

  final double damageBonus;
  final double bossDamageBonus;
  final double critChanceBonus;
  final double critMultiplierBonus;
  final double bonusSeconds;
  final double goldBonus;
  final int echoEvery;
  final double damageTakenBonus;
  final double damageReduction;
  final double bonusMaxHp;
  final double healOnKill;
  final int blocksPerStage;
}
