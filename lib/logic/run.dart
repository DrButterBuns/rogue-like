import 'dart:math';

import 'balance.dart';
import 'cards.dart';
import 'companions.dart';
import 'deck.dart';
import 'enemies.dart';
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
    this.companionFound,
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

  /// A companion freed by this boss kill (unlock it for good), or null.
  final CompanionDef? companionFound;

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
    this.companionFound,
  });

  final PlayCard card;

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
  final CompanionDef? companionFound;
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
/// Every [Balance.shopEvery] stages the run pauses at a [Shop]: taps and the
/// timer do nothing until [leaveShop]. Cards bought there last for this run.
class Run {
  Run({
    this.balance = Balance.standard,
    this.meta = MetaBonuses.none,
    this.companion,
    Iterable<CompanionDef> findableCompanions = const [],
    this.finalStage,
    this.onlyEnemy,
    this.hero,
    this.autoAdvance = true,
    Iterable<PlayCard> deck = const [],
    Iterable<PlayCard> findableCards = const [],
    int firstStage = 1,
    Random? random,
  }) : _random = random ?? Random(),
       companionStats =
           companion?.def.statsAt(
             companion.level,
             bonusLevels: meta.skills.companionBonusLevels,
             power: meta.skills.companionPower,
             speed: meta.skills.companionSpeed,
           ) ??
           const CompanionStats(),
       _findable = [...findableCompanions],
       _findableCards = [...findableCards] {
    _companionTimer = companionStats.actionSeconds;
    _autoTimer = autoAttackSeconds;
    _gold = meta.startingGold;
    _hp = playerMaxHp;
    _startStage(firstStage);
    _dealDeck(deck);
    _charge = DeckRules.chargeMax * min(1.0, meta.skills.startCharge);
  }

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

  /// The companion fighting alongside the hero this run, or null.
  final ActiveCompanion? companion;

  /// What [companion] does at its level (all zero without one).
  final CompanionStats companionStats;

  /// Companions a boss kill can still free this run.
  final List<CompanionDef> _findable;
  final List<CompanionDef> _found = [];
  double _companionTimer = 0;
  int _companionDamage = 0;
  final Random _random;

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
  int _gold = 0;
  int _goldEarned = 0;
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
  double _charge = 0;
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
  double _bounty = 0;
  int _cardsPlayed = 0;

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

  /// Charge in the meter (0 to [DeckRules.chargeMax]).
  double get charge => _charge;

  /// 0..1, how full the charge meter is.
  double get chargeProgress => _charge / DeckRules.chargeMax;

  /// True if the card in hand slot [i] can be played now.
  bool canPlay(int i) {
    if (i < 0 || i >= _hand.length || _isOver || _idle) return false;
    final c = _hand[i];
    return c != null && _charge >= c.cost;
  }

  /// How much faster cards charge (skills and upgrades).
  double get chargeRate => meta.skills.chargeRate + _stats.chargeRate;

  /// Extra power of [t] cards from upgrades (0.15 = +15%).
  double powerOf(DeckType t) => _stats.powerOf(t);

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

  /// Hits the hero's shield will still block (Guard cards).
  int get shieldLeft => _shield;

  /// True while a buff makes the hero take no damage (Immortal).
  bool get invulnerable => _buffs.any((b) => b.def.invulnerable);

  /// Tap and auto attack damage multiplier from buffs (Frenzy).
  double get buffDamageMult => _buffs.fold(1.0, (m, b) => m * b.def.damageMult);

  /// Auto attack speed multiplier from buffs (Haste).
  double get buffAutoSpeedMult =>
      _buffs.fold(1.0, (m, b) => m * b.def.autoSpeedMult);

  /// The current monster pays this much more gold (Bounty Mark).
  double get bounty => _bounty;

  void _addCharge(double amount) {
    _charge = min(
      DeckRules.chargeMax.toDouble(),
      _charge + amount * (1 + chargeRate),
    );
  }

