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

import 'dart:math';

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
  trinket('Trinket'),

  /// Special ability cards (0.17.0): charge up, then tap to fire.
  ability('Ability');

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
    this.autoDamageBonus = 0,
    this.firstHitBonus = 0,
    this.thorns = 0,
    this.executeBonus = 0,
    this.bossGoldBonus = 0,
    this.revives = 0,
    this.restHeal = 0,
    this.restGold = 0,
    this.critGold = 0,
    this.burstEvery = 0,
    this.burstMultiplier = 0,
    this.lowHpDamage = 0,
    this.companionSpeed = 0,
    this.damagePerBoss = 0,
    this.shardsPerKills = 0,
    this.shardsPerBoss = 0,
    this.runShardBonus = 0,
    this.ability,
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

  /// +0.10 means auto attacks hit 10% harder.
  final double autoDamageBonus;

  /// +2.0 means the first hit on every monster deals triple damage.
  final double firstHitBonus;

  /// Every monster hit that lands strikes back for this many times the tap
  /// damage (Thorn Mail).
  final double thorns;

  /// Extra tap damage against a monster under [CardStats.executeBelow] HP.
  final double executeBonus;

  /// +1.0 means bosses pay double gold.
  final double bossGoldBonus;

  /// Times per run the hero gets back up at 0 HP (while the card is held).
  final int revives;

  /// Share of max HP healed at every rest stop.
  final double restHeal;

  /// Gold found at every rest stop.
  final int restGold;

  /// Gold for every critical hit.
  final int critGold;

  /// Every Nth tap deals [burstMultiplier] times its damage (0 = off).
  final int burstEvery;
  final double burstMultiplier;

  /// Extra tap damage while under [CardStats.lowHpBelow] HP.
  final double lowHpDamage;

  /// 0.30 means the companion acts 30% more often.
  final double companionSpeed;

  /// +0.08 means +8% tap damage for every boss killed this run.
  final double damagePerBoss;

  /// 1 Shard for every this many kills, paid when the run ends (0.21.0).
  /// Shard cards pay nothing on the Challenge Road and never show there.
  final int shardsPerKills;

  /// Shards per boss killed, paid when the run ends.
  final int shardsPerBoss;

  /// +0.30 means the run pays 30% more Shards.
  final double runShardBonus;

  /// True for cards that only pay Shards (kept out of Road shops).
  bool get paysShards =>
      shardsPerKills > 0 || shardsPerBoss > 0 || runShardBonus > 0;

  /// The special ability this card gives (null for every other card).
  /// See [Ability].
  final Ability? ability;

  bool get isAbility => ability != null;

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
    'thorn_mail' => 'Combo: Tower Shield, Troll Blood',
    'tower_shield' => 'Combo: Thorn Mail, Hourglass',
    'berserker_mask' => 'Combo: Bloodlust, Vampiric Fang',
    'bloodlust' => "Combo: Berserker's Mask, Second Breath",
    'golden_touch' => "Combo: Assassin's Dagger, Hoarder's Blade",
    'assassins_dagger' => 'Combo: Golden Touch, Vampiric Fang',
    'pilgrims_map' => 'Combo: Wanderer skills',
    'first_strike' => 'Combo: Twin Strikes, War Bow',
    'war_bow' => 'Combo: Twin Strikes, Heavy Swing',
    'beast_whistle' => 'Combo: Pack Tactics, any companion',
    'rally_banner' => 'Combo: Giant Slayer, Bounty Hunter',
    'bounty_hunter' => 'Combo: Rally Banner, Giant Slayer',
    'static_charge' => 'Combo: Brutal Edge, Storm Edge',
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

  // 0.11.0 basic cards.

  static const luckyCoin = CardDef(
    id: 'lucky_coin',
    name: 'Lucky Coin',
    description: '+5% gold from kills.',
    rarity: Rarity.common,
    type: CardType.trinket,
    kind: CardKind.basic,
    goldBonus: 0.05,
  );

  static const battleCry = CardDef(
    id: 'battle_cry',
    name: 'Battle Cry',
    description: '+5% tap damage and +1% crit chance.',
    rarity: Rarity.common,
    type: CardType.hero,
    kind: CardKind.basic,
    damageBonus: 0.05,
    critChanceBonus: 0.01,
  );

  static const fleetFeet = CardDef(
    id: 'fleet_feet',
    name: 'Fleet Feet',
    description: 'Monsters attack 3% slower, and auto attacks 4% faster.',
    rarity: Rarity.common,
    type: CardType.hero,
    kind: CardKind.basic,
    attackSlow: 0.03,
    autoAttackSpeed: 0.04,
  );

  static const herbalPouch = CardDef(
    id: 'herbal_pouch',
    name: 'Herbal Pouch',
    description: '+6 max HP, and heal 1% of max HP after every kill.',
    rarity: Rarity.common,
    type: CardType.trinket,
    kind: CardKind.basic,
    bonusMaxHp: 6,
    healOnKill: 0.01,
  );

  static const heavySwing = CardDef(
    id: 'heavy_swing',
    name: 'Heavy Swing',
    description: 'Auto attacks hit 12% harder.',
    rarity: Rarity.common,
    type: CardType.weapon,
    kind: CardKind.basic,
    autoDamageBonus: 0.12,
  );

  static const temperedSteel = CardDef(
    id: 'tempered_steel',
    name: 'Tempered Steel',
    description: '+4% tap damage, and crits deal +0.1x more.',
    rarity: Rarity.common,
    type: CardType.weapon,
    kind: CardKind.basic,
    damageBonus: 0.04,
    critMultiplierBonus: 0.1,
  );

  // 0.11.0 deck cards.

  static const bountyHunter = CardDef(
    id: 'bounty_hunter',
    name: 'Bounty Hunter',
    description: 'Bosses pay double gold.',
    rarity: Rarity.common,
    type: CardType.trinket,
    bossGoldBonus: 1.0,
  );

  static const heartstone = CardDef(
    id: 'heartstone',
    name: 'Heartstone',
    description: '+30 max HP, and heal 2% of max HP after every kill.',
    rarity: Rarity.common,
    type: CardType.armor,
    bonusMaxHp: 30,
    healOnKill: 0.02,
  );

  static const firstStrike = CardDef(
    id: 'first_strike',
    name: 'First Strike',
    description: 'The first hit on every monster deals triple damage.',
    rarity: Rarity.common,
    type: CardType.weapon,
    firstHitBonus: 2.0,
  );

  static const rallyBanner = CardDef(
    id: 'rally_banner',
    name: 'Rally Banner',
    description: '+10% tap damage for every boss killed this run.',
    rarity: Rarity.common,
    type: CardType.hero,
    damagePerBoss: 0.10,
  );

  static const pilgrimsMap = CardDef(
    id: 'pilgrims_map',
    name: "Pilgrim's Map",
    description: 'Rest stops heal you to full and pay 25 gold.',
    rarity: Rarity.common,
    type: CardType.trinket,
    restHeal: 1.0,
    restGold: 25,
  );

  static const towerShield = CardDef(
    id: 'tower_shield',
    name: 'Tower Shield',
    description: 'Take 15% less damage, and monsters attack 8% slower.',
    rarity: Rarity.uncommon,
    type: CardType.armor,
    damageReduction: 0.15,
    attackSlow: 0.08,
  );

  static const thornMail = CardDef(
    id: 'thorn_mail',
    name: 'Thorn Mail',
    description: 'Every monster hit you take strikes back for 2x tap damage.',
    rarity: Rarity.uncommon,
    type: CardType.armor,
    thorns: 2,
  );

  static const assassinsDagger = CardDef(
    id: 'assassins_dagger',
    name: "Assassin's Dagger",
    description: '+6% crit chance, and crits deal +0.5x more.',
    rarity: Rarity.uncommon,
    type: CardType.weapon,
    critChanceBonus: 0.06,
    critMultiplierBonus: 0.5,
  );

  static const warBow = CardDef(
    id: 'war_bow',
    name: 'War Bow',
    description: 'Auto attacks come 35% faster.',
    rarity: Rarity.uncommon,
    type: CardType.weapon,
    autoAttackSpeed: 0.35,
  );

  static const bloodlust = CardDef(
    id: 'bloodlust',
    name: 'Bloodlust',
    description: 'Under 50% HP, deal +50% tap damage.',
    rarity: Rarity.uncommon,
    type: CardType.hero,
    lowHpDamage: 0.5,
  );

  static const beastWhistle = CardDef(
    id: 'beast_whistle',
    name: 'Beast Whistle',
    description: 'Your companion acts 40% more often.',
    rarity: Rarity.uncommon,
    type: CardType.trinket,
    companionSpeed: 0.4,
  );

  static const berserkerMask = CardDef(
    id: 'berserker_mask',
    name: "Berserker's Mask",
    description: '+45% tap damage, but you take +20% damage.',
    rarity: Rarity.rare,
    type: CardType.hero,
    damageBonus: 0.45,
    damageTakenBonus: 0.20,
  );

  static const executionersAxe = CardDef(
    id: 'executioners_axe',
    name: "Executioner's Axe",
    description: '+75% tap damage to monsters under 30% HP.',
    rarity: Rarity.rare,
    type: CardType.weapon,
    executeBonus: 0.75,
  );

  static const secondBreath = CardDef(
    id: 'second_breath',
    name: 'Second Breath',
    description: 'Once this run, get back up at 50% HP instead of dying.',
    rarity: Rarity.rare,
    type: CardType.hero,
    revives: 1,
  );

  static const goldenTouch = CardDef(
    id: 'golden_touch',
    name: 'Golden Touch',
    description: 'Crits pay 1 gold, up to 5 per monster.',
    rarity: Rarity.rare,
    type: CardType.trinket,
    critGold: 1,
  );

  static const staticCharge = CardDef(
    id: 'static_charge',
    name: 'Static Charge',
    description: 'Every 20th tap deals 8x damage.',
    rarity: Rarity.rare,
    type: CardType.weapon,
    burstEvery: 20,
    burstMultiplier: 8,
  );

  // Shard cards (0.21.0): no help in the fight, but the run pays more
  // Shards when it ends. A slot spent on next time instead of now.

  static const shardPouch = CardDef(
    id: 'shard_pouch',
    name: 'Shard Pouch',
    description: '+1 Shard for every 3 kills.',
    rarity: Rarity.common,
    type: CardType.trinket,
    shardsPerKills: 3,
  );

  static const soulLantern = CardDef(
    id: 'soul_lantern',
    name: 'Soul Lantern',
    description: 'Bosses drop 10 extra Shards.',
    rarity: Rarity.uncommon,
    type: CardType.trinket,
    shardsPerBoss: 10,
  );

  static const philosophersStone = CardDef(
    id: 'philosophers_stone',
    name: "Philosopher's Stone",
    description: 'The run pays +50% Shards, but kills pay 25% less gold.',
    rarity: Rarity.rare,
    type: CardType.trinket,
    runShardBonus: 0.5,
    goldBonus: -0.25,
  );

  static const shardDust = CardDef(
    id: 'shard_dust',
    name: 'Shard Dust',
    description: 'The run pays +6% Shards.',
    rarity: Rarity.common,
    type: CardType.trinket,
    kind: CardKind.basic,
    runShardBonus: 0.06,
  );

  // Special ability cards (0.17.0). Deck cards with a charge meter: taps
  // and auto attacks fill it, and the player taps the ability button to
  // fire it once full. Only one held at a time; the shop offers one.

  static const meteor = CardDef(
    id: 'meteor',
    name: 'Meteor',
    description:
        'Charge ${AbilityTuning.meteorCharge}: drop a meteor for '
        '${AbilityTuning.meteorDamage}x tap damage.',
    rarity: Rarity.rare,
    type: CardType.ability,
    ability: Ability.meteor,
  );

  static const frostNova = CardDef(
    id: 'frost_nova',
    name: 'Frost Nova',
    description:
        'Charge ${AbilityTuning.frostCharge}: freeze the monster for '
        '${AbilityTuning.frostSeconds}s. No attacks, no healing, and boss '
        'specials are snuffed out.',
    rarity: Rarity.uncommon,
    type: CardType.ability,
    ability: Ability.frostNova,
  );

  static const aegis = CardDef(
    id: 'aegis',
    name: 'Aegis',
    description:
        'Charge ${AbilityTuning.aegisCharge}: heal '
        '${AbilityTuning.aegisHealPct}% of max HP and block the next '
        '${AbilityTuning.aegisBlocks} hits, boss specials included.',
    rarity: Rarity.uncommon,
    type: CardType.ability,
    ability: Ability.aegis,
  );

  static const frenzy = CardDef(
    id: 'frenzy',
    name: 'Frenzy',
    description:
        'Charge ${AbilityTuning.frenzyCharge}: for '
        '${AbilityTuning.frenzySeconds}s, tap damage x${AbilityTuning.frenzyDamage} '
        'and auto attacks twice as fast.',
    rarity: Rarity.rare,
    type: CardType.ability,
    ability: Ability.frenzy,
  );

  static const shatter = CardDef(
    id: 'shatter',
    name: 'Shatter',
    description:
        'Charge ${AbilityTuning.shatterCharge}: '
        '${AbilityTuning.shatterDamage}x tap damage that breaks shells and '
        'shields and stuns a boss out of its special.',
    rarity: Rarity.uncommon,
    type: CardType.ability,
    ability: Ability.shatter,
  );

  // Hero signature abilities (0.20.0). Each hero starts every run holding
  // theirs (see HeroDef.signature). Selling one gives nothing back.

  static const shieldBash = CardDef(
    id: 'shield_bash',
    name: 'Shield Bash',
    description:
        'Charge ${AbilityTuning.bashCharge}: ${AbilityTuning.bashDamage}x '
        'tap damage, then block the next ${AbilityTuning.bashBlocks} hits.',
    rarity: Rarity.uncommon,
    type: CardType.ability,
    ability: Ability.shieldBash,
  );

  static const volley = CardDef(
    id: 'volley',
    name: 'Volley',
    description:
        'Charge ${AbilityTuning.volleyCharge}: fire '
        '${AbilityTuning.volleyShots} auto attacks at once.',
    rarity: Rarity.uncommon,
    type: CardType.ability,
    ability: Ability.volley,
  );

  static const rampage = CardDef(
    id: 'rampage',
    name: 'Rampage',
    description:
        'Charge ${AbilityTuning.rampageCharge}: for '
        '${AbilityTuning.rampageSeconds}s, taps deal double and heal '
        '${AbilityTuning.rampageHealPct}% max HP.',
    rarity: Rarity.uncommon,
    type: CardType.ability,
    ability: Ability.rampage,
  );

  static const wildCall = CardDef(
    id: 'wild_call',
    name: 'Wild Call',
    description:
        'Charge ${AbilityTuning.wildCallCharge}: your companion acts '
        '${AbilityTuning.wildCallActions} times at once. No companion? A '
        'spirit wolf bites for ${AbilityTuning.wildCallBite}x tap damage.',
    rarity: Rarity.uncommon,
    type: CardType.ability,
    ability: Ability.wildCall,
  );

  /// The heroes' starting abilities. Never offered in shops.
  static const signatures = <CardDef>[shieldBash, volley, rampage, wildCall];

  /// The special abilities. Sold in their own shop row, one at a time.
  static const abilities = <CardDef>[meteor, frostNova, aegis, frenzy, shatter];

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
    luckyCoin,
    battleCry,
    fleetFeet,
    herbalPouch,
    heavySwing,
    temperedSteel,
    shardDust,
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
    bountyHunter,
    heartstone,
    firstStrike,
    rallyBanner,
    pilgrimsMap,
    towerShield,
    thornMail,
    assassinsDagger,
    warBow,
    bloodlust,
    beastWhistle,
    berserkerMask,
    executionersAxe,
    secondBreath,
    goldenTouch,
    staticCharge,
    shardPouch,
    soulLantern,
    philosophersStone,
  ];

  static const all = <CardDef>[...basics, ...deck, ...abilities, ...signatures];

  static CardDef byId(String id) => all.firstWhere((c) => c.id == id);
}

