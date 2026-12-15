/// The skill tree: permanent nodes bought with Shards (vault: 02 Systems/
/// Skill Tree).
///
/// Six branches of six nodes (0.11.0 added Tactician, Wanderer and tiers 5
/// and 6). Nodes in a branch are bought in order, and the deeper ones also
/// need a best stage, so the tree tracks mastery too. Unlike armor (a
/// gamble), every node is a known, chosen effect. Respec is free.
///
/// Plain Dart. [MetaProgress] keeps which nodes are owned.
library;

import 'engines.dart';

enum SkillBranch {
  // The Knight's tree (the original one, so old saves keep their nodes).
  striker('Striker', 'Power', 'knight'),
  survivor('Survivor', 'Survival', 'knight'),
  merchant('Merchant', 'Hoard: Shards', 'knight'),
  beastmaster('Beastmaster', 'Pack: companions', 'knight'),
  tactician('Tactician', 'Blades: auto attacks', 'knight'),
  wanderer('Wanderer', 'Deck: cards and rests', 'knight'),

  // 0.20.0: one focused tree per new hero (lib/logic/heroes.dart).
  marksman('Marksman', 'Crits', 'ranger'),
  trapper('Trapper', 'Control', 'ranger'),
  windrunner('Windrunner', 'Blades: auto attacks', 'ranger'),
  fury('Fury', 'Bubbles and rage', 'berserker'),
  bloodthirst('Bloodthirst', 'Healing', 'berserker'),
  juggernaut('Juggernaut', 'Toughness and cards', 'berserker'),
  pack('Pack', 'Pack: companion power', 'beastcaller'),
  wilds('Wilds', 'Pack: companion speed', 'beastcaller'),
  spirit('Spirit', 'Deck: cards', 'beastcaller');

  const SkillBranch(this.label, this.theme, this.heroId);
  final String label;
  final String theme;

  /// The hero whose tree this branch belongs to ([HeroDef.id]).
  final String heroId;

  /// The branches of [heroId]'s tree, in order.
  static List<SkillBranch> ofHero(String heroId) => [
    for (final b in values)
      if (b.heroId == heroId) b,
  ];
}

/// One node. Every number is what the node adds; [SkillBonuses.of] adds up
/// the owned ones.
class SkillNode {
  const SkillNode({
    required this.id,
    required this.name,
    required this.description,
    required this.branch,
    required this.tier,
    this.damageBonus = 0,
    this.critChanceBonus = 0,
    this.executeBonus = 0,
    this.overkill = false,
    this.maxHpBonus = 0,
    this.healOnKill = 0,
    this.blocksPerStage = 0,
    this.lastStandReduction = 0,
    this.startingGold = 0,
    this.cardDiscount = 0,
    this.freeRerolls = 0,
    this.extraShopOffers = 0,
    this.shardBonus = 0,
    this.companionSpeed = 0,
    this.companionPower = 0,
    this.companionFindBonus = 0,
    this.companionBonusLevels = 0,
    this.autoAttackSpeed = 0,
    this.autoDamageBonus = 0,
    this.firstHitBonus = 0,
    this.autoAttackHits = 0,
    this.damageReduction = 0,
    this.revives = 0,
    this.critMultiplierBonus = 0,
    this.savingsBoost = 0,
    this.restHeal = 0,
    this.restGold = 0,
    this.extraSurprises = 0,
    this.bossGoldBonus = 0,
    this.extraBasicOffers = 0,
    this.allCardPower = 0,
    this.lowHpDamage = 0,
    this.attackSlow = 0,
    this.bossDamageBonus = 0,
    this.engine = EngineBonus.none,
  });

  final String id;
  final String name;
  final String description;
  final SkillBranch branch;

  /// 1..6. Sets the cost and the best stage needed.
  final int tier;

  /// Skill Points to buy this node (0.29.0; was Shards).
  int get cost => tier < 1 ? 0 : SkillCatalog.tierCosts[tier - 1];

  /// What this node cost in Shards before 0.29.0 (refunded once when an
  /// old save loads).
  int get legacyShards =>
      tier < 1 ? 0 : SkillCatalog.legacyShardCosts[tier - 1];

  /// Best stage the player must have reached before buying this node.
  int get stageNeeded => SkillCatalog.tierStages[tier - 1];

  /// The capstone of its branch.
  bool get isCapstone => tier == SkillCatalog.tierCosts.length;

  final double damageBonus;
  final double critChanceBonus;

  /// Extra tap damage against a monster under [SkillBonuses.executeBelow] HP.
  final double executeBonus;

  /// Damage past a kill carries into the next monster.
  final bool overkill;
  final double maxHpBonus;
  final double healOnKill;
  final int blocksPerStage;

  /// Less damage taken while under [SkillBonuses.lastStandBelow] HP.
  final double lastStandReduction;
  final int startingGold;

  /// 0.15 means cards cost 15% less.
  final double cardDiscount;

  /// Free rerolls at every shop, before the paid ones.
  final int freeRerolls;

  /// Extra cards for sale at every shop.
  final int extraShopOffers;

  /// +0.20 means runs pay 20% more Shards.
  final double shardBonus;

  /// 0.15 means the companion acts 15% more often.
  final double companionSpeed;

  /// +0.25 means every companion effect is 25% stronger.
  final double companionPower;

  /// +0.5 means Beast Eggs drop 50% more often (0.29.0).
  final double companionFindBonus;

