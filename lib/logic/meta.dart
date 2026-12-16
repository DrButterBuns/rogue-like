/// Permanent progress between runs: Shards (the meta currency), the armor
/// they buy through chests, and companions (vault: 02 Systems/Meta Currency).
///
/// Plain Dart. Saving to the device is done elsewhere through [toJson] and
/// [MetaProgress.fromJson].
library;

import 'dart:math';

import 'armor.dart';
import 'balance.dart';
import 'challenges.dart';
import 'companions.dart';
import 'eggs.dart';
import 'deck.dart';
import 'heroes.dart';
import 'items.dart';
import 'engines.dart';
import 'skills.dart';

/// What the worn armor and the skill tree add to a run.
class MetaBonuses {
  const MetaBonuses({
    this.damageBonus = 0,
    this.critChanceBonus = 0,
    this.attackSlow = 0,
    this.startingGold = 0,
    this.goldBonus = 0,
    this.maxHpBonus = 0,
    this.revives = 0,
    this.autoAttackSpeed = 0,
    this.damageReduction = 0,
    this.healOnKill = 0,
    this.critMultiplierBonus = 0,
    this.bossDamageBonus = 0,
    this.skills = SkillBonuses.none,
  });

  static const none = MetaBonuses();

  /// +0.10 means +10% tap damage. Adds to card bonuses.
  final double damageBonus;
  final double critChanceBonus;

  /// 0.06 means monsters wait 6% longer between attacks.
  final double attackSlow;
  final int startingGold;
  final double goldBonus;

  /// +0.10 means +10% max HP.
  final double maxHpBonus;

  /// Revives per run (Phoenix Feather).
  final int revives;

  /// 0.10 means the hero's auto attack comes 10% more often.
  final double autoAttackSpeed;

  /// 0.05 means monster hits deal 5% less (armor and skills; shares the cap
  /// with cards).
  final double damageReduction;

  /// Share of max HP healed after every kill (armor and skills).
  final double healOnKill;

  /// Added to the crit damage multiplier (armor and skills).
  final double critMultiplierBonus;

  /// Extra damage against bosses (armor).
  final double bossDamageBonus;

  /// The skill tree's nodes. Its plain stat bumps (damage, crit, max HP,
  /// starting gold, damage reduction, heal on kill, revives, crit damage)
  /// are already added into the fields above; the rest are read from here.
  final SkillBonuses skills;
}

/// The player's saved Shards, armor and companions.
class MetaProgress {
  MetaProgress({
    this.shards = 0,
    this.bestStage = 0,
    this.checkpoint = 0,
    this.runs = 0,
    Iterable<String> heroUnlocks = const [],
    Iterable<ArmorDef> armor = const [],
    Iterable<ArmorDef> equipped = const [],
    Map<String, int>? companionLevels,
    String? activeCompanion,
    Iterable<String> party = const [],
    this.autoPlayCards = false,
    this.engineRefund = 0,
    this.eggRefund = 0,
    this.bossesSinceEgg = 0,
    this.eggsHatched = 0,
    this.stagesCleared = 0,
    Iterable<SkillNode> skills = const [],
    this.upgradeRefund = 0,
    Map<int, int>? challengeStars,
    Map<String, int>? items,
    this._hero = HeroCatalog.knight,
    Iterable<PlayCard>? cards,
    Iterable<PlayCard>? deck,
  }) : _cards = {
         ...(cards ??
             [...DeckCatalog.starterDeck, ...DeckCatalog.starterExtras]),
       },
       _challengeStars = {...?challengeStars},
       _items = {...?items},
       _armor = {...armor},
       _skills = {...skills},
       _companionLevels = {...?companionLevels},
       _heroUnlocks = {...heroUnlocks} {
    for (final a in equipped) {
      equip(a);
    }
    selectCompanion(CompanionCatalog.byId(activeCompanion));
    for (final id in party) {
      final c = CompanionCatalog.byId(id);
      if (c != null && !_party.contains(c) && ownsCompanion(c)) _party.add(c);
    }
    for (final c in deck ?? DeckCatalog.starterDeck) {
      addToDeck(c);
    }
  }

