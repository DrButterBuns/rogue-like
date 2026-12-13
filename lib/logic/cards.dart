/// Run upgrades (called basic cards before 0.22.0): bought in the run
/// shop, they last until the run ends. Each one adds flat stats and makes
/// one type of deck card stronger ([CardDef.boostType]), so buying follows
/// the deck (see deck.dart). No limit, but each one bought makes the next
/// cost more ([Balance.basicPrice]).
///
/// [CardDef] is also the stat bundle of timed deck card buffs
/// ([BuffDef.bonus]), so every stat here can be a buff too.
///
/// Plain Dart. Every card is a set of numbers that [CardStats] adds up, so a
/// new card is one entry in [CardCatalog.all].
library;

import 'dart:math';

import 'deck.dart';
import 'engines.dart';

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
    this.name = '',
    this.description = '',
    this.rarity = Rarity.common,
    this.type = CardType.trinket,
    this.kind = CardKind.basic,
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
    this.boostType,
    this.boost = 0,
    this.allCardPower = 0,
    this.runShardBonus = 0,
    this.engine = EngineBonus.none,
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

  /// Shown over the name on shop tiles.
  String get label =>
      boostType == null ? 'Upgrade' : '${boostType!.label} upgrade';

  /// +0.15 means +15% damage. Stacks additively.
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

  /// A blocked hit strikes back for this many times the damage.
  final double blockCounter;

  /// +0.06 means +6% damage for every kill in a row without taking a
  /// hit (blocked hits don't count). Up to [CardStats.maxMomentumStacks].
  final double momentumPerKill;

  /// The second hit of an Echo tap is always a crit.
  final bool echoAlwaysCrits;

  /// +0.03 means +3% damage for every 10 gold carried (up to 150 gold).
  final double damagePerTenGold;

  /// +0.04 means +4% damage for every different card owned.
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

  /// Extra damage against a monster under [CardStats.executeBelow] HP.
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

  /// Extra damage while under [CardStats.lowHpBelow] HP.
  final double lowHpDamage;

  /// 0.30 means the companion acts 30% more often.
  final double companionSpeed;

  /// +0.08 means +8% damage for every boss killed this run.
  final double damagePerBoss;

  /// The deck card type this upgrade makes stronger, by [boost]
  /// (0.15 = +15% power). See [DeckType.powerMeans].
  final DeckType? boostType;
  final double boost;

  /// 0.10 means every deck card type gets +10% power.
  final double allCardPower;

  /// +0.06 means the run pays 6% more Shards (endless runs only).
  final double runShardBonus;

  /// "Attack cards +15%", or null.
  /// Engine and Rally stats (0.25.0).
  final EngineBonus engine;

  String? get boostText => boostType == null
      ? null
      : '${boostType!.label} cards +${(boost * 100).round()}%';

  @override
  String toString() => 'CardDef($id)';
}

class CardCatalog {
  // Run upgrades: flat stats plus a deck card type boost. 0.27.0: picked
  // free after bosses (5 a World at most), so every value is 3x 0.26's.

  /// Vault card: 03 Content/Cards/Whetstone.
  static const whetstone = CardDef(
    id: 'whetstone',
    name: 'Whetstone',
    description: '+24% damage.',
    rarity: Rarity.common,
    type: CardType.weapon,
    kind: CardKind.basic,
    boostType: DeckType.attack,
    boost: 0.45,
    damageBonus: 0.24,
  );

  static const keenEye = CardDef(
    id: 'keen_eye',
    name: 'Keen Eye',
    description: '+6% crit chance.',
    rarity: Rarity.common,
    type: CardType.hero,
    kind: CardKind.basic,
    boostType: DeckType.spell,
    boost: 0.45,
    critChanceBonus: 0.06,
  );

  static const quickHands = CardDef(
    id: 'quick_hands',
    name: 'Quick Hands',
    description: 'Auto attacks 24% faster (caps at twice as fast).',
    rarity: Rarity.common,
    type: CardType.hero,
    kind: CardKind.basic,
    boostType: DeckType.summon,
    boost: 0.3,
    autoAttackSpeed: 0.24,
  );

  static const hourglass = CardDef(
    id: 'hourglass',
    name: 'Hourglass',
    description: 'Monsters attack 15% slower (all slow caps at 50%).',
    rarity: Rarity.common,
    type: CardType.trinket,
    kind: CardKind.basic,
    boostType: DeckType.buff,
    boost: 0.45,
    attackSlow: 0.15,
  );

