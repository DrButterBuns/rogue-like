import 'dart:math';

import 'balance.dart';
import 'cards.dart';
import 'companions.dart';
import 'deck.dart';
import 'enemies.dart';
import 'engines.dart';
import 'heroes.dart';
import 'meta.dart';
import 'shop.dart';
import 'skills.dart';
import 'surprise.dart';

/// What happened when the player tapped the monster.
class TapResult {
  const TapResult({
    required this.damage,
    required this.isCrit,
    required this.killed,
    this.isEcho = false,
    this.isBurst = false,
    this.gold = 0,
    this.shopOpened = false,
  });

  /// Damage dealt (0 if the tap was ignored because the run is over).
  final int damage;
  final bool isCrit;

  /// True if this tap killed the monster and the run moved to the next stage.
  final bool killed;

  /// True if this tap hit twice (Echo Strike).
  final bool isEcho;

  /// True if this tap was a Static Charge burst.
  final bool isBurst;

  /// Gold earned from the kill (0 if nothing died).
  final int gold;

  /// True if the kill opened the shop (the run is paused until it closes).
  final bool shopOpened;

  static const ignored = TapResult(damage: 0, isCrit: false, killed: false);
}

/// What playing a deck card did right away (see [Run.playCard]). Burns
/// and summons report later through [Run.takeCardHits].
class CardPlay {
  const CardPlay({
    required this.card,
    this.damage = 0,
    this.isCrit = false,
    this.healed = 0,
    this.goldGained = 0,
    this.killed = false,
    this.gold = 0,
    this.shopOpened = false,
    this.echoed = false,
    this.slot = -1,
  });

  final PlayCard card;

  /// True if the card played twice (card echo, Deck engine).
  final bool echoed;

  /// The hand slot it was played from (auto-played cards, for the screen).
  final int slot;

  /// Damage of all its hits together.
  final int damage;
  final bool isCrit;

  /// HP restored.
  final int healed;

  /// Gold the card itself paid (Gold cards).
  final int goldGained;
  final bool killed;

  /// Gold from the kill.
  final int gold;
  final bool shopOpened;
}

/// Damage from a burn or a summon, or a summon's heal, during a tick.
class CardHit {
  const CardHit({
    required this.source,
    this.damage = 0,
    this.healed = 0,
    this.isBurn = false,
    this.killed = false,
    this.gold = 0,
    this.shopOpened = false,
  });

  /// The card behind it.
  final PlayCard source;
  final int damage;
  final int healed;
  final bool isBurn;
  final bool killed;
  final int gold;
  final bool shopOpened;
}

/// One Coin Barrage throw (Hoard engine, 0.25.0).
class CoinThrow {
  const CoinThrow({
    required this.damage,
    required this.isCrit,
    this.killed = false,
    this.gold = 0,
    this.shopOpened = false,
  });

  final int damage;
  final bool isCrit;
  final bool killed;
  final int gold;
  final bool shopOpened;
}

/// The kinds of bubble (0.30.0): pop one for a short boost. Tapping the
/// monster does nothing; bubbles are the only thing worth a tap besides
/// cards and Ember Breath's weak spot.
enum BubbleKind {
  /// A big sure crit on the monster.
  burst('Burst'),

  /// A pile of Shard dust.
  treasure('Treasure'),

  /// Every timer of the hero runs twice as fast for a while: the card
  /// timer, auto attacks, companions and Coin Barrage.
  haste('Haste'),

  /// Heals a share of max HP (only shows up when the hero is hurt).
  heal('Heal'),

  /// More damage from everything for a while.
  power('Power');

  const BubbleKind(this.label);
  final String label;
}

/// A bubble on screen. [x] and [y] are -1..1 around the monster.
class Bubble {
  Bubble(this.kind, this.x, this.y, this.timeLeft) : seconds = timeLeft;
  final BubbleKind kind;
  final double x;
  final double y;

  /// Seconds it stays in all.
  final double seconds;
  double timeLeft;
}

/// What popping a bubble gave.
class BubbleResult {
  const BubbleResult({
    required this.kind,
    this.gold = 0,
    this.damage = 0,
    this.healed = 0,
    this.seconds = 0,
    this.killed = false,
    this.shopOpened = false,
  });
  final BubbleKind kind;
  final int gold;
  final int damage;
  final int healed;

  /// How long Haste or Power lasts.
  final double seconds;
  final bool killed;
  final bool shopOpened;
}

/// One companion fighting in the run's party (Pack engine, 0.25.0).
class PackMember {
  PackMember(this.companion, this.stats) : timer = stats.actionSeconds;

  final ActiveCompanion companion;
  CompanionStats stats;

  /// Seconds until it acts next.
  double timer;

  /// Damage it dealt this run.
  int damage = 0;
}

/// A buff running on the hero.
class ActiveBuff {
  ActiveBuff(this.card, this.def, this.seconds);

  final PlayCard card;
  final BuffDef def;

  /// Seconds left.
  double seconds;
}

/// A burn on the current monster.
class ActiveBurn {
  ActiveBurn(this.card, this.perTick, this.seconds);

  final PlayCard card;

  /// Damage every [DeckRules.burnTick].
  final int perTick;
  double seconds;
  double timer = DeckRules.burnTick;
}

/// A Trap card waiting for the monster's next attack (0.30.0).
class ActiveTrap {
  ActiveTrap(this.card, this.def, this.power);

  final PlayCard card;
  final TrapDef def;

  /// The card's power when it was played.
  final double power;
}

/// A summon fighting for a while.
class ActiveSummon {
  ActiveSummon(this.card, this.def, this.hit, this.heal)
    : seconds = def.seconds,
      timer = def.every;

  final PlayCard card;
  final SummonDef def;

  /// Damage and heal of one action, worked out when it was played.
  final double hit;
  final double heal;
  double seconds;
  double timer;
}

/// One of the hero's own attacks (every few seconds, on top of tapping).
class AutoAttack {
  const AutoAttack({
    required this.damage,
    required this.isCrit,
    required this.hits,
    this.killed = false,
    this.gold = 0,
    this.shopOpened = false,
  });

  /// Damage of all its hits together.
  final int damage;
  final bool isCrit;

  /// 2 with Twin Strikes.
  final int hits;
  final bool killed;
  final int gold;
  final bool shopOpened;
}

/// What the monster did to the hero during one [Run.tick]. Usually nothing.
class MonsterAttack {
  const MonsterAttack({
    this.hits = 0,
    this.damage = 0,
    this.blocked = 0,
    this.revived = false,
    this.counterDamage = 0,
    this.counterKilled = false,
    this.gold = 0,
    this.shopOpened = false,
  });

  /// Attacks that landed (blocked ones not counted).
  final int hits;

  /// HP lost.
  final int damage;

  /// Attacks stopped by a block (Buckler).
  final int blocked;

  /// True if a revive (Phoenix Feather) saved the hero during this tick.
  final bool revived;

  /// Damage a block struck back with (Spiked Buckler).
  final int counterDamage;

  /// The counter killed the monster (the run moved to the next stage).
  final bool counterKilled;

  /// Gold from a counter kill.
  final int gold;

  /// The counter kill opened the shop.
  final bool shopOpened;

  bool get happened => hits > 0 || blocked > 0;

  static const none = MonsterAttack();
}

/// One run of the game: stages in a row until the hero dies.
///
/// Plain Dart so the rules can be tested without a phone. The Flame game
/// calls [tap] when the monster is tapped and [tick] every frame.
///
/// At each rest stop (and every [Balance.shopEvery] stages, if set) the run
/// pauses at a [Shop]: taps and the
/// timer do nothing until [leaveShop]. Cards bought there last for this run.
class Run {
  Run({
    this.balance = Balance.standard,
    this.meta = MetaBonuses.none,
    ActiveCompanion? companion,
    Iterable<ActiveCompanion> companions = const [],
    this.autoPlayCards = false,
    this.finalStage,
    this.onlyEnemy,
    this.hero,
    this.autoAdvance = true,
    Iterable<PlayCard> deck = const [],
    Iterable<PlayCard> findableCards = const [],
    int firstStage = 1,
    bool draft = false,
    Random? random,
  }) : _random = random ?? Random(),
       _findableCards = [...findableCards] {
    final party = <ActiveCompanion>[];
    for (final c in [?companion, ...companions]) {
      if (party.any((p) => p.def == c.def)) continue;
      if (party.length >= companionSlots) break;
      party.add(c);
    }
    for (final c in party) {
      _party.add(PackMember(c, _statsFor(c)));
    }
    _autoTimer = autoAttackSeconds;
    _spotTimer = _nextSpotDelay();
    _hp = playerMaxHp;
    _firstStage = firstStage;
    _startStage(firstStage);
    _dealDeck(deck);
    // 0.27.0: the World-start pick, plus one pick for every boss already
    // behind a run that starts on a checkpoint (the restart draft).
    if (draft) {
      final behind = balance.bossesBefore(firstStage);
      _openPicks(
        balance.startPicks + behind,
        behind > 0 ? PickReason.draft : PickReason.worldStart,
      );
    }
  }

  /// The stage this run started on (after the checkpoint it began at).
  int get firstStage => _firstStage;
  int _firstStage = 1;

  /// The hero playing this run, or null (tests). The hero's stats and tree
  /// come in through [meta]; this only adds their hero card to the deck.
  final HeroDef? hero;

  /// Every stage uses this monster or boss (tests and tools). Null rolls
  /// them as normal.
  final EnemyDef? onlyEnemy;

  final Balance balance;

  /// The last stage of a challenge: killing its monster wins the run. Null
  /// for the endless run.
  final int? finalStage;

  /// True if the hero beat [finalStage] (challenges only).
  bool get won => _won;
  bool _won = false;

  /// Seconds spent fighting (shop time not counted).
  double get fightSeconds => _fightSeconds;
  double _fightSeconds = 0;

  /// Bonuses from the armor worn and the skill tree this run.
  final MetaBonuses meta;

  /// The companions fighting this run, lead first (Pack engine).
  final List<PackMember> _party = [];
  List<PackMember> get party => List.unmodifiable(_party);

  /// The lead companion fighting alongside the hero, or null.
  ActiveCompanion? get companion => _party.firstOrNull?.companion;

  /// What the lead companion does at its level (all zero without one).
  CompanionStats get companionStats =>
      _party.firstOrNull?.stats ?? const CompanionStats();

  /// Companions that can fight at once: 1, plus slots from skills
  /// (Pack engine), at most [EngineRules.maxCompanions].
  int get companionSlots =>
      min(EngineRules.maxCompanions, 1 + meta.skills.engine.companionSlots);

  CompanionStats _statsFor(ActiveCompanion c) => c.def.statsAt(
    c.level,
    bonusLevels: meta.skills.companionBonusLevels + engine.companionLevels,
    power: meta.skills.companionPower,
    speed: meta.skills.companionSpeed,
  );

  /// Crit chance, crit damage and gold from every companion in the party.
  double get _partyCrit => _party.fold(0.0, (s, m) => s + m.stats.critChance);
  double get _partyCritMult =>
      _party.fold(0.0, (s, m) => s + m.stats.critMultiplier);
  double get _partyGold => _party.fold(0.0, (s, m) => s + m.stats.goldBonus);
  double get _partyReduction =>
      _party.fold(0.0, (s, m) => s + m.stats.damageReduction);

  final Random _random;

  /// Engine stats from the skill tree, hero and upgrades.
  EngineBonus get engine => meta.skills.engine + _stats.engine;

  /// True: the run plays a ready card by itself ([autoPickCard]). The
  /// player can switch it on and off during the run.
  bool autoPlayCards;

  int _stage = 1;

  // The current monster and its trick (lib/logic/enemies.dart).
  EnemyDef _enemy = EnemyCatalog.pebbleGrub;
  int _armorLeft = 0;
  double _regenTimer = 0;
  bool _hasSplit = false;
  int _stolen = 0;
  BossSpecial? _special;
  double _specialTimer = 0;
  final List<EnemyEvent> _enemyEvents = [];

  /// The monster on this stage.
  EnemyDef get enemy => _enemy;

  /// Hits left before a Shell Beetle's shell cracks.
  int get armorLeft => _armorLeft;

  /// Gold a Pocket Rat is holding (given back when it dies).
  int get stolenGold => _stolen;

  /// True once a Twin Slime has split.
  bool get hasSplit => _hasSplit;

  /// The boss special in progress, or null.
  BossSpecial? get special => _special;

  /// Seconds until the boss's next special (bosses only).
  double get specialTimer => _specialTimer;

  /// What monsters and bosses did since the last call (heals, splits,
  /// thefts, specials), for the screen. Clears the list.
  List<EnemyEvent> takeEnemyEvents() {
    final out = [..._enemyEvents];
    _enemyEvents.clear();
    return out;
  }

  int _monsterMaxHp = 0;
  int _monsterHp = 0;
  int _kills = 0;
  int _taps = 0;
  int _autos = 0;
  int _totalDamage = 0;
  int _bossesKilled = 0;
  bool _isOver = false;
  int _hp = 0;
  double _attackTimer = 0;
  int _blocksLeft = 0;
  int _revivesUsed = 0;
  bool _firstHitPending = true;
  int _damageTaken = 0;
  int _healed = 0;
  int _dust = 0;
  int _dustEarned = 0;
  int _shopsVisited = 0;
  Shop? _shop;
  final List<CardDef> _basics = [];
  double _autoTimer = 0;
  int _autoDamage = 0;

  // Run-long boosts from surprise rounds.
  double _boonDamage = 0;
  double _boonMaxHp = 0;
  double _boonAutoSpeed = 0;
  int _bonusShards = 0;
  final List<SurpriseReward> _surprises = [];

  // Deck cards (0.22.0).
  double _cardWait = 0;
  final List<PlayCard?> _hand = [];
  final List<PlayCard> _drawPile = [];
  final List<ActiveBuff> _buffs = [];
  final List<ActiveBurn> _burns = [];
  final List<ActiveSummon> _summons = [];
  final List<CardHit> _cardHits = [];
  final List<PlayCard> _findableCards;
  final List<PlayCard> _cardsFound = [];
  double _frozen = 0;