  factory MetaProgress.fromJson(Map<String, dynamic> json) {
    // Saves from before 0.7 have upgrade levels instead of armor: give back
    // every Shard spent on them so they can go into chests.
    final rawLevels = json['levels'];
    final refund = rawLevels is Map ? LegacyUpgrade.refundFor(rawLevels) : 0;
    List<ArmorDef> armorList(String key) {
      final raw = json[key];
      if (raw is! List) return const [];
      return [for (final id in raw) ?ArmorCatalog.byId('$id')];
    }

    final equippedRaw = json['equipped'];
    final companionLevels = <String, int>{};
    final rawCompanions = json['companions'];
    if (rawCompanions is Map) {
      rawCompanions.forEach((k, v) {
        final def = CompanionCatalog.byId('$k');
        if (def != null && v is num && v >= 1) {
          companionLevels[def.id] = v.toInt().clamp(1, def.maxLevel);
        }
      });
    }
    final active = json['activeCompanion'];
    final rawParty = json['party'];
    var rawSkills = json['skills'];
    // 0.25.0 (build engines): the skill trees changed, so every node
    // bought before is refunded once in full.
    var engineRefund = 0;
    if (json['engines'] != 1 && rawSkills is List) {
      for (final id in rawSkills) {
        engineRefund += SkillCatalog.byId('$id')?.legacyShards ?? 0;
      }
      rawSkills = const [];
    }
    final challengeStars = <int, int>{};
    final rawChallenges = json['challenges'];
    if (rawChallenges is Map) {
      rawChallenges.forEach((k, v) {
        final def = ChallengeCatalog.byNumber(int.tryParse('$k') ?? 0);
        if (def != null && v is num && v >= 1) {
          challengeStars[def.number] = v.toInt().clamp(1, 3);
        }
      });
    }
    final items = <String, int>{};
    final rawItems = json['items'];
    if (rawItems is Map) {
      rawItems.forEach((k, v) {
        final def = ItemCatalog.byId('$k');
        if (def != null && v is num && v >= 1) items[def.id] = v.toInt();
      });
    }
    int intOf(String key) =>
        (json[key] is num) ? (json[key] as num).toInt() : 0;
    // Deck cards (0.22.0). Older saves start with the starter deck, plus
    // the five ability cards they used to buy in runs.
    List<PlayCard>? cardList(String key) {
      final raw = json[key];
      if (raw is! List) return null;
      return [
        for (final id in raw)
          if (DeckCatalog.byId('$id') case final c? when !c.isHeroCard) c,
      ];
    }

    var cards = cardList('cards');
    final deck = cardList('deck');
    if (cards == null && (intOf('runs') > 0 || intOf('bestStage') > 0)) {
      cards = [
        ...DeckCatalog.starterDeck,
        ...DeckCatalog.starterExtras,
        ...DeckCatalog.legacyAbilities,
      ];
    }
    // 0.30.0 (card families): older saves get one common of each family.
    if (cards != null && json['families'] != 1) {
      cards = [...cards, ...DeckCatalog.familyStarters];
    }
    // 0.32.0 (lanes): older saves get the lane commons.
    if (cards != null && json['lanes'] != 1) {
      cards = [...cards, ...DeckCatalog.laneStarters];
    }
    // 0.27.0 (100-stage Worlds): everyone starts over on stage 1, keeping
    // everything else. Heroes unlocked by the old best stage stay unlocked.
    final worlds = json['worlds'] == 1;
    final oldBest = max(0, intOf('bestStage'));
    final rawUnlocks = json['heroUnlocks'];
    final heroUnlocks = <String>{
      if (rawUnlocks is List)
        for (final id in rawUnlocks) '$id',
      if (!worlds)
        for (final h in HeroCatalog.all)
          if (h.unlockStage > 0 && oldBest >= _legacyUnlockStage(h)) h.id,
    };
    // 0.29.0 (Beast Eggs and Skill Points): Jared chose reset and refund.
    // Companions and skill nodes bought with Shards are taken back and
    // every Shard spent on them is returned once. Hero Level starts from
    // the best stage, so there are points to spend right away.
    final eggs = json['eggs'] == 1;
    var eggRefund = 0;
    var party = <String>[
      if (rawParty is List)
        for (final id in rawParty) '$id',
    ];
    String? activeId = active is String ? active : null;
    final bestNow = worlds ? oldBest : 0;
    var stagesCleared = max(0, intOf('stagesCleared'));
    if (!eggs) {
      companionLevels.forEach((id, level) {
        eggRefund += legacyCompanionShards(id, level);
      });
      companionLevels.clear();
      party = [];
      activeId = null;
      if (rawSkills is List) {
        for (final id in rawSkills) {
          eggRefund += SkillCatalog.byId('$id')?.legacyShards ?? 0;
        }
      }
      rawSkills = const [];
      stagesCleared = bestNow;
    }
    return MetaProgress(
      eggRefund: eggRefund,
      bossesSinceEgg: eggs ? max(0, intOf('bossesSinceEgg')) : 0,
      eggsHatched: eggs ? max(0, intOf('eggsHatched')) : 0,
      stagesCleared: stagesCleared,
      heroUnlocks: heroUnlocks,
      checkpoint: worlds ? max(0, intOf('checkpoint')) : 0,
      shards: max(0, intOf('shards')) + refund + engineRefund + eggRefund,
      engineRefund: engineRefund,
      autoPlayCards: json['autoPlayCards'] == true,
      party: party,
      bestStage: bestNow,
      runs: max(0, intOf('runs')),
      armor: armorList('armor'),
      equipped: [
        if (equippedRaw is Map)
          for (final id in equippedRaw.values) ?ArmorCatalog.byId('$id'),
      ],
      upgradeRefund: refund,
      companionLevels: companionLevels,
      activeCompanion: activeId,
      skills: [
        if (rawSkills is List)
          for (final id in rawSkills) ?SkillCatalog.byId('$id'),
      ],
      challengeStars: challengeStars,
      items: items,
      hero: HeroCatalog.byId('${json['hero']}') ?? HeroCatalog.knight,
      cards: cards,
      deck: deck,
    );
  }