  /// The companion fights as if this many levels higher, past its cap.
  final int companionBonusLevels;

  /// 0.15 means the hero's auto attack comes 15% more often.
  final double autoAttackSpeed;

  /// +0.25 means auto attacks hit 25% harder.
  final double autoDamageBonus;

  /// +2.0 means the first hit on every monster deals triple damage.
  final double firstHitBonus;

  /// Extra hits per auto attack.
  final int autoAttackHits;

  /// 0.10 means monster hits deal 10% less (shares the card cap).
  final double damageReduction;

  /// Times per run the hero gets back up at 0 HP.
  final int revives;

  /// Added to the crit damage multiplier.
  final double critMultiplierBonus;

  /// Each point adds the base savings again (like Piggy Bank).
  final int savingsBoost;

  /// Share of max HP healed at every rest stop.
  final double restHeal;

  /// Gold found at every rest stop.
  final int restGold;

  /// Extra surprise rewards at every rest stop.
  final int extraSurprises;

  /// +1.0 means bosses pay double gold.
  final double bossGoldBonus;

  /// Extra basic cards for sale at every shop.
  final int extraBasicOffers;

  /// +0.25 means every deck card is 25% stronger (0.24.0; was charge speed).
  final double allCardPower;

  /// Extra tap damage while under half HP (like Bloodlust).
  final double lowHpDamage;

  /// 0.08 means monsters wait 8% longer between attacks (shares the cap).
  final double attackSlow;

  /// +0.25 means 25% more damage to bosses.
  final double bossDamageBonus;

  /// Engine stats (0.25.0).
  final EngineBonus engine;

  /// The hero this node belongs to.
  String get heroId => branch.heroId;

  @override
  String toString() => 'SkillNode($id)';
}

class SkillCatalog {
  /// Skill Points per tier (0.29.0).
  static const tierCosts = [1, 1, 2, 3, 5, 8];

  /// Shards per tier before 0.29.0.
  static const legacyShardCosts = [15, 40, 105, 275, 715, 1860];

  /// Best stage needed per tier.
  static const tierStages = [0, 0, 20, 40, 100, 400];

  // Striker: damage.
  static const sharpEdge = SkillNode(
    id: 'sharp_edge',
    name: 'Sharp Edge',
    description: '+10% damage, and auto attacks 15% faster.',
    branch: SkillBranch.striker,
    tier: 1,
    damageBonus: 0.10,
    autoAttackSpeed: 0.15,
  );
  static const keenInstinct = SkillNode(
    id: 'keen_instinct',
    name: 'Keen Instinct',
    description: '+5% crit chance.',
    branch: SkillBranch.striker,
    tier: 2,
    critChanceBonus: 0.05,
  );
  static const executioner = SkillNode(
    id: 'executioner',
    name: 'Executioner',
    description: '+50% damage to monsters under 30% HP.',
    branch: SkillBranch.striker,
    tier: 3,
    executeBonus: 0.5,
  );
  static const overkill = SkillNode(
    id: 'overkill',
    name: 'Overkill',
    description:
        'Extra damage from a killing hit carries into the next '
        'monster.',
    branch: SkillBranch.striker,
    tier: 4,
    overkill: true,
  );

  // Survivor: staying alive.
  static const toughSkin = SkillNode(
    id: 'tough_skin',
    name: 'Tough Skin',
    description: '+15% max HP.',
    branch: SkillBranch.survivor,
    tier: 1,
    maxHpBonus: 0.15,
  );
  static const secondHelping = SkillNode(
    id: 'second_helping',
    name: 'Second Helping',
    description: 'Heal 3% max HP on every kill.',
    branch: SkillBranch.survivor,
    tier: 2,
    healOnKill: 0.03,
  );
  static const ironGuard = SkillNode(
    id: 'iron_guard',
    name: 'Iron Guard',
    description: 'Block the first monster hit of every stage.',
    branch: SkillBranch.survivor,
    tier: 3,
    blocksPerStage: 1,
  );
  static const lastStand = SkillNode(
    id: 'last_stand',
    name: 'Last Stand',
    description: 'Under 30% HP, take 40% less damage.',
    branch: SkillBranch.survivor,
    tier: 4,
    lastStandReduction: 0.4,
  );

  // Merchant: greed.
  static const nestEgg = SkillNode(
    id: 'nest_egg',
    name: 'Nest Egg',
    description: 'Coin Barrage: every 2s throw coins that hit harder the more Shards the run has banked. Runs pay 10% more Shards.',
    branch: SkillBranch.merchant,
    tier: 1,
    shardBonus: 0.10,
    engine: EngineBonus(coinBarrage: 0.4),
  );
  static const haggler = SkillNode(
    id: 'haggler',
    name: 'Haggler',
    description: 'Runs pay 15% more Shards. Coin Barrage +20%.',
    branch: SkillBranch.merchant,
    tier: 2,
    shardBonus: 0.15,
    engine: EngineBonus(coinBarrage: 0.2),
  );
  static const freeReroll = SkillNode(
    id: 'free_reroll',
    name: 'Friendly Face',
    description: 'Bosses pay double Shards. Coin Barrage +30%.',
    branch: SkillBranch.merchant,
    tier: 3,
    bossGoldBonus: 1.0,
    engine: EngineBonus(coinBarrage: 0.3),
  );
  static const fortune = SkillNode(
    id: 'fortune',
    name: 'Fortune',
    description: 'Upgrade picks offer 1 more choice, and runs pay 20% more Shards. Coin Barrage +30%.',
    branch: SkillBranch.merchant,
    tier: 4,
    extraShopOffers: 1,
    shardBonus: 0.20,
    engine: EngineBonus(coinBarrage: 0.3),
  );

