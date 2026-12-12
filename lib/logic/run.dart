import 'dart:math';

import 'balance.dart';
import 'cards.dart';
import 'companions.dart';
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

/// What firing a special ability did (see [Run.useAbility]).
class AbilityResult {
  const AbilityResult({
    required this.ability,
    this.damage = 0,
    this.healed = 0,
    this.killed = false,
    this.gold = 0,
    this.shopOpened = false,
    this.companionFound,
  });

  final Ability ability;

  /// Damage dealt (Meteor, Shatter).
  final int damage;

  /// HP restored (Aegis).
  final int healed;
  final bool killed;
  final int gold;
  final bool shopOpened;
  final CompanionDef? companionFound;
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
    this.autoAdvance = true,
    this.hero,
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
       _findable = [...findableCompanions] {
    _companionTimer = companionStats.actionSeconds;
    _autoTimer = autoAttackSeconds;
    _gold = meta.startingGold;
    _hp = playerMaxHp;
    _startStage(firstStage);
    if (hero case final h?) {
      _addCard(h.signature, paid: 0);
      _charge = abilityChargeNeeded * min(1.0, meta.skills.startCharge);
    }
  }

  /// True: a kill moves straight on to the next monster (tests, the
  /// simulator). False (the real game, 0.21.0): the run waits on a
  /// cleared stage until [nextStage], so the player can take a breath and
  /// stray taps can't land in the shop.
  final bool autoAdvance;

  /// The hero playing this run, or null (tests). The hero's stats and tree
  /// come in through [meta]; this only hands them their signature ability.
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

  // Special abilities (0.17.0).
  double _charge = 0;
  double _frozen = 0;
  double _frenzy = 0;
  double _rampage = 0;
  int _aegis = 0;
  int _abilitiesUsed = 0;

  /// Golden Touch gold paid on the current monster (capped).
  int _critGoldThisMonster = 0;

  /// The ability card held, or null. At most one at a time.
  CardDef? get abilityCard {
    for (final c in _cards) {
      if (c.isAbility) return c;
    }
    return null;
  }

  /// The ability held, or null.
  Ability? get ability => abilityCard?.ability;

  /// Charge built up so far (0 to [abilityChargeNeeded]).
  double get abilityCharge => _charge;

  /// Charge the held ability needs (0 without one).
  int get abilityChargeNeeded => ability?.charge ?? 0;

  /// 0..1, how full the ability meter is.
  double get abilityProgress => abilityChargeNeeded == 0
      ? 0
      : (_charge / abilityChargeNeeded).clamp(0.0, 1.0);

  /// True when the ability can be fired.
  bool get abilityReady =>
      ability != null && _charge >= abilityChargeNeeded && !_isOver && !_idle;

  /// Seconds the monster stays frozen (Frost Nova).
  double get frozenSeconds => _frozen;
  bool get isFrozen => _frozen > 0;

  /// Seconds of Frenzy left.
  double get frenzySeconds => _frenzy;
  bool get frenzyActive => _frenzy > 0;

  /// Seconds of Rampage left (Berserker).
  double get rampageSeconds => _rampage;
  bool get rampageActive => _rampage > 0;

  /// Hits the Aegis will still block.
  int get aegisLeft => _aegis;

  /// Abilities fired this run.
  int get abilitiesUsed => _abilitiesUsed;

  /// True while the held ability's own effect is still going (frozen
  /// monster, Frenzy, Rampage, Aegis or Shield Bash blocks left). The meter doesn't fill then, so
  /// an ability can't be fired again before the last one wears off
  /// (0.21.0: Frost Nova could freeze a monster forever).
  bool get abilityEffectActive => switch (ability) {
    Ability.frostNova => _frozen > 0,
    Ability.frenzy => _frenzy > 0,
    Ability.aegis || Ability.shieldBash => _aegis > 0,
    Ability.rampage => _rampage > 0,
    _ => false,
  };

  void _addCharge(double amount) {
    if (ability == null || abilityEffectActive) return;
    _charge = min(
      abilityChargeNeeded.toDouble(),
      _charge + amount * (1 + meta.skills.chargeRate),
    );
  }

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

  /// Extra Shards paid when this run ends: Shard Cache surprises plus
  /// Shard cards (0.21.0).
  int get bonusShards => _bonusShards + cardShards;

  /// Shards the Shard cards add when the run ends. Challenge runs pay no
  /// run Shards, so the cards don't show there.
  int get cardShards {
    if (finalStage != null) return 0;
    final perKills = _stats.shardsPerKills > 0
        ? _kills ~/ _stats.shardsPerKills
        : 0;
    final base = shardsForRun(
      stageReached: _stage,
      bossesKilled: _bossesKilled,
    );
    return perKills +
        _stats.shardsPerBoss * _bossesKilled +
        (base * _stats.runShardBonus).round();
  }