  static const brutalEdge = CardDef(
    id: 'brutal_edge',
    name: 'Brutal Edge',
    description: 'Crits deal +0.6x more damage.',
    rarity: Rarity.common,
    type: CardType.weapon,
    kind: CardKind.basic,
    boostType: DeckType.attack,
    boost: 0.3,
    critMultiplierBonus: 0.6,
  );

  static const giantSlayer = CardDef(
    id: 'giant_slayer',
    name: 'Giant Slayer',
    description: '+45% damage against bosses.',
    rarity: Rarity.common,
    type: CardType.weapon,
    kind: CardKind.basic,
    boostType: DeckType.attack,
    boost: 0.45,
    bossDamageBonus: 0.45,
  );

  static const ironSkin = CardDef(
    id: 'iron_skin',
    name: 'Iron Skin',
    description: 'Take 15% less damage (caps at 50%).',
    rarity: Rarity.common,
    type: CardType.armor,
    kind: CardKind.basic,
    boostType: DeckType.guard,
    boost: 0.45,
    damageReduction: 0.15,
  );

  static const trollBlood = CardDef(
    id: 'troll_blood',
    name: 'Troll Blood',
    description: 'Heal 9% of max HP after every kill.',
    rarity: Rarity.common,
    type: CardType.hero,
    kind: CardKind.basic,
    boostType: DeckType.guard,
    boost: 0.3,
    healOnKill: 0.09,
  );

  static const vitalCharm = CardDef(
    id: 'vital_charm',
    name: 'Vital Charm',
    description: '+36 max HP.',
    rarity: Rarity.common,
    type: CardType.armor,
    kind: CardKind.basic,
    boostType: DeckType.guard,
    boost: 0.45,
    bonusMaxHp: 36,
  );

  // 0.11.0 basic cards.

  static const luckyCoin = CardDef(
    id: 'lucky_coin',
    name: 'Lucky Coin',
    description: 'Kills pay +18% Shards.',
    rarity: Rarity.common,
    type: CardType.trinket,
    kind: CardKind.basic,
    boostType: DeckType.gold,
    boost: 0.6,
    goldBonus: 0.18,
  );

  static const battleCry = CardDef(
    id: 'battle_cry',
    name: 'Battle Cry',
    description: '+15% damage and +3% crit chance.',
    rarity: Rarity.common,
    type: CardType.hero,
    kind: CardKind.basic,
    boostType: DeckType.buff,
    boost: 0.45,
    damageBonus: 0.15,
    critChanceBonus: 0.03,
  );

  static const fleetFeet = CardDef(
    id: 'fleet_feet',
    name: 'Fleet Feet',
    description: 'Monsters attack 9% slower, and auto attacks 12% faster.',
    rarity: Rarity.common,
    type: CardType.hero,
    kind: CardKind.basic,
    boostType: DeckType.summon,
    boost: 0.3,
    attackSlow: 0.09,
    autoAttackSpeed: 0.12,
  );

  static const herbalPouch = CardDef(
    id: 'herbal_pouch',
    name: 'Herbal Pouch',
    description: '+18 max HP, and heal 3% of max HP after every kill.',
    rarity: Rarity.common,
    type: CardType.trinket,
    kind: CardKind.basic,
    boostType: DeckType.guard,
    boost: 0.3,
    bonusMaxHp: 18,
    healOnKill: 0.03,
  );

  static const heavySwing = CardDef(
    id: 'heavy_swing',
    name: 'Heavy Swing',
    description: 'Auto attacks hit 36% harder.',
    rarity: Rarity.common,
    type: CardType.weapon,
    kind: CardKind.basic,
    boostType: DeckType.summon,
    boost: 0.45,
    autoDamageBonus: 0.36,
  );

  static const temperedSteel = CardDef(
    id: 'tempered_steel',
    name: 'Tempered Steel',
    description: '+12% damage, and crits deal +0.3x more.',
    rarity: Rarity.common,
    type: CardType.weapon,
    kind: CardKind.basic,
    boostType: DeckType.buff,
    boost: 0.3,
    damageBonus: 0.12,
    critMultiplierBonus: 0.3,
  );

  // 0.22.0 upgrades: more ways to boost each deck card type.

  static const arcaneInk = CardDef(
    id: 'arcane_ink',
    name: 'Arcane Ink',
    description: '+15% damage.',
    type: CardType.trinket,
    damageBonus: 0.15,
    boostType: DeckType.spell,
    boost: 0.45,
  );