  /// Freezes on the current monster so far: each one lasts half as long
  /// as the one before (0.23.0, so freeze cards can't lock a monster).
  int _freezes = 0;

  /// Crit gold (Midas Touch and friends) paid on the current monster.
  int _critGoldThisMonster = 0;
  int _shield = 0;
  double _shieldCounter = 0;

  /// Hits blocked in a row since the last one that landed (0.31.0 guard
  /// break, see [Balance.maxBlockStreak]).
  int _blockStreak = 0;
  double _bounty = 0;
  int _cardsPlayed = 0;

  // Card families (0.30.0).
  final List<double> _held = [];
  PlayCard? _lastPlayed;
  PlayCard? _lastPlayedBefore;
  final Set<DeckType> _typesThisMonster = {};
  double _prime = 0;
  DeckType? _primeType;
  double _vuln = 0;
  double _doomMark = 0;
  double _doomNext = 0;
  final List<ActiveTrap> _traps = [];
  bool _quickUsed = false;

  // ---- Lanes, Toss and Hold (0.32.0) ----

  double _burn = 0;
  double _burnTimer = DeckRules.burnTick;
  PlayCard? _burnSource;
  int _chill = 0;
  double _chillTimer = DeckRules.chillFadeSeconds;
  bool _wildfire = false;
  bool _chillDouble = false;
  bool _pact = false;
  double _tossWait = 0;
  int _freeCards = 0;
  int _echoes = 0;
  int _tapCharges = 0;
  double _tapChargePower = 0;
  final List<PlayCard> _runCards = [];
  final List<PlayCard> _removed = [];

  /// Burn stacks on the monster.
  double get burn => _burn;

  /// Chill stacks on the monster.
  int get chill => _chill;

  /// True if this monster's Burn moves on when it dies (Wildfire).
  bool get wildfire => _wildfire;

  /// True while summons stay and auto attacks stop (Ancient Treant).
  bool get pactActive => _pact;

  /// Cards that won't start the card timer.
  int get freeCards => _freeCards;

  /// Cards that will also play a copy (Echo Chamber).
  int get echoesLeft => _echoes;

  /// Taps left that deal extra damage (Thousand Fists).
  int get tapCharges => _tapCharges;

  /// Cards picked at Card Shops this World (in the deck until it ends).
  List<PlayCard> get runCards => List.unmodifiable(_runCards);

  /// Cards removed at Card Shops this World.
  List<PlayCard> get removedCards => List.unmodifiable(_removed);

  /// While-in-hand effects of the cards in hand.
  Iterable<HoldDef> get _holds sync* {
    for (final c in _hand) {
      if (c?.hold case final h?) yield h;
    }
  }

  bool get _burnNoFade => _holds.any((h) => h.burnNoFade);

  bool get _chillNoFade => _buffs.any((b) => b.def.chillNoFade);

  /// Extra share a frozen monster takes (Permafrost).
  double get _frozenVuln =>
      _frozen > 0 ? _buffs.fold(0.0, (m, b) => max(m, b.def.frozenVuln)) : 0;

  /// Hand slots right now (Bottomless Bag adds one while held).
  int get handSlots =>
      DeckRules.handSize + _holds.fold(0, (s, h) => s + h.extraHand);

  /// Share of Power each tap deals (Tap cards). 0 = taps do nothing.
  double get tapShare =>
      balance.tapShare +
      _buffs.fold(0.0, (s, b) => s + b.def.tapShare) +
      _holds.fold(0.0, (s, h) => s + h.tapShare);

  /// True if tapping the monster does anything now.
  bool get tapsDeal => tapShare > 0 || _tapCharges > 0;

  /// True if a card can be tossed now: once per card played, or once per
  /// card timer while none is (Juggler: any number).
  bool get canToss =>
      !_isOver &&
      !_idle &&
      (_tossWait <= 0 || _buffs.any((b) => b.def.tossTwice));

  /// Seconds the card in each hand slot has waited there (Charge cards).
  List<double> get heldSeconds => List.unmodifiable(_held);

  /// Power the card in hand slot [i] would play at from Charge (1 = none).
  double chargeOf(int i) {
    if (i < 0 || i >= _hand.length) return 1;
    final c = _hand[i];
    if (c == null || c.chargeRate <= 0) return 1;
    return 1 + c.chargeRate * min(_held[i], c.chargeMaxSeconds);
  }

  /// The card played last this run (Combo and Encore read it).
  PlayCard? get lastPlayed => _lastPlayed;

  /// Card types played on the current monster (Grand Finale).
  Set<DeckType> get typesThisMonster => Set.unmodifiable(_typesThisMonster);

  /// The next card (of [primeType], or any) gets this much more power.
  double get prime => _prime;
  DeckType? get primeType => _primeType;

  /// The current monster takes this much more damage (Hunter's Mark).
  double get markBonus => _vuln;

  /// True if the current monster carries a Death Mark.
  bool get doomed => _doomMark > 0;

  /// Traps waiting for the monster's next attack.
  List<ActiveTrap> get traps => List.unmodifiable(_traps);

  /// True if a Quick card played now won't start the card timer.
  bool get quickReady => !_quickUsed;

  /// Shuffles [deck] (and the hero's card) into the draw pile and deals the
  /// first hand. The hero's own card always starts in hand.
  void _dealDeck(Iterable<PlayCard> deck) {
    final cards = [...deck]..shuffle(_random);
    // The hero's own card is always in the deck, and starts in hand.
    final own = hero?.signature;
    if (own != null) {
      cards.remove(own);
      cards.insert(0, own);
    }
    _drawPile.addAll(cards);
    for (var i = 0; i < DeckRules.handSize; i++) {
      _hand.add(_drawPile.isEmpty ? null : _drawPile.removeAt(0));
      _held.add(0);
    }
  }

  /// The cards in hand, left to right (null = empty slot, when the deck
  /// has fewer cards than the hand holds).
  List<PlayCard?> get hand => List.unmodifiable(_hand);

  /// The draw pile, top first. Played cards go to the bottom.
  List<PlayCard> get drawPile => List.unmodifiable(_drawPile);

  /// The card drawn next, or null.
  PlayCard? get nextCard => _drawPile.firstOrNull;

  /// Every card in this run's deck (hand and pile).
  List<PlayCard> get deck => [..._hand.nonNulls, ..._drawPile];

  /// Card types in the deck (the shop favours upgrades for these).
  Set<DeckType> get deckTypes => {for (final c in deck) c.type};

  /// Seconds until the next card can be played (0 = ready).
  double get cardWait => _cardWait;

  /// True when a card can be played now (the card timer has run out).
  bool get cardReady => _cardWait <= 0;

  /// 0..1, how far the card timer has run (1 = ready).
  double get cardReadyProgress =>
      1 - (_cardWait / cardCooldown).clamp(0.0, 1.0);

  /// Seconds between cards: [DeckRules.playCooldown], shorter with card
  /// speed (Deck engine), never under [EngineRules.minCardSeconds].
  double get cardCooldown {
    var base = DeckRules.playCooldown;
    // The Hourglass (held) and Overclock set a shorter timer (0.32.0).
    for (final h in _holds) {
      if (h.cooldown > 0) base = min(base, h.cooldown);
    }
    for (final b in _buffs) {
      if (b.def.cooldown > 0) base = min(base, b.def.cooldown);
    }
    return max(
      EngineRules.minCardSeconds,
      base / (1 + engine.cardSpeed.clamp(0.0, EngineRules.maxCardSpeed)),
    );
  }

  /// Chance a played card plays again for free (Deck engine).
  double get cardEcho => engine.cardEcho.clamp(0.0, EngineRules.maxCardEcho);

  /// True if the card in hand slot [i] can be played now.
  bool canPlay(int i) {
    if (i < 0 || i >= _hand.length || _isOver || _idle) return false;
    final c = _hand[i];
    return c != null && _cardWait <= 0;
  }

  /// Extra power of every card type (skills and upgrades).
  double get allCardPower => meta.skills.allCardPower + _stats.allCardPower;

  /// Extra power of [t] cards from upgrades and skills (0.15 = +15%).
  double powerOf(DeckType t) => _stats.powerOf(t) + meta.skills.allCardPower;

  /// Cards played this run.
  int get cardsPlayed => _cardsPlayed;

  /// Cards a boss dropped this run (add them to the collection).
  List<PlayCard> get cardsFound => List.unmodifiable(_cardsFound);

  /// Buffs running now.
  List<ActiveBuff> get buffs => List.unmodifiable(_buffs);

  /// Burns on the monster now.
  List<ActiveBurn> get burns => List.unmodifiable(_burns);

  /// Summons fighting now.
  List<ActiveSummon> get summons => List.unmodifiable(_summons);

  /// Seconds the monster stays frozen.
  double get frozenSeconds => _frozen;
  bool get isFrozen => _frozen > 0;

  /// True when the next hit can be blocked (fewer than
  /// [Balance.maxBlockStreak] blocks in a row).
  bool get canBlock => _blockStreak < balance.maxBlockStreak;

  /// Blocked hits in a row so far.
  int get blockStreak => _blockStreak;

  /// Hits the hero's shield will still block (Guard cards).
  int get shieldLeft => _shield;

  /// True while a buff makes the hero take no damage (Immortal).
  bool get invulnerable => _buffs.any((b) => b.def.invulnerable);

  /// Tap and auto attack damage multiplier from buffs (Frenzy).
  /// Only the strongest one counts (0.24.0): with a card every 3 seconds,
  /// stacked multipliers ran away.
  /// A Power bubble multiplies on top (0.30.0).
  double get buffDamageMult =>
      _buffs.fold(1.0, (m, b) => max(m, b.def.damageMult)) *
      (_bubblePower > 0 ? BubbleRules.powerMult : 1);

  /// Auto attack speed multiplier from buffs (Haste).
  /// Only the strongest one counts (0.24.0).
  double get buffAutoSpeedMult =>
      _buffs.fold(1.0, (m, b) => max(m, b.def.autoSpeedMult));

  /// The current monster pays this much more gold (Bounty Mark).
  double get bounty => _bounty;

  CardStats _stats = CardStats.none;
  int _streak = 0;

  int get stage => _stage;

  /// Damage the companions dealt this run.
  int get companionDamage => _party.fold(0, (s, m) => s + m.damage);

  /// Seconds until the lead companion acts next (attack or heal).
  double get companionTimer => _party.firstOrNull?.timer ?? 0;

  /// Damage of one attack by the lead companion.
  int get companionHitDamage => _hitOf(companionStats);
  int _hitOf(CompanionStats s) =>
      max(1, (power * s.attackShare * (isBoss ? 1 + s.bossDamage : 1)).round());

  /// HP restored by one heal of the lead companion.
  int get companionHealAmount => _healOf(companionStats);
  int _healOf(CompanionStats s) => max(1, (playerMaxHp * s.healShare).round());
  int get monsterMaxHp => _monsterMaxHp;
  int get monsterHp => _monsterHp;
  int get kills => _kills;
  int get taps => _taps;
  int get totalDamage => _totalDamage;
  int get bossesKilled => _bossesKilled;
  bool get isOver => _isOver;

  /// Ends the run now, as a loss (the player gave up from the pause menu).
  void giveUp() {
    _isOver = true;
  }

  /// The hero's HP right now.
  int get hp => _hp;

  /// The hero's max HP. Card and surprise bonuses add together; armor and
  /// skill tree bonuses multiply the result, so every permanent upgrade
  /// counts in full whatever the run's cards are (0.13.0).
  int get playerMaxHp => max(
    1,
    ((balance.playerBaseHp * max(0.2, 1 + _stats.maxHpScale + _boonMaxHp) +
                _stats.bonusMaxHp) *
            (1 + meta.maxHpBonus))
        .round(),
  );

  /// Seconds until the monster attacks next.
  double get attackTimer => _attackTimer;

  /// Seconds between the current monster's attacks, slowed by cards and
  /// armor (together capped at [Balance.maxAttackSlow]).
  double get attackSeconds =>
      balance.attackSecondsForStage(_stage) *
      _enemy.attackScale *
      (1 + attackSlow) *
      (1 + DeckRules.chillSlow * _chill);

  /// How much slower monsters attack, after the cap (0.2 = 20%).
  double get attackSlow =>
      min(balance.maxAttackSlow, _stats.attackSlow + meta.attackSlow);

  /// Blocks left this stage (Buckler).
  int get blocksLeft => _blocksLeft;

  /// Revives left this run (Phoenix Feather).
  int get revivesLeft => max(0, meta.revives + _stats.revives - _revivesUsed);

  int get damageTaken => _damageTaken;

  /// HP restored this run (kills, shops, cards).
  int get healed => _healed;

  /// True while Last Stand is cutting damage (skill tree, low HP).
  bool get lastStandActive =>
      meta.skills.lastStandReduction > 0 &&
      _hp < playerMaxHp * SkillBonuses.lastStandBelow;

  /// Share of incoming damage removed by cards and Last Stand (0.15 = 15%).
  double get damageReduction => min(
    balance.maxDamageReduction,
    _stats.damageReduction +
        meta.damageReduction +
        _partyReduction +
        (lastStandActive ? meta.skills.lastStandReduction : 0),
  );

  /// Damage one hit from the current monster deals, after card effects.
  int get monsterDamage => max(
    1,
    (balance.monsterDamageForStage(_stage) *
            _enemy.damageScale *
            enrage *
            (1 + _stats.damageTakenBonus) *
            (1 - damageReduction))
        .round(),
  );
  bool get isBoss => balance.isBossStage(_stage);

  /// True on an Elite boss: the one ending a World (100, 200...), with
  /// [Balance.eliteHpMultiplier] more HP.
  bool get isElite => isEliteStage(_stage);
  bool isEliteStage(int stage) => balance.isWorldBoss(stage);

  /// Rest stops passed this run (no monster: a heal and a surprise).
  int get restStops => _restStops;
  int _restStops = 0;

  /// Shard dust banked this run (0.27.0: what gold used to be). Every
  /// [Balance.dustPerShard] dust pays 1 Shard when an endless run ends.
  int get dust => _dust;

  /// All dust picked up this run, stolen or not.
  int get dustEarned => _dustEarned;