  /// How much faster the hero auto attacks, after the cap (0.2 = 20%).
  double get autoAttackSpeed => min(
    balance.maxAutoAttackSpeed,
    _stats.autoAttackSpeed + meta.autoAttackSpeed + _boonAutoSpeed,
  );

  /// Seconds between the hero's auto attacks.
  double get autoAttackSeconds =>
      balance.autoAttackSeconds /
      (1 + autoAttackSpeed) /
      (frenzyActive ? 2 : 1);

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

  /// True while the run waits on a cleared stage for [nextStage].
  bool get awaitingNext => _cleared;
  bool _cleared = false;

  /// What [nextStage] will lead to: the shop, or just the next monster.
  bool get nextOpensShop =>
      _cleared &&
      (balance.isSurpriseStage(_stage + 1) || balance.shopAfterStage(_stage));

  /// Shop open or stage cleared: nothing fights.
  bool get _idle => _shop != null || _cleared;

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
    if (frenzyActive) dmg *= AbilityTuning.frenzyDamage;
    if (rampageActive) dmg *= AbilityTuning.rampageDamage;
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
    _critGoldThisMonster = 0;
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
    _addCharge(1);
    if (rampageActive) {
      _heal((playerMaxHp * AbilityTuning.rampageHealPct / 100).round());
    }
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
        _critGoldThisMonster < CardStats.maxCritGoldPerMonster) {
      final gold = min(
        _stats.critGold,
        CardStats.maxCritGoldPerMonster - _critGoldThisMonster,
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
    if (!autoAdvance) {
      _cleared = true;
      return (gold: gold, shopOpened: false, found: found);
    }
    return (gold: gold, shopOpened: _advance(), found: found);
  }

  /// Moves on from a cleared stage (the "Next stage" button). True if the
  /// shop opened. Does nothing unless [awaitingNext].
  bool nextStage() {
    if (!_cleared || _isOver) return false;
    _cleared = false;
    _autoTimer = autoAttackSeconds;
    return _advance();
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
        catalog: _deckCatalog,
        basics: _basicCatalog,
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

  /// Deck cards the shop and the Smith can offer. Shard cards are left
  /// out of challenge runs, where they would pay nothing.
  List<CardDef> get _deckCatalog => finalStage == null
      ? CardCatalog.deck
      : [
          for (final c in CardCatalog.deck)
            if (!c.paysShards) c,
        ];

  List<CardDef> get _basicCatalog => finalStage == null
      ? CardCatalog.basics
      : [
          for (final c in CardCatalog.basics)
            if (!c.paysShards) c,
        ];

  /// Picks and applies a random surprise reward (every one is good).
  SurpriseReward _rollSurprise() {
    var kind = Surprise.values[_random.nextInt(Surprise.values.length)];
    // Challenge runs pay no run Shards: no Shard Cache or Shard cards.
    while (finalStage != null && kind == Surprise.shardCache) {
      kind = Surprise.values[_random.nextInt(Surprise.values.length)];
    }
    final deckLeft = [
      for (final c in _deckCatalog)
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
            _basicCatalog[_random.nextInt(_basicCatalog.length)],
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

  /// Extra gold from kills, all sources added up, after the cap
  /// ([Balance.maxGoldBonus]). Philosopher's Stone can push it below 0.
  double get goldBonus => min(
    Balance.maxGoldBonus,
    _stats.goldBonus + meta.goldBonus + companionStats.goldBonus,
  );

  /// Gold for killing the monster on [stage], with card and armor bonuses.
  int goldForKill(int stage) => max(
    1,
    (balance.goldForStage(stage) *
            (1 + goldBonus) *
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
    // A new ability starts its meter from empty.
    if (_cards[index].isAbility) _charge = 0;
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
    if (charge) _addCharge(AbilityTuning.autoCharge.toDouble());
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
    if (_frenzy > 0) _frenzy = max(0, _frenzy - dt);
    if (_rampage > 0) _rampage = max(0, _rampage - dt);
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
      if (_aegis > 0) {
        _aegis--;
        blocked++;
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
        if (_useAegis()) return;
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
        if (_useAegis()) return;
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
    _addCharge(1);
    if (rampageActive) {
      _heal((playerMaxHp * AbilityTuning.rampageHealPct / 100).round());
    }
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

  // ---- Special abilities (0.17.0) ----

  /// Gives the hero [card] for free (tests and screenshot builds).
  void grantCard(CardDef card) => _addCard(card, paid: 0);

  /// Fills the ability meter (tests and screenshot builds).
  void fillAbility() => _addCharge(abilityChargeNeeded.toDouble());

  /// Spends one Aegis block on a special's hit. True if it was blocked.
  bool _useAegis() {
    if (_aegis <= 0) return false;
    _aegis--;
    _enemyEvents.add(const EnemyEvent(EnemyEventKind.countered, 'Aegis!'));
    return true;
  }

  /// Buys the shop's ability offer. A held ability is sold first (for
  /// [sellValue]), so this swaps one for the other. Returns false if it
  /// can't be bought.
  bool buyAbility() {
    final offer = _shop?.abilityOffer;
    if (offer == null || offer.sold) return false;
    final held = _cards.indexWhere((c) => c.isAbility);
    final refund = held >= 0 ? sellValue(held) : 0;
    if (offer.price > _gold + refund) return false;
    if (held < 0 && slotsFull) return false;
    if (held >= 0) sell(held);
    _gold -= offer.price;
    offer.sold = true;
    _addCard(offer.card, paid: offer.price);
    return true;
  }

  /// Fires the held ability once its meter is full. Null if it isn't
  /// ready. The meter starts over from empty.
  AbilityResult? useAbility() {
    final a = ability;
    if (a == null || !abilityReady) return null;
    _charge = 0;
    _abilitiesUsed++;
    switch (a) {
      case Ability.meteor:
        return _abilityHit(
          a,
          max(1, (tapDamage * AbilityTuning.meteorDamage).round()),
        );
      case Ability.shatter:
        if (_armorLeft > 0) {
          _armorLeft = 0;
          _enemyEvents.add(
            const EnemyEvent(EnemyEventKind.armorBroken, 'Shell shattered!'),
          );
        }
        if (_special != null) {
          _special!.shieldHp = 0;
          _endSpecial(countered: 'Shattered!');
        }
        return _abilityHit(
          a,
          max(1, (tapDamage * AbilityTuning.shatterDamage).round()),
        );
      case Ability.frostNova:
        _frozen = AbilityTuning.frostSeconds.toDouble();
        if (_special != null) _endSpecial(countered: 'Frozen solid!');
        _attackTimer = attackSeconds;
        return AbilityResult(ability: a);
      case Ability.aegis:
        _aegis = AbilityTuning.aegisBlocks;
        final before = _hp;
        _heal((playerMaxHp * AbilityTuning.aegisHealPct / 100).round());
        return AbilityResult(ability: a, healed: _hp - before);
      case Ability.frenzy:
        _frenzy = AbilityTuning.frenzySeconds.toDouble();
        // The faster auto attack starts now, not after the old wait.
        _autoTimer = min(_autoTimer, autoAttackSeconds);
        return AbilityResult(ability: a);
      case Ability.shieldBash:
        _aegis = max(_aegis, AbilityTuning.bashBlocks);
        return _abilityHit(
          a,
          max(1, (tapDamage * AbilityTuning.bashDamage).round()),
        );
      case Ability.volley:
        // The shots show up through takeAutoAttacks like normal ones, and
        // stop at the first kill (one volley, one monster).
        final stageBefore = _stage;
        for (var i = 0; i < AbilityTuning.volleyShots; i++) {
          if (_isOver || _idle || _stage != stageBefore) break;
          _autoAttack(charge: false);
        }
        return AbilityResult(ability: a);
      case Ability.rampage:
        _rampage = AbilityTuning.rampageSeconds.toDouble();
        return AbilityResult(ability: a);
      case Ability.wildCall:
        if (!companionStats.acts) {
          return _abilityHit(
            a,
            max(1, (tapDamage * AbilityTuning.wildCallBite).round()),
          );
        }
        final stageBefore = _stage;
        for (var i = 0; i < AbilityTuning.wildCallActions; i++) {
          if (_isOver || _idle || _stage != stageBefore) break;
          _companionAct();
        }
        return AbilityResult(ability: a);
    }
  }

  AbilityResult _abilityHit(Ability a, int damage) {
    final hit = _hitMonster(damage);
    if (_monsterHp > 0 || _trySplit()) {
      return AbilityResult(ability: a, damage: hit.landed);
    }
    final kill = _killMonster();
    return AbilityResult(
      ability: a,
      damage: hit.landed,
      killed: true,
      gold: kill.gold,
      shopOpened: kill.shopOpened,
      companionFound: kill.found,
    );
  }
}
