/// Deck cards (0.22.0): the player collects cards outside runs and builds a
/// deck of [DeckRules.deckSize] different ones. In a run the hero holds
/// [DeckRules.handSize] of them. Taps and auto attacks fill one charge
/// meter; a card in hand can be played once the meter holds its cost. A
/// played card goes to the bottom of the deck and the next one is drawn.
///
/// Every card has a [DeckType]. Upgrades bought in the run shop add stats
/// and raise the power of one type ("Spell cards +15%"), so shopping
/// follows the deck.
///
/// Plain Dart. [Run] plays the cards; [MetaProgress] keeps the collection.
library;

import 'dart:math';

import 'cards.dart';

/// What a card does, and which shop upgrades make it stronger.
enum DeckType {
  attack('Attack', 0xFFEF5350, 'damage'),
  spell('Spell', 0xFFAB47BC, 'damage, burn and freeze time'),
  guard('Guard', 0xFF42A5F5, 'healing and shield time'),
  buff('Buff', 0xFFFF9800, 'buff time'),
  summon('Summon', 0xFF43A047, 'summon damage and healing'),
  gold('Gold', 0xFFFFB300, 'gold');

  const DeckType(this.label, this.color, this.powerMeans);

  final String label;

  /// Card face color (ARGB).
  final int color;

  /// What "+X% power" does for this type, for help text.
  final String powerMeans;
}

enum DeckRarity {
  common('Common', 0xFF90A4AE, salvage: 3),
  uncommon('Uncommon', 0xFF66BB6A, salvage: 8),
  rare('Rare', 0xFF42A5F5, salvage: 20),
  epic('Epic', 0xFFAB47BC, salvage: 50),
  legendary('Legendary', 0xFFFFB300, salvage: 120),

  /// A hero's own card: never in packs, always in that hero's deck.
  hero('Hero', 0xFFFF7043, salvage: 0);

  const DeckRarity(this.label, this.color, {required this.salvage});

  final String label;

  /// Border and gem color (ARGB).
  final int color;

  /// Shards for a copy already owned.
  final int salvage;
}

/// A timed effect on the hero (Buff cards and some Guard, Spell and Gold
/// cards).
class BuffDef {
  const BuffDef({
    required this.seconds,
    this.bonus,
    this.damageMult = 1,
    this.autoSpeedMult = 1,
    this.invulnerable = false,
    this.healPerTap = 0,
    this.healPerSecond = 0,
  });

  final double seconds;

  /// Stats added while it lasts (any upgrade stat: damage, crit, thorns,
  /// echo, gold, slow...).
  final CardDef? bonus;

  /// Tap and auto attack damage is multiplied by this.
  final double damageMult;

  /// Auto attacks come this many times as often.
  final double autoSpeedMult;

  /// Monster hits and boss specials do nothing.
  final bool invulnerable;

  /// Share of max HP healed by every tap.
  final double healPerTap;

  /// Share of max HP healed every second.
  final double healPerSecond;
}

/// Something that fights for a while (Summon cards).
class SummonDef {
  const SummonDef({
    required this.name,
    required this.every,
    required this.seconds,
    this.hit = 0,
    this.heal = 0,
  });

  final String name;

  /// Seconds between actions.
  final double every;

  /// How long it stays.
  final double seconds;

  /// Damage of one action, times tap damage.
  final double hit;

  /// Share of max HP one action heals.
  final double heal;
}

class PlayCard {
  const PlayCard({
    required this.id,
    required this.name,
    required this.type,
    required this.rarity,
    required this.cost,
    required this.text,
    this.damage = 0,
    this.hits = 1,
    this.alwaysCrit = false,
    this.breaks = false,
    this.stuns = false,
    this.executeMult = 0,
    this.bossMult = 0,
    this.freshMult = 0,
    this.burn = 0,
    this.burnSeconds = 0,
    this.freezeSeconds = 0,
    this.heal = 0,
    this.blocks = 0,
    this.blockCounter = 0,
    this.buff,
    this.summon,
    this.companionActions = 0,
    this.spiritBite = 0,
    this.autoShots = 0,
    this.gold = 0,
    this.goldShare = 0,
    this.goldShareCap = 0,
    this.bounty = 0,
    this.chargeBack = 0,
    this.shards = 0,
    this.heroId,
  });

  final String id;
  final String name;
  final DeckType type;
  final DeckRarity rarity;