  /// Shards the banked dust is worth right now (before bonuses).
  int get dustShards => _dust ~/ Balance.dustPerShard;

  /// Upgrades picked (or found) this run, in order. Cleared when a new
  /// World starts.
  List<CardDef> get upgrades => List.unmodifiable(_basics);

  /// The share of max HP healed at every rest stop (Pilgrim's Map,
  /// Campfire).
  double get restHeal => _stats.restHeal + meta.skills.restHeal;

  /// Dust found at every rest stop.
  int get restGold => _stats.restGold + meta.skills.restGold;

  /// Surprise rewards per rest stop (Treasure Sense, Pilgrimage).
  int get surprisesPerRest => 1 + meta.skills.extraSurprises;

  /// Surprise rewards this run, in order.
  List<SurpriseReward> get surprises => List.unmodifiable(_surprises);

  /// Extra Shards paid when this run ends (Shard Cache).
  int get bonusShards => _bonusShards + cardShards;

  /// Shards this run pays when it ends, before the skill tree bonus: the
  /// banked dust (with Shard Dust upgrades) plus Shard cards. Challenge
  /// runs pay no run Shards (0.23.0).
  int get cardShards {
    if (finalStage != null) return 0;
    return _playedShards + (dustShards * (1 + _stats.runShardBonus)).floor();
  }

  int _playedShards = 0;

  /// How much faster the hero auto attacks, after the cap (0.2 = 20%).
  double get autoAttackSpeed => min(
    balance.maxAutoAttackSpeed,
    _stats.autoAttackSpeed +
        meta.autoAttackSpeed +
        _boonAutoSpeed +
        momentumSpeed,
  );

  /// Blades engine: auto attacks on the current monster so far (Momentum
  /// stacks, at most [EngineRules.momentumStacks]).
  int get momentumStacks => _momentum;
  int _momentum = 0;

  /// Extra auto attack speed from Momentum right now.
  double get momentumSpeed =>
      engine.momentum * min(_momentum, EngineRules.momentumStacks);

  /// Seconds between the hero's auto attacks.
  double get autoAttackSeconds =>
      balance.autoAttackSeconds / (1 + autoAttackSpeed) / buffAutoSpeedMult;

  /// Seconds until the next auto attack.
  double get autoAttackTimer => _autoTimer;

  /// Hits per auto attack (2 with Twin Strikes).
  int get autoAttackHits =>
      1 + _stats.autoAttackHits + meta.skills.autoAttackHits;

  /// One auto attack hit as a multiple of Power.
  double get autoAttackPower =>
      balance.autoAttackDamage *
      (1 + _stats.autoDamageBonus + meta.skills.autoDamageBonus);

  /// Extra damage on the first hit on every monster (First Strike,
  /// Opening Blow, Warlord). 2.0 = triple.
  double get firstHitBonus => _stats.firstHitBonus + meta.skills.firstHitBonus;

  /// True until the current monster has been hit once.
  bool get firstHitPending => _firstHitPending;

  /// Damage the auto attack dealt this run.
  int get autoDamage => _autoDamage;

  /// Kills in a row without taking a hit (Momentum).
  int get streak => _streak;

  /// Extra tap damage from combo cards right now (Momentum, Hoarder's
  /// Blade, Collector's Charm). Adds to the other damage bonuses.
  double get comboDamageBonus =>
      _stats.momentumPerKill * min(_streak, CardStats.maxMomentumStacks) +
      _stats.damagePerTenGold * min(_dust ~/ 10, CardStats.maxHoardSteps) +
      _stats.damagePerCardKind * _stats.cardKinds +
      _stats.damagePerBoss * _bossesKilled +
      (bloodlustActive ? _stats.lowHpDamage + meta.skills.lowHpDamage : 0);

  /// True while Bloodlust (card) or Bloodied (skill) adds damage (under
  /// half HP).
  bool get bloodlustActive =>
      _stats.lowHpDamage + meta.skills.lowHpDamage > 0 &&
      _hp < playerMaxHp * CardStats.lowHpBelow;

  /// The combined effect of [cards].
  CardStats get stats => _stats;

  /// The open pick, or null while fighting (still called the shop).
  Shop? get shop => _shop;
  bool get inShop => _shop != null;

  /// True: a kill moves straight on to the next monster (tests, the
  /// simulator). False (the real game, 0.23.0): the run waits on a
  /// cleared stage until [nextStage], so the player can take a breath and
  /// stray taps can't land in the shop.
  final bool autoAdvance;

  /// True while the run waits on a cleared stage for [nextStage].
  bool get awaitingNext => _cleared && !_autoNext;
  bool _cleared = false;

  /// True for a moment after a kill that needs no Next stage button
  /// (0.31.0): [tick] starts the next monster after
  /// [Balance.autoNextSeconds].
  bool get autoNextPending => _cleared && _autoNext;
  bool _autoNext = false;
  double _autoNextIn = 0;
  bool _autoAdvanced = false;

  /// True once after [tick] moved on to the next monster by itself (the
  /// game shows it).
  bool takeAutoAdvanced() {
    final out = _autoAdvanced;
    _autoAdvanced = false;
    return out;
  }

  /// True if clearing [cleared] stops on the Next stage button (0.31.0):
  /// after a boss (its pick follows), before a boss, and before a rest
  /// stop. Other kills move straight on to the next monster.
  bool needsNextButton(int cleared) =>
      balance.isBossStage(cleared) ||
      balance.isBossStage(cleared + 1) ||
      balance.isSurpriseStage(cleared + 1);

  /// What [nextStage] will lead to: an upgrade pick (after a boss), or
  /// just the next monster.
  bool get nextOpensShop =>
      _cleared &&
      (balance.isBossStage(_stage) ||
          (balance.restShop && balance.isSurpriseStage(_stage + 1)));

  /// True if [nextStage] walks through a rest stop.
  bool get nextIsRestStop => _cleared && balance.isSurpriseStage(_stage + 1);

  /// True if [nextStage] heals the hero after a boss.
  bool get nextHealsAfterBoss =>
      _cleared && balance.isBossStage(_stage) && balance.bossHealFraction > 0;

  /// True if the stage just cleared ended a World (upgrades reset next).
  bool get clearedWorld => _cleared && balance.isWorldBoss(_stage);

  /// Shop open or stage cleared: nothing fights.
  bool get _idle => _shop != null || _cleared;

  /// Moves on from a cleared stage (the "Next stage" button). True if the
  /// shop opened. Does nothing unless [awaitingNext].
  bool nextStage() {
    if (!_cleared || _isOver) return false;
    _cleared = false;
    _autoNext = false;
    _autoTimer = autoAttackSeconds;
    return _advance();
  }

  double get critChance => min(
    1.0,
    balance.critChance +
        _stats.critChanceBonus +
        meta.critChanceBonus +
        _partyCrit,
  );
  double get critMultiplier =>
      balance.critMultiplier +
      _stats.critMultiplierBonus +
      meta.critMultiplierBonus +
      _partyCritMult;

  /// The hero's Power: every hit is a multiple of it (0.25.0; it was tap
  /// damage before). Card, combo and surprise bonuses add together; armor
  /// and skill tree bonuses multiply the result, so every permanent
  /// upgrade counts in full (0.13.0).
  double get power {
    var dmg =
        balance.baseTapDamage *
        (1 + _stats.damageBonus + comboDamageBonus + _boonDamage) *
        (1 + meta.damageBonus) *
        (1 + rageBonus);
    if (isBoss) dmg *= 1 + _stats.bossDamageBonus + meta.bossDamageBonus;
    if (executeActive) dmg *= 1 + executeBonus;
    return dmg * buffDamageMult;
  }

  /// Average damage of one [tap]: a share of Power ([Balance.tapShare],
  /// 0 since 0.30.0, when tapping the monster stopped doing damage).
  double get tapDamage =>
      power * (tapShare + (_tapCharges > 0 ? _tapChargePower : 0));

  /// Berserker's Rage: hits taken from the current monster.
  int get rageStacks => _rage;
  int _rage = 0;

  /// Extra Power from Rage right now (0.2 = +20%).
  double get rageBonus => engine.rage * min(_rage, EngineRules.rageStacks);

  // ---- Damage split and DPS (0.25.0) ----

  int _tapDealt = 0;
  int _barrageDamage = 0;
  int _cardDamage = 0;

  /// Damage dealt this run by taps (weak spots and power orbs too).
  int get tapDamageDealt => _tapDealt;

  /// Damage dealt this run by Coin Barrage.
  int get barrageDamage => _barrageDamage;

  /// Damage dealt this run by deck cards (hits, burns, summons).
  int get cardDamage => _cardDamage;

  /// Where this run's damage came from, biggest first (shares 0..1).
  List<({String label, double share})> get damageSplit {
    final total = max(1, _totalDamage);
    final parts = [
      (label: 'Bubbles', amount: _tapDealt),
      (label: 'Blades', amount: _autoDamage),
      (label: 'Pack', amount: companionDamage),
      (label: 'Hoard', amount: _barrageDamage),
      (label: 'Deck', amount: _cardDamage),
    ];
    final other = _totalDamage - parts.fold(0, (s, p) => s + p.amount);
    return [
      for (final p in parts)
        if (p.amount > 0) (label: p.label, share: p.amount / total),
      if (other > total * 0.01) (label: 'Other', share: other / total),
    ]..sort((a, b) => b.share.compareTo(a.share));
  }

  static const _dpsBucket = 0.5;
  static const _dpsBuckets = 10;
  final List<int> _dpsHistory = [];
  int _dpsNow = 0;
  double _dpsClock = 0;

  /// Damage per second over the last few seconds of fighting.
  double get dps {
    if (_dpsHistory.isEmpty) return _dpsNow / _dpsBucket;
    final sum = _dpsHistory.fold(0, (s, d) => s + d);
    return sum / (_dpsHistory.length * _dpsBucket);
  }

  void _tickDps(double dt) {
    _dpsClock += dt;
    while (_dpsClock >= _dpsBucket) {
      _dpsClock -= _dpsBucket;
      _dpsHistory.add(_dpsNow);
      _dpsNow = 0;
      if (_dpsHistory.length > _dpsBuckets) _dpsHistory.removeAt(0);
    }
  }

  /// Extra damage against a monster low on HP (Executioner skill,
  /// Executioner's Axe card).
  double get executeBonus => meta.skills.executeBonus + _stats.executeBonus;

  /// True while Executioner adds damage (monster low on HP).
  bool get executeActive =>
      executeBonus > 0 &&
      _monsterHp < _monsterMaxHp * SkillBonuses.executeBelow;

  /// Damage carried into the next monster by Overkill this run.
  int get overkillDamage => _overkillDamage;
  int _overkillDamage = 0;

  /// The highest stage the player cleared (0 if they never killed a monster).
  int get stagesCleared => _stage - 1;

  /// Seconds spent fighting the current monster.
  double get monsterSeconds => _monsterSeconds;
  double _monsterSeconds = 0;

  /// How much harder the current monster hits for lasting too long
  /// (1 = not enraged). See [Balance.enrageAfterSeconds].
  double get enrage => balance.enrageFor(_monsterSeconds);

  /// True once the current monster has lasted long enough to enrage.
  bool get isEnraged => enrage > 1;

  void _startStage(int stage) {
    _stage = stage;
    _monsterSeconds = 0;
    _enemy = _pickEnemy(stage);
    _monsterMaxHp = max(
      1,
      (balance.monsterHpForStage(stage) *
              _enemy.hpScale *
              (isEliteStage(stage) ? Balance.eliteHpMultiplier : 1))
          .round(),
    );
    _monsterHp = _monsterMaxHp;
    _typesThisMonster.clear();
    _vuln = 0;
    _doomMark = 0;
    if (_doomNext > 0) {
      final share = _doomNext * (isBoss ? DeckRules.doomOnBoss : 1);
      _monsterHp = max(1, (_monsterMaxHp * (1 - share)).round());
      _doomNext = 0;
    }
    _armorLeft = _enemy.trait == EnemyTrait.armored ? EnemyTuning.armorHits : 0;
    _regenTimer = EnemyTuning.regenSeconds;
    _hasSplit = false;
    _stolen = 0;
    _special = null;
    _specialTimer = EnemyTuning.firstSpecialSeconds;
    _attackTimer = attackSeconds;
    _blocksLeft = blocksPerStage;
    _firstHitPending = true;
    _frozen = 0;
    _freezes = 0;
    _critGoldThisMonster = 0;
    _bounty = 0;
    _burns.clear();
    // Wildfire: the Burn moves on to the next monster.
    _burn = _wildfire ? _burn : 0;
    _wildfire = false;
    _burnTimer = DeckRules.burnTick;
    _chill = 0;
    _chillTimer = DeckRules.chillFadeSeconds;
    _chillDouble = false;
    if (_pact) {
      _pact = false;
      _summons.clear();
    }
    _momentum = 0;
    _rage = 0;
    _spot = null;
  }

  /// Blocks at the start of every stage (Buckler, Iron Guard). They don't
  /// stack past [Balance.maxBlocksPerStage].
  int get blocksPerStage => min(
    balance.maxBlocksPerStage,
    _stats.blocksPerStage + meta.skills.blocksPerStage,
  );

  void _heal(int amount) {
    final gained = min(amount, playerMaxHp - _hp);
    if (gained <= 0) return;
    _hp += gained;
    _healed += gained;
  }

  /// Rolls the damage for one tap.
  ({int damage, bool isCrit}) rollDamage({bool forceCrit = false}) =>
      _roll(tapDamage, forceCrit: forceCrit);

  /// Rolls one hit of [base] average damage (spread and crits).
  ({int damage, bool isCrit}) _roll(double base, {bool forceCrit = false}) {
    final spread = balance.damageSpread;
    final roll = 1 - spread + _random.nextDouble() * 2 * spread;
    final isCrit = _random.nextDouble() < critChance || forceCrit;
    var damage = base * roll;
    if (isCrit) damage *= critMultiplier;
    return (damage: max(1, damage.round()), isCrit: isCrit);
  }