/// The five special abilities (0.17.0).
enum Ability {
  meteor('Meteor', 0xFFFF7043),
  frostNova('Frost Nova', 0xFF4FC3F7),
  aegis('Aegis', 0xFFFFD54F),
  frenzy('Frenzy', 0xFFEF5350),
  shatter('Shatter', 0xFFB388FF),

  // Hero signature abilities (0.20.0): each hero starts every run holding
  // one. Never sold in shops.
  shieldBash('Shield Bash', 0xFF90CAF9),
  volley('Volley', 0xFF9CCC65),
  rampage('Rampage', 0xFFE53935),
  wildCall('Wild Call', 0xFF4DB6AC);

  const Ability(this.label, this.color);

  final String label;

  /// Button and effect color (ARGB).
  final int color;

  /// Charge needed to fire it.
  int get charge => switch (this) {
    meteor => AbilityTuning.meteorCharge,
    frostNova => AbilityTuning.frostCharge,
    aegis => AbilityTuning.aegisCharge,
    frenzy => AbilityTuning.frenzyCharge,
    shatter => AbilityTuning.shatterCharge,
    shieldBash => AbilityTuning.bashCharge,
    volley => AbilityTuning.volleyCharge,
    rampage => AbilityTuning.rampageCharge,
    wildCall => AbilityTuning.wildCallCharge,
  };