  // Beastmaster: companions.
  static const quickPaws = SkillNode(
    id: 'quick_paws',
    name: 'Quick Paws',
    description: 'Your companion acts 15% more often.',
    branch: SkillBranch.beastmaster,
    tier: 1,
    companionSpeed: 0.15,
  );
  static const kindredBond = SkillNode(
    id: 'kindred_bond',
    name: 'Kindred Bond',
    description: 'Companion effects are 25% stronger.',
    branch: SkillBranch.beastmaster,
    tier: 2,
    companionPower: 0.25,
  );
  static const beastLure = SkillNode(
    id: 'beast_lure',
    name: 'Beast Lure',
    description: 'Beast Eggs 50% more likely. +1 companion slot.',
    branch: SkillBranch.beastmaster,
    tier: 3,
    companionFindBonus: 0.5,
    engine: EngineBonus(companionSlots: 1),
  );
  static const alphaBond = SkillNode(
    id: 'alpha_bond',
    name: 'Alpha Bond',
    description: 'Your companion fights 3 levels higher, even past its cap.',
    branch: SkillBranch.beastmaster,
    tier: 4,
    companionBonusLevels: 3,
  );

  // 0.11.0: tiers 5 and 6 of the first four branches.
  static const deadlyPrecision = SkillNode(
    id: 'deadly_precision',
    name: 'Deadly Precision',
    description: 'Crits deal +0.5x more damage.',
    branch: SkillBranch.striker,
    tier: 5,
    critMultiplierBonus: 0.5,
  );
  static const warlord = SkillNode(
    id: 'warlord',
    name: 'Warlord',
    description:
        '+30% damage, and the first hit on every monster '
        'deals triple damage.',
    branch: SkillBranch.striker,
    tier: 6,
    damageBonus: 0.30,
    firstHitBonus: 2.0,
  );
  static const thickSkull = SkillNode(
    id: 'thick_skull',
    name: 'Thick Skull',
    description: 'Take 10% less damage.',
    branch: SkillBranch.survivor,
    tier: 5,
    damageReduction: 0.10,
  );
  static const undying = SkillNode(
    id: 'undying',
    name: 'Undying',
    description: 'Once per run, get back up at 50% HP instead of dying.',
    branch: SkillBranch.survivor,
    tier: 6,
    revives: 1,
  );
  static const deepPockets = SkillNode(
    id: 'deep_pockets_skill',
    name: 'Deep Pockets',
    description: 'Runs pay 25% more Shards. Coin Barrage +40%.',
    branch: SkillBranch.merchant,
    tier: 5,
    shardBonus: 0.25,
    engine: EngineBonus(coinBarrage: 0.4),
  );
  static const tycoon = SkillNode(
    id: 'tycoon',
    name: 'Tycoon',
    description: 'Upgrade picks offer 1 more choice, and runs pay 30% more Shards. Coin Barrage +60%.',
    branch: SkillBranch.merchant,
    tier: 6,
    shardBonus: 0.30,
    extraBasicOffers: 1,
    engine: EngineBonus(coinBarrage: 0.6),
  );
  static const packLeader = SkillNode(
    id: 'pack_leader',
    name: 'Pack Leader',
    description: 'Companion effects are 25% stronger again.',
    branch: SkillBranch.beastmaster,
    tier: 5,
    companionPower: 0.25,
  );
  static const wildHeart = SkillNode(
    id: 'wild_heart',
    name: 'Wild Heart',
    description:
        'Your companion acts 25% more often and fights 2 more '
        'levels higher.',
    branch: SkillBranch.beastmaster,
    tier: 6,
    companionSpeed: 0.25,
    companionBonusLevels: 2,
  );

  // Tactician: the hero's auto attack.
  static const rhythm = SkillNode(
    id: 'rhythm',
    name: 'Rhythm',
    description: 'Auto attacks 10% faster. Momentum: each auto hit on a monster is 3% faster.',
    branch: SkillBranch.tactician,
    tier: 1,
    autoAttackSpeed: 0.10,
    engine: EngineBonus(momentum: 0.03),
  );
  static const followThrough = SkillNode(
    id: 'follow_through',
    name: 'Follow Through',
    description: 'Auto attacks hit 25% harder.',
    branch: SkillBranch.tactician,
    tier: 2,
    autoDamageBonus: 0.25,
  );
  static const openingBlow = SkillNode(
    id: 'opening_blow',
    name: 'Opening Blow',
    description: 'The first hit on every monster deals double damage.',
    branch: SkillBranch.tactician,
    tier: 3,
    firstHitBonus: 1.0,
  );
  static const drills = SkillNode(
    id: 'drills',
    name: 'Drills',
    description: '+4% crit chance, auto attacks 15% faster, Momentum +1%.',
    branch: SkillBranch.tactician,
    tier: 4,
    critChanceBonus: 0.04,
    autoAttackSpeed: 0.15,
    engine: EngineBonus(momentum: 0.01),
  );
  static const whirlwind = SkillNode(
    id: 'whirlwind',
    name: 'Whirlwind',
    description: 'Your auto attack hits one more time.',
    branch: SkillBranch.tactician,
    tier: 5,
    autoAttackHits: 1,
  );
  static const bladeStorm = SkillNode(
    id: 'blade_storm',
    name: 'Blade Storm',
    description:
        'Auto attacks come 25% faster and hit 50% harder. Momentum +2%.',
    branch: SkillBranch.tactician,
    tier: 6,
    autoAttackSpeed: 0.25,
    autoDamageBonus: 0.5,
    engine: EngineBonus(momentum: 0.02),
  );