  /// The player tapped the monster.
  TapResult tap() {
    if (_isOver || _idle) return TapResult.ignored;
    _taps++;
    _healPerHit();
    var roll = rollDamage();
    if (_tapCharges > 0) _tapCharges--;
    _tapRules();
    if (_isOver || _idle) return TapResult.ignored;
    final echo = _stats.echoEvery > 0 && _taps % _stats.echoEvery == 0;
    if (echo) {
      final second = rollDamage(forceCrit: _stats.echoAlwaysCrits);
      roll = (
        damage: roll.damage + second.damage,
        isCrit: roll.isCrit || second.isCrit,
      );
    }
    final burst = _stats.burstEvery > 0 && _taps % _stats.burstEvery == 0;
    if (burst) {
      roll = (
        damage: (roll.damage * _stats.burstMultiplier).round(),
        isCrit: roll.isCrit,
      );
    }
    if (_firstHitPending) {
      _firstHitPending = false;
      roll = (
        damage: (roll.damage * (1 + firstHitBonus)).round(),
        isCrit: roll.isCrit,
      );
    }
    if (roll.isCrit) _onCrit();
    final hit = _hitMonster(roll.damage);
    _tapDealt += hit.dealt;
    roll = (damage: hit.landed, isCrit: roll.isCrit);
    final dealt = hit.dealt;
    _onTapSpecial();
    if (_isOver) {
      return TapResult(damage: roll.damage, isCrit: roll.isCrit, killed: false);
    }
    if (_monsterHp > 0 || _trySplit()) {
      if (roll.isCrit && _stats.critCallsCompanion) _companionAct(lead: true);
      return TapResult(
        damage: roll.damage,
        isCrit: roll.isCrit,
        killed: false,
        isEcho: echo,
        isBurst: burst,
      );
    }
    final overflow = roll.damage - dealt;
    final kill = _killMonster();
    if (meta.skills.overkill && overflow > 0 && !_isOver) {
      // Never kills the next monster outright, so one tap is one kill.
      final carried = min(overflow, _monsterHp - 1);
      _monsterHp -= carried;
      _totalDamage += carried;
      _overkillDamage += carried;
    }
    return TapResult(
      damage: roll.damage,
      isCrit: roll.isCrit,
      killed: true,
      isEcho: echo,
      isBurst: burst,
      gold: kill.gold,
      shopOpened: kill.shopOpened,
    );
  }

  /// Rhythm and Flurry of Fists count taps (0.32.0).
  void _tapRules() {
    for (final b in [..._buffs]) {
      final every = b.def.tapCooldownEvery;
      if (every > 0 && _taps % every == 0) {
        _cardWait = max(0, _cardWait - 1);
      }
      final recast = b.def.tapRecastEvery;
      final last = _lastPlayed;
      if (recast > 0 &&
          _taps % recast == 0 &&
          last != null &&
          last.tapCharges == 0 &&
          last.buff?.tapRecastEvery == 0) {
        _autoPlays.add(_resolveCard(last, -1, boost: b.def.tapRecastPower));
        if (_isOver || _idle) return;
      }
    }
  }

  /// Card effects of any critical hit (tap or auto attack).
  void _onCrit() {
    if (_stats.critHeal > 0) {
      _heal(max(1, (playerMaxHp * _stats.critHeal).round()));
    }
    if (_stats.critGold > 0 &&
        _critGoldThisMonster < Balance.maxCritGoldPerMonster) {
      final gold = min(
        _stats.critGold,
        Balance.maxCritGoldPerMonster - _critGoldThisMonster,
      );
      _critGoldThisMonster += gold;
      _dust += gold;
      _dustEarned += gold;
    }
  }

  /// The monster just died: pay gold, move on to
  /// the next stage and maybe open the shop.
  ({int gold, bool shopOpened}) _killMonster() {
    _kills++;
    _doomNext = _doomMark;
    _traps.clear();
    _streak++;
    if (_stolen > 0) {
      _dust += _stolen;
      _enemyEvents.add(
        EnemyEvent(
          EnemyEventKind.refund,
          '+${_shardText(_stolen)} Shards back!',
          amount: _stolen,
        ),
      );
      _stolen = 0;
    }
    _special = null;
    if (isBoss) {
      _bossesKilled++;
      _bossStages.add(_stage);
      _rollCardFind();
    }
    final cleared = _stage;
    var gold = (goldForKill(cleared) * (1 + _bounty)).round();
    final every = _stats.doubleGoldEvery;
    if (every > 0 && _kills % every == 0) gold *= 2;
    _dust += gold;
    _dustEarned += gold;
    final healOnKill = _stats.healOnKill + meta.healOnKill;
    if (healOnKill > 0) {
      _heal((playerMaxHp * healOnKill).round());
    }
    // The challenge's last monster: the run is won and stops here.
    if (finalStage case final last? when cleared >= last) {
      _won = true;
      _isOver = true;
      return (gold: gold, shopOpened: false);
    }
    if (!autoAdvance) {
      _cleared = true;
      _autoNext = !needsNextButton(_stage);
      _autoNextIn = balance.autoNextSeconds;
      return (gold: gold, shopOpened: false);
    }
    return (gold: gold, shopOpened: _advance());
  }

  /// Starts the stage after the one just cleared, walking through a rest
  /// stop, and opens an upgrade pick after a boss. True if a pick opened.
  bool _advance() {
    final cleared = _stage;
    // A rest stop has no monster: walk straight through it to the stage
    // after, collecting its surprise and its heal.
    final restStage = cleared + 1;
    final isRest = balance.isSurpriseStage(restStage);
    _startStage(isRest ? restStage + 1 : restStage);
    if (isRest) {
      _lastRest = _restAt(restStage);
      // A Card Shop at every rest stop (0.32.0).
      if (balance.restShop) _openPicks(1, PickReason.rest);
    }
    if (!balance.isBossStage(cleared)) return _shop != null;
    _heal((playerMaxHp * balance.bossHealFraction).round());
    // A new World: the upgrades and run cards reset, then its start pick
    // (0.27.0).
    if (balance.isWorldBoss(cleared)) {
      _basics.clear();
      _resetRunCards();
      _restat();
      _hp = min(_hp, playerMaxHp);
      _worldsCleared++;
      _openPicks(balance.startPicks, PickReason.worldStart);
    } else {
      _openPicks(1, PickReason.boss);
    }
    return _shop != null;
  }

  final List<int> _bossStages = [];
  int _bossesTaken = 0;

  /// Boss stages beaten this run, in order (checkpoints in Endless).
  List<int> get bossStagesBeaten => List.unmodifiable(_bossStages);

  /// Boss stages beaten since the last call (the game saves each one as a
  /// checkpoint right away).
  List<int> takeBossesBeaten() {
    final out = _bossStages.sublist(_bossesTaken);
    _bossesTaken = _bossStages.length;
    return out;
  }

  /// Worlds cleared this run.
  int get worldsCleared => _worldsCleared;
  int _worldsCleared = 0;

  RestStop? _lastRest;

  /// The rest stop the hero just walked through, once (for the screen).
  RestStop? takeRestStop() {
    final r = _lastRest;
    _lastRest = null;
    return r;
  }

  int _picksLeft = 0;
  int _picksTotal = 0;
  PickReason _pickReason = PickReason.boss;

  /// Picks still owed after the open one (a draft has several).
  int get picksLeft => _picksLeft;

  /// Opens [count] upgrade picks in a row.
  void _openPicks(int count, PickReason reason) {
    if (count <= 0) return;
    _picksLeft = count;
    _picksTotal = count;
    _pickReason = reason;
    _nextPick();
  }

  void _nextPick() {
    _shopsVisited++;
    _shop = Shop(
      number: _shopsVisited,
      balance: balance,
      random: _random,
      reason: _pickReason,
      pickNumber: _picksTotal - _picksLeft + 1,
      picksTotal: _picksTotal,
      deck: deck,
      extraOffers: meta.skills.extraShopOffers + meta.skills.extraBasicOffers,
    );
  }

  /// Done with the open pick: opens the next one if more are owed, else
  /// the fight goes on.
  void _pickDone() {
    _picksLeft--;
    if (_picksLeft > 0) {
      _nextPick();
    } else {
      leaveShop();
    }
  }

  /// Adds [card] to this run's deck until the World ends (0.32.0). It is
  /// shuffled into the draw pile, or fills an empty hand slot.
  void addRunCard(PlayCard card) {
    _runCards.add(card);
    final empty = _hand.indexOf(null);
    if (empty >= 0) {
      _hand[empty] = card;
      _held[empty] = 0;
    } else {
      _drawPile.insert(_random.nextInt(_drawPile.length + 1), card);
    }
    _fitHand();
  }

  /// Takes [card] out of this run's deck until the World ends. The hero's
  /// own card can't be removed. False if it isn't in the deck.
  bool removeRunCard(PlayCard card) {
    if (card == hero?.signature || card.isHeroCard) return false;
    final slot = _hand.indexOf(card);
    if (slot >= 0) {
      _hand[slot] = _draw();
      _held[slot] = 0;
    } else if (!_drawPile.remove(card)) {
      return false;
    }
    if (!_runCards.remove(card)) _removed.add(card);
    _fitHand();
    return true;
  }

  /// A new World: picked cards leave and removed cards come back.
  void _resetRunCards() {
    for (final c in [..._runCards]) {
      final slot = _hand.indexOf(c);
      if (slot >= 0) {
        _hand[slot] = null;
      } else {
        _drawPile.remove(c);
      }
    }
    _runCards.clear();
    _drawPile.addAll(_removed);
    _removed.clear();
    for (var i = 0; i < _hand.length; i++) {
      if (_hand[i] == null && _drawPile.isNotEmpty) {
        _hand[i] = _drawPile.removeAt(0);
        _held[i] = 0;
      }
    }
    _fitHand();
  }

  /// The hero walks through the rest stop on [stage]: surprise rewards,
  /// rest-stop healing and gold.
  RestStop _restAt(int stage) {
    _restStops++;
    final rewards = [
      for (var i = 0; i < surprisesPerRest; i++) _rollSurprise(),
    ];
    final before = _hp;
    _heal((playerMaxHp * (balance.shopHealFraction + restHeal)).round());
    final gold = restGold;
    _dust += gold;
    _dustEarned += gold;
    return RestStop(
      stage: stage,
      rewards: rewards,
      healed: _hp - before,
      gold: gold,
    );
  }

  /// Picks and applies a random surprise reward (every one is good).
  SurpriseReward _rollSurprise() {
    var kind = Surprise.values[_random.nextInt(Surprise.values.length)];
    // Challenge runs pay no run Shards: no Shard Cache there (0.23.0).
    // Rest stops with a Card Shop give no stat upgrades (0.32.0).
    bool skip(Surprise k) =>
        (finalStage != null && k == Surprise.shardCache) ||
        (balance.restShop && (k == Surprise.smith || k == Surprise.tinker));
    while (skip(kind)) {
      kind = Surprise.values[_random.nextInt(Surprise.values.length)];
    }
    final SurpriseReward reward;
    switch (kind) {
      case Surprise.treasure:
        _dust += SurpriseTuning.treasureGold;
        _dustEarned += SurpriseTuning.treasureGold;
        reward = SurpriseReward(
          kind,
          'Found ${SurpriseTuning.treasureGold ~/ Balance.dustPerShard} '
          'Shards for this run.',
        );
      case Surprise.smith:
        // An upgrade for a card type in the deck.
        final types = deckTypes;
        final fits = [
          for (final c in CardCatalog.basics)
            if (c.boostType != null && types.contains(c.boostType)) c,
        ];
        final pool = fits.isEmpty ? CardCatalog.basics : fits;
        final card = pool[_random.nextInt(pool.length)];
        _addCard(card, paid: 0);
        reward = SurpriseReward(
          kind,
          'Gave you ${card.name} for free.',
          cards: [card],
        );
      case Surprise.tinker:
        final given = [
          for (var i = 0; i < SurpriseTuning.tinkerCards; i++)
            CardCatalog.basics[_random.nextInt(CardCatalog.basics.length)],
        ];
        for (final c in given) {
          _addCard(c, paid: 0);
        }
        reward = SurpriseReward(
          kind,
          'Gave you ${given.map((c) => c.name).join(' and ')} for free.',
          cards: given,
        );
      case Surprise.spring:
        _boonMaxHp += SurpriseTuning.springMaxHp;
        _heal(playerMaxHp);
        reward = SurpriseReward(
          kind,
          'Healed to full, and +${_pct(SurpriseTuning.springMaxHp)} max HP '
          'for this run.',
        );
      case Surprise.warDrum:
        _boonDamage += SurpriseTuning.warDrumDamage;
        reward = SurpriseReward(
          kind,
          '+${_pct(SurpriseTuning.warDrumDamage)} damage for this run.',
        );
      case Surprise.hasteShrine:
        _boonAutoSpeed += SurpriseTuning.hasteSpeed;
        reward = SurpriseReward(
          kind,
          'Auto attacks ${_pct(SurpriseTuning.hasteSpeed)} faster for this '
          'run.',
        );
      case Surprise.shardCache:
        _bonusShards += SurpriseTuning.shardCache;
        reward = SurpriseReward(
          kind,
          '+${SurpriseTuning.shardCache} Shards when this run ends.',
        );
    }
    _surprises.add(reward);
    return reward;
  }

  static String _pct(double v) => '${(v * 100).round()}%';

  /// [dust] as Shards for the screen ("0.3", "2").
  static String _shardText(int dust) {
    final v = dust / Balance.dustPerShard;
    return v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(1);
  }

  /// Adds an upgrade and updates stats and HP.
  void _addCard(CardDef card, {required int paid}) {
    final oldMax = playerMaxHp;
    _basics.add(card);
    _restat();
    // Extra max HP comes in full, so a Vital Charm also heals.
    if (playerMaxHp > oldMax) _hp += playerMaxHp - oldMax;
    _hp = max(1, min(_hp, playerMaxHp));
  }

  /// Adds up the upgrades and the running buffs.
  void _restat() {
    _stats = CardStats.of([..._basics, for (final b in _buffs) ?b.def.bonus]);
    for (final m in _party) {
      m.stats = _statsFor(m.companion);
    }
  }

  /// Gold for killing the monster on [stage], with card and armor bonuses.
  /// Extra gold from kills, all sources added up (upgrades, buffs, armor,
  /// skills, companion), after the cap ([Balance.maxGoldBonus]).
  double get goldBonus =>
      min(Balance.maxGoldBonus, _stats.goldBonus + meta.goldBonus + _partyGold);