  /// Shards a companion at [level] cost before 0.29.0 (unlock price plus
  /// every level bought), for the one-time refund.
  static int legacyCompanionShards(String id, int level) {
    const unlock = {
      'ember_fox': 10,
      'moss_sprite': 25,
      'shadow_owl': 25,
      'gold_magpie': 20,
      'thunder_pup': 45,
    };
    final base = unlock[id];
    if (base == null) return 0;
    var total = base;
    for (var l = 1; l < level; l++) {
      total += (15 * pow(1.45, l - 1)).round();
    }
    return total;
  }

  // ---- Deck cards (0.22.0) ----

  /// Deck cards owned.
  final Set<PlayCard> _cards;

  /// The deck taken into runs, in the order cards were added.
  final List<PlayCard> _deck = [];

  bool ownsCard(PlayCard c) => _cards.contains(c);

  /// Owned cards, in catalog order.
  List<PlayCard> get collection => [
    for (final c in DeckCatalog.collectible)
      if (_cards.contains(c)) c,
  ];

  /// Collectible cards not owned yet.
  List<PlayCard> get lockedCards => [
    for (final c in DeckCatalog.collectible)
      if (!_cards.contains(c)) c,
  ];

  /// The deck, in the order cards were added.
  List<PlayCard> get deck => List.unmodifiable(_deck);

  bool inDeck(PlayCard c) => _deck.contains(c);

  /// True when the deck has [DeckRules.deckSize] cards (needed to play).
  bool get deckReady => _deck.length >= DeckRules.deckSize;

  /// Adds an owned card to the deck. False if it isn't owned, is already
  /// in, or the deck is full.
  bool addToDeck(PlayCard c) {
    if (!ownsCard(c) || inDeck(c) || deckReady) return false;
    _deck.add(c);
    return true;
  }

  bool removeFromDeck(PlayCard c) => _deck.remove(c);

  /// The cards a run is dealt from (the hero's own card is added by
  /// [Run]).
  List<PlayCard> get deckForRun => [..._deck];

  /// Gives the player [c]. A new card joins the deck if there is room.
  /// Returns false if it was already owned.
  bool addCard(PlayCard c) {
    if (c.isHeroCard || !_cards.add(c)) return false;
    addToDeck(c);
    return true;
  }

  bool canBuyPack(CardPack p) => p.cost <= shards;

  /// A random card not owned yet, its rarity rolled with [pack]'s odds
  /// (any rarity left if none of that one is). Null once all are owned.
  PlayCard? _randomLockedCard(CardPack pack, Random random) {
    final locked = lockedCards;
    if (locked.isEmpty) return null;
    final rarity = pack.rollRarity(random);
    final ofRarity = [
      for (final c in locked)
        if (c.rarity == rarity) c,
    ];
    final pool = ofRarity.isEmpty ? locked : ofRarity;
    return pool[random.nextInt(pool.length)];
  }

  /// Pays for [pack] and opens it. Copies already owned turn into Shards.
  /// Null if there aren't enough Shards.
  PackOpening? openPack(CardPack pack, Random random) {
    if (!canBuyPack(pack)) return null;
    shards -= pack.cost;
    final drops = <PackDrop>[];
    for (final c in pack.roll(random)) {
      if (ownsCard(c)) {
        shards += c.rarity.salvage;
        drops.add(PackDrop(c, isNew: false, salvage: c.rarity.salvage));
      } else {
        addCard(c);
        drops.add(PackDrop(c, isNew: true, inDeck: inDeck(c)));
      }
    }
    return PackOpening(pack, drops);
  }

  int shards;

  /// The last boss beaten in Endless (0.27.0): runs start on the stage
  /// after it. 0 = start on stage 1.
  int checkpoint;

  /// Ids of heroes unlocked for good (0.27.0: saved, so starting over on
  /// stage 1 doesn't lock them again).
  final Set<String> _heroUnlocks;

  /// The stage the next Endless run starts on.
  int get startStage => checkpoint + 1;

  /// The World the next Endless run is in (1 = World 1).
  int get world => Balance.standard.worldOf(startStage) + 1;

  /// Before 0.27.0, heroes unlocked at these best stages.
  static int _legacyUnlockStage(HeroDef h) => switch (h.unlockStage) {
    20 => 10,
    100 => 20,
    400 => 30,
    final s => s,
  };

  /// Highest stage ever reached.
  int bestStage;

  /// Runs finished.
  int runs;

  /// Shards given back for old upgrades when this was loaded (0 if the save
  /// had none). Not saved: the next save has no upgrades left.
  final int upgradeRefund;

  /// Shards given back this launch because the skill trees changed in
  /// 0.25.0 (0 otherwise). Shown once on the home screen.
  final int engineRefund;

  /// Shards given back this launch because companions and skills stopped
  /// costing Shards in 0.29.0 (0 otherwise). Shown once on the home screen.
  final int eggRefund;

  /// True: deck cards play themselves in runs (the player's setting).
  bool autoPlayCards;

  /// Armor owned.
  final Set<ArmorDef> _armor;