  CardStats _stats = CardStats.none;
  int _streak = 0;
  int _lastSavings = 0;

  int get stage => _stage;

  /// Companions freed by boss kills this run.
  List<CompanionDef> get companionsFound => List.unmodifiable(_found);

  /// Damage the companion dealt this run.
  int get companionDamage => _companionDamage;

  /// Seconds until the companion acts next (attack or heal).
  double get companionTimer => _companionTimer;

  /// Damage of one companion attack.
  int get companionHitDamage =>
      max(1, (tapDamage * companionStats.attackShare).round());

  /// HP restored by one companion heal.
  int get companionHealAmount =>
      max(1, (playerMaxHp * companionStats.healShare).round());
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
      (1 + attackSlow);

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

  /// Rest stops passed this run (stages ending in 5: no monster, a
  /// surprise reward, then the shop).
  int get restStops => _restStops;
  int _restStops = 0;

  /// Gold in the player's pocket right now.
  int get gold => _gold;

  /// All gold picked up this run, spent or not.
  int get goldEarned => _goldEarned;

  /// Upgrades bought (or found) this run, in order.
  List<CardDef> get upgrades => List.unmodifiable(_basics);

  /// What the next upgrade costs. Rises with every upgrade owned.
  int get upgradePrice =>
      _shop?.upgradePrice(_basics.length) ?? balance.basicPrice(_basics.length);

  /// The share of max HP healed at every rest stop (Pilgrim's Map,
  /// Campfire).
  double get restHeal => _stats.restHeal + meta.skills.restHeal;

  /// Gold found at every rest stop.
  int get restGold => _stats.restGold + meta.skills.restGold;

  /// Surprise rewards per rest stop (Treasure Sense, Pilgrimage).
  int get surprisesPerRest => 1 + meta.skills.extraSurprises;

  /// Savings multiplier (Piggy Bank, Deep Pockets).
  int get savingsMultiplier =>
      1 + _stats.savingsBoost + meta.skills.savingsBoost;

  /// Surprise rewards this run, in order.
  List<SurpriseReward> get surprises => List.unmodifiable(_surprises);

  /// Extra Shards paid when this run ends (Shard Cache).
  int get bonusShards => _bonusShards + cardShards;

  /// Shards from Shard cards and Shard Dust, paid when the run ends.
  /// Challenge runs pay no run Shards (0.23.0).
  int get cardShards {
    if (finalStage != null) return 0;
    final base = shardsForRun(
      stageReached: _stage,
      bossesKilled: _bossesKilled,
    );
    return _playedShards + (base * _stats.runShardBonus).round();
  }

  int _playedShards = 0;

  /// How much faster the hero auto attacks, after the cap (0.2 = 20%).
  double get autoAttackSpeed => min(
    balance.maxAutoAttackSpeed,
    _stats.autoAttackSpeed + meta.autoAttackSpeed + _boonAutoSpeed,
  );

  /// Seconds between the hero's auto attacks.
  double get autoAttackSeconds =>
      balance.autoAttackSeconds / (1 + autoAttackSpeed) / buffAutoSpeedMult;

  /// Seconds until the next auto attack.
  double get autoAttackTimer => _autoTimer;

  /// Hits per auto attack (2 with Twin Strikes).
  int get autoAttackHits =>
      1 + _stats.autoAttackHits + meta.skills.autoAttackHits;

  /// One auto attack hit as a multiple of tap damage.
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

  /// Savings paid when the current (or last) shop opened.
  int get lastSavings => _lastSavings;

  /// Extra tap damage from combo cards right now (Momentum, Hoarder's
  /// Blade, Collector's Charm). Adds to the other damage bonuses.
  double get comboDamageBonus =>
      _stats.momentumPerKill * min(_streak, CardStats.maxMomentumStacks) +
      _stats.damagePerTenGold * min(_gold ~/ 10, CardStats.maxHoardSteps) +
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

  /// The open shop, or null while fighting.
  Shop? get shop => _shop;
  bool get inShop => _shop != null;