  // Wanderer: rest stops and the road.
  static const campfire = SkillNode(
    id: 'campfire',
    name: 'Campfire',
    description: 'Rest stops heal 25% of max HP. Card timer 10% faster.',
    branch: SkillBranch.wanderer,
    tier: 1,
    restHeal: 0.25,
    engine: EngineBonus(cardSpeed: 0.10),
  );
  static const scavenger = SkillNode(
    id: 'scavenger',
    name: 'Scavenger',
    description: 'Find 2 Shards at every rest stop. Card timer 10% faster.',
    branch: SkillBranch.wanderer,
    tier: 2,
    restGold: 20,
    engine: EngineBonus(cardSpeed: 0.10),
  );
  static const wellTraveled = SkillNode(
    id: 'well_traveled',
    name: 'Well Traveled',
    description: '+10% max HP, and upgrade picks offer 1 more choice.',
    branch: SkillBranch.wanderer,
    tier: 3,
    maxHpBonus: 0.10,
    extraBasicOffers: 1,
  );
  static const treasureSense = SkillNode(
    id: 'treasure_sense',
    name: 'Treasure Sense',
    description:
        'Every rest stop gives two surprises. 10% chance a card plays twice.',
    branch: SkillBranch.wanderer,
    tier: 4,
    extraSurprises: 1,
    engine: EngineBonus(cardEcho: 0.10),
  );
  static const roadHardened = SkillNode(
    id: 'road_hardened',
    name: 'Road Hardened',
    description:
        'Take 5% less damage, rest stops heal 25% more. Card timer 15% faster.',
    branch: SkillBranch.wanderer,
    tier: 5,
    damageReduction: 0.05,
    restHeal: 0.25,
    engine: EngineBonus(cardSpeed: 0.15),
  );
  static const pilgrimage = SkillNode(
    id: 'pilgrimage',
    name: 'Pilgrimage',
    description:
        'Runs pay 30% more Shards, a third rest surprise. Card '
        'timer 20% faster, 10% card echo.',
    branch: SkillBranch.wanderer,
    tier: 6,
    shardBonus: 0.30,
    extraSurprises: 1,
    engine: EngineBonus(cardSpeed: 0.20, cardEcho: 0.10),
  );

  // ---- Ranger (0.20.0) ----

  // Marksman: crits and big opening shots.
  static const steadyAim = SkillNode(
    id: 'steady_aim',
    name: 'Steady Aim',
    description: '+5% crit chance.',
    branch: SkillBranch.marksman,
    tier: 1,
    critChanceBonus: 0.05,
  );
  static const hawkEye = SkillNode(
    id: 'hawk_eye',
    name: 'Hawk Eye',
    description: 'Crits deal +0.5x damage.',
    branch: SkillBranch.marksman,
    tier: 2,
    critMultiplierBonus: 0.5,
  );
  static const calledShot = SkillNode(
    id: 'called_shot',
    name: 'Called Shot',
    description: 'First hit on each monster deals double.',
    branch: SkillBranch.marksman,
    tier: 3,
    firstHitBonus: 1.0,
  );
  static const piercingShot = SkillNode(
    id: 'piercing_shot',
    name: 'Piercing Shot',
    description: '+30% damage to bosses.',
    branch: SkillBranch.marksman,
    tier: 4,
    bossDamageBonus: 0.30,
  );
  static const sniper = SkillNode(
    id: 'sniper',
    name: 'Sniper',
    description: '+8% crit chance, crits +0.5x damage.',
    branch: SkillBranch.marksman,
    tier: 5,
    critChanceBonus: 0.08,
    critMultiplierBonus: 0.5,
  );
  static const deadeye = SkillNode(
    id: 'deadeye',
    name: 'Deadeye',
    description: '+20% damage. First hit on each monster deals 5x.',
    branch: SkillBranch.marksman,
    tier: 6,
    damageBonus: 0.20,
    firstHitBonus: 3.0,
  );

  // Trapper: slow monsters down and stay safe.
  static const snare = SkillNode(
    id: 'snare',
    name: 'Snare',
    description: 'Monsters attack 8% slower.',
    branch: SkillBranch.trapper,
    tier: 1,
    attackSlow: 0.08,
  );
  static const fieldDressing = SkillNode(
    id: 'field_dressing',
    name: 'Field Dressing',
    description: 'Heal 3% max HP on every kill.',
    branch: SkillBranch.trapper,
    tier: 2,
    healOnKill: 0.03,
  );
  static const huntersMark = SkillNode(
    id: 'hunters_mark',
    name: "Hunter's Mark",
    description: '+50% damage to monsters under 30% HP.',
    branch: SkillBranch.trapper,
    tier: 3,
    executeBonus: 0.5,
  );
  static const tripwire = SkillNode(
    id: 'tripwire',
    name: 'Tripwire',
    description: 'Block the first hit of every stage.',
    branch: SkillBranch.trapper,
    tier: 4,
    blocksPerStage: 1,
  );
  static const bearTrap = SkillNode(
    id: 'bear_trap',
    name: 'Bear Trap',
    description: 'Monsters attack 12% slower. Take 5% less damage.',
    branch: SkillBranch.trapper,
    tier: 5,
    attackSlow: 0.12,
    damageReduction: 0.05,
  );
  static const camouflage = SkillNode(
    id: 'camouflage',
    name: 'Camouflage',
    description: '+10% max HP. Once per run, get back up at 50% HP.',
    branch: SkillBranch.trapper,
    tier: 6,
    maxHpBonus: 0.10,
    revives: 1,
  );

