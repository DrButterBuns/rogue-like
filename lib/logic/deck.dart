/// Deck cards (0.22.0): the player collects cards outside runs and builds a
/// deck of [DeckRules.deckSize] different ones. In a run the hero holds
/// [DeckRules.handSize] of them. Cards cost nothing: one can be played
/// every [DeckRules.playCooldown] seconds (0.24.0; they cost charge
/// before). A played card goes to the bottom of the deck and the next one
/// is drawn.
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
  gold('Greed', 0xFFFFB300, 'gold');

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
    this.healPerHit = 0,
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

  /// Share of max HP healed by every auto attack (every tap before
  /// 0.30.0).
  final double healPerHit;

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

  /// Damage of one action, times Power.
  final double hit;

  /// Share of max HP one action heals.
  final double heal;
}

/// A card's mechanic family (0.30.0). Shown as a small badge on the card;
/// [CardTag.none] cards are plain.
enum CardTag {
  none('', ''),
  combo('Combo', 'Stronger after the right card.'),
  charge('Charge', 'Grows while it waits in your hand.'),
  mark('Mark', 'Sets up the monster for later hits.'),
  trap('Trap', 'Goes off when the monster attacks.'),
  hand('Hand', 'Changes the cards in your hand.');

  const CardTag(this.label, this.rule);
  final String label;

  /// One line on what the family does (card details).
  final String rule;
}

/// What a Trap card does when the monster next attacks (or, with
/// [onSpecial], starts a boss special).
class TrapDef {
  const TrapDef({
    this.damage = 0,
    this.blocks = false,
    this.freezeSeconds = 0,
    this.companionActions = 0,
    this.autoShots = 0,
    this.onSpecial = false,
  });

  /// Damage, times Power.
  final double damage;

  /// The attack does nothing.
  final bool blocks;

  /// The monster does nothing for this long.
  final double freezeSeconds;

  /// The companion acts this many times (a spirit bites 1.5x each with no
  /// companion).
  final int companionActions;

  /// Auto attacks fired at once.
  final int autoShots;

  /// Also goes off when a boss special starts, and stops it.
  final bool onSpecial;
}

class PlayCard {
  const PlayCard({
    required this.id,
    required this.name,
    required this.type,
    required this.rarity,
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
    this.shards = 0,
    this.heroId,
    this.tag = CardTag.none,
    this.quick = false,
    this.comboAfter,
    this.comboDamage = 0,
    this.damagePerType = 0,
    this.prime = 0,
    this.primeType,
    this.chargeRate = 0,
    this.chargeMaxSeconds = 0,
    this.markAll = 0,
    this.doom = 0,
    this.trap,
    this.redraw = false,
    this.echoLast = 0,
    this.tutor,
  });

  final String id;
  final String name;
  final DeckType type;
  final DeckRarity rarity;

  /// What it does, short enough for a card in hand.
  final String text;

  /// Damage of each hit, times Power (0 = no hit). Every hit rolls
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

  /// Burn: damage per second, times Power, on the current monster.
  final double burn;
  final double burnSeconds;

  /// The monster does nothing for this long.

  final double freezeSeconds;

  /// Share of max HP healed.
  final double heal;

  /// Monster hits (and boss specials) blocked.
  final int blocks;

  /// Blocked hits strike back for this times Power.
  final double blockCounter;

  final BuffDef? buff;
  final SummonDef? summon;

  /// The companion acts this many times at once...
  final int companionActions;

  /// ...or, with no companion, a spirit bites for this times Power.
  final double spiritBite;

  /// Auto attacks fired at once (Volley).
  final int autoShots;

  /// Shard dust banked (gold until 0.27.0; 10 dust = 1 Shard).
  final int gold;

  /// Dust banked as a share of the dust already banked, up to
  /// [goldShareCap].
  final double goldShare;

  /// Shards paid when the run ends, times the card's power (0.23.0).
  /// Endless runs only: the Challenge Road pays no run Shards.
  final int shards;
  final int goldShareCap;

  /// The current monster pays this much more dust (2 = triple).
  final double bounty;

  /// The hero this card belongs to (hero cards only).
  final String? heroId;

  bool get isHeroCard => heroId != null;

  // ---- Card families (0.30.0) ----

  final CardTag tag;

