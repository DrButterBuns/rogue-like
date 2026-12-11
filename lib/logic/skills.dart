/// The skill tree: permanent nodes bought with Shards (vault: 02 Systems/
/// Skill Tree).
///
/// Four branches of four nodes. Nodes in a branch are bought in order, and
/// the deeper ones also need a best stage, so the tree tracks mastery too.
/// Unlike armor (a gamble), every node is a known, chosen effect, and the
/// last node of each branch adds a new mechanic. Respec is free.
///
/// Plain Dart. [MetaProgress] keeps which nodes are owned.
library;

enum SkillBranch {
  striker('Striker', 'Damage'),
  survivor('Survivor', 'Survival'),
  merchant('Merchant', 'Greed'),
  beastmaster('Beastmaster', 'Companions');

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
  });

  final String id;
  final String name;
  final String description;
  final SkillBranch branch;

  /// 1..4. Sets the cost and the best stage needed.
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

  @override
  String toString() => 'SkillNode($id)';
}

class SkillCatalog {
  /// Shards per tier.
  static const tierCosts = [25, 60, 120, 250];

  /// Best stage needed per tier.
  static const tierStages = [0, 0, 10, 15];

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
}