  // Windrunner: auto attacks and card power.
  static const quickDraw = SkillNode(
    id: 'quick_draw',
    name: 'Quick Draw',
    description: 'Auto attacks 15% faster. Momentum +2% per hit.',
    branch: SkillBranch.windrunner,
    tier: 1,
    autoAttackSpeed: 0.15,
    engine: EngineBonus(momentum: 0.02),
  );
  static const broadheads = SkillNode(
    id: 'broadheads',
    name: 'Broadheads',
    description: 'Auto attacks hit 30% harder.',
    branch: SkillBranch.windrunner,
    tier: 2,
    autoDamageBonus: 0.30,
  );
  static const fullQuiver = SkillNode(
    id: 'full_quiver',
    name: 'Full Quiver',
    description: 'All cards 10% stronger.',
    branch: SkillBranch.windrunner,
    tier: 3,
    allCardPower: 0.10,
  );
  static const doubleNock = SkillNode(
    id: 'double_nock',
    name: 'Double Nock',
    description: 'Auto attacks hit one more time. Momentum +1%.',
    branch: SkillBranch.windrunner,
    tier: 4,
    autoAttackHits: 1,
    engine: EngineBonus(momentum: 0.01),
  );
  static const tailwind = SkillNode(
    id: 'tailwind',
    name: 'Tailwind',
    description: 'Auto attacks 20% faster. All cards 20% stronger.',
    branch: SkillBranch.windrunner,
    tier: 5,
    autoAttackSpeed: 0.20,
    allCardPower: 0.20,
  );
  static const arrowStorm = SkillNode(
    id: 'arrow_storm',
    name: 'Arrow Storm',
    description: 'Auto attacks hit one more time and 50% harder. Momentum +2%.',
    branch: SkillBranch.windrunner,
    tier: 6,
    autoAttackHits: 1,
    autoDamageBonus: 0.5,
    engine: EngineBonus(momentum: 0.02),
  );

  // ---- Berserker (0.20.0) ----

  // Fury: hit hard, harder when hurt.
  static const heavyHands = SkillNode(
    id: 'heavy_hands',
    name: 'Heavy Hands',
    description: '+12% damage. Bubbles 25% stronger.',
    branch: SkillBranch.fury,
    tier: 1,
    damageBonus: 0.12,
    engine: EngineBonus(bubbleBonus: 0.25),
  );
  static const bloodied = SkillNode(
    id: 'bloodied',
    name: 'Bloodied',
    description: 'Under half HP, +30% damage.',
    branch: SkillBranch.fury,
    tier: 2,
    lowHpDamage: 0.30,
  );
  static const cleaver = SkillNode(
    id: 'cleaver',
    name: 'Cleaver',
    description: '+50% damage to monsters under 30% HP.',
    branch: SkillBranch.fury,
    tier: 3,
    executeBonus: 0.5,
  );
  static const carnage = SkillNode(
    id: 'carnage',
    name: 'Carnage',
    description: 'Extra damage from a kill carries over. Bubbles +25%.',
    branch: SkillBranch.fury,
    tier: 4,
    overkill: true,
    engine: EngineBonus(bubbleBonus: 0.25),
  );
  static const seeingRed = SkillNode(
    id: 'seeing_red',
    name: 'Seeing Red',
    description:
        'Under half HP, +40% more damage. Crits +0.5x. Rage +2% per hit.',
    branch: SkillBranch.fury,
    tier: 5,
    lowHpDamage: 0.40,
    critMultiplierBonus: 0.5,
    engine: EngineBonus(rage: 0.02),
  );
  static const warcry = SkillNode(
    id: 'warcry',
    name: 'Warcry',
    description: '+35% damage, first hit deals triple. Rage +2% per hit.',
    branch: SkillBranch.fury,
    tier: 6,
    damageBonus: 0.35,
    firstHitBonus: 2.0,
    engine: EngineBonus(rage: 0.02),
  );