  /// Doesn't start the card timer (one Quick card per timer, see
  /// [DeckRules]).
  final bool quick;

  /// Combo: if the card played before this one was of this type, each hit
  /// deals [comboDamage] instead of [damage].
  final DeckType? comboAfter;
  final double comboDamage;

  /// Combo: damage of each hit is this times the number of card types
  /// played on this monster (this card's type included).
  final double damagePerType;

  /// The next card played (of [primeType], or any) is this much stronger
  /// (0.6 = +60%).
  final double prime;
  final DeckType? primeType;

  /// Charge: +this much power per second the card has waited in hand, up
  /// to [chargeMaxSeconds].
  final double chargeRate;
  final double chargeMaxSeconds;

  /// Mark: the monster takes this much more damage from everything until
  /// it dies (0.25 = +25%).
  final double markAll;

  /// Mark: when this monster dies, the next one starts this share of its
  /// HP down (half on bosses).
  final double doom;

  /// Trap: waits for the monster's next attack.
  final TrapDef? trap;

  /// Hand: the other cards in hand go to the bottom and new ones come.
  final bool redraw;

  /// Hand: plays the card played before this one again, at this power.
  final double echoLast;

  /// Hand: the card that replaces this one is the rarest of this type in
  /// the draw pile (the top card if there is none).
  final DeckType? tutor;

  /// Most power a Charge card can reach (1 + rate x max seconds).
  double get chargeMax => 1 + chargeRate * chargeMaxSeconds;

  @override
  String toString() => 'PlayCard($id)';
}

/// Deck and hand sizes and the card timer.
class DeckRules {
  static const deckSize = 8;
  static const handSize = 4;

  /// Cards have no cost (0.24.0): after playing one, the next can be
  /// played this many seconds later.
  static const playCooldown = 3.0;

  /// Burns tick this often.
  static const burnTick = 0.5;

  /// [PlayCard.executeMult] works under this share of the monster's HP.
  static const executeBelow = 0.3;

  /// Most Trap cards waiting at once (the oldest goes off the table).
  static const maxTraps = 3;