  int goldForKill(int stage) => max(
    1,
    (balance.goldForStage(stage) *
            (1 + goldBonus) *
            (balance.isBossStage(stage)
                ? 1 + _stats.bossGoldBonus + meta.skills.bossGoldBonus
                : 1))
        .round(),
  );

  /// Takes the card offered at [index] (free) into the run deck. Opens
  /// the next pick if more are owed, else closes the pick and the fight
  /// goes on. Returns false if there is no such offer.
  bool buy(int index) {
    final shop = _shop;
    if (shop == null || index < 0 || index >= shop.offers.length) {
      return false;
    }
    addRunCard(shop.offers[index].card);
    _pickDone();
    return true;
  }

  /// Removes [card] from the run deck instead of taking an offer
  /// (0.32.0). False if there is no pick open or the card can't go.
  bool removeAtShop(PlayCard card) {
    if (_shop == null || !removeRunCard(card)) return false;
    _pickDone();
    return true;
  }

  /// Takes nothing at the open pick.
  bool skipPick() {
    if (_shop == null) return false;
    _pickDone();
    return true;
  }

  final List<CompanionAction> _companionActions = [];

  /// What the companion did since the last call (attacks and heals), for
  /// the screen. Clears the list.
  List<CompanionAction> takeCompanionActions() {
    final out = [..._companionActions];
    _companionActions.clear();
    return out;
  }

  /// Seconds between the lead companion's actions, with Beast Whistle.
  double get companionActionSeconds => _secondsOf(companionStats);

  /// Seconds between [m]'s actions.
  double companionActionSecondsOf(PackMember m) => _secondsOf(m.stats);

  double _secondsOf(CompanionStats s) =>
      s.actionSeconds / (1 + _stats.companionSpeed);

  void _tickCompanion(double dt) {
    for (var i = 0; i < _party.length; i++) {
      final m = _party[i];
      if (!m.stats.acts) continue;
      var time = dt;
      while (!_idle && !_isOver && m.timer <= time) {
        time -= m.timer;
        m.timer = _secondsOf(m.stats);
        _memberAct(i);
      }
      if (_idle || _isOver) return;
      m.timer -= time;
    }
  }

  /// Companion actions (attack and/or heal) on top of the normal ones:
  /// every companion acts once, or only the lead with [lead]. Timers are
  /// not touched, so Pack Tactics adds actions.
  void _companionAct({bool lead = false}) {
    for (var i = 0; i < (lead ? min(1, _party.length) : _party.length); i++) {
      _memberAct(i);
    }
  }

  /// One action of the companion in party slot [i].
  void _memberAct(int i) {
    final m = _party[i];
    final s = m.stats;
    if (!s.acts || _idle || _isOver) return;
    if (s.attackShare > 0) {
      final dmg = _hitOf(s);
      m.damage += _hitMonster(dmg).dealt;
      if (_monsterHp <= 0 && !_trySplit()) {
        final kill = _killMonster();
        _companionActions.add(
          CompanionAction.attack(
            amount: dmg,
            killed: true,
            gold: kill.gold,
            shopOpened: kill.shopOpened,
            slot: i,
          ),
        );
      } else {
        _companionActions.add(CompanionAction.attack(amount: dmg, slot: i));
      }
    }
    if (s.healShare > 0 && !_isOver) {
      final before = _hp;
      _heal(_healOf(s));
      if (_hp > before) {
        _companionActions.add(CompanionAction.heal(_hp - before, slot: i));
      }
    }
  }

  /// True if any companion in the party attacks or heals.
  bool get _partyActs => _party.any((m) => m.stats.acts);

  final List<AutoAttack> _autoAttacks = [];

  /// The hero's auto attacks since the last call, for the screen. Clears
  /// the list.
  List<AutoAttack> takeAutoAttacks() {
    final out = [..._autoAttacks];
    _autoAttacks.clear();
    return out;
  }

  void _tickAutoAttack(double dt) {
    if (balance.autoAttackSeconds <= 0) return;
    // Ancient Treant: no auto attacks this fight (0.32.0).
    if (_pact) return;
    var time = dt;
    while (!_idle && !_isOver && _autoTimer <= time) {
      time -= _autoTimer;
      _autoTimer = autoAttackSeconds;
      _autoAttack();
    }
    if (!_idle) _autoTimer -= time;
  }

  /// One auto attack: [autoAttackHits] rolls of [Balance.autoAttackDamage]
  /// times tap damage. Crits count like tap crits.
  ///
  /// Since 0.30.0 the old tap effects ride on auto attacks: every Nth one
  /// echoes or bursts (Storm Edge, Static Charge, Echo Strike) and each
  /// one heals with Rampage.
  void _autoAttack() {
    _autos++;
    _healPerHit();
    var total = 0;
    var crit = false;
    for (var i = 0; i < autoAttackHits; i++) {
      final roll = _roll(power);
      total += (roll.damage * autoAttackPower).round();
      crit = crit || roll.isCrit;
    }
    if (_stats.echoEvery > 0 && _autos % _stats.echoEvery == 0) {
      final roll = _roll(power, forceCrit: _stats.echoAlwaysCrits);
      total += (roll.damage * autoAttackPower).round();
      crit = crit || roll.isCrit;
    }
    if (_stats.burstEvery > 0 && _autos % _stats.burstEvery == 0) {
      total = (total * _stats.burstMultiplier).round();
    }
    if (_momentum < EngineRules.momentumStacks) _momentum++;
    if (_firstHitPending) {
      _firstHitPending = false;
      total = (total * (1 + firstHitBonus)).round();
    }
    if (crit) _onCrit();
    final hit = _hitMonster(total);
    total = hit.landed;
    _autoDamage += hit.dealt;
    if (_monsterHp <= 0 && !_trySplit()) {
      final kill = _killMonster();
      _autoAttacks.add(
        AutoAttack(
          damage: total,
          isCrit: crit,
          hits: autoAttackHits,
          killed: true,
          gold: kill.gold,
          shopOpened: kill.shopOpened,
        ),
      );
      return;
    }
    _autoAttacks.add(
      AutoAttack(damage: total, isCrit: crit, hits: autoAttackHits),
    );
    if (crit && _stats.critCallsCompanion) _companionAct(lead: true);
  }

  /// Closes the pick (giving up any picks still owed) and starts the next
  /// fight. The monster's attack timer starts over (with any slow
  /// upgrades just picked).
  void leaveShop() {
    if (_shop == null) return;
    _shop = null;
    _picksLeft = 0;
    _attackTimer = attackSeconds;
    _autoTimer = autoAttackSeconds;
    _blocksLeft = blocksPerStage;
  }

  /// Advances the monster's attack timer by [dt] seconds. The run ends when
  /// the hero's HP reaches zero.
  ///
  /// The companion acts first (see [takeCompanionActions]). If its attack
  /// opens the shop, the monster's turn is skipped.
  MonsterAttack tick(double dt) {
    if (!_isOver && autoNextPending) {
      _autoNextIn -= dt;
      if (_autoNextIn > 0) return MonsterAttack.none;
      _autoNext = false;
      _cleared = false;
      _autoTimer = autoAttackSeconds;
      _advance();
      _autoAdvanced = true;
      return MonsterAttack.none;
    }
    if (_isOver || _idle) return MonsterAttack.none;
    _fightSeconds += dt;
    _monsterSeconds += dt;
    _tickDps(dt);
    // Haste bubble: the hero's timers run faster (not buffs or burns).
    final fast = _haste > 0 ? dt * BubbleRules.hasteSpeed : dt;
    _tickBubble(dt);
    _cardWait = max(0, _cardWait - (fast - dt));
    _tickCards(dt);
    if (_isOver || _idle) return MonsterAttack.none;
    _tickAutoPlay();
    if (_isOver || _idle) return MonsterAttack.none;
    _tickCompanion(fast);
    if (_isOver || _idle) return MonsterAttack.none;
    _tickAutoAttack(fast);
    if (_isOver || _idle) return MonsterAttack.none;
    _tickBarrage(fast);
    if (_isOver || _idle) return MonsterAttack.none;
    // Normal attacks wait during any tick a boss special is part of.
    final hadSpecial = _special != null;
    // Frost Nova: the monster does nothing at all while frozen.
    if (_frozen > 0) {
      _frozen = max(0, _frozen - dt);
      return MonsterAttack.none;
    }
    _tickEnemy(dt);
    if (_isOver || _idle) return MonsterAttack.none;
    final frozen = hadSpecial || _special != null;
    var hits = 0, damage = 0, blocked = 0, counter = 0;
    var revived = false;
    var attackTime = dt;
    // Normal attacks wait while a boss special is going on.
    while (!_isOver && !frozen && _attackTimer <= attackTime) {
      attackTime -= _attackTimer;
      _attackTimer = attackSeconds;
      if (_traps.isNotEmpty) {
        final kills = _kills;
        final blocks = _fireTraps();
        if (_isOver || _idle || _kills != kills) {
          return MonsterAttack(
            hits: hits,
            damage: damage,
            blocked: blocked + (blocks ? 1 : 0),
            revived: revived,
            counterDamage: counter,
          );
        }
        if (blocks && canBlock) {
          _blockStreak++;
          blocked++;
          continue;
        }
      }
      // Immortal ignores guard break, and doesn't count toward it.
      if (invulnerable) {
        blocked++;
        continue;
      }
      if (!canBlock && (_shield > 0 || _blocksLeft > 0)) {
        _enemyEvents.add(
          const EnemyEvent(EnemyEventKind.countered, 'Guard break!'),
        );
      }
      if (_shield > 0 && canBlock) {
        _blockStreak++;
        _shield--;
        blocked++;
        final strike = _shieldCounter;
        if (_shield == 0) _shieldCounter = 0;
        if (strike > 0) {
          final hit = max(1, (power * strike).round());
          counter += _hitMonster(hit).landed;
          if (_monsterHp <= 0 && !_trySplit()) {
            final kill = _killMonster();
            return MonsterAttack(
              hits: hits,
              damage: damage,
              blocked: blocked,
              revived: revived,
              counterDamage: counter,
              counterKilled: true,
              gold: kill.gold,
              shopOpened: kill.shopOpened,
            );
          }
        }
        continue;
      }
      if (_blocksLeft > 0 && canBlock) {
        _blockStreak++;
        _blocksLeft--;
        blocked++;
        if (_stats.blockCounter > 0) {
          final hit = max(1, (power * _stats.blockCounter).round());
          counter += _hitMonster(hit).landed;
          if (_monsterHp <= 0 && !_trySplit()) {
            final kill = _killMonster();
            return MonsterAttack(
              hits: hits,
              damage: damage,
              blocked: blocked,
              revived: revived,
              counterDamage: counter,
              counterKilled: true,
              gold: kill.gold,
              shopOpened: kill.shopOpened,
            );
          }
        }
        continue;
      }
      _streak = 0;
      final dmg = min(monsterDamage, _hp);
      damage += dmg;
      hits++;
      if (_rage < EngineRules.rageStacks) _rage++;
      if (_hurtHero(dmg)) revived = true;
      _steal();
      if (!_isOver && _stats.thorns > 0) {
        final hit = max(1, (power * _stats.thorns).round());
        counter += _hitMonster(hit).landed;
        if (_monsterHp <= 0 && !_trySplit()) {
          final kill = _killMonster();
          return MonsterAttack(
            hits: hits,
            damage: damage,
            blocked: blocked,
            revived: revived,
            counterDamage: counter,
            counterKilled: true,
            gold: kill.gold,
            shopOpened: kill.shopOpened,
          );
        }
      }
    }
    if (!_isOver && !frozen) _attackTimer -= attackTime;
    return MonsterAttack(
      hits: hits,
      damage: damage,
      blocked: blocked,
      revived: revived,
      counterDamage: counter,
    );
  }

  // ---- Monster tricks and boss specials (0.15.0) ----

  EnemyDef _pickEnemy(int stage) {
    if (onlyEnemy case final e?) return e;
    if (!balance.enemyTraits) return EnemyCatalog.pebbleGrub;
    if (balance.isWorldBoss(stage)) {
      // The Elite boss ending a World (0.27.0) rotates by World.
      final bosses = EnemyCatalog.bosses;
      return bosses[balance.worldOf(stage) % bosses.length];
    }
    if (balance.isBossStage(stage)) {
      final inWorld = stage - balance.worldStart(stage) + 1;
      return EnemyCatalog.bossNumber(inWorld ~/ balance.bossEvery);
    }
    // The first stages always teach plain tapping.
    if (stage <= 2) return EnemyCatalog.pebbleGrub;
    return EnemyCatalog.roll(stage, _random);
  }

  /// Puts [raw] damage on the monster, through a Brood Shield and a Shell
  /// Beetle's shell. [landed] is the hit after the shell (or what the
  /// shield soaked), [dealt] what came off the monster's HP.
  ({int landed, int dealt}) _hitMonster(int hit) {
    // Hunter's Mark: the marked monster takes more from everything.
    final vuln = _vuln + _frozenVuln;
    final raw = vuln > 0 ? (hit * (1 + vuln)).round() : hit;
    var dmg = raw;
    final s = _special;
    if (s != null && s.move == BossMove.broodShield && s.shieldHp > 0) {
      final soak = min(dmg, s.shieldHp);
      s.shieldHp -= soak;
      dmg -= soak;
      if (s.shieldHp <= 0) _endSpecial(countered: 'Shield broken!');
      if (dmg <= 0) return (landed: raw, dealt: 0);
    }
    if (_armorLeft > 0) {
      _armorLeft--;
      dmg = max(1, (dmg * (1 - EnemyTuning.armorReduction)).round());
      if (_armorLeft == 0) {
        _enemyEvents.add(
          const EnemyEvent(EnemyEventKind.armorBroken, 'Shell cracked!'),
        );
      }
    }
    final dealt = min(dmg, _monsterHp);
    _monsterHp -= dealt;
    _totalDamage += dealt;
    _dpsNow += dealt;
    // Ground Slam: any damage (not just taps) staggers the boss once it
    // adds up to [EnemyTuning.slamTaps] hits of Power (0.25.0).
    // Ember Breath: the build can also burn through it (0.25.0), so a
    // player who doesn't tap the weak spot isn't stuck.
    final sp = _special;
    if (sp != null && sp.active) {
      if (sp.move == BossMove.groundSlam) {
        sp.damage += dealt;
        if (sp.damage >= power * EnemyTuning.slamTaps) {
          _endSpecial(countered: 'Staggered!');
        }
      } else if (sp.move == BossMove.emberBreath) {
        sp.damage += dealt;
        if (sp.damage >= power * EnemyTuning.breathPower) {
          _endSpecial(countered: 'Breath broken!');
        }
      }
    }
    return (landed: dmg, dealt: dealt);
  }

