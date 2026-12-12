import 'dart:math';

import 'balance.dart';
import 'cards.dart';
import 'companions.dart';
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
       _findable = [...findableCompanions] {
    _companionTimer = companionStats.actionSeconds;
    _autoTimer = autoAttackSeconds;
    _gold = meta.startingGold;
    _hp = playerMaxHp;
    _startStage(1);
  }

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
  final List<CardDef> _cards = [];
  final List<CardDef> _basics = [];
  double _autoTimer = 0;
  int _autoDamage = 0;

  // Run-long boosts from surprise rounds.
  double _boonDamage = 0;
  double _boonMaxHp = 0;
  double _boonAutoSpeed = 0;
  int _bonusShards = 0;
  final List<SurpriseReward> _surprises = [];

  /// What was paid for each of [_cards], for selling.
  final List<int> _paid = [];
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
      balance.attackSecondsForStage(_stage) * (1 + attackSlow);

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

  /// Deck cards held, in the order they were bought (at most [cardSlots]).
  List<CardDef> get cards => List.unmodifiable(_cards);

  /// Basic cards bought this run (no limit), in order.
  List<CardDef> get basicCards => List.unmodifiable(_basics);

  /// Most deck cards the hero can hold ([Balance.cardSlots]).
  int get cardSlots => balance.cardSlots;

  /// True when buying a deck card needs a sale first.
  bool get slotsFull => _cards.length >= cardSlots;

  /// What the next basic card costs. Rises with every basic card owned.
  int get basicPrice =>
      _shop?.basicPrice(_basics.length) ?? balance.basicPrice(_basics.length);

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
  int get bonusShards => _bonusShards;

  /// How much faster the hero auto attacks, after the cap (0.2 = 20%).
  double get autoAttackSpeed => min(
    balance.maxAutoAttackSpeed,
    _stats.autoAttackSpeed + meta.autoAttackSpeed + _boonAutoSpeed,
  );

  /// Seconds between the hero's auto attacks.
  double get autoAttackSeconds =>
      balance.autoAttackSeconds / (1 + autoAttackSpeed);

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

  /// Gold that selling the card at [index] of [cards] pays.
  int sellValue(int index) => (_paid[index] * balance.sellFraction).floor();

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
      (bloodlustActive ? _stats.lowHpDamage : 0);

  /// True while Bloodlust adds damage (under half HP).
  bool get bloodlustActive =>
      _stats.lowHpDamage > 0 && _hp < playerMaxHp * CardStats.lowHpBelow;

  /// The combined effect of [cards].
  CardStats get stats => _stats;

  /// The open shop, or null while fighting.
  Shop? get shop => _shop;
  bool get inShop => _shop != null;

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
    return dmg;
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
    _monsterMaxHp = balance.monsterHpForStage(stage);
    _monsterHp = _monsterMaxHp;
    _attackTimer = attackSeconds;
    _blocksLeft = blocksPerStage;
    _firstHitPending = true;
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
    if (_isOver || inShop) return TapResult.ignored;
    _taps++;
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
    final dealt = min(roll.damage, _monsterHp);
    _totalDamage += dealt;
    _monsterHp -= dealt;
    if (_monsterHp > 0) {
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
    if (_stats.critGold > 0) {
      _gold += _stats.critGold;
      _goldEarned += _stats.critGold;
    }
  }

  /// The monster just died: pay gold, maybe free a companion, move on to
  /// the next stage and maybe open the shop.
  ({int gold, bool shopOpened, CompanionDef? found}) _killMonster() {
    _kills++;
    _streak++;
    CompanionDef? found;
    if (isBoss) {
      _bossesKilled++;
      if (_findable.isNotEmpty && _random.nextDouble() < companionFindChance) {
        found = _findable.removeAt(_random.nextInt(_findable.length));
        _found.add(found);
      }
    }
    final cleared = _stage;
    var gold = goldForKill(cleared);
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
        owned: _cards,
        priceDiscount: meta.skills.cardDiscount,
        freeRerolls: meta.skills.freeRerolls,
        extraOffers: meta.skills.extraShopOffers,
        extraBasicOffers: meta.skills.extraBasicOffers,
        restStop: restStop,
      );
      _heal((playerMaxHp * balance.shopHealFraction).round());
    }
    return (gold: gold, shopOpened: shopOpened, found: found);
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
    final deckLeft = [
      for (final c in CardCatalog.deck)
        if (!_cards.contains(c)) c,
    ];
    // No room or nothing left for the Smith: hand out basics instead.
    if (kind == Surprise.smith && (slotsFull || deckLeft.isEmpty)) {
      kind = Surprise.tinker;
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
        final card = deckLeft[_random.nextInt(deckLeft.length)];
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

  /// Adds a card (deck or basic) and updates stats and HP.
  void _addCard(CardDef card, {required int paid}) {
    final oldMax = playerMaxHp;
    if (card.isBasic) {
      _basics.add(card);
    } else {
      _cards.add(card);
      _paid.add(paid);
    }
    _stats = CardStats.of([..._cards, ..._basics]);
    // Extra max HP comes in full, so a Vital Charm also heals.
    if (playerMaxHp > oldMax) _hp += playerMaxHp - oldMax;
    _hp = max(1, min(_hp, playerMaxHp));
  }

  /// Chance a boss kill frees a companion (Beast Lure raises it).
  double get companionFindChance => min(
    1.0,
    balance.companionFindChance * (1 + meta.skills.companionFindBonus),
  );

  /// Gold for killing the monster on [stage], with card and armor bonuses.
  int goldForKill(int stage) => max(
    1,
    (balance.goldForStage(stage) *
            (1 + _stats.goldBonus + meta.goldBonus + companionStats.goldBonus) *
            (balance.isBossStage(stage)
                ? 1 + _stats.bossGoldBonus + meta.skills.bossGoldBonus
                : 1))
        .round(),
  );

  /// Buys the shop offer at [index]. Returns false if it can't be bought
  /// (sold, too expensive, or every card slot is full).
  bool buy(int index) {
    final shop = _shop;
    if (shop == null || index < 0 || index >= shop.offers.length) {
      return false;
    }
    final offer = shop.offers[index];
    if (offer.sold || offer.price > _gold || slotsFull) return false;
    _gold -= offer.price;
    offer.sold = true;
    _addCard(offer.card, paid: offer.price);
    return true;
  }

  /// Buys the basic card offer at [index] for [basicPrice]. Each basic
  /// offer sells once per shop (rerolls bring new ones). Returns false if
  /// it can't be bought.
  bool buyBasic(int index) {
    final shop = _shop;
    if (shop == null || index < 0 || index >= shop.basicOffers.length) {
      return false;
    }
    final offer = shop.basicOffers[index];
    final price = basicPrice;
    if (offer.sold || price > _gold) return false;
    _gold -= price;
    offer.sold = true;
    _addCard(offer.card, paid: price);
    return true;
  }

  /// Sells the card at [index] of [cards] for [sellValue], freeing its
  /// slot. Only in the shop. Returns false if it can't be sold.
  bool sell(int index) {
    if (_shop == null || index < 0 || index >= _cards.length) return false;
    final value = sellValue(index);
    _cards.removeAt(index);
    _paid.removeAt(index);
    _gold += value;
    _stats = CardStats.of([..._cards, ..._basics]);
    _hp = max(1, min(_hp, playerMaxHp));
    return true;
  }

  /// Pays for new shop offers. Returns false if the player can't afford it.
  bool reroll() {
    final shop = _shop;
    if (shop == null || shop.rerollCost > _gold) return false;
    _gold -= shop.rerollCost;
    shop.reroll([..._cards, ..._basics]);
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
    while (!inShop && _companionTimer <= time) {
      time -= _companionTimer;
      _companionTimer = companionActionSeconds;
      _companionAct();
    }
    if (!inShop) _companionTimer -= time;
  }

  /// One companion action (attack and/or heal). Its timer is not touched,
  /// so Pack Tactics adds actions on top of the normal ones.
  void _companionAct() {
    if (!companionStats.acts || inShop || _isOver) return;
    if (companionStats.attackShare > 0) {
      final dmg = companionHitDamage;
      final dealt = min(dmg, _monsterHp);
      _monsterHp -= dealt;
      _totalDamage += dealt;
      _companionDamage += dealt;
      if (_monsterHp <= 0) {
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
    while (!inShop && !_isOver && _autoTimer <= time) {
      time -= _autoTimer;
      _autoTimer = autoAttackSeconds;
      _autoAttack();
    }
    if (!inShop) _autoTimer -= time;
  }

  /// One auto attack: [autoAttackHits] rolls of [Balance.autoAttackDamage]
  /// times tap damage. Crits count like tap crits.
  void _autoAttack() {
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
    final dealt = min(total, _monsterHp);
    _monsterHp -= dealt;
    _totalDamage += dealt;
    _autoDamage += dealt;
    if (_monsterHp <= 0) {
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
    if (_isOver || inShop) return MonsterAttack.none;
    _fightSeconds += dt;
    _monsterSeconds += dt;
    _tickCompanion(dt);
    if (inShop) return MonsterAttack.none;
    _tickAutoAttack(dt);
    if (inShop) return MonsterAttack.none;
    var hits = 0, damage = 0, blocked = 0, counter = 0;
    var revived = false;
    var attackTime = dt;
    while (!_isOver && _attackTimer <= attackTime) {
      attackTime -= _attackTimer;
      _attackTimer = attackSeconds;
      if (_blocksLeft > 0) {
        _blocksLeft--;
        blocked++;
        if (_stats.blockCounter > 0) {
          final hit = max(1, (tapDamage * _stats.blockCounter).round());
          final dealt = min(hit, _monsterHp);
          _monsterHp -= dealt;
          _totalDamage += dealt;
          counter += hit;
          if (_monsterHp <= 0) {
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
      _hp -= dmg;
      _damageTaken += dmg;
      damage += dmg;
      hits++;
      if (_hp <= 0) {
        if (revivesLeft > 0) {
          _revivesUsed++;
          _hp = max(1, (playerMaxHp * balance.secondWindHealFraction).round());
          _healed += _hp;
          revived = true;
        } else {
          _isOver = true;
        }
      }
      if (!_isOver && _stats.thorns > 0) {
        final hit = max(1, (tapDamage * _stats.thorns).round());
        final dealt = min(hit, _monsterHp);
        _monsterHp -= dealt;
        _totalDamage += dealt;
        counter += hit;
        if (_monsterHp <= 0) {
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
    if (!_isOver) _attackTimer -= attackTime;
    return MonsterAttack(
      hits: hits,
      damage: damage,
      blocked: blocked,
      revived: revived,
      counterDamage: counter,
    );
  }
}