  /// Charge needed to play it.
  final int cost;

  /// What it does, short enough for a card in hand.
  final String text;

  /// Damage of each hit, times tap damage (0 = no hit). Every hit rolls
  /// for a crit.
  final double damage;
  final int hits;
  final bool alwaysCrit;

  /// Cracks shells, breaks shields and ends boss specials.
  final bool breaks;

  /// The monster's next attack starts over.
  final bool stuns;

  /// Extra damage against a monster under [DeckRules.executeBelow] HP
  /// (2 = triple).
  final double executeMult;

  /// Extra damage against bosses (1 = double).
  final double bossMult;

  /// Extra damage against a monster that hasn't been hurt yet.
  final double freshMult;

  /// Burn: damage per second, times tap damage, on the current monster.
  final double burn;
  final double burnSeconds;

  /// The monster does nothing for this long.
  final double freezeSeconds;

  /// Share of max HP healed.
  final double heal;

  /// Monster hits (and boss specials) blocked.
  final int blocks;

  /// Blocked hits strike back for this times tap damage.
  final double blockCounter;

  final BuffDef? buff;
  final SummonDef? summon;

  /// The companion acts this many times at once...
  final int companionActions;

  /// ...or, with no companion, a spirit bites for this times tap damage.
  final double spiritBite;

  /// Auto attacks fired at once (Volley).
  final int autoShots;

  /// Gold gained.
  final int gold;

  /// Gold gained as a share of the gold carried, up to [goldShareCap].
  final double goldShare;

  /// Shards paid when the run ends, times the card's power (0.23.0).
  /// Endless runs only: the Challenge Road pays no run Shards.
  final int shards;
  final int goldShareCap;

  /// The current monster pays this much more gold (2 = triple).
  final double bounty;

  /// Charge given back right away.
  final int chargeBack;

  /// The hero this card belongs to (hero cards only).
  final String? heroId;

  bool get isHeroCard => heroId != null;

  @override
  String toString() => 'PlayCard($id)';
}

/// Deck and hand sizes and the charge meter.
class DeckRules {
  static const deckSize = 10;
  static const handSize = 3;

  /// The charge meter holds at most this much.
  static const chargeMax = 100;

  /// Charge from one tap and from one auto attack.
  static const tapCharge = 1.0;
  static const autoCharge = 2.0;

  /// Burns tick this often.
  static const burnTick = 0.5;

  /// [PlayCard.executeMult] works under this share of the monster's HP.
  static const executeBelow = 0.3;

  /// Chance a boss kill drops a card you don't own yet.
  static const bossCardChance = 0.25;
}

/// Shard-bought packs of random cards. Copies already owned turn into
/// Shards ([DeckRarity.salvage]).
class CardPack {
  const CardPack({
    required this.id,
    required this.name,
    required this.cost,
    required this.cards,
    required this.weights,
  });

  final String id;
  final String name;
  final int cost;
  final int cards;

  /// Chance weight of each rarity for every card in the pack.
  final Map<DeckRarity, double> weights;

  static const basic = CardPack(
    id: 'basic',
    name: 'Card Pack',
    cost: 40,
    cards: 3,
    weights: {
      DeckRarity.common: 70,
      DeckRarity.uncommon: 25,
      DeckRarity.rare: 5,
    },
  );

  static const big = CardPack(
    id: 'big',
    name: 'Big Pack',
    cost: 120,
    cards: 4,
    weights: {
      DeckRarity.common: 35,
      DeckRarity.uncommon: 40,
      DeckRarity.rare: 20,
      DeckRarity.epic: 5,
    },
  );

  static const royal = CardPack(
    id: 'royal',
    name: 'Royal Pack',
    cost: 300,
    cards: 5,
    weights: {
      DeckRarity.uncommon: 40,
      DeckRarity.rare: 38,
      DeckRarity.epic: 17,
      DeckRarity.legendary: 5,
    },
  );

  static const all = [basic, big, royal];

  /// Chance (0..1) of [r] for one card.
  double chanceOf(DeckRarity r) {
    final total = weights.values.fold(0.0, (a, b) => a + b);
    return (weights[r] ?? 0) / total;
  }

  /// Rolls one rarity.
  DeckRarity rollRarity(Random random) => rollWeighted(weights, random);