  /// A hero's starting ability (not sold in shops).
  bool get isSignature => index >= shieldBash.index;
}

/// Numbers for the special abilities. A tap adds 1 charge, an auto attack
/// adds [autoCharge].
class AbilityTuning {
  static const autoCharge = 2;

  static const meteorCharge = 90;
  static const meteorDamage = 25;

  static const frostCharge = 60;
  static const frostSeconds = 6;

  static const aegisCharge = 50;
  static const aegisHealPct = 25;
  static const aegisBlocks = 3;

  static const frenzyCharge = 70;
  static const frenzySeconds = 8;
  static const frenzyDamage = 2.5;

  static const shatterCharge = 60;
  static const shatterDamage = 12;

  // Hero signature abilities (0.20.0).
  static const bashCharge = 50;
  static const bashDamage = 6;
  static const bashBlocks = 2;

  static const volleyCharge = 60;
  static const volleyShots = 5;

  static const rampageCharge = 70;
  static const rampageSeconds = 8;
  static const rampageDamage = 2.0;
  static const rampageHealPct = 1;

  static const wildCallCharge = 60;
  static const wildCallActions = 4;

  /// Wild Call with no companion: a spirit wolf bites for this x tap damage.
  static const wildCallBite = 10;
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
    this.autoDamageBonus = 0,
    this.firstHitBonus = 0,
    this.thorns = 0,
    this.executeBonus = 0,
    this.bossGoldBonus = 0,
    this.revives = 0,
    this.restHeal = 0,
    this.restGold = 0,
    this.critGold = 0,
    this.burstEvery = 0,
    this.burstMultiplier = 0,
    this.lowHpDamage = 0,
    this.companionSpeed = 0,
    this.damagePerBoss = 0,
    this.shardsPerKills = 0,
    this.shardsPerBoss = 0,
    this.runShardBonus = 0,
  });

  /// Golden Touch pays at most this much gold per monster.
  static const maxCritGoldPerMonster = 5;

  /// Executioner's Axe works under this share of the monster's max HP.
  static const executeBelow = 0.3;

  /// Bloodlust works under this share of the hero's max HP.
  static const lowHpBelow = 0.5;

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
    var autoDmg = 0.0, firstHit = 0.0, thorns = 0.0, execute = 0.0;
    var bossGold = 0.0, revives = 0, restHeal = 0.0, restGold = 0;
    var critGold = 0, burstEvery = 0, burstMult = 0.0, lowHp = 0.0;
    var companionSpeed = 0.0, perBoss = 0.0;
    var shardKills = 0, shardBoss = 0, shardBonus = 0.0;
    final kinds = <String>{};
    for (final c in cards) {
      if (c.shardsPerKills > 0 &&
          (shardKills == 0 || c.shardsPerKills < shardKills)) {
        shardKills = c.shardsPerKills;
      }
      shardBoss += c.shardsPerBoss;
      shardBonus += c.runShardBonus;
      kinds.add(c.id);
      autoDmg += c.autoDamageBonus;
      firstHit += c.firstHitBonus;
      thorns += c.thorns;
      execute += c.executeBonus;
      bossGold += c.bossGoldBonus;
      revives += c.revives;
      restHeal += c.restHeal;
      restGold += c.restGold;
      critGold += c.critGold;
      if (c.burstEvery > 0 && (burstEvery == 0 || c.burstEvery < burstEvery)) {
        burstEvery = c.burstEvery;
      }
      burstMult = max(burstMult, c.burstMultiplier);
      lowHp += c.lowHpDamage;
      companionSpeed += c.companionSpeed;
      perBoss += c.damagePerBoss;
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
      autoDamageBonus: autoDmg,
      firstHitBonus: firstHit,
      thorns: thorns,
      executeBonus: execute,
      bossGoldBonus: bossGold,
      revives: revives,
      restHeal: restHeal,
      restGold: restGold,
      critGold: critGold,
      burstEvery: burstEvery,
      burstMultiplier: burstMult,
      lowHpDamage: lowHp,
      companionSpeed: companionSpeed,
      damagePerBoss: perBoss,
      shardsPerKills: shardKills,
      shardsPerBoss: shardBoss,
      runShardBonus: shardBonus,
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
  final double autoDamageBonus;
  final double firstHitBonus;
  final double thorns;
  final double executeBonus;
  final double bossGoldBonus;
  final int revives;
  final double restHeal;
  final int restGold;
  final int critGold;
  final int burstEvery;
  final double burstMultiplier;
  final double lowHpDamage;
  final double companionSpeed;
  final double damagePerBoss;
  final int shardsPerKills;
  final int shardsPerBoss;
  final double runShardBonus;
}