  static const runeStone = CardDef(
    id: 'rune_stone',
    name: 'Rune Stone',
    description: '+3% crit chance.',
    type: CardType.trinket,
    critChanceBonus: 0.03,
    boostType: DeckType.spell,
    boost: 0.75,
  );

  static const beastTreats = CardDef(
    id: 'beast_treats',
    name: 'Beast Treats',
    description: 'Your companion acts 24% more often.',
    type: CardType.trinket,
    companionSpeed: 0.24,
    boostType: DeckType.summon,
    boost: 0.6,
  );

  static const coinPouch = CardDef(
    id: 'coin_pouch',
    name: 'Coin Pouch',
    description: 'Kills pay +12% Shards.',
    type: CardType.trinket,
    goldBonus: 0.12,
    boostType: DeckType.gold,
    boost: 0.45,
  );

  static const shardDust = CardDef(
    id: 'shard_dust',
    name: 'Shard Dust',
    description: 'Banked Shards pay +18% (endless runs).',
    type: CardType.trinket,
    runShardBonus: 0.18,
    boostType: DeckType.gold,
    boost: 0.3,
  );

  static const focusCrystal = CardDef(
    id: 'focus_crystal',
    name: 'Focus Crystal',
    description: '+9% damage. All cards +30% power.',
    type: CardType.trinket,
    damageBonus: 0.09,
    allCardPower: 0.3,
  );

  /// Flat stats, no limit, rising price.
  // 0.25.0 engine upgrades.

  static const packTreats = CardDef(
    id: 'pack_treats',
    name: 'Pack Treats',
    description: 'Every companion fights 3 levels higher this run.',
    type: CardType.trinket,
    engine: EngineBonus(companionLevels: 3),
    boostType: DeckType.summon,
    boost: 0.3,
  );

  static const coinSack = CardDef(
    id: 'coin_sack',
    name: 'Coin Sack',
    description: 'Coin Barrage +45% (no Barrage yet: starts a small one).',
    type: CardType.trinket,
    engine: EngineBonus(coinBarrage: 0.45),
    boostType: DeckType.gold,
    boost: 0.3,
  );

  static const cardSleeve = CardDef(
    id: 'card_sleeve',
    name: 'Card Sleeve',
    description: 'The card timer runs 24% faster.',
    type: CardType.trinket,
    engine: EngineBonus(cardSpeed: 0.24),
    boostType: DeckType.spell,
    boost: 0.3,
  );

  static const whetBlade = CardDef(
    id: 'whet_blade',
    name: 'Honed Rhythm',
    description: 'Momentum: each auto hit on a monster is 3% faster.',
    type: CardType.trinket,
    engine: EngineBonus(momentum: 0.03),
    boostType: DeckType.attack,
    boost: 0.3,
  );

  static const rallyHorn = CardDef(
    id: 'rally_horn',
    name: 'Rally Horn',
    description: 'Rally fills 45% faster and lasts 3s longer.',
    type: CardType.trinket,
    engine: EngineBonus(rallyFill: 0.45, rallySeconds: 3),
    boostType: DeckType.buff,
    boost: 0.3,
  );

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
    arcaneInk,
    runeStone,
    beastTreats,
    coinPouch,
    focusCrystal,
    shardDust,
    packTreats,
    coinSack,
    cardSleeve,
    whetBlade,
    rallyHorn,
  ];

  static const all = <CardDef>[...basics];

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
    this.power = const {},
    this.allCardPower = 0,
    this.runShardBonus = 0,
    this.engine = EngineBonus.none,
  });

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
    final kinds = <String>{};
    final power = <DeckType, double>{};
    var allCardPower = 0.0;
    var shardBonus = 0.0;
    var engine = EngineBonus.none;
    for (final c in cards) {
      engine = engine + c.engine;
      kinds.add(c.id);
      if (c.boostType case final t?) power[t] = (power[t] ?? 0) + c.boost;
      allCardPower += c.allCardPower;
      shardBonus += c.runShardBonus;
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
      power: power,
      allCardPower: allCardPower,
      runShardBonus: shardBonus,
      engine: engine,
    );
  }

  static const none = CardStats();

  /// Extra power of each deck card type from upgrades (0.15 = +15%).
  final Map<DeckType, double> power;

  /// 0.10 means every deck card type gets +10% power.
  final double allCardPower;
  final double runShardBonus;

  /// Engine and Rally stats from upgrades and buffs (0.25.0).
  final EngineBonus engine;

  /// Power bonus for [t] (0 if none).
  double powerOf(DeckType t) => (power[t] ?? 0) + allCardPower;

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
}