  /// Rolls the pack's cards (copies can repeat).
  List<PlayCard> roll(Random random) => [
    for (var i = 0; i < cards; i++)
      DeckCatalog.randomOf(rollRarity(random), random),
  ];

  static DeckRarity rollWeighted(
    Map<DeckRarity, double> weights,
    Random random,
  ) {
    final total = weights.values.fold(0.0, (a, b) => a + b);
    var r = random.nextDouble() * total;
    for (final e in weights.entries) {
      r -= e.value;
      if (r < 0) return e.key;
    }
    return weights.keys.last;
  }
}

class DeckCatalog {
  // ---- Attack: hit hard right now. ----

  static const quickJab = PlayCard(
    id: 'quick_jab',
    name: 'Quick Jab',
    type: DeckType.attack,
    rarity: DeckRarity.common,
    cost: 25,
    text: '4.5x damage.',
    damage: 4.5,
  );
  static const heavyBlow = PlayCard(
    id: 'heavy_blow',
    name: 'Heavy Blow',
    type: DeckType.attack,
    rarity: DeckRarity.common,
    cost: 40,
    text: '8x damage.',
    damage: 8,
  );
  static const twinDaggers = PlayCard(
    id: 'twin_daggers',
    name: 'Twin Daggers',
    type: DeckType.attack,
    rarity: DeckRarity.common,
    cost: 35,
    text: '2 hits of 3.5x.',
    damage: 3.5,
    hits: 2,
  );
  static const openingStrike = PlayCard(
    id: 'opening_strike',
    name: 'Opening Strike',
    type: DeckType.attack,
    rarity: DeckRarity.common,
    cost: 30,
    text: '4x damage. 10x if the monster is unhurt.',
    damage: 4,
    freshMult: 1.5,
  );
  static const execution = PlayCard(
    id: 'execution',
    name: 'Execution',
    type: DeckType.attack,
    rarity: DeckRarity.uncommon,
    cost: 45,
    text: '6x damage. Triple under 30% HP.',
    damage: 6,
    executeMult: 2,
  );
  static const giantsBane = PlayCard(
    id: 'giants_bane',
    name: "Giant's Bane",
    type: DeckType.attack,
    rarity: DeckRarity.uncommon,
    cost: 50,
    text: '9x damage. Double on bosses.',
    damage: 9,
    bossMult: 1,
  );
  static const shatter = PlayCard(
    id: 'shatter',
    name: 'Shatter',
    type: DeckType.attack,
    rarity: DeckRarity.uncommon,
    cost: 55,
    text: '12x damage. Breaks shells and shields, stops boss specials.',
    damage: 12,
    breaks: true,
  );
  static const flurry = PlayCard(
    id: 'flurry',
    name: 'Flurry',
    type: DeckType.attack,
    rarity: DeckRarity.rare,
    cost: 55,
    text: '8 hits of 2x.',
    damage: 2,
    hits: 8,
  );
  static const meteor = PlayCard(
    id: 'meteor',
    name: 'Meteor',
    type: DeckType.attack,
    rarity: DeckRarity.rare,
    cost: 85,
    text: '24x damage.',
    damage: 24,
  );
  static const assassinate = PlayCard(
    id: 'assassinate',
    name: 'Assassinate',
    type: DeckType.attack,
    rarity: DeckRarity.epic,
    cost: 70,
    text: '10x damage. Always crits.',
    damage: 10,
    alwaysCrit: true,
  );
  static const titanStrike = PlayCard(
    id: 'titan_strike',
    name: 'Titan Strike',
    type: DeckType.attack,
    rarity: DeckRarity.legendary,
    cost: 95,
    text: '34x damage. Stuns: its next attack starts over.',
    damage: 34,
    stuns: true,
  );

  // ---- Spell: burn, freeze and zap. ----