  // Bloodthirst: heal by killing.
  static const tasteOfBlood = SkillNode(
    id: 'taste_of_blood',
    name: 'Taste of Blood',
    description: 'Heal 3% max HP on every kill.',
    branch: SkillBranch.bloodthirst,
    tier: 1,
    healOnKill: 0.03,
  );
  static const thickBlood = SkillNode(
    id: 'thick_blood',
    name: 'Thick Blood',
    description: '+15% max HP.',
    branch: SkillBranch.bloodthirst,
    tier: 2,
    maxHpBonus: 0.15,
  );
  static const feast = SkillNode(
    id: 'feast',
    name: 'Feast',
    description: 'Heal 4% more max HP on every kill.',
    branch: SkillBranch.bloodthirst,
    tier: 3,
    healOnKill: 0.04,
  );
  static const deathWish = SkillNode(
    id: 'death_wish',
    name: 'Death Wish',
    description: 'Under 30% HP, take 35% less damage.',
    branch: SkillBranch.bloodthirst,
    tier: 4,
    lastStandReduction: 0.35,
  );
  static const bloodbath = SkillNode(
    id: 'bloodbath',
    name: 'Bloodbath',
    description: 'Heal 5% more max HP on every kill.',
    branch: SkillBranch.bloodthirst,
    tier: 5,
    healOnKill: 0.05,
  );
  static const unkillable = SkillNode(
    id: 'unkillable',
    name: 'Unkillable',
    description: '+15% max HP. Once per run, get back up at 50% HP.',
    branch: SkillBranch.bloodthirst,
    tier: 6,
    maxHpBonus: 0.15,
    revives: 1,
  );

  // Juggernaut: shrug off hits, rage builds fast.
  static const brawler = SkillNode(
    id: 'brawler',
    name: 'Brawler',
    description: 'All cards 15% stronger. Card timer 10% faster.',
    branch: SkillBranch.juggernaut,
    tier: 1,
    allCardPower: 0.15,
    engine: EngineBonus(cardSpeed: 0.10),
  );
  static const hideArmor = SkillNode(
    id: 'hide_armor',
    name: 'Hide Armor',
    description: 'Take 5% less damage.',
    branch: SkillBranch.juggernaut,
    tier: 2,
    damageReduction: 0.05,
  );
  static const shrugOff = SkillNode(
    id: 'shrug_off',
    name: 'Shrug Off',
    description: 'Block the first hit of every stage.',
    branch: SkillBranch.juggernaut,
    tier: 3,
    blocksPerStage: 1,
  );
  static const rageBuilds = SkillNode(
    id: 'rage_builds',
    name: 'Rage Builds',
    description: 'All cards 20% stronger. Card timer 15% faster.',
    branch: SkillBranch.juggernaut,
    tier: 4,
    allCardPower: 0.20,
    engine: EngineBonus(cardSpeed: 0.15),
  );
  static const ironHide = SkillNode(
    id: 'iron_hide',
    name: 'Iron Hide',
    description: 'Take 10% less damage.',
    branch: SkillBranch.juggernaut,
    tier: 5,
    damageReduction: 0.10,
  );
  static const titan = SkillNode(
    id: 'titan',
    name: 'Titan',
    description: '+25% max HP, boss damage, card power. Cards 15% faster.',
    branch: SkillBranch.juggernaut,
    tier: 6,
    maxHpBonus: 0.25,
    bossDamageBonus: 0.25,
    allCardPower: 0.25,
    engine: EngineBonus(cardSpeed: 0.15),
  );

  // ---- Beastcaller (0.20.0) ----

  // Pack: stronger companions.
  static const kinship = SkillNode(
    id: 'kinship',
    name: 'Kinship',
    description: 'Companion effects 20% stronger.',
    branch: SkillBranch.pack,
    tier: 1,
    companionPower: 0.20,
  );
  static const feralBond = SkillNode(
    id: 'feral_bond',
    name: 'Feral Bond',
    description: 'Companion fights 2 levels higher.',
    branch: SkillBranch.pack,
    tier: 2,
    companionBonusLevels: 2,
  );
  static const callOfHome = SkillNode(
    id: 'call_of_home',
    name: 'Call of Home',
    description: 'Beast Eggs 50% more likely. +1 companion slot.',
    branch: SkillBranch.pack,
    tier: 3,
    companionFindBonus: 0.5,
    engine: EngineBonus(companionSlots: 1),
  );
  static const alphaCall = SkillNode(
    id: 'alpha_call',
    name: 'Alpha Call',
    description: 'Companion effects 30% stronger.',
    branch: SkillBranch.pack,
    tier: 4,
    companionPower: 0.30,
  );
  static const ancientBond = SkillNode(
    id: 'ancient_bond',
    name: 'Ancient Bond',
    description: 'Companion fights 3 more levels higher.',
    branch: SkillBranch.pack,
    tier: 5,
    companionBonusLevels: 3,
  );
  static const primalPack = SkillNode(
    id: 'primal_pack',
    name: 'Primal Pack',
    description:
        'Companion effects 40% stronger, 2 more levels. +1 companion slot.',
    branch: SkillBranch.pack,
    tier: 6,
    companionPower: 0.40,
    companionBonusLevels: 2,
    engine: EngineBonus(companionSlots: 1),
  );

  // Wilds: a faster companion and a sturdier hero.
  static const swiftPaws = SkillNode(
    id: 'swift_paws',
    name: 'Swift Paws',
    description: 'Companion acts 15% more often.',
    branch: SkillBranch.wilds,
    tier: 1,
    companionSpeed: 0.15,
  );
  static const mossBed = SkillNode(
    id: 'moss_bed',
    name: 'Moss Bed',
    description: 'Rest stops heal 25% max HP.',
    branch: SkillBranch.wilds,
    tier: 2,
    restHeal: 0.25,
  );
  static const thicket = SkillNode(
    id: 'thicket',
    name: 'Thicket',
    description: '+15% max HP.',
    branch: SkillBranch.wilds,
    tier: 3,
    maxHpBonus: 0.15,
  );
  static const stampede = SkillNode(
    id: 'stampede',
    name: 'Stampede',
    description: 'Companion acts 25% more often.',
    branch: SkillBranch.wilds,
    tier: 4,
    companionSpeed: 0.25,
  );
  static const barkskin = SkillNode(
    id: 'barkskin',
    name: 'Barkskin',
    description: 'Take 10% less damage.',
    branch: SkillBranch.wilds,
    tier: 5,
    damageReduction: 0.10,
  );
  static const wildSurge = SkillNode(
    id: 'wild_surge',
    name: 'Wild Surge',
    description: 'Companion acts 30% more often. +15% damage.',
    branch: SkillBranch.wilds,
    tier: 6,
    companionSpeed: 0.30,
    damageBonus: 0.15,
  );