  /// Armor worn, one per slot.
  final Map<ArmorSlot, ArmorDef> _equipped = {};

  bool ownsArmor(ArmorDef a) => _armor.contains(a);

  /// Armor owned, in catalog order.
  List<ArmorDef> get armor => [
    for (final a in ArmorCatalog.all)
      if (_armor.contains(a)) a,
  ];

  /// What is worn in [slot], or null.
  ArmorDef? equippedIn(ArmorSlot slot) => _equipped[slot];

  bool isEquipped(ArmorDef a) => _equipped[a.slot] == a;

  /// Wears [a] in its slot. Ignored if it isn't owned.
  void equip(ArmorDef a) {
    if (ownsArmor(a)) _equipped[a.slot] = a;
  }

  /// Takes off whatever is in [slot].
  void unequip(ArmorSlot slot) => _equipped.remove(slot);

  /// Stackable items owned (item id -> count, missing = none).
  final Map<String, int> _items;

  /// How many of [item] are owned.
  int itemCount(ItemDef item) => _items[item.id] ?? 0;

  /// Adds [count] of [item] to the inventory.
  void addItem(ItemDef item, [int count = 1]) {
    if (count <= 0) return;
    _items[item.id] = itemCount(item) + count;
  }

  /// Items owned at least once, in catalog order.
  List<ItemDef> get items => [
    for (final i in ItemCatalog.all)
      if (itemCount(i) > 0) i,
  ];

  /// Uses one [item]. Returns false if none is owned or it can't be used
  /// yet (the Energy Potion waits for the energy system).
  bool useItem(ItemDef item) {
    if (!item.usable || itemCount(item) <= 0) return false;
    final left = itemCount(item) - 1;
    if (left == 0) {
      _items.remove(item.id);
    } else {
      _items[item.id] = left;
    }
    return true;
  }

  bool canBuyChest(ChestDef c) => c.cost <= shards;

  /// True if [a] can be bought outright in the armor shop right now
  /// (not owned yet and enough Shards).
  bool canBuyArmor(ArmorDef a) =>
      !ownsArmor(a) && ArmorShop.priceOf(a) <= shards;

  /// Buys [a] outright from the armor shop. It is worn if its slot is empty
  /// or it is rarer than what is worn (same rule as chests). Returns false
  /// if it is already owned or too expensive. The caller checks it is in
  /// stock.
  bool buyArmor(ArmorDef a) {
    if (!canBuyArmor(a)) return false;
    shards -= ArmorShop.priceOf(a);
    _armor.add(a);
    final worn = _equipped[a.slot];
    if (worn == null || a.rarity.index > worn.rarity.index) {
      _equipped[a.slot] = a;
    }
    return true;
  }

  /// Pays for [chest] and opens it. New pieces are kept and worn if their
  /// slot is empty or they are rarer than what is worn; pieces already owned
  /// are salvaged for Shards. Returns null if there aren't enough Shards.
  ChestOpening? openChest(ChestDef chest, Random random) {
    if (!canBuyChest(chest)) return null;
    shards -= chest.cost;
    return _openFree(chest, random);
  }

  /// Opens [chest] without paying (challenge prizes).
  ChestOpening _openFree(ChestDef chest, Random random) {
    final drops = <ChestDrop>[];
    for (final a in chest.roll(random)) {
      if (ownsArmor(a)) {
        shards += a.rarity.salvageShards;
        drops.add(
          ChestDrop(
            armor: a,
            isNew: false,
            equipped: false,
            salvage: a.rarity.salvageShards,
          ),
        );
        continue;
      }
      _armor.add(a);
      final worn = _equipped[a.slot];
      final wear = worn == null || a.rarity.index > worn.rarity.index;
      if (wear) _equipped[a.slot] = a;
      drops.add(ChestDrop(armor: a, isNew: true, equipped: false, salvage: 0));
    }
    final potions =
        chest.potionChance > 0 && random.nextDouble() < chest.potionChance
        ? 1
        : 0;
    addItem(ItemCatalog.energyPotion, potions);
    // A later piece from the same chest may have replaced an earlier one,
    // so mark what is worn once everything is out.
    return ChestOpening(chest, potions: potions, [
      for (final d in drops)
        d.isNew
            ? ChestDrop(
                armor: d.armor,
                isNew: true,
                equipped: isEquipped(d.armor),
                salvage: 0,
              )
            : d,
    ]);
  }

  /// Owned companions and their levels (missing = locked).
  final Map<String, int> _companionLevels;

  /// The companions picked for the next run, lead first (Pack engine,
  /// 0.25.0). Only the first [companionSlots] fight.
  final List<CompanionDef> _party = [];

  /// The lead companion picked for the next run, or null for none.
  CompanionDef? get activeCompanion => _party.firstOrNull;

  /// Companions that can fight at once for the picked hero: 1, plus
  /// slots from the skill tree, at most [EngineRules.maxCompanions].
  int get companionSlots =>
      min(EngineRules.maxCompanions, 1 + skillBonuses.engine.companionSlots);

  /// The picked companions that fight next run (lead first).
  List<CompanionDef> get party => _party.take(companionSlots).toList();