  static const spark = PlayCard(
    id: 'spark',
    name: 'Spark',
    type: DeckType.spell,
    rarity: DeckRarity.common,
    cost: 25,
    text: '3x damage. Gives back 8 charge.',
    damage: 3,
    chargeBack: 8,
  );
  static const ember = PlayCard(
    id: 'ember',
    name: 'Ember',
    type: DeckType.spell,
    rarity: DeckRarity.common,
    cost: 30,
    text: 'Burn: 0.9x damage a second for 6s.',
    burn: 0.9,
    burnSeconds: 6,
  );
  static const frostBite = PlayCard(
    id: 'frost_bite',
    name: 'Frost Bite',
    type: DeckType.spell,
    rarity: DeckRarity.common,
    cost: 35,
    text: '4x damage. Monsters attack 25% slower for 8s.',
    damage: 4,
    buff: BuffDef(
      seconds: 8,
      bonus: CardDef(id: 'frost_bite', attackSlow: 0.25),
    ),
  );
  static const frostNova = PlayCard(
    id: 'frost_nova',
    name: 'Frost Nova',
    type: DeckType.spell,
    rarity: DeckRarity.uncommon,
    cost: 55,
    text: 'Freeze the monster for 5s. Stops boss specials.',
    freezeSeconds: 5,
  );
  static const poisonCloud = PlayCard(
    id: 'poison_cloud',
    name: 'Poison Cloud',
    type: DeckType.spell,
    rarity: DeckRarity.uncommon,
    cost: 45,
    text: 'Burn: 1.1x damage a second for 10s.',
    burn: 1.1,
    burnSeconds: 10,
  );
  static const chainLightning = PlayCard(
    id: 'chain_lightning',
    name: 'Chain Lightning',
    type: DeckType.spell,
    rarity: DeckRarity.uncommon,
    cost: 50,
    text: '3 bolts of 4x.',
    damage: 4,
    hits: 3,
  );
  static const fireball = PlayCard(
    id: 'fireball',
    name: 'Fireball',
    type: DeckType.spell,
    rarity: DeckRarity.rare,
    cost: 70,
    text: '13x damage, then burn 1x a second for 5s.',
    damage: 13,
    burn: 1,
    burnSeconds: 5,
  );
  static const timeWarp = PlayCard(
    id: 'time_warp',
    name: 'Time Warp',
    type: DeckType.spell,
    rarity: DeckRarity.rare,
    cost: 55,
    text: 'Monsters attack 40% slower for 12s.',
    buff: BuffDef(
      seconds: 12,
      bonus: CardDef(id: 'time_warp', attackSlow: 0.4),
    ),
  );
  static const blizzard = PlayCard(
    id: 'blizzard',
    name: 'Blizzard',
    type: DeckType.spell,
    rarity: DeckRarity.epic,
    cost: 85,
    text: 'Freeze for 4s and burn 2x a second for 8s.',
    freezeSeconds: 4,
    burn: 2,
    burnSeconds: 8,
  );
  static const inferno = PlayCard(
    id: 'inferno',
    name: 'Inferno',
    type: DeckType.spell,
    rarity: DeckRarity.legendary,
    cost: 95,
    text: 'Burn: 3.4x damage a second for 10s.',
    burn: 3.4,
    burnSeconds: 10,
  );

  // ---- Guard: heal and block. ----

  static const bandage = PlayCard(
    id: 'bandage',
    name: 'Bandage',
    type: DeckType.guard,
    rarity: DeckRarity.common,
    cost: 30,
    text: 'Heal 15% HP.',
    heal: 0.15,
  );
  static const shieldUp = PlayCard(
    id: 'shield_up',
    name: 'Shield Up',
    type: DeckType.guard,
    rarity: DeckRarity.common,
    cost: 35,
    text: 'Block the next 2 hits.',
    blocks: 2,
  );
  static const parry = PlayCard(
    id: 'parry',
    name: 'Parry',
    type: DeckType.guard,
    rarity: DeckRarity.common,
    cost: 25,
    text: 'Block the next hit. It strikes back for 4x.',
    blocks: 1,
    blockCounter: 4,
  );
  static const aegis = PlayCard(
    id: 'aegis',
    name: 'Aegis',
    type: DeckType.guard,
    rarity: DeckRarity.uncommon,
    cost: 55,
    text: 'Heal 25% HP and block the next 3 hits.',
    heal: 0.25,
    blocks: 3,
  );
  static const thornWall = PlayCard(
    id: 'thorn_wall',
    name: 'Thorn Wall',
    type: DeckType.guard,
    rarity: DeckRarity.uncommon,
    cost: 45,
    text: '12s: take 10% less, and hits strike back for 3x.',
    buff: BuffDef(
      seconds: 12,
      bonus: CardDef(id: 'thorn_wall', thorns: 3, damageReduction: 0.1),
    ),
  );
  static const regrowth = PlayCard(
    id: 'regrowth',
    name: 'Regrowth',
    type: DeckType.guard,
    rarity: DeckRarity.uncommon,
    cost: 40,
    text: 'Heal 2% HP a second for 10s.',
    buff: BuffDef(seconds: 10, healPerSecond: 0.02),
  );
  static const stoneSkin = PlayCard(
    id: 'stone_skin',
    name: 'Stone Skin',
    type: DeckType.guard,
    rarity: DeckRarity.rare,
    cost: 55,
    text: '15s: take 40% less damage.',
    buff: BuffDef(
      seconds: 15,
      bonus: CardDef(id: 'stone_skin', damageReduction: 0.4),
    ),
  );
  static const bulwark = PlayCard(
    id: 'bulwark',
    name: 'Bulwark',
    type: DeckType.guard,
    rarity: DeckRarity.rare,
    cost: 70,
    text: 'Block the next 4 hits. Each strikes back for 5x.',
    blocks: 4,
    blockCounter: 5,
  );
  static const sanctuary = PlayCard(
    id: 'sanctuary',
    name: 'Sanctuary',
    type: DeckType.guard,
    rarity: DeckRarity.epic,
    cost: 80,
    text: 'Heal 50% HP and block the next 2 hits.',
    heal: 0.5,
    blocks: 2,
  );
  static const immortal = PlayCard(
    id: 'immortal',
    name: 'Immortal',
    type: DeckType.guard,
    rarity: DeckRarity.legendary,
    cost: 95,
    text: 'Heal 10% HP. Take no damage for 8s.',
    heal: 0.1,
    buff: BuffDef(seconds: 8, invulnerable: true),
  );