  // Spirit: the hero card and the hero's own hits.
  static const spiritCall = SkillNode(
    id: 'spirit_call',
    name: 'Spirit Call',
    description: 'All cards 15% stronger. Card timer 10% faster.',
    branch: SkillBranch.spirit,
    tier: 1,
    allCardPower: 0.15,
    engine: EngineBonus(cardSpeed: 0.10),
  );
  static const totem = SkillNode(
    id: 'totem',
    name: 'Totem',
    description: 'All cards 10% stronger.',
    branch: SkillBranch.spirit,
    tier: 2,
    allCardPower: 0.10,
  );
  static const kindredStrikes = SkillNode(
    id: 'kindred_strikes',
    name: 'Kindred Strikes',
    description: '+15% damage, +5% crit chance.',
    branch: SkillBranch.spirit,
    tier: 3,
    damageBonus: 0.15,
    critChanceBonus: 0.05,
  );
  static const spiritWard = SkillNode(
    id: 'spirit_ward',
    name: 'Spirit Ward',
    description: 'Block the first hit of every stage.',
    branch: SkillBranch.spirit,
    tier: 4,
    blocksPerStage: 1,
  );
  static const moonHowl = SkillNode(
    id: 'moon_howl',
    name: 'Moon Howl',
    description: 'All cards 25% stronger. 10% chance a card plays twice.',
    branch: SkillBranch.spirit,
    tier: 5,
    allCardPower: 0.25,
    engine: EngineBonus(cardEcho: 0.10),
  );
  static const greatSpirit = SkillNode(
    id: 'great_spirit',
    name: 'Great Spirit',
    description: '+25% damage. Card timer 20% faster. Once per run, get back up at 50% HP.',
    branch: SkillBranch.spirit,
    tier: 6,
    damageBonus: 0.25,
    revives: 1,
    engine: EngineBonus(cardSpeed: 0.20),
  );

  static const ranger = [
    steadyAim,
    hawkEye,
    calledShot,
    piercingShot,
    sniper,
    deadeye,
    snare,
    fieldDressing,
    huntersMark,
    tripwire,
    bearTrap,
    camouflage,
    quickDraw,
    broadheads,
    fullQuiver,
    doubleNock,
    tailwind,
    arrowStorm,
  ];

  static const berserker = [
    heavyHands,
    bloodied,
    cleaver,
    carnage,
    seeingRed,
    warcry,
    tasteOfBlood,
    thickBlood,
    feast,
    deathWish,
    bloodbath,
    unkillable,
    brawler,
    hideArmor,
    shrugOff,
    rageBuilds,
    ironHide,
    titan,
  ];

  static const beastcaller = [
    kinship,
    feralBond,
    callOfHome,
    alphaCall,
    ancientBond,
    primalPack,
    swiftPaws,
    mossBed,
    thicket,
    stampede,
    barkskin,
    wildSurge,
    spiritCall,
    totem,
    kindredStrikes,
    spiritWard,
    moonHowl,
    greatSpirit,
  ];

  /// Every node of every hero.
  static const all = [...knight, ...ranger, ...berserker, ...beastcaller];

  /// The nodes of [heroId]'s tree, in catalog order.
  static List<SkillNode> ofHero(String heroId) => [
    for (final n in all)
      if (n.heroId == heroId) n,
  ];

  /// The Knight's tree: the original 36 nodes (kept from before heroes).
  static const knight = [
    sharpEdge,
    keenInstinct,
    executioner,
    overkill,
    toughSkin,
    secondHelping,
    ironGuard,
    lastStand,
    nestEgg,
    haggler,
    freeReroll,
    fortune,
    quickPaws,
    kindredBond,
    beastLure,
    alphaBond,
    deadlyPrecision,
    warlord,
    thickSkull,
    undying,
    deepPockets,
    tycoon,
    packLeader,
    wildHeart,
    rhythm,
    followThrough,
    openingBlow,
    drills,
    whirlwind,
    bladeStorm,
    campfire,
    scavenger,
    wellTraveled,
    treasureSense,
    roadHardened,
    pilgrimage,
  ];

  /// The nodes of [branch], in buying order.
  static List<SkillNode> branch(SkillBranch branch) => [
    for (final n in all)
      if (n.branch == branch) n,
  ]..sort((a, b) => a.tier.compareTo(b.tier));

  static SkillNode? byId(String? id) {
    for (final n in all) {
      if (n.id == id) return n;
    }
    return null;
  }
}

/// Why a node can or can't be bought right now.
enum SkillState {
  owned,
  available,
  tooExpensive,
  needsPrevious,
  needsStage,

  /// The node's hero isn't unlocked yet.
  heroLocked,
}

