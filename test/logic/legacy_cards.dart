// The rule-changing deck cards the run shop sold before 0.23.0. Deck
// cards are now collected outside runs (lib/logic/deck.dart), but their
// stats still run through CardStats as buff bonuses, so these tests keep
// checking the stat engine with them (given with Run.grantCard).
import 'package:rogue_like/logic/cards.dart';

class Legacy {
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

  static const echoStrike = CardDef(
    id: 'echo_strike',
    name: 'Echo Strike',
    description: 'Every 10th tap hits twice.',
    rarity: Rarity.uncommon,
    type: CardType.weapon,
    echoEvery: 10,
  );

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
    description: 'Every crit pays 2 gold.',
    rarity: Rarity.rare,
    type: CardType.trinket,
    critGold: 2,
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
}