  /// True if [c] is in the party that fights next run.
  bool inParty(CompanionDef c) => party.contains(c);

  /// Adds [c] to the party (as the last member; with no free slot it
  /// replaces the last one), or takes it out if it is in. Returns false
  /// if [c] isn't owned.
  bool toggleCompanion(CompanionDef c) {
    if (!ownsCompanion(c)) return false;
    if (inParty(c)) {
      _party.remove(c);
      return true;
    }
    _party.remove(c);
    final slots = companionSlots;
    if (_party.length >= slots) _party.removeRange(slots - 1, _party.length);
    _party.add(c);
    return true;
  }

  bool ownsCompanion(CompanionDef c) => _companionLevels.containsKey(c.id);

  /// 0 if locked.
  int companionLevel(CompanionDef c) => _companionLevels[c.id] ?? 0;

  bool isCompanionMaxed(CompanionDef c) => companionLevel(c) >= c.maxLevel;

  /// Unlocks [c] at level 1 (tests and the model player). Picks it if a
  /// party slot is free. Returns false if it was already owned.
  bool unlockCompanion(CompanionDef c) {
    if (ownsCompanion(c)) return false;
    _companionLevels[c.id] = 1;
    if (_party.length < companionSlots) _party.add(c);
    return true;
  }

  // ---- Beast Eggs (0.29.0) ----

  /// Boss kills since the last egg (the hidden pity counter).
  int bossesSinceEgg;

  /// Eggs hatched by this save.
  int eggsHatched;

  /// A boss was just killed: maybe it drops an egg, which hatches at once.
  /// Null when it drops nothing.
  EggHatch? rollEgg(Random random) {
    bossesSinceEgg++;
    final chance = EggRules.chanceWith(skillBonuses.companionFindBonus);
    if (bossesSinceEgg < EggRules.pity && random.nextDouble() >= chance) {
      return null;
    }
    bossesSinceEgg = 0;
    return hatchEgg(random);
  }

  /// Hatches an egg: a new companion at level 1, or a duplicate that adds
  /// [EggRules.duplicateLevels] levels (Shards once it is maxed). New
  /// companions don't join the party here; the hatch screen offers it.
  EggHatch hatchEgg(Random random) {
    final firstEgg = eggsHatched == 0;
    eggsHatched++;
    final pool = CompanionCatalog.ofRarity(EggRules.rollRarity(random));
    final c = pool[random.nextInt(pool.length)];
    final before = companionLevel(c);
    if (before == 0) {
      _companionLevels[c.id] = 1;
      return EggHatch(
        companion: c,
        levelBefore: 0,
        levelAfter: 1,
        firstEgg: firstEgg,
      );
    }
    if (before >= c.maxLevel) {
      final pay = EggRules.maxedShards(c.rarity);
      shards += pay;
      return EggHatch(
        companion: c,
        levelBefore: before,
        levelAfter: before,
        shards: pay,
        firstEgg: firstEgg,
      );
    }
    final after = min(c.maxLevel, before + EggRules.duplicateLevels);
    _companionLevels[c.id] = after;
    return EggHatch(
      companion: c,
      levelBefore: before,
      levelAfter: after,
      firstEgg: firstEgg,
    );
  }

  /// True if [c] can join the party without pushing anyone out.
  bool hasRoomFor(CompanionDef c) =>
      ownsCompanion(c) && !inParty(c) && party.length < companionSlots;

  /// Picks the lead companion for the next run (the rest of the party
  /// stays behind it). null empties the whole party. Ignored for a
  /// companion that isn't owned.
  void selectCompanion(CompanionDef? c) {
    if (c == null) {
      _party.clear();
      return;
    }
    if (!ownsCompanion(c)) return;
    _party.remove(c);
    _party.insert(0, c);
  }

  /// Companions not owned yet (a boss can free one of these).
  List<CompanionDef> get lockedCompanions => [
    for (final c in CompanionCatalog.all)
      if (!ownsCompanion(c)) c,
  ];

  /// The picked companion at its level, to hand to a new run.
  ActiveCompanion? get companionForRun {
    final c = activeCompanion;
    return c == null ? null : ActiveCompanion(c, companionLevel(c));
  }

  /// The whole party at their levels, lead first, to hand to a new run.
  List<ActiveCompanion> get partyForRun => [
    for (final c in party) ActiveCompanion(c, companionLevel(c)),
  ];

  // ---- Heroes (0.20.0) ----

  HeroDef _hero;

  /// The hero picked for the next run. Their tree is the one that counts.
  HeroDef get hero => _hero;

  /// True once [h] can be played.
  bool heroUnlocked(HeroDef h) =>
      bestStage >= h.unlockStage || _heroUnlocks.contains(h.id);

  void _unlockHeroes() {
    for (final h in HeroCatalog.all) {
      if (h.unlockStage > 0 && bestStage >= h.unlockStage) {
        _heroUnlocks.add(h.id);
      }
    }
  }

  /// Picks [h] for the next runs. False if it is still locked.
  bool selectHero(HeroDef h) {
    if (!heroUnlocked(h)) return false;
    _hero = h;
    return true;
  }