  // ---- Buff: the hero gets stronger for a while. ----

  static const battleCry = PlayCard(
    id: 'battle_cry',
    name: 'Battle Cry',
    type: DeckType.buff,
    rarity: DeckRarity.common,
    cost: 35,
    text: '8s: +35% damage.',
    buff: BuffDef(
      seconds: 8,
      bonus: CardDef(id: 'battle_cry', damageBonus: 0.35),
    ),
  );
  static const focus = PlayCard(
    id: 'focus',
    name: 'Focus',
    type: DeckType.buff,
    rarity: DeckRarity.common,
    cost: 30,
    text: '8s: +15% crit chance.',
    buff: BuffDef(
      seconds: 8,
      bonus: CardDef(id: 'focus', critChanceBonus: 0.15),
    ),
  );
  static const haste = PlayCard(
    id: 'haste',
    name: 'Haste',
    type: DeckType.buff,
    rarity: DeckRarity.common,
    cost: 35,
    text: '8s: auto attacks twice as fast.',
    buff: BuffDef(seconds: 8, autoSpeedMult: 2),
  );
  static const berserk = PlayCard(
    id: 'berserk',
    name: 'Berserk',
    type: DeckType.buff,
    rarity: DeckRarity.uncommon,
    cost: 45,
    text: '10s: +80% damage, but take 25% more.',
    buff: BuffDef(
      seconds: 10,
      bonus: CardDef(id: 'berserk', damageBonus: 0.8, damageTakenBonus: 0.25),
    ),
  );
  static const stormEdge = PlayCard(
    id: 'storm_edge',
    name: 'Storm Edge',
    type: DeckType.buff,
    rarity: DeckRarity.uncommon,
    cost: 45,
    text: '12s: every 3rd tap hits twice and the 2nd hit crits.',
    buff: BuffDef(
      seconds: 12,
      bonus: CardDef(id: 'storm_edge', echoEvery: 3, echoAlwaysCrits: true),
    ),
  );
  static const bloodthirst = PlayCard(
    id: 'bloodthirst',
    name: 'Bloodthirst',
    type: DeckType.buff,
    rarity: DeckRarity.uncommon,
    cost: 45,
    text: '12s: +10% crit chance, and crits heal 2% HP.',
    buff: BuffDef(
      seconds: 12,
      bonus: CardDef(id: 'bloodthirst', critChanceBonus: 0.1, critHeal: 0.02),
    ),
  );
  static const frenzy = PlayCard(
    id: 'frenzy',
    name: 'Frenzy',
    type: DeckType.buff,
    rarity: DeckRarity.rare,
    cost: 70,
    text: '8s: damage x2.5, auto attacks twice as fast.',
    buff: BuffDef(seconds: 8, damageMult: 2.5, autoSpeedMult: 2),
  );
  static const staticCharge = PlayCard(
    id: 'static_charge',
    name: 'Static Charge',
    type: DeckType.buff,
    rarity: DeckRarity.rare,
    cost: 55,
    text: '12s: every 5th tap deals 6x.',
    buff: BuffDef(
      seconds: 12,
      bonus: CardDef(id: 'static_charge', burstEvery: 5, burstMultiplier: 6),
    ),
  );
  static const killingSpree = PlayCard(
    id: 'killing_spree',
    name: 'Killing Spree',
    type: DeckType.buff,
    rarity: DeckRarity.rare,
    cost: 55,
    text: '20s: +12% damage per kill in a row without getting hit.',
    buff: BuffDef(
      seconds: 20,
      bonus: CardDef(id: 'killing_spree', momentumPerKill: 0.12),
    ),
  );
  static const avatar = PlayCard(
    id: 'avatar',
    name: 'Avatar',
    type: DeckType.buff,
    rarity: DeckRarity.epic,
    cost: 85,
    text: '10s: damage x2.5 and +20% crit chance.',
    buff: BuffDef(
      seconds: 10,
      damageMult: 2.5,
      bonus: CardDef(id: 'avatar', critChanceBonus: 0.2),
    ),
  );
  static const ascension = PlayCard(
    id: 'ascension',
    name: 'Ascension',
    type: DeckType.buff,
    rarity: DeckRarity.legendary,
    cost: 95,
    text: '12s: damage x2.5, autos twice as fast, crits heal 2%.',
    buff: BuffDef(
      seconds: 12,
      damageMult: 2.5,
      autoSpeedMult: 2,
      bonus: CardDef(id: 'ascension', critHeal: 0.02),
    ),
  );