  /// True: a kill moves straight on to the next monster (tests, the
  /// simulator). False (the real game, 0.23.0): the run waits on a
  /// cleared stage until [nextStage], so the player can take a breath and
  /// stray taps can't land in the shop.
  final bool autoAdvance;

  /// True while the run waits on a cleared stage for [nextStage].
  bool get awaitingNext => _cleared;
  bool _cleared = false;

  /// What [nextStage] will lead to: the shop, or just the next monster.
  bool get nextOpensShop =>
      _cleared &&
      (balance.isSurpriseStage(_stage + 1) || balance.shopAfterStage(_stage));

  /// Shop open or stage cleared: nothing fights.
  bool get _idle => _shop != null || _cleared;

  /// Moves on from a cleared stage (the "Next stage" button). True if the
  /// shop opened. Does nothing unless [awaitingNext].
  bool nextStage() {
    if (!_cleared || _isOver) return false;
    _cleared = false;
    _autoTimer = autoAttackSeconds;
    return _advance();
  }

  double get critChance => min(
    1.0,
    balance.critChance +
        _stats.critChanceBonus +
        meta.critChanceBonus +
        companionStats.critChance,
  );
  double get critMultiplier =>
      balance.critMultiplier +
      _stats.critMultiplierBonus +
      meta.critMultiplierBonus +
      companionStats.critMultiplier;

  /// Average tap damage before spread and crits. Card, combo and surprise
  /// bonuses add together; armor and skill tree bonuses multiply the
  /// result, so every permanent upgrade counts in full (0.13.0).
  double get tapDamage {
    var dmg =
        balance.baseTapDamage *
        (1 + _stats.damageBonus + comboDamageBonus + _boonDamage) *
        (1 + meta.damageBonus);
    if (isBoss) dmg *= 1 + _stats.bossDamageBonus + meta.bossDamageBonus;
    if (executeActive) dmg *= 1 + executeBonus;
    return dmg * buffDamageMult;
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
      (balance.monsterHpForStage(stage) * _enemy.hpScale).round(),
    );
    _monsterHp = _monsterMaxHp;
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
  ({int damage, bool isCrit}) rollDamage({bool forceCrit = false}) {
    final spread = balance.damageSpread;
    final roll = 1 - spread + _random.nextDouble() * 2 * spread;
    final isCrit = _random.nextDouble() < critChance || forceCrit;
    var damage = tapDamage * roll;
    if (isCrit) damage *= critMultiplier;
    return (damage: max(1, damage.round()), isCrit: isCrit);
  }