  /// Skill tree nodes owned, across every hero.
  final Set<SkillNode> _skills;

  bool ownsSkill(SkillNode n) => _skills.contains(n);

  /// Nodes owned, in catalog order, across every hero.
  List<SkillNode> get skills => [
    for (final n in SkillCatalog.all)
      if (_skills.contains(n)) n,
  ];

  /// Nodes owned in [h]'s tree (the picked hero's by default).
  List<SkillNode> skillsOf([HeroDef? h]) => [
    for (final n in (h ?? _hero).nodes)
      if (_skills.contains(n)) n,
  ];

  /// Skill Points spent on [h]'s tree (what its respec gives back).
  int skillPointsSpentOn([HeroDef? h]) =>
      skillsOf(h).fold(0, (sum, n) => sum + n.cost);

  // ---- Hero Level and Skill Points (0.29.0) ----

  /// Stages cleared in every run and challenge, ever. Drives the Hero
  /// Level.
  int stagesCleared;

  /// The shared Hero Level: 1, plus 1 for every
  /// [SkillPoints.stagesPerLevel] stages cleared.
  int get heroLevel => 1 + stagesCleared ~/ SkillPoints.stagesPerLevel;

  /// Stages cleared toward the next Hero Level.
  int get heroLevelProgress => stagesCleared % SkillPoints.stagesPerLevel;

  /// Skill Points earned so far (one per Hero Level past 1).
  int get skillPointsEarned => heroLevel - 1;

  /// Skill Points in owned nodes, across every hero.
  int get skillPointsSpent => _skills.fold(0, (sum, n) => sum + n.cost);

  /// Skill Points free to spend, shared by every hero.
  int get skillPoints => max(0, skillPointsEarned - skillPointsSpent);

  /// Counts [n] more stages cleared. Returns the Hero Levels gained.
  int addStagesCleared(int n) {
    if (n <= 0) return 0;
    final before = heroLevel;
    stagesCleared += n;
    return heroLevel - before;
  }

  SkillState skillState(SkillNode n) {
    if (ownsSkill(n)) return SkillState.owned;
    final h = HeroCatalog.byId(n.heroId);
    if (h != null && !heroUnlocked(h)) return SkillState.heroLocked;
    final previous = SkillCatalog.branch(n.branch)
        .where((p) => p.tier < n.tier);
    if (!previous.every(ownsSkill)) return SkillState.needsPrevious;
    if (bestStage < n.stageNeeded) return SkillState.needsStage;
    if (n.cost > skillPoints) return SkillState.tooExpensive;
    return SkillState.available;
  }

  /// Buys [n]. Returns false unless it is [SkillState.available].
  bool buySkill(SkillNode n) {
    if (skillState(n) != SkillState.available) return false;
    _skills.add(n);
    return true;
  }

  /// Gives back every node of [h]'s tree (the picked hero's by default):
  /// its Skill Points return to the shared pool, never as Shards. Other
  /// heroes keep theirs. Returns the points refunded.
  int respecSkills([HeroDef? h]) {
    final nodes = skillsOf(h);
    final refund = nodes.fold(0, (sum, n) => sum + n.cost);
    _skills.removeAll(nodes);
    return refund;
  }

  /// Best stars on each challenge beaten (challenge number -> 1 to 3).
  final Map<int, int> _challengeStars;

  /// Best stars on [c] (0 if never beaten).
  int challengeStars(ChallengeDef c) => _challengeStars[c.number] ?? 0;

  /// Stars across the whole road.
  int get totalStars => _challengeStars.values.fold(0, (a, b) => a + b);

  /// Challenges beaten at least once.
  int get challengesBeaten => _challengeStars.length;

  /// Challenge 1 is always open; each one after opens when the one before
  /// it is beaten.
  bool challengeUnlocked(ChallengeDef c) =>
      c.number == 1 || _challengeStars.containsKey(c.number - 1);

  /// Records a finished challenge attempt: saves the best stars and hands
  /// out every prize earned for the first time (first clear, first 3
  /// stars, star milestones). Chests are opened
  /// for free right away.
  ChallengeOutcome finishChallenge({
    required ChallengeDef challenge,
    required bool won,
    required double hpShare,
    required double fightSeconds,
    required int stageReached,
    required int bossesKilled,
    int bonusShards = 0,
    required Random random,
  }) {
    // 0.23.0: the Road pays Shards only for the first clear and the first
    // 3 stars (the prizes below), never for replays.
    const runShards = 0;
    runs++;
    final stars = ChallengeDef.starsFor(
      won: won,
      hpShare: hpShare,
      fightSeconds: fightSeconds,
    );
    final before = challengeStars(challenge);
    final totalBefore = totalStars;
    var prizeShards = 0, prizePotions = 0;
    final chests = <ChestDef>[];
    var firstClear = false, firstThreeStars = false;
    PlayCard? card;
    if (stars > before) {
      _challengeStars[challenge.number] = stars;
      if (before == 0) {
        firstClear = true;
        card = _randomLockedCard(CardPack.big, random);
        if (card != null) addCard(card);
        prizeShards += challenge.firstClearShards;
        prizePotions += challenge.firstClearPotions;
        chests.addAll(challenge.firstClearChests);
      }
      if (stars == 3) {
        firstThreeStars = true;
        prizeShards += challenge.threeStarShards;
      }
    }
    final milestones = [
      for (final m in ChallengeCatalog.milestones)
        if (m.stars > totalBefore && m.stars <= totalStars) m,
    ];
    for (final m in milestones) {
      chests.addAll(m.chests);
      prizePotions += m.potions;
    }
    shards += prizeShards;
    addItem(ItemCatalog.energyPotion, prizePotions);
    return ChallengeOutcome(
      challenge: challenge,
      won: won,
      stars: stars,
      bestStars: challengeStars(challenge),
      runShards: runShards,
      prizeShards: prizeShards,
      firstClear: firstClear,
      firstThreeStars: firstThreeStars,
      milestones: milestones,
      prizePotions: prizePotions,
      card: card,
      openings: [for (final c in chests) _openFree(c, random)],
    );
  }