  // ---- Summon: helpers that fight for a while. ----

  static const wolfPup = PlayCard(
    id: 'wolf_pup',
    name: 'Wolf Pup',
    type: DeckType.summon,
    rarity: DeckRarity.common,
    cost: 35,
    text: 'A wolf bites for 1x every second for 7s.',
    summon: SummonDef(name: 'Wolf', hit: 1, every: 1, seconds: 7),
  );
  static const skeleton = PlayCard(
    id: 'skeleton',
    name: 'Skeleton',
    type: DeckType.summon,
    rarity: DeckRarity.common,
    cost: 30,
    text: 'A skeleton hits for 1.2x every 2s for 10s.',
    summon: SummonDef(name: 'Skeleton', hit: 1.2, every: 2, seconds: 10),
  );
  static const whistle = PlayCard(
    id: 'whistle',
    name: 'Whistle',
    type: DeckType.summon,
    rarity: DeckRarity.common,
    cost: 25,
    text: 'Your companion acts twice now. None? A spirit bites for 4x.',
    companionActions: 2,
    spiritBite: 4,
  );
  static const archers = PlayCard(
    id: 'archers',
    name: 'Archers',
    type: DeckType.summon,
    rarity: DeckRarity.uncommon,
    cost: 50,
    text: 'Archers shoot 0.6x every 0.5s for 10s.',
    summon: SummonDef(name: 'Archers', hit: 0.6, every: 0.5, seconds: 10),
  );
  static const healingSprite = PlayCard(
    id: 'healing_sprite',
    name: 'Healing Sprite',
    type: DeckType.summon,
    rarity: DeckRarity.uncommon,
    cost: 40,
    text: 'A sprite heals 3% HP every 2s for 12s.',
    summon: SummonDef(name: 'Sprite', heal: 0.03, every: 2, seconds: 12),
  );
  static const beastCall = PlayCard(
    id: 'beast_call',
    name: 'Beast Call',
    type: DeckType.summon,
    rarity: DeckRarity.uncommon,
    cost: 50,
    text: 'Your companion acts 3 times now. None? A spirit bites for 7x.',
    companionActions: 3,
    spiritBite: 7,
  );
  static const golem = PlayCard(
    id: 'golem',
    name: 'Golem',
    type: DeckType.summon,
    rarity: DeckRarity.rare,
    cost: 70,
    text: 'Blocks the next hit, and smashes for 2.5x every 1.5s for 12s.',
    blocks: 1,
    summon: SummonDef(name: 'Golem', hit: 2.5, every: 1.5, seconds: 12),
  );
  static const swarm = PlayCard(
    id: 'swarm',
    name: 'Swarm',
    type: DeckType.summon,
    rarity: DeckRarity.rare,
    cost: 65,
    text: 'Bees sting for 0.5x every 0.25s for 8s.',
    summon: SummonDef(name: 'Bees', hit: 0.5, every: 0.25, seconds: 8),
  );
  static const dragonWhelp = PlayCard(
    id: 'dragon_whelp',
    name: 'Dragon Whelp',
    type: DeckType.summon,
    rarity: DeckRarity.epic,
    cost: 85,
    text: 'A whelp breathes 3x fire every 1.5s for 13s.',
    summon: SummonDef(name: 'Whelp', hit: 3, every: 1.5, seconds: 13),
  );
  static const ancientTreant = PlayCard(
    id: 'ancient_treant',
    name: 'Ancient Treant',
    type: DeckType.summon,
    rarity: DeckRarity.legendary,
    cost: 95,
    text: 'Slams for 3.5x and heals 3% HP every 1.5s for 15s.',
    summon: SummonDef(
      name: 'Treant',
      hit: 3.5,
      heal: 0.03,
      every: 1.5,
      seconds: 15,
    ),
  );