/// The combined effect of the owned nodes.
class SkillBonuses {
  const SkillBonuses({
    this.damageBonus = 0,
    this.critChanceBonus = 0,
    this.executeBonus = 0,
    this.overkill = false,
    this.maxHpBonus = 0,
    this.healOnKill = 0,
    this.blocksPerStage = 0,
    this.lastStandReduction = 0,
    this.startingGold = 0,
    this.cardDiscount = 0,
    this.freeRerolls = 0,
    this.extraShopOffers = 0,
    this.shardBonus = 0,
    this.companionSpeed = 0,
    this.companionPower = 0,
    this.companionFindBonus = 0,
    this.companionBonusLevels = 0,
    this.autoAttackSpeed = 0,
    this.autoDamageBonus = 0,
    this.firstHitBonus = 0,
    this.autoAttackHits = 0,
    this.damageReduction = 0,
    this.revives = 0,
    this.critMultiplierBonus = 0,
    this.savingsBoost = 0,
    this.restHeal = 0,
    this.restGold = 0,
    this.extraSurprises = 0,
    this.bossGoldBonus = 0,
    this.extraBasicOffers = 0,
    this.allCardPower = 0,
    this.lowHpDamage = 0,
    this.attackSlow = 0,
    this.bossDamageBonus = 0,
    this.engine = EngineBonus.none,
  });

  static const none = SkillBonuses();

  /// Executioner works under this share of the monster's max HP.
  static const executeBelow = 0.3;

  /// Last Stand works under this share of the hero's max HP.
  static const lastStandBelow = 0.3;

  factory SkillBonuses.of(Iterable<SkillNode> nodes) {
    var b = const SkillBonuses();
    for (final n in nodes) {
      b = SkillBonuses(
        damageBonus: b.damageBonus + n.damageBonus,
        critChanceBonus: b.critChanceBonus + n.critChanceBonus,
        executeBonus: b.executeBonus + n.executeBonus,
        overkill: b.overkill || n.overkill,
        maxHpBonus: b.maxHpBonus + n.maxHpBonus,
        healOnKill: b.healOnKill + n.healOnKill,
        blocksPerStage: b.blocksPerStage + n.blocksPerStage,
        lastStandReduction: b.lastStandReduction + n.lastStandReduction,
        startingGold: b.startingGold + n.startingGold,
        cardDiscount: b.cardDiscount + n.cardDiscount,
        freeRerolls: b.freeRerolls + n.freeRerolls,
        extraShopOffers: b.extraShopOffers + n.extraShopOffers,
        shardBonus: b.shardBonus + n.shardBonus,
        companionSpeed: b.companionSpeed + n.companionSpeed,
        companionPower: b.companionPower + n.companionPower,
        companionFindBonus: b.companionFindBonus + n.companionFindBonus,
        companionBonusLevels: b.companionBonusLevels + n.companionBonusLevels,
        autoAttackSpeed: b.autoAttackSpeed + n.autoAttackSpeed,
        autoDamageBonus: b.autoDamageBonus + n.autoDamageBonus,
        firstHitBonus: b.firstHitBonus + n.firstHitBonus,
        autoAttackHits: b.autoAttackHits + n.autoAttackHits,
        damageReduction: b.damageReduction + n.damageReduction,
        revives: b.revives + n.revives,
        critMultiplierBonus: b.critMultiplierBonus + n.critMultiplierBonus,
        savingsBoost: b.savingsBoost + n.savingsBoost,
        restHeal: b.restHeal + n.restHeal,
        restGold: b.restGold + n.restGold,
        extraSurprises: b.extraSurprises + n.extraSurprises,
        bossGoldBonus: b.bossGoldBonus + n.bossGoldBonus,
        extraBasicOffers: b.extraBasicOffers + n.extraBasicOffers,
        allCardPower: b.allCardPower + n.allCardPower,
        lowHpDamage: b.lowHpDamage + n.lowHpDamage,
        attackSlow: b.attackSlow + n.attackSlow,
        bossDamageBonus: b.bossDamageBonus + n.bossDamageBonus,
        engine: b.engine + n.engine,
      );
    }
    return b;
  }

  final double damageBonus;
  final double critChanceBonus;
  final double executeBonus;
  final bool overkill;
  final double maxHpBonus;
  final double healOnKill;
  final int blocksPerStage;
  final double lastStandReduction;
  final int startingGold;
  final double cardDiscount;
  final int freeRerolls;
  final int extraShopOffers;
  final double shardBonus;
  final double companionSpeed;
  final double companionPower;
  final double companionFindBonus;
  final int companionBonusLevels;
  final double autoAttackSpeed;
  final double autoDamageBonus;
  final double firstHitBonus;
  final int autoAttackHits;
  final double damageReduction;
  final int revives;
  final double critMultiplierBonus;
  final int savingsBoost;
  final double restHeal;
  final int restGold;
  final int extraSurprises;
  final double bossGoldBonus;
  final int extraBasicOffers;
  final double allCardPower;
  final double lowHpDamage;
  final double attackSlow;
  final double bossDamageBonus;

  /// Engine stats, all nodes added up.
  final EngineBonus engine;
}

/// Skill Points (0.29.0): skill nodes cost points, not Shards. Points come
/// from a Hero Level shared by every hero, which rises with stages cleared
/// in any mode. Respec gives the points back to the pool.
class SkillPoints {
  /// Stages cleared per Hero Level (and per Skill Point).
  static const stagesPerLevel = 24;
}