  /// A Twin Slime that just died splits once instead. True if it did (the
  /// monster lives on).
  bool _trySplit() {
    if (_enemy.trait != EnemyTrait.split || _hasSplit || _isOver) {
      return false;
    }
    _hasSplit = true;
    _monsterHp = max(1, (_monsterMaxHp * EnemyTuning.splitShare).round());
    _enemyEvents.add(const EnemyEvent(EnemyEventKind.split, 'It split!'));
    return true;
  }

  /// The hero takes [amount] damage (already capped by the caller or
  /// not). True if a revive saved them.
  bool _hurtHero(int amount) {
    if (amount > 0) _blockStreak = 0;
    final dmg = min(amount, _hp);
    _hp -= dmg;
    _damageTaken += dmg;
    if (_hp > 0) return false;
    if (revivesLeft > 0) {
      _revivesUsed++;
      _hp = max(1, (playerMaxHp * balance.secondWindHealFraction).round());
      _healed += _hp;
      return true;
    }
    _isOver = true;
    return false;
  }

  /// A Pocket Rat's hit landed: it takes some gold.
  void _steal() {
    if (_enemy.trait != EnemyTrait.thief || _dust <= 0 || _isOver) return;
    final amount = min(_dust, EnemyTuning.stealGold);
    _dust -= amount;
    _stolen += amount;
    _enemyEvents.add(
      EnemyEvent(
        EnemyEventKind.stole,
        '-${_shardText(amount)} Shards',
        amount: amount,
      ),
    );
  }

  /// Seconds between boss specials for the current boss.
  double get specialCooldown =>
      EnemyTuning.specialCooldown *
      (_stage ~/ max(1, balance.bossEvery) >= 5
          ? EnemyTuning.lateCooldownScale
          : 1);

  void _tickEnemy(double dt) {
    if (_enemy.trait == EnemyTrait.regen) {
      _regenTimer -= dt;
      while (_regenTimer <= 0) {
        _regenTimer += EnemyTuning.regenSeconds;
        final heal = min(
          max(1, (_monsterMaxHp * EnemyTuning.regenShare).round()),
          _monsterMaxHp - _monsterHp,
        );
        if (heal > 0) {
          _monsterHp += heal;
          _enemyEvents.add(
            EnemyEvent(EnemyEventKind.healed, '+$heal', amount: heal),
          );
        }
      }
    }
    final move = _enemy.move;
    if (move == null) return;
    final s = _special;
    if (s == null) {
      _specialTimer -= dt;
      if (_specialTimer <= 0) _startSpecial(move);
      return;
    }
    final wasWarning = s.warning;
    s.timeLeft -= dt;
    if (wasWarning && s.active && move == BossMove.thornBloom) {
      _enemyEvents.add(
        const EnemyEvent(EnemyEventKind.special, 'Thorns are up!'),
      );
    }
    if (s.timeLeft <= 0) _specialRanOut(s);
  }

  /// Sets off waiting traps: all of them on a monster attack, or only the
  /// ones that also catch specials when [special] is true. True if one
  /// blocks the attack.
  bool _fireTraps({bool special = false}) {
    final firing = [
      for (final t in _traps)
        if (!special || t.def.onSpecial) t,
    ];
    if (firing.isEmpty) return false;
    _traps.removeWhere(firing.contains);
    final kills = _kills;
    var blocks = false;
    for (final t in firing) {
      final d = t.def;
      blocks = blocks || d.blocks;
      if (d.freezeSeconds > 0) {
        _frozen = max(_frozen, d.freezeSeconds * pow(0.5, _freezes));
        _freezes++;
        _attackTimer = attackSeconds;
      }
      for (var n = 0; n < d.companionActions; n++) {
        if (_partyActs) {
          _companionAct();
        } else if (_cardStrike(
          t.card,
          max(1, (power * 1.5 * t.power).round()),
        )) {
          return blocks;
        }
        if (_isOver || _idle || _kills != kills) return blocks;
      }
      for (var n = 0; n < d.autoShots; n++) {
        _autoAttack();
        if (_isOver || _idle || _kills != kills) return blocks;
      }
      if (d.damage > 0 &&
          _cardStrike(t.card, max(1, (power * d.damage * t.power).round()))) {
        return blocks;
      }
      if (_isOver || _idle || _kills != kills) return blocks;
    }
    return blocks;
  }

  void _startSpecial(BossMove move) {
    final s = switch (move) {
      BossMove.thornBloom => BossSpecial(
        move: move,
        warnSeconds: EnemyTuning.thornWarnSeconds,
        activeSeconds: EnemyTuning.thornSeconds,
      ),
      BossMove.groundSlam => BossSpecial(
        move: move,
        warnSeconds: 0,
        activeSeconds: EnemyTuning.slamSeconds,
        tapsNeeded: EnemyTuning.slamTaps,
      ),
      BossMove.emberBreath => BossSpecial(
        move: move,
        warnSeconds: 0,
        activeSeconds: EnemyTuning.breathSeconds,
        weakX: _random.nextDouble() * 1.2 - 0.6,
        weakY: _random.nextDouble() * 1.0 - 0.6,
      ),
      BossMove.broodShield => BossSpecial(
        move: move,
        warnSeconds: 0,
        activeSeconds: EnemyTuning.shieldSeconds,
        shieldMax: max(1, (power * EnemyTuning.shieldTaps).round()),
      ),
    };
    _special = s;
    _enemyEvents.add(
      EnemyEvent(EnemyEventKind.special, switch (move) {
        BossMove.thornBloom => 'Thorn Bloom!',
        BossMove.groundSlam => 'Ground Slam!',
        BossMove.emberBreath => 'Ember Breath!',
        BossMove.broodShield => 'Brood Shield!',
      }),
    );
    // Rune Mine: a trap that also catches specials sets off and stops it.
    if (_traps.any((t) => t.def.onSpecial)) {
      final kills = _kills;
      _fireTraps(special: true);
      if (!_isOver && !_idle && _kills == kills && _special == s) {
        _endSpecial(countered: 'Trapped!');
      }
    }
  }

  /// A special's time is up without the player beating it.
  void _specialRanOut(BossSpecial s) {
    switch (s.move) {
      case BossMove.thornBloom:
        _endSpecial();
      case BossMove.groundSlam:
      case BossMove.emberBreath:
        final mult = s.move == BossMove.groundSlam
            ? EnemyTuning.slamMultiplier
            : EnemyTuning.breathMultiplier;
        final dmg = min(max(1, (monsterDamage * mult).round()), _hp);
        _endSpecial();
        if (_useShield()) return;
        _streak = 0;
        final revived = _hurtHero(dmg);
        _enemyEvents.add(
          EnemyEvent(
            EnemyEventKind.hurt,
            s.move == BossMove.groundSlam ? 'SLAM -$dmg' : 'BURNED -$dmg',
            amount: dmg,
            revived: revived,
          ),
        );
      case BossMove.broodShield:
        final heal = min(
          (_monsterMaxHp * EnemyTuning.shieldHeal).round(),
          _monsterMaxHp - _monsterHp,
        );
        _monsterHp += heal;
        _endSpecial();
        _enemyEvents.add(
          EnemyEvent(
            EnemyEventKind.healed,
            'Shield held: +$heal',
            amount: heal,
          ),
        );
    }
  }

  /// Ends the special. A countered one stuns the boss: its next normal
  /// attack starts over.
  void _endSpecial({String? countered}) {
    _special = null;
    _specialTimer = specialCooldown;
    if (countered != null) {
      _attackTimer = attackSeconds;
      _enemyEvents.add(EnemyEvent(EnemyEventKind.countered, countered));
    }
  }

  /// Special rules for a tap on the boss's body.
  /// A tap on the monster during a special ([tap], rule tests only since
  /// 0.30.0): it counts toward Ground Slam.
  void _onTapSpecial() {
    final s = _special;
    if (s == null || !s.active) return;
    if (s.move == BossMove.groundSlam) {
      s.taps++;
      if (s.taps >= s.tapsNeeded) _endSpecial(countered: 'Staggered!');
    }
  }

  /// A card was played. Thorn Bloom's thorns hurt the hero for it
  /// (0.30.0; they hurt taps before).
  void _onCardSpecial() {
    final s = _special;
    if (s == null || !s.active || s.move != BossMove.thornBloom) return;
    final dmg = min(
      max(1, (monsterDamage * EnemyTuning.thornShare).round()),
      _hp,
    );
    if (_useShield()) return;
    _streak = 0;
    final revived = _hurtHero(dmg);
    _enemyEvents.add(
      EnemyEvent(
        EnemyEventKind.hurt,
        'Thorns -$dmg',
        amount: dmg,
        revived: revived,
      ),
    );
  }

  /// True while Ember Breath's weak spot can be tapped.
  bool get weakSpotOpen =>
      _special?.move == BossMove.emberBreath && !_isOver && !_idle;

  /// The player tapped Ember Breath's weak spot: a big sure crit that
  /// stops the breath.
  TapResult tapWeakSpot() {
    if (!weakSpotOpen) return TapResult.ignored;
    _taps++;
    _healPerHit();
    // A weak spot hit is worth a big share of Power, not of a tap.
    final roll = _roll(power, forceCrit: true);
    final damage = (roll.damage * EnemyTuning.weakSpotMultiplier).round();
    _endSpecial(countered: 'Weak spot!');
    _onCrit();
    final hit = _hitMonster(damage);
    _tapDealt += hit.dealt;
    if (_monsterHp > 0 || _trySplit()) {
      return TapResult(damage: hit.landed, isCrit: true, killed: false);
    }
    final kill = _killMonster();
    return TapResult(
      damage: hit.landed,
      isCrit: true,
      killed: true,
      gold: kill.gold,
      shopOpened: kill.shopOpened,
    );
  }

  // ---- Deck cards (0.22.0) ----

  /// Gives the hero upgrade [card] for free (tests and screenshot builds).
  void grantCard(CardDef card) => _addCard(card, paid: 0);

  /// Makes a card playable now (tests and screenshot builds).
  void readyCard() => _cardWait = 0;

  /// Burns and summons since the last call, for the screen. Clears the
  /// list.
  List<CardHit> takeCardHits() {
    final out = [..._cardHits];
    _cardHits.clear();
    return out;
  }

  /// Spends a shield block (or Immortal) on a special's hit. True if it was
  /// blocked.
  bool _useShield() {
    if (invulnerable) {
      _enemyEvents.add(const EnemyEvent(EnemyEventKind.countered, 'Immune!'));
      return true;
    }
    if (_shield <= 0) return false;
    if (!canBlock) {
      _enemyEvents.add(
        const EnemyEvent(EnemyEventKind.countered, 'Guard break!'),
      );
      return false;
    }
    _blockStreak++;
    _shield--;
    if (_shield == 0) _shieldCounter = 0;
    _enemyEvents.add(const EnemyEvent(EnemyEventKind.countered, 'Blocked!'));
    return true;
  }

  /// Fractions of HP from slow heals, kept until they add up to 1.
  double _healCarry = 0;

  void _healShare(double share) {
    _healCarry += playerMaxHp * share;
    final whole = _healCarry.floor();
    if (whole > 0) {
      _healCarry -= whole;
      _heal(whole);
    }
  }

  void _healPerHit() {
    for (final b in _buffs) {
      if (b.def.healPerHit > 0) _healShare(b.def.healPerHit);
    }
  }

  /// A boss may drop a card the player doesn't own yet (rarity rolled like
  /// a Card Pack).
  void _rollCardFind() {
    if (_findableCards.isEmpty) return;
    if (_random.nextDouble() >= DeckRules.bossCardChance) return;
    final rarity = CardPack.basic.rollRarity(_random);
    final ofRarity = [
      for (final c in _findableCards)
        if (c.rarity == rarity) c,
    ];
    final pool = ofRarity.isEmpty ? _findableCards : ofRarity;
    final card = pool[_random.nextInt(pool.length)];
    _findableCards.remove(card);
    _cardsFound.add(card);
  }

  /// 1 + the upgrade power of [c]'s type.
  double cardPower(PlayCard c) => 1 + powerOf(c.type);

  /// Multiplier on [c]'s buff time: buffs last longer with Spell, Guard,
  /// Buff and Gold power.
  double _timeScale(PlayCard c) => switch (c.type) {
    DeckType.spell ||
    DeckType.guard ||
    DeckType.buff ||
    DeckType.gold => cardPower(c),
    DeckType.attack || DeckType.summon => 1,
  };

