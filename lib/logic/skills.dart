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

enum SkillBranch {
  striker('Striker', 'Damage'),
  survivor('Survivor', 'Survival'),
  merchant('Merchant', 'Greed'),
  beastmaster('Beastmaster', 'Companions'),
  tactician('Tactician', 'Auto attacks'),
  wanderer('Wanderer', 'Rest stops');

  const SkillBranch(this.label, this.theme);
  final String label;
  final String theme;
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
  });

  final String id;
  final String name;
  final String description;
  final SkillBranch branch;

  /// 1..6. Sets the cost and the best stage needed.
  final int tier;

  /// Shards to buy this node.
  int get cost => SkillCatalog.tierCosts[tier - 1];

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

  /// +1.0 means double the chance a boss frees a companion.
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

  @override
  String toString() => 'SkillNode($id)';
}

class SkillCatalog {
  /// Shards per tier.
  static const tierCosts = [15, 50, 150, 400, 900, 1600];

  /// Best stage needed per tier.
  static const tierStages = [0, 0, 10, 15, 20, 30];

  // Striker: damage.
  static const sharpEdge = SkillNode(
    id: 'sharp_edge',
    name: 'Sharp Edge',
    description: '+10% tap damage, and auto attacks 15% faster.',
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
        'Extra damage from a killing tap carries into the next '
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
    description: 'Start every run with 30 gold.',
    branch: SkillBranch.merchant,
    tier: 1,
    startingGold: 30,
  );
  static const haggler = SkillNode(
    id: 'haggler',
    name: 'Haggler',
    description: 'Shop cards cost 15% less.',
    branch: SkillBranch.merchant,
    tier: 2,
    cardDiscount: 0.15,
  );
  static const freeReroll = SkillNode(
    id: 'free_reroll',
    name: 'Friendly Face',
    description: 'The first reroll at every shop is free.',
    branch: SkillBranch.merchant,
    tier: 3,
    freeRerolls: 1,
  );
  static const fortune = SkillNode(
    id: 'fortune',
    name: 'Fortune',
    description: 'Shops sell a 4th deck card, and runs pay 20% more Shards.',
    branch: SkillBranch.merchant,
    tier: 4,
    extraShopOffers: 1,
    shardBonus: 0.20,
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
    description: 'Bosses are twice as likely to free a companion.',
    branch: SkillBranch.beastmaster,
    tier: 3,
    companionFindBonus: 1.0,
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
        '+30% tap damage, and the first hit on every monster '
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
    description: 'Savings pay double at every shop.',
    branch: SkillBranch.merchant,
    tier: 5,
    savingsBoost: 1,
  );
  static const tycoon = SkillNode(
    id: 'tycoon',
    name: 'Tycoon',
    description: 'Bosses pay double gold, and shops sell a 3rd basic card.',
    branch: SkillBranch.merchant,
    tier: 6,
    bossGoldBonus: 1.0,
    extraBasicOffers: 1,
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
    description: 'Auto attacks come 10% faster.',
    branch: SkillBranch.tactician,
    tier: 1,
    autoAttackSpeed: 0.10,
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
    description: '+4% crit chance, and auto attacks come 15% faster.',
    branch: SkillBranch.tactician,
    tier: 4,
    critChanceBonus: 0.04,
    autoAttackSpeed: 0.15,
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
    description: 'Auto attacks come 25% faster and hit 50% harder.',
    branch: SkillBranch.tactician,
    tier: 6,
    autoAttackSpeed: 0.25,
    autoDamageBonus: 0.5,
  );

  // Wanderer: rest stops and the road.
  static const campfire = SkillNode(
    id: 'campfire',
    name: 'Campfire',
    description: 'Rest stops heal 25% of max HP.',
    branch: SkillBranch.wanderer,
    tier: 1,
    restHeal: 0.25,
  );
  static const scavenger = SkillNode(
    id: 'scavenger',
    name: 'Scavenger',
    description: 'Find 20 gold at every rest stop.',
    branch: SkillBranch.wanderer,
    tier: 2,
    restGold: 20,
  );
  static const wellTraveled = SkillNode(
    id: 'well_traveled',
    name: 'Well Traveled',
    description: '+10% max HP, and shops sell a 3rd basic card.',
    branch: SkillBranch.wanderer,
    tier: 3,
    maxHpBonus: 0.10,
    extraBasicOffers: 1,
  );
  static const treasureSense = SkillNode(
    id: 'treasure_sense',
    name: 'Treasure Sense',
    description: 'Every rest stop gives two surprises instead of one.',
    branch: SkillBranch.wanderer,
    tier: 4,
    extraSurprises: 1,
  );
  static const roadHardened = SkillNode(
    id: 'road_hardened',
    name: 'Road Hardened',
    description: 'Take 5% less damage, and rest stops heal 25% more.',
    branch: SkillBranch.wanderer,
    tier: 5,
    damageReduction: 0.05,
    restHeal: 0.25,
  );
  static const pilgrimage = SkillNode(
    id: 'pilgrimage',
    name: 'Pilgrimage',
    description:
        'Runs pay 30% more Shards, and rest stops give a third '
        'surprise.',
    branch: SkillBranch.wanderer,
    tier: 6,
    shardBonus: 0.30,
    extraSurprises: 1,
  );

  static const all = [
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
enum SkillState { owned, available, tooExpensive, needsPrevious, needsStage }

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
}