  /// Records a finished Endless run and pays out its Shards: [runShards]
  /// (banked dust and Shard cards, [Run.cardShards]) with the skill tree
  /// bonus, plus [bonusShards] (Shard Cache). Returns the payout.
  int finishRun({
    required int stageReached,
    int runShards = 0,
    int bonusShards = 0,
  }) {
    final earned =
        (runShards * (1 + skillBonuses.shardBonus)).round() + bonusShards;
    shards += earned;
    runs++;
    // The stage the run died on was reached, not cleared.
    final cleared = max(0, stageReached - 1);
    if (cleared > bestStage) bestStage = cleared;
    _unlockHeroes();
    return earned;
  }

  /// A boss on [stage] was just beaten in Endless (0.27.0): saves the
  /// checkpoint and pays its drop once. Null if [stage] isn't a boss past
  /// the checkpoint (nothing happens).
  BossReward? reachCheckpoint(int stage, Random random) {
    const b = Balance.standard;
    if (!b.isBossStage(stage) || stage <= checkpoint) return null;
    checkpoint = stage;
    if (stage > bestStage) bestStage = stage;
    _unlockHeroes();
    final drop = BossDrop.forStage(stage);
    shards += drop.shards;
    final chest = drop.chest;
    final packs = [
      for (var i = 0; i < drop.packCount; i++)
        if (drop.pack case final p?) _openPackFree(p, random),
    ];
    return BossReward(
      drop: drop,
      chest: chest == null ? null : _openFree(chest, random),
      packs: packs,
    );
  }

  /// Opens [pack] without paying (boss drops).
  PackOpening _openPackFree(CardPack pack, Random random) {
    shards += pack.cost;
    return openPack(pack, random)!;
  }

  /// The picked hero's built-in stats plus the nodes owned in their tree.
  /// Other heroes' nodes do nothing until that hero is picked.
  SkillBonuses get skillBonuses =>
      SkillBonuses.of([?_hero.innate, ...skillsOf()]);

  MetaBonuses get bonuses {
    final skills = skillBonuses;
    var damage = skills.damageBonus, crit = skills.critChanceBonus;
    var slow = skills.attackSlow, goldBonus = 0.0;
    var startGold = skills.startingGold, revives = skills.revives;
    var maxHp = skills.maxHpBonus;
    var autoSpeed = skills.autoAttackSpeed;
    var reduction = skills.damageReduction, heal = skills.healOnKill;
    var critMult = skills.critMultiplierBonus, boss = skills.bossDamageBonus;
    for (final a in _equipped.values) {
      reduction += a.damageReduction;
      heal += a.healOnKill;
      critMult += a.critMultiplierBonus;
      boss += a.bossDamageBonus;
      autoSpeed += a.autoAttackSpeed;
      maxHp += a.maxHpBonus;
      revives += a.revives;
      damage += a.damageBonus;
      crit += a.critChanceBonus;
      slow += a.attackSlow;
      startGold += a.startingGold;
      goldBonus += a.goldBonus;
    }
    return MetaBonuses(
      damageBonus: damage,
      critChanceBonus: crit,
      attackSlow: slow,
      startingGold: startGold,
      goldBonus: goldBonus,
      maxHpBonus: maxHp,
      revives: revives,
      autoAttackSpeed: autoSpeed,
      damageReduction: reduction,
      healOnKill: heal,
      critMultiplierBonus: critMult,
      bossDamageBonus: boss,
      skills: skills,
    );
  }

  Map<String, dynamic> toJson() => {
    'shards': shards,
    'bestStage': bestStage,
    'worlds': 1,
    'checkpoint': checkpoint,
    'heroUnlocks': [..._heroUnlocks],
    'runs': runs,
    'armor': [for (final a in armor) a.id],
    'equipped': {for (final e in _equipped.entries) e.key.name: e.value.id},
    'companions': {..._companionLevels},
    if (activeCompanion != null) 'activeCompanion': activeCompanion!.id,
    'party': [for (final c in _party) c.id],
    'engines': 1,
    'families': 1,
    'lanes': 1,
    'eggs': 1,
    'bossesSinceEgg': bossesSinceEgg,
    'eggsHatched': eggsHatched,
    'stagesCleared': stagesCleared,
    if (autoPlayCards) 'autoPlayCards': true,
    'skills': [for (final n in skills) n.id],
    'hero': _hero.id,
    'cards': [for (final c in collection) c.id],
    'deck': [for (final c in _deck) c.id],
    'challenges': {
      for (final e in _challengeStars.entries) '${e.key}': e.value,
    },
    if (_items.isNotEmpty) 'items': {..._items},
  };
}