  /// The player tapped the monster.
  TapResult tap() {
    if (_isOver || _idle) return TapResult.ignored;
    _taps++;
    _addCharge(DeckRules.tapCharge);
    _healPerTap();
    var roll = rollDamage();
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
    roll = (damage: hit.landed, isCrit: roll.isCrit);
    final dealt = hit.dealt;
    _onTapSpecial();
    if (_isOver) {
      return TapResult(damage: roll.damage, isCrit: roll.isCrit, killed: false);
    }
    if (_monsterHp > 0 || _trySplit()) {
      if (roll.isCrit && _stats.critCallsCompanion) _companionAct();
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
      companionFound: kill.found,
    );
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
      _gold += gold;
      _goldEarned += gold;
    }
  }

  /// The monster just died: pay gold, maybe free a companion, move on to
  /// the next stage and maybe open the shop.
  ({int gold, bool shopOpened, CompanionDef? found}) _killMonster() {
    _kills++;
    _streak++;
    if (_stolen > 0) {
      _gold += _stolen;
      _enemyEvents.add(
        EnemyEvent(
          EnemyEventKind.refund,
          '+$_stolen gold back!',
          amount: _stolen,
        ),
      );
      _stolen = 0;
    }
    _special = null;
    CompanionDef? found;
    if (isBoss) {
      _bossesKilled++;
      if (_findable.isNotEmpty && _random.nextDouble() < companionFindChance) {
        found = _findable.removeAt(_random.nextInt(_findable.length));
        _found.add(found);
      }
      _rollCardFind();
    }
    final cleared = _stage;
    var gold = (goldForKill(cleared) * (1 + _bounty)).round();
    final every = _stats.doubleGoldEvery;
    if (every > 0 && _kills % every == 0) gold *= 2;
    _gold += gold;
    _goldEarned += gold;
    final healOnKill = _stats.healOnKill + meta.healOnKill;
    if (healOnKill > 0) {
      _heal((playerMaxHp * healOnKill).round());
    }
    // The challenge's last monster: the run is won and stops here.
    if (finalStage case final last? when cleared >= last) {
      _won = true;
      _isOver = true;
      return (gold: gold, shopOpened: false, found: found);
    }
    if (!autoAdvance) {
      _cleared = true;
      return (gold: gold, shopOpened: false, found: found);
    }
    return (gold: gold, shopOpened: _advance(), found: found);
  }

  /// Starts the stage after the one just cleared, walking through a rest
  /// stop and opening the shop when one is due. True if the shop opened.
  bool _advance() {
    final cleared = _stage;
    // A rest stop has no monster: walk straight through it to the stage
    // after, collecting its surprise, and shop there.
    final restStage = cleared + 1;
    final isRest = balance.isSurpriseStage(restStage);
    _startStage(isRest ? restStage + 1 : restStage);
    final restStop = isRest ? _restAt(restStage) : null;
    final shopOpened = isRest || balance.shopAfterStage(cleared);
    if (shopOpened) {
      _shopsVisited++;
      _lastSavings = balance.savingsFor(_gold, multiplier: savingsMultiplier);
      _gold += _lastSavings;
      _goldEarned += _lastSavings;
      _shop = Shop(
        number: _shopsVisited,
        balance: balance,
        random: _random,
        deckTypes: deckTypes,
        priceDiscount: meta.skills.cardDiscount,
        freeRerolls: meta.skills.freeRerolls,
        extraOffers: meta.skills.extraShopOffers + meta.skills.extraBasicOffers,
        restStop: restStop,
      );
      _heal((playerMaxHp * balance.shopHealFraction).round());
    }
    return shopOpened;
  }

  /// The hero walks through the rest stop on [stage]: surprise rewards,
  /// rest-stop healing and gold.
  RestStop _restAt(int stage) {
    _restStops++;
    final rewards = [
      for (var i = 0; i < surprisesPerRest; i++) _rollSurprise(),
    ];
    final before = _hp;
    if (restHeal > 0) _heal((playerMaxHp * restHeal).round());
    final gold = restGold;
    _gold += gold;
    _goldEarned += gold;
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
    while (finalStage != null && kind == Surprise.shardCache) {
      kind = Surprise.values[_random.nextInt(Surprise.values.length)];
    }
    final SurpriseReward reward;
    switch (kind) {
      case Surprise.treasure:
        _gold += SurpriseTuning.treasureGold;
        _goldEarned += SurpriseTuning.treasureGold;
        reward = SurpriseReward(
          kind,
          'Found ${SurpriseTuning.treasureGold} gold.',
        );
      case Surprise.smith:
        // An upgrade for a card type in the deck, and a full charge meter.
        final types = deckTypes;
        final fits = [
          for (final c in CardCatalog.basics)
            if (c.boostType != null && types.contains(c.boostType)) c,
        ];
        final pool = fits.isEmpty ? CardCatalog.basics : fits;
        final card = pool[_random.nextInt(pool.length)];
        _addCard(card, paid: 0);
        _charge = DeckRules.chargeMax.toDouble();
        reward = SurpriseReward(
          kind,
          'Gave you ${card.name} for free, and filled your charge.',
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
          '+${_pct(SurpriseTuning.warDrumDamage)} tap damage for this run.',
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
  }

  /// Chance a boss kill frees a companion (Beast Lure raises it).
  double get companionFindChance => min(
    1.0,
    balance.companionFindChance * (1 + meta.skills.companionFindBonus),
  );

  /// Gold for killing the monster on [stage], with card and armor bonuses.
  /// Extra gold from kills, all sources added up (upgrades, buffs, armor,
  /// skills, companion), after the cap ([Balance.maxGoldBonus]).
  double get goldBonus => min(
    Balance.maxGoldBonus,
    _stats.goldBonus + meta.goldBonus + companionStats.goldBonus,
  );

  int goldForKill(int stage) => max(
    1,
    (balance.goldForStage(stage) *
            (1 + goldBonus) *
            (balance.isBossStage(stage)
                ? 1 + _stats.bossGoldBonus + meta.skills.bossGoldBonus
                : 1))
        .round(),
  );

  /// Buys the upgrade offer at [index] for [upgradePrice]. Each offer
  /// sells once per shop (rerolls bring new ones). Returns false if it
  /// can't be bought.
  bool buy(int index) {
    final shop = _shop;
    if (shop == null || index < 0 || index >= shop.offers.length) {
      return false;
    }
    final offer = shop.offers[index];
    final price = upgradePrice;
    if (offer.sold || price > _gold) return false;
    _gold -= price;
    offer.sold = true;
    _addCard(offer.card, paid: price);
    return true;
  }

  /// Pays for new shop offers. Returns false if the player can't afford it.
  bool reroll() {
    final shop = _shop;
    if (shop == null || shop.rerollCost > _gold) return false;
    _gold -= shop.rerollCost;
    shop.reroll();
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

  /// Seconds between companion actions, with Beast Whistle.
  double get companionActionSeconds =>
      companionStats.actionSeconds / (1 + _stats.companionSpeed);

  void _tickCompanion(double dt) {
    if (!companionStats.acts) return;
    var time = dt;
    while (!_idle && _companionTimer <= time) {
      time -= _companionTimer;
      _companionTimer = companionActionSeconds;
      _companionAct();
    }
    if (!_idle) _companionTimer -= time;
  }

  /// One companion action (attack and/or heal). Its timer is not touched,
  /// so Pack Tactics adds actions on top of the normal ones.
  void _companionAct() {
    if (!companionStats.acts || _idle || _isOver) return;
    if (companionStats.attackShare > 0) {
      final dmg = companionHitDamage;
      _companionDamage += _hitMonster(dmg).dealt;
      if (_monsterHp <= 0 && !_trySplit()) {
        final kill = _killMonster();
        _companionActions.add(
          CompanionAction.attack(
            amount: dmg,
            killed: true,
            gold: kill.gold,
            shopOpened: kill.shopOpened,
          ),
        );
      } else {
        _companionActions.add(CompanionAction.attack(amount: dmg));
      }
    }
    if (companionStats.healShare > 0) {
      final before = _hp;
      _heal(companionHealAmount);
      if (_hp > before) {
        _companionActions.add(CompanionAction.heal(_hp - before));
      }
    }
  }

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
  void _autoAttack({bool charge = true}) {
    if (charge) _addCharge(DeckRules.autoCharge);
    var total = 0;
    var crit = false;
    for (var i = 0; i < autoAttackHits; i++) {
      final roll = rollDamage();
      total += (roll.damage * autoAttackPower).round();
      crit = crit || roll.isCrit;
    }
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
    if (crit && _stats.critCallsCompanion) _companionAct();
  }

  /// Closes the shop and starts the next fight. The monster's attack timer
  /// starts over (with any slow cards just bought).
  void leaveShop() {
    if (_shop == null) return;
    _shop = null;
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
    if (_isOver || _idle) return MonsterAttack.none;
    _fightSeconds += dt;
    _monsterSeconds += dt;
    _tickCards(dt);
    if (_isOver || _idle) return MonsterAttack.none;
    _tickCompanion(dt);
    if (_idle) return MonsterAttack.none;
    _tickAutoAttack(dt);
    if (_idle) return MonsterAttack.none;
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
      if (invulnerable) {
        blocked++;
        continue;
      }
      if (_shield > 0) {
        _shield--;
        blocked++;
        final strike = _shieldCounter;
        if (_shield == 0) _shieldCounter = 0;
        if (strike > 0) {
          final hit = max(1, (tapDamage * strike).round());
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
      if (_blocksLeft > 0) {
        _blocksLeft--;
        blocked++;
        if (_stats.blockCounter > 0) {
          final hit = max(1, (tapDamage * _stats.blockCounter).round());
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
      if (_hurtHero(dmg)) revived = true;
      _steal();
      if (!_isOver && _stats.thorns > 0) {
        final hit = max(1, (tapDamage * _stats.thorns).round());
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
    if (balance.isBossStage(stage)) {
      return EnemyCatalog.bossNumber(stage ~/ balance.bossEvery);
    }
    // The first stages always teach plain tapping.
    if (stage <= 2) return EnemyCatalog.pebbleGrub;
    return EnemyCatalog.roll(stage, _random);
  }

  /// Puts [raw] damage on the monster, through a Brood Shield and a Shell
  /// Beetle's shell. [landed] is the hit after the shell (or what the
  /// shield soaked), [dealt] what came off the monster's HP.
  ({int landed, int dealt}) _hitMonster(int raw) {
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
    if (_enemy.trait != EnemyTrait.thief || _gold <= 0 || _isOver) return;
    final amount = min(_gold, EnemyTuning.stealGold);
    _gold -= amount;
    _stolen += amount;
    _enemyEvents.add(
      EnemyEvent(EnemyEventKind.stole, '-$amount gold', amount: amount),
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
        shieldMax: max(1, (tapDamage * EnemyTuning.shieldTaps).round()),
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
  void _onTapSpecial() {
    final s = _special;
    if (s == null || !s.active) return;
    switch (s.move) {
      case BossMove.thornBloom:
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
      case BossMove.groundSlam:
        s.taps++;
        if (s.taps >= s.tapsNeeded) _endSpecial(countered: 'Staggered!');
      case BossMove.emberBreath:
      case BossMove.broodShield:
        break;
    }
  }

  /// True while Ember Breath's weak spot can be tapped.
  bool get weakSpotOpen =>
      _special?.move == BossMove.emberBreath && !_isOver && !_idle;

  /// The player tapped Ember Breath's weak spot: a big sure crit that
  /// stops the breath.
  TapResult tapWeakSpot() {
    if (!weakSpotOpen) return TapResult.ignored;
    _taps++;
    _addCharge(DeckRules.tapCharge);
    _healPerTap();
    final roll = rollDamage(forceCrit: true);
    final damage = (roll.damage * EnemyTuning.weakSpotMultiplier).round();
    _endSpecial(countered: 'Weak spot!');
    _onCrit();
    final hit = _hitMonster(damage);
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
      companionFound: kill.found,
    );
  }

  // ---- Deck cards (0.22.0) ----

  /// Gives the hero upgrade [card] for free (tests and screenshot builds).
  void grantCard(CardDef card) => _addCard(card, paid: 0);

  /// Fills the charge meter (tests and screenshot builds).
  void fillCharge() => _charge = DeckRules.chargeMax.toDouble();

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

  void _healPerTap() {
    for (final b in _buffs) {
      if (b.def.healPerTap > 0) _healShare(b.def.healPerTap);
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

  /// Plays the card in hand slot [i] if the charge meter holds its cost.
  /// The card goes to the bottom of the deck and the top card takes its
  /// place. Null if it can't be played.
  CardPlay? playCard(int i) {
    if (!canPlay(i)) return null;
    final card = _hand[i]!;
    _charge -= card.cost;
    _cardsPlayed++;
    _drawPile.add(card);
    _hand[i] = _drawPile.removeAt(0);

    final power = cardPower(card);
    if (card.chargeBack > 0) _addCharge(card.chargeBack.toDouble());

    var goldGained = 0;
    if (card.gold > 0) goldGained += (card.gold * power).round();
    if (card.goldShare > 0) {
      goldGained += (min(card.goldShareCap, _gold * card.goldShare) * power)
          .round();
    }
    _gold += goldGained;
    _goldEarned += goldGained;
    if (card.bounty > 0) _bounty = max(_bounty, card.bounty * power);
    if (card.shards > 0) _playedShards += (card.shards * power).round();

    final before = _hp;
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
    if (card.freezeSeconds > 0) {
      final seconds =
          card.freezeSeconds * _timeScale(card) * pow(0.5, _freezes);
      _freezes++;
      _frozen = max(_frozen, seconds);
      if (_special != null) _endSpecial(countered: 'Frozen solid!');
      _attackTimer = attackSeconds;
    }
    if (card.stuns) _attackTimer = attackSeconds;
    if (card.burn > 0) {
      _burns.add(
        ActiveBurn(
          card,
          max(1, (tapDamage * card.burn * power * DeckRules.burnTick).round()),
          card.burnSeconds,
        ),
      );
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
    final healed = _hp - before;

    // Companion calls (Whistle, Wild Call). No companion: a spirit bites.
    var damage = 0;
    var crit = false;
    if (card.companionActions > 0) {
      if (companionStats.acts) {
        for (var n = 0; n < card.companionActions; n++) {
          _companionAct();
        }
      } else {
        damage += _hitMonster(
          max(1, (tapDamage * card.spiritBite * power).round()),
        ).landed;
      }
    }
    for (var n = 0; n < card.autoShots && !_isOver && !_idle; n++) {
      _autoAttack(charge: false);
    }
    // Hits come last: a kill moves the run on (and may open the shop).
    if (card.damage > 0 && !_isOver && !_idle) {
      final fresh = _monsterHp >= _monsterMaxHp;
      for (var n = 0; n < card.hits; n++) {
        var mult = card.damage * power;
        if (fresh) mult *= 1 + card.freshMult;
        if (isBoss) mult *= 1 + card.bossMult;
        if (_monsterHp < _monsterMaxHp * DeckRules.executeBelow) {
          mult *= 1 + card.executeMult;
        }
        final roll = rollDamage(forceCrit: card.alwaysCrit);
        if (roll.isCrit) {
          crit = true;
          _onCrit();
        }
        damage += _hitMonster(max(1, (roll.damage * mult).round())).landed;
        if (_monsterHp <= 0) break;
      }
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
        companionFound: kill.found,
      );
    }
    return CardPlay(
      card: card,
      damage: damage,
      isCrit: crit,
      healed: healed,
      goldGained: goldGained,
    );
  }

  /// Buffs run out, burns tick and summons act.
  void _tickCards(double dt) {
    var changed = false;
    for (final b in [..._buffs]) {
      if (b.def.healPerSecond > 0) {
        _healShare(b.def.healPerSecond * min(dt, b.seconds));
      }
      b.seconds -= dt;
      if (b.seconds <= 0) {
        _buffs.remove(b);
        changed = true;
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
    for (final s in [..._summons]) {
      s.seconds -= dt;
      s.timer -= dt;
      while (s.timer <= 0) {
        s.timer += s.def.every;
        if (s.heal > 0) {
          final before = _hp;
          _heal(max(1, (playerMaxHp * s.heal).round()));
          if (_hp > before) {
            _cardHits.add(CardHit(source: s.card, healed: _hp - before));
          }
        }
        if (s.hit > 0 &&
            _cardStrike(s.card, max(1, (tapDamage * s.hit).round()))) {
          return;
        }
      }
      if (s.seconds <= 0) _summons.remove(s);
    }
  }

  /// A burn or summon hits the monster. True if the kill opened the shop
  /// or ended the run (stop ticking).
  bool _cardStrike(PlayCard card, int amount, {bool isBurn = false}) {
    if (_isOver || _idle) return true;
    final hit = _hitMonster(amount);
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
}