  /// Doom (Mark) counts this much on bosses.
  static const doomOnBoss = 0.5;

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
    text: '2.5x damage.',
    damage: 2.5,
  );
  static const heavyBlow = PlayCard(
    id: 'heavy_blow',
    name: 'Heavy Blow',
    type: DeckType.attack,
    rarity: DeckRarity.common,
    text: '3x damage.',
    damage: 3,
  );
  static const twinDaggers = PlayCard(
    id: 'twin_daggers',
    name: 'Twin Daggers',
    type: DeckType.attack,
    rarity: DeckRarity.common,
    text: '2 hits of 1.3x.',
    damage: 1.3,
    hits: 2,
  );
  static const openingStrike = PlayCard(
    id: 'opening_strike',
    name: 'Opening Strike',
    type: DeckType.attack,
    rarity: DeckRarity.common,
    text: '2x damage. 4.5x if the monster is unhurt.',
    damage: 2,
    freshMult: 1.25,
  );
  static const execution = PlayCard(
    id: 'execution',
    name: 'Execution',
    type: DeckType.attack,
    rarity: DeckRarity.uncommon,
    text: '2x damage. Triple under 30% HP.',
    damage: 2,
    executeMult: 2,
  );
  static const giantsBane = PlayCard(
    id: 'giants_bane',
    name: "Giant's Bane",
    type: DeckType.attack,
    rarity: DeckRarity.uncommon,
    text: '2.5x damage. Double on bosses.',
    damage: 2.5,
    bossMult: 1,
  );
  static const shatter = PlayCard(
    id: 'shatter',
    name: 'Shatter',
    type: DeckType.attack,
    rarity: DeckRarity.uncommon,
    text: '3x damage. Breaks shells and shields, stops boss specials.',
    damage: 3,
    breaks: true,
  );
  static const flurry = PlayCard(
    id: 'flurry',
    name: 'Flurry',
    type: DeckType.attack,
    rarity: DeckRarity.rare,
    text: '4 hits of 0.9x.',
    damage: 0.9,
    hits: 4,
  );
  static const meteor = PlayCard(
    id: 'meteor',
    name: 'Meteor',
    type: DeckType.attack,
    rarity: DeckRarity.rare,
    text: '4x damage.',
    damage: 4,
  );
  static const assassinate = PlayCard(
    id: 'assassinate',
    name: 'Assassinate',
    type: DeckType.attack,
    rarity: DeckRarity.epic,
    text: '2.5x damage. Always crits.',
    damage: 2.5,
    alwaysCrit: true,
  );
  static const titanStrike = PlayCard(
    id: 'titan_strike',
    name: 'Titan Strike',
    type: DeckType.attack,
    rarity: DeckRarity.legendary,
    text: '5x damage. Stuns: its next attack starts over.',
    damage: 5,
    stuns: true,
  );

  // ---- Spell: burn, freeze and zap. ----

  static const spark = PlayCard(
    id: 'spark',
    name: 'Spark',
    type: DeckType.spell,
    rarity: DeckRarity.common,
    text: '2x damage, then burn 0.3x a second for 4s.',
    damage: 2,
    burn: 0.3,
    burnSeconds: 4,
  );
  static const ember = PlayCard(
    id: 'ember',
    name: 'Ember',
    type: DeckType.spell,
    rarity: DeckRarity.common,
    text: 'Burn: 0.45x damage a second for 5s.',
    burn: 0.45,
    burnSeconds: 5,
  );
  static const frostBite = PlayCard(
    id: 'frost_bite',
    name: 'Frost Bite',
    type: DeckType.spell,
    rarity: DeckRarity.common,
    text: '1.5x damage. Monsters attack 25% slower for 4s.',
    damage: 1.5,
    buff: BuffDef(
      seconds: 4,
      bonus: CardDef(id: 'frost_bite', attackSlow: 0.25),
    ),
  );
  static const frostNova = PlayCard(
    id: 'frost_nova',
    name: 'Frost Nova',
    type: DeckType.spell,
    rarity: DeckRarity.uncommon,
    text: 'Freeze the monster for 2s. Stops boss specials.',
    freezeSeconds: 2,
  );
  static const poisonCloud = PlayCard(
    id: 'poison_cloud',
    name: 'Poison Cloud',
    type: DeckType.spell,
    rarity: DeckRarity.uncommon,
    text: 'Burn: 0.4x damage a second for 8s.',
    burn: 0.4,
    burnSeconds: 8,
  );
  static const chainLightning = PlayCard(
    id: 'chain_lightning',
    name: 'Chain Lightning',
    type: DeckType.spell,
    rarity: DeckRarity.uncommon,
    text: '3 bolts of 1x.',
    damage: 1,
    hits: 3,
  );
  static const fireball = PlayCard(
    id: 'fireball',
    name: 'Fireball',
    type: DeckType.spell,
    rarity: DeckRarity.rare,
    text: '2.5x damage, then burn 0.3x a second for 4s.',
    damage: 2.5,
    burn: 0.3,
    burnSeconds: 4,
  );
  static const timeWarp = PlayCard(
    id: 'time_warp',
    name: 'Time Warp',
    type: DeckType.spell,
    rarity: DeckRarity.rare,
    text: 'Monsters attack 40% slower for 4s.',
    buff: BuffDef(seconds: 4, bonus: CardDef(id: 'time_warp', attackSlow: 0.4)),
  );
  static const blizzard = PlayCard(
    id: 'blizzard',
    name: 'Blizzard',
    type: DeckType.spell,
    rarity: DeckRarity.epic,
    text: 'Freeze for 1.5s and burn 0.5x a second for 6s.',
    freezeSeconds: 1.5,
    burn: 0.5,
    burnSeconds: 6,
  );
  static const inferno = PlayCard(
    id: 'inferno',
    name: 'Inferno',
    type: DeckType.spell,
    rarity: DeckRarity.legendary,
    text: 'Burn: 0.75x damage a second for 6s.',
    burn: 0.75,
    burnSeconds: 6,
  );

  // ---- Guard: heal and block. ----

  static const bandage = PlayCard(
    id: 'bandage',
    name: 'Bandage',
    type: DeckType.guard,
    rarity: DeckRarity.common,
    text: 'Heal 6% HP.',
    heal: 0.06,
  );
  static const shieldUp = PlayCard(
    id: 'shield_up',
    name: 'Shield Up',
    type: DeckType.guard,
    rarity: DeckRarity.common,
    text: 'Block the next hit and heal 2% HP.',
    blocks: 1,
    heal: 0.02,
  );
  static const parry = PlayCard(
    id: 'parry',
    name: 'Parry',
    type: DeckType.guard,
    rarity: DeckRarity.common,
    text: 'Block the next hit. It strikes back for 2x.',
    blocks: 1,
    blockCounter: 2,
  );
  static const aegis = PlayCard(
    id: 'aegis',
    name: 'Aegis',
    type: DeckType.guard,
    rarity: DeckRarity.uncommon,
    text: 'Heal 6% HP and block the next 2 hits.',
    heal: 0.06,
    blocks: 2,
  );
  static const thornWall = PlayCard(
    id: 'thorn_wall',
    name: 'Thorn Wall',
    type: DeckType.guard,
    rarity: DeckRarity.uncommon,
    text: '4s: take 10% less, and hits strike back for 2x.',
    buff: BuffDef(
      seconds: 4,
      bonus: CardDef(id: 'thorn_wall', thorns: 2, damageReduction: 0.1),
    ),
  );
  static const regrowth = PlayCard(
    id: 'regrowth',
    name: 'Regrowth',
    type: DeckType.guard,
    rarity: DeckRarity.uncommon,
    text: 'Heal 1% HP a second for 6s.',
    buff: BuffDef(seconds: 6, healPerSecond: 0.01),
  );
  static const stoneSkin = PlayCard(
    id: 'stone_skin',
    name: 'Stone Skin',
    type: DeckType.guard,
    rarity: DeckRarity.rare,
    text: '4s: take 40% less damage.',
    buff: BuffDef(
      seconds: 4,
      bonus: CardDef(id: 'stone_skin', damageReduction: 0.4),
    ),
  );
  static const bulwark = PlayCard(
    id: 'bulwark',
    name: 'Bulwark',
    type: DeckType.guard,
    rarity: DeckRarity.rare,
    text: 'Block the next 2 hits. Each strikes back for 2.5x.',
    blocks: 2,
    blockCounter: 2.5,
  );
  static const sanctuary = PlayCard(
    id: 'sanctuary',
    name: 'Sanctuary',
    type: DeckType.guard,
    rarity: DeckRarity.epic,
    text: 'Heal 12% HP and block the next hit.',
    heal: 0.12,
    blocks: 1,
  );
  static const immortal = PlayCard(
    id: 'immortal',
    name: 'Immortal',
    type: DeckType.guard,
    rarity: DeckRarity.legendary,
    text: 'Heal 5% HP. Take no damage for 3s.',
    heal: 0.05,
    buff: BuffDef(seconds: 3, invulnerable: true),
  );

  // ---- Buff: the hero gets stronger for a while. ----

  static const battleCry = PlayCard(
    id: 'battle_cry',
    name: 'Battle Cry',
    type: DeckType.buff,
    rarity: DeckRarity.common,
    text: '4s: +25% damage.',
    buff: BuffDef(
      seconds: 4,
      bonus: CardDef(id: 'battle_cry', damageBonus: 0.25),
    ),
  );
  static const focus = PlayCard(
    id: 'focus',
    name: 'Focus',
    type: DeckType.buff,
    rarity: DeckRarity.common,
    text: '4s: +15% crit chance.',
    buff: BuffDef(
      seconds: 4,
      bonus: CardDef(id: 'focus', critChanceBonus: 0.15),
    ),
  );
  static const haste = PlayCard(
    id: 'haste',
    name: 'Haste',
    type: DeckType.buff,
    rarity: DeckRarity.common,
    text: '3s: auto attacks twice as fast.',
    buff: BuffDef(seconds: 3, autoSpeedMult: 2),
  );
  static const berserk = PlayCard(
    id: 'berserk',
    name: 'Berserk',
    type: DeckType.buff,
    rarity: DeckRarity.uncommon,
    text: '4s: +60% damage, but take 25% more.',
    buff: BuffDef(
      seconds: 4,
      bonus: CardDef(id: 'berserk', damageBonus: 0.6, damageTakenBonus: 0.25),
    ),
  );
  static const stormEdge = PlayCard(
    id: 'storm_edge',
    name: 'Storm Edge',
    type: DeckType.buff,
    rarity: DeckRarity.uncommon,
    text: '6s: auto attacks hit twice, 2nd crits.',
    buff: BuffDef(
      seconds: 6,
      bonus: CardDef(id: 'storm_edge', echoEvery: 1, echoAlwaysCrits: true),
    ),
  );
  static const bloodthirst = PlayCard(
    id: 'bloodthirst',
    name: 'Bloodthirst',
    type: DeckType.buff,
    rarity: DeckRarity.uncommon,
    text: '4s: +10% crit chance, and crits heal 2% HP.',
    buff: BuffDef(
      seconds: 4,
      bonus: CardDef(id: 'bloodthirst', critChanceBonus: 0.1, critHeal: 0.02),
    ),
  );
  static const frenzy = PlayCard(
    id: 'frenzy',
    name: 'Frenzy',
    type: DeckType.buff,
    rarity: DeckRarity.rare,
    text: '3s: damage x2, auto attacks twice as fast.',
    buff: BuffDef(seconds: 3, damageMult: 2, autoSpeedMult: 2),
  );
  static const staticCharge = PlayCard(
    id: 'static_charge',
    name: 'Static Charge',
    type: DeckType.buff,
    rarity: DeckRarity.rare,
    text: '6s: every 2nd auto attack deals 3x.',
    buff: BuffDef(
      seconds: 6,
      bonus: CardDef(id: 'static_charge', burstEvery: 2, burstMultiplier: 3),
    ),
  );
  static const killingSpree = PlayCard(
    id: 'killing_spree',
    name: 'Killing Spree',
    type: DeckType.buff,
    rarity: DeckRarity.rare,
    text: '6s: +12% damage per kill in a row without getting hit.',
    buff: BuffDef(
      seconds: 6,
      bonus: CardDef(id: 'killing_spree', momentumPerKill: 0.12),
    ),
  );
  static const avatar = PlayCard(
    id: 'avatar',
    name: 'Avatar',
    type: DeckType.buff,
    rarity: DeckRarity.epic,
    text: '4s: damage x1.5 and +20% crit chance.',
    buff: BuffDef(
      seconds: 4,
      damageMult: 1.5,
      bonus: CardDef(id: 'avatar', critChanceBonus: 0.2),
    ),
  );
  static const ascension = PlayCard(
    id: 'ascension',
    name: 'Ascension',
    type: DeckType.buff,
    rarity: DeckRarity.legendary,
    text: '4s: damage x2, autos twice as fast, crits heal 2%.',
    buff: BuffDef(
      seconds: 4,
      damageMult: 2,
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
    text: 'A wolf bites for 0.6x every second for 4s.',
    summon: SummonDef(name: 'Wolf', hit: 0.6, every: 1, seconds: 4),
  );
  static const skeleton = PlayCard(
    id: 'skeleton',
    name: 'Skeleton',
    type: DeckType.summon,
    rarity: DeckRarity.common,
    text: 'A skeleton hits for 0.8x every 2s for 7s.',
    summon: SummonDef(name: 'Skeleton', hit: 0.8, every: 2, seconds: 7),
  );
  static const whistle = PlayCard(
    id: 'whistle',
    name: 'Whistle',
    type: DeckType.summon,
    rarity: DeckRarity.common,
    text: 'Your companion acts now. None? A spirit bites for 2x.',
    companionActions: 1,
    spiritBite: 2,
  );
  static const archers = PlayCard(
    id: 'archers',
    name: 'Archers',
    type: DeckType.summon,
    rarity: DeckRarity.uncommon,
    text: 'Archers shoot 0.4x every 0.5s for 4s.',
    summon: SummonDef(name: 'Archers', hit: 0.4, every: 0.5, seconds: 4),
  );
  static const healingSprite = PlayCard(
    id: 'healing_sprite',
    name: 'Healing Sprite',
    type: DeckType.summon,
    rarity: DeckRarity.uncommon,
    text: 'A sprite heals 2% HP every 2s for 6s.',
    summon: SummonDef(name: 'Sprite', heal: 0.02, every: 2, seconds: 6),
  );
  static const beastCall = PlayCard(
    id: 'beast_call',
    name: 'Beast Call',
    type: DeckType.summon,
    rarity: DeckRarity.uncommon,
    text: 'Your companion acts twice now. None? A spirit bites for 3x.',
    companionActions: 2,
    spiritBite: 3,
  );
  static const golem = PlayCard(
    id: 'golem',
    name: 'Golem',
    type: DeckType.summon,
    rarity: DeckRarity.rare,
    text: 'Blocks the next hit, and smashes for 1.2x every 1.5s for 4.5s.',
    blocks: 1,
    summon: SummonDef(name: 'Golem', hit: 1.2, every: 1.5, seconds: 4.5),
  );
  static const swarm = PlayCard(
    id: 'swarm',
    name: 'Swarm',
    type: DeckType.summon,
    rarity: DeckRarity.rare,
    text: 'Bees sting for 0.3x every 0.25s for 3s.',
    summon: SummonDef(name: 'Bees', hit: 0.3, every: 0.25, seconds: 3),
  );
  static const dragonWhelp = PlayCard(
    id: 'dragon_whelp',
    name: 'Dragon Whelp',
    type: DeckType.summon,
    rarity: DeckRarity.epic,
    text: 'A whelp breathes 1.5x fire every second for 3s.',
    summon: SummonDef(name: 'Whelp', hit: 1.5, every: 1, seconds: 3),
  );
  static const ancientTreant = PlayCard(
    id: 'ancient_treant',
    name: 'Ancient Treant',
    type: DeckType.summon,
    rarity: DeckRarity.legendary,
    text: 'Slams for 1.5x and heals 1% HP every second for 3s.',
    summon: SummonDef(
      name: 'Treant',
      hit: 1.5,
      heal: 0.01,
      every: 1,
      seconds: 3,
    ),
  );

  // ---- Greed (was Gold): bank Shards during the run (0.27.0: gold left
  // the game; amounts are Shard dust, 10 dust = 1 Shard). ----

  static const coinToss = PlayCard(
    id: 'coin_toss',
    name: 'Coin Toss',
    type: DeckType.gold,
    rarity: DeckRarity.common,
    text: '+1 Shard.',
    gold: 10,
  );
  static const pickpocket = PlayCard(
    id: 'pickpocket',
    name: 'Pickpocket',
    type: DeckType.gold,
    rarity: DeckRarity.common,
    text: '1.5x damage and +0.5 Shard.',
    damage: 1.5,
    gold: 5,
  );
  static const luckyStreak = PlayCard(
    id: 'lucky_streak',
    name: 'Lucky Streak',
    type: DeckType.gold,
    rarity: DeckRarity.common,
    text: '8s: kills pay +50% Shards.',
    buff: BuffDef(
      seconds: 8,
      bonus: CardDef(id: 'lucky_streak', goldBonus: 0.5),
    ),
  );
  static const bountyMark = PlayCard(
    id: 'bounty_mark',
    name: 'Bounty Mark',
    type: DeckType.gold,
    rarity: DeckRarity.uncommon,
    text: 'This monster pays 50% more Shards.',
    bounty: 0.5,
  );
  static const midasTouch = PlayCard(
    id: 'midas_touch',
    name: 'Midas Touch',
    type: DeckType.gold,
    rarity: DeckRarity.uncommon,
    text: '4s: every crit banks 0.2 Shards.',
    buff: BuffDef(seconds: 4, bonus: CardDef(id: 'midas_touch', critGold: 2)),
  );
  static const treasureMap = PlayCard(
    id: 'treasure_map',
    name: 'Treasure Map',
    type: DeckType.gold,
    rarity: DeckRarity.rare,
    text: '+3 Shards.',
    gold: 30,
  );
  static const investment = PlayCard(
    id: 'investment',
    name: 'Investment',
    type: DeckType.gold,
    rarity: DeckRarity.rare,
    text: 'Bank 6% of the Shards banked so far (up to 3).',
    goldShare: 0.06,
    goldShareCap: 30,
  );
  static const goldenStrike = PlayCard(
    id: 'golden_strike',
    name: 'Golden Strike',
    type: DeckType.gold,
    rarity: DeckRarity.epic,
    text: '2.5x damage. This monster pays double Shards.',
    damage: 2.5,
    bounty: 1,
  );
  static const philosophersStone = PlayCard(
    id: 'philosophers_stone',
    name: "Philosopher's Stone",
    type: DeckType.gold,
    rarity: DeckRarity.legendary,
    text: '6s: kills pay +100% Shards, and crits bank 0.2 Shards.',
    buff: BuffDef(
      seconds: 6,
      bonus: CardDef(id: 'philosophers_stone', goldBonus: 1, critGold: 2),
    ),
  );

  // Shard cards (0.23.0): nothing for this run, Shards for the next one.
  static const shardHarvest = PlayCard(
    id: 'shard_harvest',
    name: 'Shard Harvest',
    type: DeckType.gold,
    rarity: DeckRarity.common,
    text: '+1 Shard when the run ends.',
    shards: 1,
  );
  static const soulLantern = PlayCard(
    id: 'soul_lantern',
    name: 'Soul Lantern',
    type: DeckType.gold,
    rarity: DeckRarity.rare,
    text: '+2 Shards when the run ends.',
    shards: 2,
  );

  // ---- Hero cards: each hero's deck always has theirs. ----

  static const shieldBash = PlayCard(
    id: 'shield_bash',
    name: 'Shield Bash',
    type: DeckType.attack,
    rarity: DeckRarity.hero,
    text: '2x damage, then block the next hit.',
    damage: 2,
    blocks: 1,
    heroId: 'knight',
  );
  static const volley = PlayCard(
    id: 'volley',
    name: 'Volley',
    type: DeckType.attack,
    rarity: DeckRarity.hero,
    text: 'Fire 2 auto attacks at once.',
    autoShots: 2,
    heroId: 'ranger',
  );
  static const rampage = PlayCard(
    id: 'rampage',
    name: 'Rampage',
    type: DeckType.buff,
    rarity: DeckRarity.hero,
    text: '3s: damage x2, and auto attacks heal 1% HP.',
    buff: BuffDef(seconds: 3, damageMult: 2, healPerHit: 0.01),
    heroId: 'berserker',
  );
  static const wildCall = PlayCard(
    id: 'wild_call',
    name: 'Wild Call',
    type: DeckType.summon,
    rarity: DeckRarity.hero,
    text: 'Your companion acts twice now. None? A spirit wolf bites 3x.',
    companionActions: 2,
    spiritBite: 3,
    heroId: 'beastcaller',
  );

  // ---- Card families (0.30.0) ----

  static const followThrough = PlayCard(
    id: 'follow_through',
    name: 'Follow-Through',
    type: DeckType.attack,
    rarity: DeckRarity.common,
    tag: CardTag.combo,
    text: '1.5x damage. 4.5x right after an Attack.',
    damage: 1.5,
    comboAfter: DeckType.attack,
    comboDamage: 4.5,
  );
  static const kindling = PlayCard(
    id: 'kindling',
    name: 'Kindling',
    type: DeckType.spell,
    rarity: DeckRarity.uncommon,
    tag: CardTag.combo,
    quick: true,
    text: 'Quick. Your next Spell is twice as strong.',
    prime: 1,
    primeType: DeckType.spell,
  );
  static const grandFinale = PlayCard(
    id: 'grand_finale',
    name: 'Grand Finale',
    type: DeckType.attack,
    rarity: DeckRarity.rare,
    tag: CardTag.combo,
    text: '1.2x damage for each card type played on this monster.',
    damagePerType: 1.2,
  );
  static const deepBreath = PlayCard(
    id: 'deep_breath',
    name: 'Deep Breath',
    type: DeckType.guard,
    rarity: DeckRarity.common,
    tag: CardTag.charge,
    text: 'Heal 3% HP. +25% a second held, up to x4.',
    heal: 0.03,
    chargeRate: 0.25,
    chargeMaxSeconds: 12,
  );
  static const slowBurn = PlayCard(
    id: 'slow_burn',
    name: 'Slow Burn',
    type: DeckType.spell,
    rarity: DeckRarity.uncommon,
    tag: CardTag.charge,
    text: 'Burn 0.3x a second for 5s. +30% a second held, up to x4.',
    burn: 0.3,
    burnSeconds: 5,
    chargeRate: 0.3,
    chargeMaxSeconds: 10,
  );
  static const windUp = PlayCard(
    id: 'wind_up',
    name: 'Wind-Up',
    type: DeckType.attack,
    rarity: DeckRarity.rare,
    tag: CardTag.charge,
    text: '2x damage. +40% a second held, up to x5.',
    damage: 2,
    chargeRate: 0.4,
    chargeMaxSeconds: 10,
  );
  static const expose = PlayCard(
    id: 'expose',
    name: 'Expose',
    type: DeckType.spell,
    rarity: DeckRarity.common,
    tag: CardTag.mark,
    quick: true,
    text: 'Quick. Your next card is 60% stronger.',
    prime: 0.6,
  );
  static const huntersMark = PlayCard(
    id: 'hunters_mark',
    name: "Hunter's Mark",
    type: DeckType.attack,
    rarity: DeckRarity.uncommon,
    tag: CardTag.mark,
    text: '1.2x damage. It takes 25% more from everything.',
    damage: 1.2,
    markAll: 0.25,
  );
  static const deathMark = PlayCard(
    id: 'death_mark',
    name: 'Death Mark',
    type: DeckType.spell,
    rarity: DeckRarity.rare,
    tag: CardTag.mark,
    text: '1x damage. When it dies, the next monster loses 30% HP.',
    damage: 1,
    doom: 0.3,
  );
  static const bearTrap = PlayCard(
    id: 'bear_trap',
    name: 'Bear Trap',
    type: DeckType.guard,
    rarity: DeckRarity.common,
    tag: CardTag.trap,
    text: 'Its next attack is blocked, hits it for 3x and freezes it 1.5s.',
    trap: TrapDef(damage: 3, blocks: true, freezeSeconds: 1.5),
  );
  static const runeMine = PlayCard(
    id: 'rune_mine',
    name: 'Rune Mine',
    type: DeckType.spell,
    rarity: DeckRarity.uncommon,
    tag: CardTag.trap,
    text: 'Its next attack or boss special sets off 5x damage.',
    trap: TrapDef(damage: 5, onSpecial: true),
  );
  static const ambush = PlayCard(
    id: 'ambush',
    name: 'Ambush',
    type: DeckType.summon,
    rarity: DeckRarity.rare,
    tag: CardTag.trap,
    text: 'Its next attack is blocked: companions act twice, 2 auto attacks.',
    trap: TrapDef(blocks: true, companionActions: 2, autoShots: 2),
  );
  static const shuffleUp = PlayCard(
    id: 'shuffle_up',
    name: 'Shuffle Up',
    type: DeckType.buff,
    rarity: DeckRarity.common,
    tag: CardTag.hand,
    quick: true,
    text: 'Quick. Swap the rest of your hand for new cards.',
    redraw: true,
  );
  static const callToArms = PlayCard(
    id: 'call_to_arms',
    name: 'Call to Arms',
    type: DeckType.buff,
    rarity: DeckRarity.uncommon,
    tag: CardTag.hand,
    quick: true,
    text: 'Quick. Draw your best Attack in its place.',
    tutor: DeckType.attack,
  );
  static const encore = PlayCard(
    id: 'encore',
    name: 'Encore',
    type: DeckType.buff,
    rarity: DeckRarity.rare,
    tag: CardTag.hand,
    text: 'Play your last card again at 80%.',
    echoLast: 0.8,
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
    followThrough,
    kindling,
    grandFinale,
    deepBreath,
    slowBurn,
    windUp,
    expose,
    huntersMark,
    deathMark,
    bearTrap,
    runeMine,
    ambush,
    shuffleUp,
    callToArms,
    encore,
  ];

  static const all = <PlayCard>[...collectible, ...heroCards];

  /// The deck every new save starts with: one or two commons of each type.
  static const starterDeck = <PlayCard>[
    quickJab,
    heavyBlow,
    spark,
    ember,
    bandage,
    shieldUp,
    battleCry,
    wolfPup,
  ];

  /// Owned from the start but not in the starter deck, so there is a
  /// choice to make on day one. Twin Daggers and Coin Toss left the deck
  /// when decks went to 8 cards (0.27.0).
  static const starterExtras = <PlayCard>[
    twinDaggers,
    coinToss,
    frostBite,
    focus,
    ...familyStarters,
  ];

  /// One common of each card family (0.30.0). New saves own them, and
  /// older saves are given them once.
  static const familyStarters = <PlayCard>[
    followThrough,
    deepBreath,
    expose,
    bearTrap,
    shuffleUp,
  ];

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