  /// Plays the card in hand slot [i] if the card timer has run out.
  /// The card goes to the bottom of the deck and the top card takes its
  /// place. Null if it can't be played.
  CardPlay? playCard(int i) {
    if (!canPlay(i)) return null;
    final card = _hand[i]!;
    final charge = chargeOf(i);
    final quick =
        card.quick ||
        (card.lane == CardLane.fire && _buffs.any((b) => b.def.fireQuick));
    if (_freeCards > 0) {
      // The Hourglass and Bottomless Bag: free cards (0.32.0).
      _freeCards--;
    } else if (quick && !_quickUsed) {
      // Quick cards don't start the timer, one per timer (0.30.0).
      _quickUsed = true;
    } else {
      _cardWait = cardCooldown;
      _quickUsed = false;
    }
    _tossWait = 0;
    _cardsPlayed++;
    _drawPile.add(card);
    _hand[i] = _draw(card.tutor);
    _held[i] = 0;
    if (card.redraw) _redraw(except: i);
    _fitHand();
    _onCardSpecial();
    if (_isOver) {
      _lastPlayed = card;
      return CardPlay(card: card, slot: i);
    }
    // Encore plays the card before it again.
    final last = _lastPlayed;
    final target = card.echoLast > 0 && last != null && last.echoLast <= 0
        ? last
        : card;
    final boost = target == card ? charge : card.echoLast;
    _lastPlayedBefore = last;
    _lastPlayed = card;
    var first = _resolveCard(target, i, boost: boost);
    // Pack Leader: every card makes the companion act (0.32.0).
    if (!_isOver && !_idle && _buffs.any((b) => b.def.cardsCallCompanion)) {
      if (_partyActs) {
        _companionAct();
      } else {
        _cardHitMonster(max(1, power.round()));
      }
    }
    // Echo Chamber: the next cards also play a copy at half power.
    if (target.echoNext <= 0 && _echoes > 0 && !_isOver && !_idle) {
      _echoes--;
      final copy = _resolveCard(
        target,
        i,
        boost: boost * DeckRules.echoNextPower,
      );
      first = CardPlay(
        card: target,
        damage: first.damage + copy.damage,
        isCrit: first.isCrit || copy.isCrit,
        healed: first.healed + copy.healed,
        goldGained: first.goldGained + copy.goldGained,
        killed: first.killed || copy.killed,
        gold: first.gold + copy.gold,
        shopOpened: first.shopOpened || copy.shopOpened,
        echoed: true,
        slot: i,
      );
    }
    // Deck engine: an echo plays the same card again for free.
    if (cardEcho > 0 && !_isOver && !_idle && _random.nextDouble() < cardEcho) {
      final again = _resolveCard(target, i, boost: boost);
      return CardPlay(
        card: target,
        damage: first.damage + again.damage,
        isCrit: first.isCrit || again.isCrit,
        healed: first.healed + again.healed,
        goldGained: first.goldGained + again.goldGained,
        killed: again.killed,
        gold: again.gold,
        shopOpened: again.shopOpened,
        echoed: true,
        slot: i,
      );
    }
    return first;
  }

  /// Takes the next card off the draw pile: the rarest card of [type] if
  /// given and there is one (Call to Arms), else the top card.
  PlayCard? _draw([DeckType? type]) {
    if (_drawPile.isEmpty) return null;
    if (type != null) {
      var best = -1;
      for (var j = 0; j < _drawPile.length; j++) {
        final c = _drawPile[j];
        if (c.type != type) continue;
        if (best < 0 || c.rarity.index > _drawPile[best].rarity.index) {
          best = j;
        }
      }
      if (best >= 0) return _drawPile.removeAt(best);
    }
    return _drawPile.removeAt(0);
  }

  /// Shuffle Up: every other card in hand goes to the bottom of the
  /// deck, and new ones are drawn.
  void _redraw({required int except}) {
    for (var j = 0; j < _hand.length; j++) {
      if (j == except) continue;
      final c = _hand[j];
      if (c == null) continue;
      _drawPile.add(c);
      _hand[j] = _drawPile.removeAt(0);
      _held[j] = 0;
    }
  }

  /// Bottomless Bag: while it is in hand the hand has an extra slot. When
  /// it leaves, the last slot's card goes back to the bottom of the deck.
  void _fitHand() {
    while (_hand.length < handSlots && _drawPile.isNotEmpty) {
      _hand.add(_drawPile.removeAt(0));
      _held.add(0);
    }
    while (_hand.length > handSlots) {
      final c = _hand.removeLast();
      _held.removeLast();
      if (c != null) _drawPile.add(c);
    }
  }

  /// Tosses the card in hand slot [i] (0.32.0): it goes to the bottom of
  /// the deck, the next card is drawn, and its Toss effect happens. Once
  /// per card timer (any number with Juggler). False if it can't.
  bool toss(int i) {
    if (!canToss || i < 0 || i >= _hand.length) return false;
    final card = _hand[i];
    if (card == null || _drawPile.isEmpty) return false;
    final twice = _buffs.any((b) => b.def.tossTwice);
    _tossWait = cardCooldown;
    _drawPile.add(card);
    _hand[i] = _drawPile.removeAt(0);
    _held[i] = 0;
    _fitHand();
    final power = cardPower(card);
    for (var n = 0; n < (twice ? 2 : 1); n++) {
      if (card.tossBurn > 0) _addBurn(card.tossBurn * power, card);
      if (card.tossChill > 0) _addChill(card.tossChill);
      if (card.tossPrime > 0) {
        _prime += card.tossPrime;
        _primeType = null;
      }
      if (card.tossHeal > 0) {
        _heal(max(1, (playerMaxHp * card.tossHeal * power).round()));
      }
    }
    return true;
  }

  /// Adds Burn stacks to the monster.
  void _addBurn(double stacks, PlayCard source) {
    if (stacks <= 0) return;
    _burn = min(DeckRules.maxBurn, _burn + stacks);
    _burnSource = source;
  }

  /// Adds Chill; at [DeckRules.chillToFreeze] the monster freezes and the
  /// Chill resets.
  void _addChill(int stacks) {
    if (stacks <= 0) return;
    _chill += _chillDouble ? stacks * 2 : stacks;
    _chillTimer = DeckRules.chillFadeSeconds;
    if (_chill >= DeckRules.chillToFreeze) {
      _chill = 0;
      _freeze(DeckRules.chillFreezeSeconds);
    } else {
      // The slower attack starts counting now.
      _attackTimer = min(_attackTimer, attackSeconds);
    }
  }

  /// Freezes the monster (each freeze on the same monster lasts half as
  /// long as the last). Ends a boss special.
  void _freeze(double seconds) {
    final s = seconds * pow(0.5, _freezes);
    _freezes++;
    _frozen = max(_frozen, s);
    if (_special != null) _endSpecial(countered: 'Frozen solid!');
    _attackTimer = attackSeconds;
  }

  /// Rough worth of playing the card in hand slot [i] now, in hits of
  /// Power (0.32.0). Auto-play and the pacing sim play the best card and
  /// toss the worst. Negative = keep it in hand (While-in-hand cards).
  double cardScore(int i) {
    if (i < 0 || i >= _hand.length) return -1;
    final c = _hand[i];
    if (c == null) return -1;
    if (c.hold != null) {
      // Ember Crown cashes in a big Burn; the others stay held.
      if (c.detonate > 0) return _burn >= 8 ? c.detonate * _burn : -1;
      return -1;
    }
    final hurt = _hp < playerMaxHp * 0.7;
    var v = 0.0;
    final last = _lastPlayed;
    var dmg = c.comboAfter != null && last?.type == c.comboAfter
        ? c.comboDamage
        : c.damage;
    if (c.damagePerType > 0) {
      dmg = c.damagePerType * {..._typesThisMonster, c.type}.length;
    }
    if (dmg > 0) {
      var hit = dmg + c.perBurn * _burn + c.perChill * _chill;
      if (_monsterHp < _monsterMaxHp * DeckRules.executeBelow) {
        hit *= 1 + c.executeMult;
      }
      if (isBoss) hit *= 1 + c.bossMult;
      if (_monsterHp >= _monsterMaxHp) hit *= 1 + c.freshMult;
      v += hit * c.hits;
    }
    v += c.burnStacks * 0.9 + (c.burnMult - 1).clamp(0, 9) * _burn * 0.9;
    v += c.chillStacks * 0.6 + c.chillPerHit * c.hits * 0.6;
    if (c.freezeSeconds > 0) v += _frozen > 0 ? 0.5 : 2.5;
    if (c.heal > 0 || c.blocks > 0 || c.trap?.blocks == true) {
      v += hurt ? 3 : 0.2;
    }
    if (c.trap case final t?) {
      v += _traps.length >= DeckRules.maxTraps ? 0 : t.damage * 0.8 + 0.5;
    }
    if (c.buff case final b?) {
      final running = _buffs.any((x) => x.card == c);
      final guard = c.type == DeckType.guard && !hurt;
      v += running || guard ? 0.3 : (b.tapShare > 0 ? 0.6 : 2.5);
    }
    if (c.summon case final sm?) {
      v += sm.hit * sm.seconds / sm.every + (sm.heal > 0 && hurt ? 2 : 0);
    }
    v += c.summonsAct * _summons.length * 1.5;
    v += c.companionActions * 2 + c.autoShots * 1.5;
    if (c.type == DeckType.gold) v += 1.5;
    v += (c.prime + c.markAll) * 3 + c.doom * 4;
    v += c.echoNext + c.freeCards + c.echoLast * 2;
    if (c.redraw || c.tutor != null) v += 1;
    if (c.chargeRate > 0) {
      final charge = chargeOf(i);
      v *= charge;
      if (charge < c.chargeMax * 0.7) v *= 0.5;
    }
    if (c.quick && !_quickUsed) v += 1;
    return v;
  }

  /// Picks the hand slot an auto-playing hero plays next, or -1: the card
  /// with the best [cardScore] (0.32.0; the rarest card before). Keeps
  /// While-in-hand cards and holds everything while Thorn Bloom is up.
  int autoPickCard() {
    // Auto-play holds its cards while Thorn Bloom's thorns are up.
    final sp = _special;
    if (sp != null && sp.active && sp.move == BossMove.thornBloom) return -1;
    var best = -1;
    var bestScore = 0.0;
    for (var i = 0; i < _hand.length; i++) {
      if (!canPlay(i)) continue;
      final v = cardScore(i);
      if (v > bestScore) {
        best = i;
        bestScore = v;
      }
    }
    return best;
  }

  /// The hand slot auto-play tosses, or -1: the weakest card if it is
  /// worth little now (or its Toss beats playing it).
  int autoTossCard() {
    if (!canToss || _drawPile.isEmpty) return -1;
    var worst = -1;
    var worstScore = 1.0;
    for (var i = 0; i < _hand.length; i++) {
      final c = _hand[i];
      if (c == null || c.hold != null) continue;
      var v = cardScore(i);
      if (c.hasToss) v -= 1;
      if (v < worstScore) {
        worst = i;
        worstScore = v;
      }
    }
    return worst;
  }

  final List<CardPlay> _autoPlays = [];

  /// Cards the run played by itself since the last call (auto-play), for
  /// the screen. Clears the list.
  List<CardPlay> takeAutoPlays() {
    final out = [..._autoPlays];
    _autoPlays.clear();
    return out;
  }

  void _tickAutoPlay() {
    if (!autoPlayCards || !cardReady) return;
    final t = autoTossCard();
    if (t >= 0) toss(t);
    final i = autoPickCard();
    if (i < 0) return;
    final play = playCard(i);
    if (play != null) _autoPlays.add(play);
  }