  // ---- Gold: more gold for the run shop. ----

  static const coinToss = PlayCard(
    id: 'coin_toss',
    name: 'Coin Toss',
    type: DeckType.gold,
    rarity: DeckRarity.common,
    cost: 25,
    text: '+8 gold.',
    gold: 8,
  );
  static const pickpocket = PlayCard(
    id: 'pickpocket',
    name: 'Pickpocket',
    type: DeckType.gold,
    rarity: DeckRarity.common,
    cost: 35,
    text: '4x damage and +6 gold.',
    damage: 4,
    gold: 6,
  );
  static const luckyStreak = PlayCard(
    id: 'lucky_streak',
    name: 'Lucky Streak',
    type: DeckType.gold,
    rarity: DeckRarity.common,
    cost: 35,
    text: '20s: +50% gold from kills.',
    buff: BuffDef(
      seconds: 20,
      bonus: CardDef(id: 'lucky_streak', goldBonus: 0.5),
    ),
  );
  static const bountyMark = PlayCard(
    id: 'bounty_mark',
    name: 'Bounty Mark',
    type: DeckType.gold,
    rarity: DeckRarity.uncommon,
    cost: 40,
    text: 'This monster pays triple gold.',
    bounty: 2,
  );
  static const midasTouch = PlayCard(
    id: 'midas_touch',
    name: 'Midas Touch',
    type: DeckType.gold,
    rarity: DeckRarity.uncommon,
    cost: 45,
    text: '15s: every crit pays 2 gold.',
    buff: BuffDef(seconds: 15, bonus: CardDef(id: 'midas_touch', critGold: 2)),
  );
  static const treasureMap = PlayCard(
    id: 'treasure_map',
    name: 'Treasure Map',
    type: DeckType.gold,
    rarity: DeckRarity.rare,
    cost: 55,
    text: '+25 gold.',
    gold: 25,
  );
  static const investment = PlayCard(
    id: 'investment',
    name: 'Investment',
    type: DeckType.gold,
    rarity: DeckRarity.rare,
    cost: 50,
    text: 'Gain 25% of the gold you carry (up to 40).',
    goldShare: 0.25,
    goldShareCap: 40,
  );
  static const goldenStrike = PlayCard(
    id: 'golden_strike',
    name: 'Golden Strike',
    type: DeckType.gold,
    rarity: DeckRarity.epic,
    cost: 70,
    text: '10x damage. This monster pays double gold.',
    damage: 10,
    bounty: 1,
  );
  static const philosophersStone = PlayCard(
    id: 'philosophers_stone',
    name: "Philosopher's Stone",
    type: DeckType.gold,
    rarity: DeckRarity.legendary,
    cost: 90,
    text: '30s: +100% gold from kills, and crits pay 2 gold.',
    buff: BuffDef(
      seconds: 30,
      bonus: CardDef(id: 'philosophers_stone', goldBonus: 1, critGold: 2),
    ),
  );

  // Shard cards (0.23.0): nothing for this run, Shards for the next one.
  static const shardHarvest = PlayCard(
    id: 'shard_harvest',
    name: 'Shard Harvest',
    type: DeckType.gold,
    rarity: DeckRarity.common,
    cost: 30,
    text: '+2 Shards when the run ends.',
    shards: 2,
  );
  static const soulLantern = PlayCard(
    id: 'soul_lantern',
    name: 'Soul Lantern',
    type: DeckType.gold,
    rarity: DeckRarity.rare,
    cost: 60,
    text: '+6 Shards when the run ends.',
    shards: 6,
  );