/// What a boss pays the first time it is beaten (0.27.0). Odd Worlds drop
/// armor chests, even Worlds card packs; every boss pays Shards that grow
/// with each World.
class BossDrop {
  const BossDrop({
    required this.stage,
    required this.shards,
    this.chest,
    this.pack,
    this.packCount = 0,
  });

  final int stage;
  final int shards;
  final ChestDef? chest;
  final CardPack? pack;
  final int packCount;

  /// Shards for bosses 20, 40, 60, 80 and 100 of World 1.
  static const baseShards = [10, 15, 25, 35, 50];

  /// Boss Shards grow this much with every World.
  static const worldGrowth = 1.3;

  static BossDrop forStage(int stage) {
    const b = Balance.standard;
    final world = b.worldOf(stage);
    final k = ((stage - b.worldStart(stage)) ~/ b.bossEvery).clamp(0, 4);
    final shards = (baseShards[k] * pow(worldGrowth, world)).round();
    final armorWorld = world.isEven; // World 1, 3, 5...
    if (armorWorld) {
      return BossDrop(
        stage: stage,
        shards: shards,
        chest: switch (k) {
          1 => ChestCatalog.wooden,
          2 => ChestCatalog.iron,
          3 => ChestCatalog.golden,
          4 => ChestCatalog.royal,
          _ => null,
        },
      );
    }
    return switch (k) {
      1 => BossDrop(
        stage: stage,
        shards: shards,
        pack: CardPack.basic,
        packCount: 1,
      ),
      2 => BossDrop(
        stage: stage,
        shards: shards,
        pack: CardPack.big,
        packCount: 1,
      ),
      3 => BossDrop(
        stage: stage,
        shards: shards,
        pack: CardPack.big,
        packCount: 2,
      ),
      4 => BossDrop(
        stage: stage,
        shards: shards,
        pack: CardPack.royal,
        packCount: 1,
      ),
      _ => BossDrop(stage: stage, shards: shards),
    };
  }

  /// "Iron Chest", "2 Big Packs", or null for Shards only.
  String? get prizeName {
    if (chest case final c?) return c.name;
    if (pack case final p?) {
      return packCount > 1 ? '$packCount ${p.name}s' : p.name;
    }
    return null;
  }
}

/// What reaching a checkpoint paid: the drop, and what came out of it.
class BossReward {
  const BossReward({required this.drop, this.chest, this.packs = const []});

  final BossDrop drop;
  final ChestOpening? chest;
  final List<PackOpening> packs;
}

/// What a finished challenge attempt paid out.
class ChallengeOutcome {
  const ChallengeOutcome({
    required this.challenge,
    required this.won,
    required this.stars,
    required this.bestStars,
    required this.runShards,
    required this.prizeShards,
    required this.firstClear,
    required this.firstThreeStars,
    required this.milestones,
    required this.openings,
    this.prizePotions = 0,
    this.card,
  });

  final ChallengeDef challenge;

  /// A deck card won by the first clear (one not owned yet), or null.
  final PlayCard? card;
  final bool won;

  /// Stars this attempt earned (0 if lost).
  final int stars;

  /// Best stars on this challenge after this attempt.
  final int bestStars;

  /// The normal run payout (paid win or lose).
  final int runShards;

  /// First-clear and first-3-star Shards.
  final int prizeShards;
  final bool firstClear;
  final bool firstThreeStars;

  /// Star milestones reached by this attempt.
  final List<StarMilestone> milestones;

  /// Prize chests, already opened.
  final List<ChestOpening> openings;

  /// Energy Potions won as prizes (first clear of a gate, star
  /// milestones). Potions found in [openings] are counted there.
  final int prizePotions;

  /// Every Energy Potion this attempt added to the inventory.
  int get totalPotions =>
      prizePotions + openings.fold(0, (sum, o) => sum + o.potions);

  int get totalShards =>
      runShards + prizeShards + openings.fold(0, (sum, o) => sum + o.salvage);
}

/// One card out of a pack.
class PackDrop {
  const PackDrop(
    this.card, {
    required this.isNew,
    this.salvage = 0,
    this.inDeck = false,
  });

  final PlayCard card;

  /// False for a copy already owned, salvaged for [salvage] Shards.
  final bool isNew;
  final int salvage;

  /// A new card that went straight into the deck (it had room).
  final bool inDeck;
}

/// What a pack gave.
class PackOpening {
  const PackOpening(this.pack, this.drops);

  final CardPack pack;
  final List<PackDrop> drops;

  int get salvage => drops.fold(0, (sum, d) => sum + d.salvage);
}