  /// Does what [card] does (played from hand slot [slot]).
  CardPlay _resolveCard(PlayCard card, int slot, {double boost = 1}) {
    var power = cardPower(card) * boost;
    if (card.type == DeckType.attack) {
      // Titan Strike in hand: Attacks are stronger (0.32.0).
      power *= 1 + _holds.fold(0.0, (s, h) => s + h.attackBonus);
    }
    // Expose and Kindling: the next (matching) card is stronger.
    if (_prime > 0 &&
        card.prime <= 0 &&
        (_primeType == null || _primeType == card.type)) {
      power *= 1 + _prime;
      _prime = 0;
      _primeType = null;
    }
    if (card.prime > 0) {
      _prime = card.prime;
      _primeType = card.primeType;
    }
    if (card.markAll > 0) _vuln = max(_vuln, card.markAll);
    if (card.doom > 0) _doomMark = max(_doomMark, card.doom);
    if (card.trap case final t?) {
      if (_traps.length >= DeckRules.maxTraps) _traps.removeAt(0);
      _traps.add(ActiveTrap(card, t, power));
    }
    // Combo: Follow-Through after an Attack, Grand Finale per type.
    var cardDamage = card.damage;
    final before = _lastPlayedBefore;
    if (card.comboAfter != null && before?.type == card.comboAfter) {
      cardDamage = card.comboDamage;
    }
    _typesThisMonster.add(card.type);
    if (card.damagePerType > 0) {
      cardDamage = card.damagePerType * _typesThisMonster.length;
    }

    var goldGained = 0;
    if (card.gold > 0) goldGained += (card.gold * power).round();
    if (card.goldShare > 0) {
      goldGained += (min(card.goldShareCap, _dust * card.goldShare) * power)
          .round();
    }
    _dust += goldGained;
    _dustEarned += goldGained;
    if (card.bounty > 0) _bounty = max(_bounty, card.bounty * power);
    if (card.shards > 0) _playedShards += (card.shards * power).round();

    final hpBefore = _hp;
    if (card.heal > 0) _heal(max(1, (playerMaxHp * card.heal * power).round()));
    if (card.blocks > 0) {
      // Shields don't stack: a new one replaces a smaller one (0.23.0).
      _shield = max(_shield, card.blocks);
      _shieldCounter = max(_shieldCounter, card.blockCounter * power);
    }
    if (card.buff case final b?) {
      final seconds = b.seconds * _timeScale(card);
      final same = _buffs.where((x) => x.card == card).firstOrNull;
      if (same != null) {
        same.seconds = max(same.seconds, seconds);
      } else {
        _buffs.add(ActiveBuff(card, b, seconds));
        final oldMax = playerMaxHp;
        _restat();
        if (playerMaxHp > oldMax) _hp += playerMaxHp - oldMax;
      }
      // A faster auto attack starts now, not after the old wait.
      _autoTimer = min(_autoTimer, autoAttackSeconds);
    }
    if (card.freezeSeconds > 0) _freeze(card.freezeSeconds * _timeScale(card));
    // Lanes (0.32.0).
    if (card.burnMult > 0) {
      _burn = min(DeckRules.maxBurn, _burn * card.burnMult);
    }
    if (card.burnStacks > 0) _addBurn(card.burnStacks * power, card);
    if (card.chillDouble) _chillDouble = true;
    if (card.chillStacks > 0) _addChill(card.chillStacks);
    if (card.wildfire) _wildfire = true;
    if (card.pact) _pact = true;
    if (card.freeCards > 0) {
      // Free cards can be played right away.
      _freeCards = max(_freeCards, card.freeCards);
      _cardWait = 0;
    }
    if (card.echoNext > 0) _echoes = max(_echoes, card.echoNext);
    if (card.tapCharges > 0) {
      _tapCharges = max(_tapCharges, card.tapCharges);
      _tapChargePower = card.tapChargePower * power;
    }
    if (card.stuns) _attackTimer = attackSeconds;
    if (card.burn > 0) {
      _burns.add(
        ActiveBurn(
          card,
          max(1, (this.power * card.burn * power * DeckRules.burnTick).round()),
          card.burnSeconds,
        ),
      );
    }
    // Pack Howl: summons already out act now (before the new one).
    for (var n = 0; n < card.summonsAct; n++) {
      for (final s in [..._summons]) {
        if (_summonAct(s)) break;
      }
      if (_isOver || _idle) break;
    }
    if (card.summon case final s?) {
      _summons.add(ActiveSummon(card, s, s.hit * power, s.heal * power));
    }
    if (card.breaks) {
      if (_armorLeft > 0) {
        _armorLeft = 0;
        _enemyEvents.add(
          const EnemyEvent(EnemyEventKind.armorBroken, 'Shell shattered!'),
        );
      }
      if (_special case final sp?) {
        sp.shieldHp = 0;
        _endSpecial(countered: 'Shattered!');
      }
    }
    final healed = _hp - hpBefore;

    // Companion calls (Whistle, Wild Call). No companion: a spirit bites.
    var damage = 0;
    var crit = false;
    if (card.companionActions > 0) {
      if (_partyActs) {
        for (var n = 0; n < card.companionActions; n++) {
          _companionAct();
        }
      } else {
        damage += _cardHitMonster(
          max(1, (this.power * card.spiritBite * power).round()),
        ).landed;
      }
    }
    for (var n = 0; n < card.autoShots && !_isOver && !_idle; n++) {
      _autoAttack();
    }
    // Ember Crown: all the Burn at once (0.32.0).
    if (card.detonate > 0 && _burn > 0 && !_isOver && !_idle) {
      final roll = _roll(this.power);
      if (roll.isCrit) {
        crit = true;
        _onCrit();
      }
      damage += _cardHitMonster(
        max(1, (roll.damage * card.detonate * _burn * power).round()),
      ).landed;
      _burn = 0;
    }
    // Hits come last: a kill moves the run on (and may open the shop).
    if (cardDamage > 0 && !_isOver && !_idle && _monsterHp > 0) {
      final fresh = _monsterHp >= _monsterMaxHp;
      final perStack = card.perBurn * _burn + card.perChill * _chill;
      final sureCrit =
          card.alwaysCrit ||
          _buffs.any((b) => b.def.cardsCrit) ||
          (card.critIfChilled && (_chill > 0 || _frozen > 0));
      for (var n = 0; n < card.hits; n++) {
        var mult = (cardDamage + perStack) * power;
        if (fresh) mult *= 1 + card.freshMult;
        if (isBoss) mult *= 1 + card.bossMult;
        if (_monsterHp < _monsterMaxHp * DeckRules.executeBelow) {
          mult *= 1 + card.executeMult;
        }
        final roll = _roll(this.power, forceCrit: sureCrit);
        if (roll.isCrit) {
          crit = true;
          _onCrit();
        }
        damage += _cardHitMonster(max(1, (roll.damage * mult).round())).landed;
        if (_monsterHp <= 0) break;
        if (card.chillPerHit > 0) _addChill(card.chillPerHit);
      }
      if (card.consumeChill) _chill = 0;
    }
    if (_monsterHp <= 0 && !_isOver && !_idle && !_trySplit()) {
      final kill = _killMonster();
      return CardPlay(
        card: card,
        damage: damage,
        isCrit: crit,
        healed: healed,
        goldGained: goldGained,
        killed: true,
        gold: kill.gold,
        shopOpened: kill.shopOpened,
        slot: slot,
      );
    }
    return CardPlay(
      card: card,
      damage: damage,
      isCrit: crit,
      healed: healed,
      goldGained: goldGained,
      slot: slot,
    );
  }

  /// A deck card's own hit (counted as Deck damage).
  ({int landed, int dealt}) _cardHitMonster(int raw) {
    final hit = _hitMonster(raw);
    _cardDamage += hit.dealt;
    return hit;
  }

  /// Buffs run out, burns tick and summons act.
  void _tickCards(double dt) {
    _cardWait = max(0, _cardWait - dt);
    _tossWait = max(0, _tossWait - dt);
    for (var i = 0; i < _held.length; i++) {
      _held[i] += dt;
    }
    var changed = false;
    for (final b in [..._buffs]) {
      if (b.def.healPerSecond > 0) {
        _healShare(b.def.healPerSecond * min(dt, b.seconds));
      }
      b.seconds -= dt;
      if (b.seconds <= 0) {
        _buffs.remove(b);
        changed = true;
        // Overclock: a pause after the rush (0.32.0).
        if (b.def.lockout > 0) _cardWait = max(_cardWait, b.def.lockout);
      }
    }
    if (changed) {
      _restat();
      _hp = max(1, min(_hp, playerMaxHp));
    }
    for (final burn in [..._burns]) {
      // A kill clears the burns (they stay on the monster they hit).
      if (!_burns.contains(burn)) continue;
      burn.timer -= dt;
      while (burn.timer <= 0 && burn.seconds > 0) {
        burn.timer += DeckRules.burnTick;
        burn.seconds -= DeckRules.burnTick;
        if (_cardStrike(burn.card, burn.perTick, isBurn: true)) return;
        if (!_burns.contains(burn)) break;
      }
      if (burn.seconds <= 0) _burns.remove(burn);
    }
    if (_tickBurnChill(dt)) return;
    for (final s in [..._summons]) {
      // Ancient Treant: summons stay for the whole fight.
      if (!_pact) s.seconds -= dt;
      s.timer -= dt;
      while (s.timer <= 0) {
        s.timer += s.def.every;
        if (_summonAct(s)) return;
      }
      if (s.seconds <= 0) _summons.remove(s);
    }
  }

  /// One action of a summon. True if it ended the fight (stop ticking).
  bool _summonAct(ActiveSummon s) {
    if (s.heal > 0) {
      final before = _hp;
      _heal(max(1, (playerMaxHp * s.heal).round()));
      if (_hp > before) {
        _cardHits.add(CardHit(source: s.card, healed: _hp - before));
      }
    }
    if (s.def.burn > 0) _addBurn(s.def.burn, s.card);
    if (s.hit > 0 && _cardStrike(s.card, max(1, (power * s.hit).round()))) {
      return true;
    }
    return false;
  }

  /// Burn ticks and fades, Chill fades (0.32.0). True if a Burn tick ended
  /// the fight.
  bool _tickBurnChill(double dt) {
    if (_chill > 0 && !_chillNoFade) {
      _chillTimer -= dt;
      if (_chillTimer <= 0) {
        _chill--;
        _chillTimer = DeckRules.chillFadeSeconds;
      }
    }
    if (_burn <= 0) return false;
    final heal = _buffs.fold(0.0, (m, b) => max(m, b.def.burnHeal));
    if (heal > 0) _healShare(heal * dt);
    _burnTimer -= dt;
    while (_burnTimer <= 0 && _burn > 0) {
      _burnTimer += DeckRules.burnTick;
      final source = _burnSource ?? DeckCatalog.ember;
      final amount = max(
        1,
        (power * DeckRules.burnPerStack * _burn * DeckRules.burnTick).round(),
      );
      if (_cardStrike(source, amount, isBurn: true)) return true;
    }
    if (!_burnNoFade) {
      _burn *= pow(1 - DeckRules.burnFade, dt);
      if (_burn < 0.5) _burn = 0;
    }
    return false;
  }

  /// A burn or summon hits the monster. True if the kill opened the shop
  /// or ended the run (stop ticking).
  bool _cardStrike(PlayCard card, int amount, {bool isBurn = false}) {
    if (_isOver || _idle) return true;
    final hit = _cardHitMonster(amount);
    if (_monsterHp <= 0 && !_trySplit()) {
      final kill = _killMonster();
      _cardHits.add(
        CardHit(
          source: card,
          damage: hit.landed,
          isBurn: isBurn,
          killed: true,
          gold: kill.gold,
          shopOpened: kill.shopOpened,
        ),
      );
      return _isOver || _idle;
    }
    _cardHits.add(CardHit(source: card, damage: hit.landed, isBurn: isBurn));
    return false;
  }

  // ---- Hoard engine: Coin Barrage (0.25.0) ----

  double _barrageTimer = EngineRules.barrageSeconds;
  final List<CoinThrow> _coinThrows = [];

  /// True if the hero throws coins (Hoard engine).
  bool get hasBarrage => engine.coinBarrage > 0;

  /// Average damage of one coin throw right now (more dust banked, bigger
  /// hit).
  double get barrageHit =>
      power * engine.coinBarrage * EngineRules.barrageGoldMultiplier(_dust);

  /// Seconds until the next coin throw.
  double get barrageTimer => _barrageTimer;

  /// Coin throws since the last call, for the screen. Clears the list.
  List<CoinThrow> takeCoinThrows() {
    final out = [..._coinThrows];
    _coinThrows.clear();
    return out;
  }

  void _tickBarrage(double dt) {
    if (!hasBarrage) return;
    var time = dt;
    while (!_idle && !_isOver && _barrageTimer <= time) {
      time -= _barrageTimer;
      _barrageTimer = EngineRules.barrageSeconds;
      _throwCoins();
    }
    if (!_idle && !_isOver) _barrageTimer -= time;
  }

  void _throwCoins() {
    final roll = _roll(barrageHit);
    if (roll.isCrit) _onCrit();
    final hit = _hitMonster(roll.damage);
    _barrageDamage += hit.dealt;
    if (_monsterHp <= 0 && !_trySplit()) {
      final kill = _killMonster();
      _coinThrows.add(
        CoinThrow(
          damage: hit.landed,
          isCrit: roll.isCrit,
          killed: true,
          gold: kill.gold,
          shopOpened: kill.shopOpened,
        ),
      );
      return;
    }
    _coinThrows.add(CoinThrow(damage: hit.landed, isCrit: roll.isCrit));
  }

  // ---- Bubbles (0.30.0; goblins and orbs since 0.25.0) ----

  Bubble? _spot;
  double _spotTimer = 4;
  int _spotsTapped = 0;
  int _spotsMissed = 0;
  double _haste = 0;
  double _bubblePower = 0;

  /// The bubble on screen now, or null.
  Bubble? get bubble => _spot;

  /// Bubbles popped and missed this run.
  int get bubblesTapped => _spotsTapped;
  int get bubblesMissed => _spotsMissed;

  /// Seconds of Haste left (the hero's timers run
  /// [BubbleRules.hasteSpeed] times as fast).
  double get hasteSeconds => _haste;

  /// Seconds of the Power bubble's damage boost left.
  double get bubblePowerSeconds => _bubblePower;

  /// 1 + bubble bonuses (Berserker, skills, War Horn).
  double get bubbleStrength => max(0.3, 1 + engine.bubbleBonus);

  double _nextSpotDelay() {
    final every = balance.bubbleEvery;
    if (every <= 0) return double.infinity;
    // Between 2/3 and 4/3 of the average.
    return every * (2 / 3 + _random.nextDouble() * 2 / 3);
  }

  void _tickBubble(double dt) {
    _haste = max(0, _haste - dt);
    _bubblePower = max(0, _bubblePower - dt);
    final spot = _spot;
    if (spot != null) {
      spot.timeLeft -= dt;
      if (spot.timeLeft <= 0) {
        _spot = null;
        _spotsMissed++;
      }
      return;
    }
    if (_special != null) return;
    _spotTimer -= dt;
    if (_spotTimer > 0) return;
    _spotTimer = _nextSpotDelay();
    final kinds = [
      for (final k in BubbleKind.values)
        if (k != BubbleKind.heal || _hp < playerMaxHp * 0.8) k,
    ];
    _spot = Bubble(
      kinds[_random.nextInt(kinds.length)],
      _random.nextDouble() * 1.6 - 0.8,
      _random.nextDouble() * 1.2 - 0.8,
      balance.bubbleSeconds,
    );
  }

  /// Dust a Treasure bubble pays.
  int get goblinGold =>
      (goldForKill(_stage) * BubbleRules.treasureKills * bubbleStrength)
          .round();

  /// The player popped the bubble. Null if there is none.
  BubbleResult? tapBubble() {
    final spot = _spot;
    if (spot == null || _isOver || _idle) return null;
    _spot = null;
    _spotsTapped++;
    final strength = bubbleStrength;
    switch (spot.kind) {
      case BubbleKind.treasure:
        final gold = goblinGold;
        _dust += gold;
        _dustEarned += gold;
        return BubbleResult(kind: spot.kind, gold: gold);
      case BubbleKind.haste:
        final seconds = BubbleRules.hasteSeconds * strength;
        _haste = max(_haste, seconds);
        return BubbleResult(kind: spot.kind, seconds: seconds);
      case BubbleKind.power:
        final seconds = BubbleRules.powerSeconds * strength;
        _bubblePower = max(_bubblePower, seconds);
        return BubbleResult(kind: spot.kind, seconds: seconds);
      case BubbleKind.heal:
        final before = _hp;
        _heal(max(1, (playerMaxHp * BubbleRules.healShare * strength).round()));
        return BubbleResult(kind: spot.kind, healed: _hp - before);
      case BubbleKind.burst:
        final roll = _roll(
          power * BubbleRules.burstPower * strength,
          forceCrit: true,
        );
        _onCrit();
        final hit = _hitMonster(roll.damage);
        _tapDealt += hit.dealt;
        if (_monsterHp <= 0 && !_trySplit()) {
          final kill = _killMonster();
          return BubbleResult(
            kind: spot.kind,
            damage: hit.landed,
            killed: true,
            gold: kill.gold,
            shopOpened: kill.shopOpened,
          );
        }
        return BubbleResult(kind: spot.kind, damage: hit.landed);
    }
  }

  /// Puts a bubble on screen now (tests and screenshot builds).
  void showBubble(BubbleKind kind) {
    _spot = Bubble(kind, 0.5, -0.4, balance.bubbleSeconds);
  }
}