  // ---- Hero cards: each hero's deck always has theirs. ----

  static const shieldBash = PlayCard(
    id: 'shield_bash',
    name: 'Shield Bash',
    type: DeckType.attack,
    rarity: DeckRarity.hero,
    cost: 45,
    text: '6x damage, then block the next 2 hits.',
    damage: 6,
    blocks: 2,
    heroId: 'knight',
  );
  static const volley = PlayCard(
    id: 'volley',
    name: 'Volley',
    type: DeckType.attack,
    rarity: DeckRarity.hero,
    cost: 55,
    text: 'Fire 5 auto attacks at once.',
    autoShots: 5,
    heroId: 'ranger',
  );
  static const rampage = PlayCard(
    id: 'rampage',
    name: 'Rampage',
    type: DeckType.buff,
    rarity: DeckRarity.hero,
    cost: 60,
    text: '8s: damage x2, and every tap heals 1% HP.',
    buff: BuffDef(seconds: 8, damageMult: 2, healPerTap: 0.01),
    heroId: 'berserker',
  );
  static const wildCall = PlayCard(
    id: 'wild_call',
    name: 'Wild Call',
    type: DeckType.summon,
    rarity: DeckRarity.hero,
    cost: 55,
    text: 'Your companion acts 4 times now. None? A spirit wolf bites 10x.',
    companionActions: 4,
    spiritBite: 10,
    heroId: 'beastcaller',
  );

  static const heroCards = [shieldBash, volley, rampage, wildCall];

  /// Every card that can be collected (hero cards are not).
  static const collectible = <PlayCard>[
    quickJab,
    heavyBlow,
    twinDaggers,
    openingStrike,
    execution,
    giantsBane,
    shatter,
    flurry,
    meteor,
    assassinate,
    titanStrike,
    spark,
    ember,
    frostBite,
    frostNova,
    poisonCloud,
    chainLightning,
    fireball,
    timeWarp,
    blizzard,
    inferno,
    bandage,
    shieldUp,
    parry,
    aegis,
    thornWall,
    regrowth,
    stoneSkin,
    bulwark,
    sanctuary,
    immortal,
    battleCry,
    focus,
    haste,
    berserk,
    stormEdge,
    bloodthirst,
    frenzy,
    staticCharge,
    killingSpree,
    avatar,
    ascension,
    wolfPup,
    skeleton,
    whistle,
    archers,
    healingSprite,
    beastCall,
    golem,
    swarm,
    dragonWhelp,
    ancientTreant,
    coinToss,
    pickpocket,
    luckyStreak,
    bountyMark,
    midasTouch,
    treasureMap,
    investment,
    goldenStrike,
    philosophersStone,
    shardHarvest,
    soulLantern,
  ];

  static const all = <PlayCard>[...collectible, ...heroCards];

  /// The deck every new save starts with: one or two commons of each type.
  static const starterDeck = <PlayCard>[
    quickJab,
    heavyBlow,
    twinDaggers,
    spark,
    ember,
    bandage,
    shieldUp,
    battleCry,
    wolfPup,
    coinToss,
  ];

  /// Owned from the start but not in the starter deck, so there is a
  /// choice to make on day one.
  static const starterExtras = <PlayCard>[frostBite, focus];

  /// Saves from before 0.22 also get the five ability cards they used to
  /// buy in the run shop.
  static const legacyAbilities = <PlayCard>[
    meteor,
    frostNova,
    aegis,
    frenzy,
    shatter,
  ];

  static PlayCard? byId(String id) {
    for (final c in all) {
      if (c.id == id) return c;
    }
    return null;
  }

  static List<PlayCard> ofRarity(DeckRarity r) => [
    for (final c in collectible)
      if (c.rarity == r) c,
  ];

  static List<PlayCard> ofType(DeckType t) => [
    for (final c in collectible)
      if (c.type == t) c,
  ];

  /// A random collectible card of rarity [r].
  static PlayCard randomOf(DeckRarity r, Random random) {
    final pool = ofRarity(r);
    return pool[random.nextInt(pool.length)];
  }
}
