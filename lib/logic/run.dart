import 'dart:math';

import 'balance.dart';
import 'cards.dart';
import 'meta.dart';
import 'shop.dart';

/// What happened when the player tapped the monster.
class TapResult {
  const TapResult({
    required this.damage,
    required this.isCrit,
    required this.killed,
    this.isEcho = false,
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

  /// Gold earned from the kill (0 if nothing died).
  final int gold;

  /// True if the kill opened the shop (the run is paused until it closes).
  final bool shopOpened;

  static const ignored = TapResult(damage: 0, isCrit: false, killed: false);
}

/// Why a run ended.
enum RunEnd { timeUp, defeated }

/// What the monster did to the hero during one [Run.tick]. Usually nothing.
class MonsterAttack {
  const MonsterAttack({
    this.hits = 0,
    this.damage = 0,
    this.blocked = 0,
    this.revived = false,
  });

  /// Attacks that landed (blocked ones not counted).
  final int hits;

  /// HP lost.
  final int damage;

  /// Attacks stopped by a block (Buckler).
  final int blocked;

  /// True if Second Wind saved the hero during this tick.
  final bool revived;

  bool get happened => hits > 0 || blocked > 0;

  static const none = MonsterAttack();
}

/// One run of the game: stages in a row until the hero dies or the timer
/// beats the player.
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
    Random? random,
  }) : _random = random ?? Random() {
    _gold = meta.startingGold;
    _revivesLeft = meta.revives;
    _hp = playerMaxHp;
    _startStage(1);
  }

  final Balance balance;

  /// Permanent upgrades bought between runs.
  final MetaBonuses meta;
  final Random _random;

  int _stage = 1;
  int _monsterMaxHp = 0;
  int _monsterHp = 0;
  double _timeLeft = 0;
  int _kills = 0;
  int _taps = 0;
  int _totalDamage = 0;
  int _bossesKilled = 0;
  bool _isOver = false;
  RunEnd? _endReason;
  int _hp = 0;
  double _attackTimer = 0;
  int _blocksLeft = 0;
  int _revivesLeft = 0;
  int _damageTaken = 0;
  int _healed = 0;
  int _gold = 0;
  int _goldEarned = 0;
  int _shopsVisited = 0;
  Shop? _shop;
  final List<CardDef> _cards = [];
  CardStats _stats = CardStats.none;

  int get stage => _stage;
  int get monsterMaxHp => _monsterMaxHp;
  int get monsterHp => _monsterHp;
  double get timeLeft => _timeLeft;
  double get stageTime => max(
    balance.minStageSeconds,
    balance.timeForStage(_stage) + _stats.bonusSeconds + meta.bonusSeconds,
  );
  int get kills => _kills;
  int get taps => _taps;
  int get totalDamage => _totalDamage;
  int get bossesKilled => _bossesKilled;
  bool get isOver => _isOver;

  /// Why the run ended, or null while it's going.
  RunEnd? get endReason => _endReason;

  /// The hero's HP right now.
  int get hp => _hp;

  /// The hero's max HP, with Thick Hide and card bonuses.
  int get playerMaxHp => max(
    1,
    (balance.playerBaseHp * (1 + meta.maxHpBonus) + _stats.bonusMaxHp).round(),
  );

  /// Seconds until the monster attacks next.
  double get attackTimer => _attackTimer;
  double get attackSeconds => balance.attackSecondsForStage(_stage);

  /// Blocks left this stage (Buckler).
  int get blocksLeft => _blocksLeft;

  /// Second Wind revives left this run.
  int get revivesLeft => _revivesLeft;

  int get damageTaken => _damageTaken;

  /// HP restored this run (kills, shops, cards).
  int get healed => _healed;

  /// Share of incoming damage removed by cards (0.15 = 15%).
  double get damageReduction =>
      min(balance.maxDamageReduction, _stats.damageReduction);

  /// Damage one hit from the current monster deals, after card effects.
  int get monsterDamage => max(
    1,
    (balance.monsterDamageForStage(_stage) *
            (1 + _stats.damageTakenBonus) *
            (1 - damageReduction))
        .round(),
  );
  bool get isBoss => balance.isBossStage(_stage);

  /// Gold in the player's pocket right now.
  int get gold => _gold;

  /// All gold picked up this run, spent or not.
  int get goldEarned => _goldEarned;

  /// Cards bought this run, in the order they were bought.
  List<CardDef> get cards => List.unmodifiable(_cards);

  /// The combined effect of [cards].
  CardStats get stats => _stats;

  /// The open shop, or null while fighting.
  Shop? get shop => _shop;
  bool get inShop => _shop != null;

  double get critChance => min(
    1.0,
    balance.critChance + _stats.critChanceBonus + meta.critChanceBonus,
  );
  double get critMultiplier =>
      balance.critMultiplier + _stats.critMultiplierBonus;

  /// Average tap damage before spread and crits, with card and upgrade
  /// bonuses (they add together).
  double get tapDamage {
    var dmg =
        balance.baseTapDamage * (1 + _stats.damageBonus + meta.damageBonus);
    if (isBoss) dmg *= 1 + _stats.bossDamageBonus;
    return dmg;
  }

  /// The highest stage the player cleared (0 if they never killed a monster).
  int get stagesCleared => _stage - 1;

  void _startStage(int stage) {
    _stage = stage;
    _monsterMaxHp = balance.monsterHpForStage(stage);
    _monsterHp = _monsterMaxHp;
    _timeLeft = stageTime;
    _attackTimer = attackSeconds;
    _blocksLeft = _stats.blocksPerStage;
  }

  void _heal(int amount) {
    final gained = min(amount, playerMaxHp - _hp);
    if (gained <= 0) return;
    _hp += gained;
    _healed += gained;
  }

  /// Rolls the damage for one tap.
  ({int damage, bool isCrit}) rollDamage() {
    final spread = balance.damageSpread;
    final roll = 1 - spread + _random.nextDouble() * 2 * spread;
    final isCrit = _random.nextDouble() < critChance;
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
      final second = rollDamage();
      roll = (
        damage: roll.damage + second.damage,
        isCrit: roll.isCrit || second.isCrit,
      );
    }
    final dealt = min(roll.damage, _monsterHp);
    _totalDamage += dealt;
    _monsterHp -= dealt;
    if (_monsterHp > 0) {
      return TapResult(
        damage: roll.damage,
        isCrit: roll.isCrit,
        killed: false,
        isEcho: echo,
      );
    }
    _kills++;
    if (isBoss) _bossesKilled++;
    final cleared = _stage;
    final gold = goldForKill(cleared);
    _gold += gold;
    _goldEarned += gold;
    if (_stats.healOnKill > 0) {
      _heal((playerMaxHp * _stats.healOnKill).round());
    }
    _startStage(cleared + 1);
    final shopOpened = balance.shopAfterStage(cleared);
    if (shopOpened) {
      _shopsVisited++;
      _shop = Shop(
        number: _shopsVisited,
        balance: balance,
        random: _random,
        owned: _cards,
      );
      _heal((playerMaxHp * balance.shopHealFraction).round());
    }
    return TapResult(
      damage: roll.damage,
      isCrit: roll.isCrit,
      killed: true,
      isEcho: echo,
      gold: gold,
      shopOpened: shopOpened,
    );
  }

  /// Gold for killing the monster on [stage], with card and upgrade bonuses.
  int goldForKill(int stage) => max(
    1,
    (balance.goldForStage(stage) * (1 + _stats.goldBonus + meta.goldBonus))
        .round(),
  );

  /// Buys the shop offer at [index]. Returns false if it can't be bought.
  bool buy(int index) {
    final shop = _shop;
    if (shop == null || index < 0 || index >= shop.offers.length) {
      return false;
    }
    final offer = shop.offers[index];
    if (offer.sold || offer.price > _gold) return false;
    _gold -= offer.price;
    offer.sold = true;
    final oldMax = playerMaxHp;
    _cards.add(offer.card);
    _stats = CardStats.of(_cards);
    // Extra max HP comes in full, so a Vital Charm also heals.
    if (playerMaxHp > oldMax) _hp += playerMaxHp - oldMax;
    _hp = min(_hp, playerMaxHp);
    return true;
  }

  /// Pays for new shop offers. Returns false if the player can't afford it.
  bool reroll() {
    final shop = _shop;
    if (shop == null || shop.rerollCost > _gold) return false;
    _gold -= shop.rerollCost;
    shop.reroll(_cards);
    return true;
  }

  /// Closes the shop and starts the next stage with a full timer (including
  /// any time cards just bought).
  void leaveShop() {
    if (_shop == null) return;
    _shop = null;
    _timeLeft = stageTime;
    _attackTimer = attackSeconds;
    _blocksLeft = _stats.blocksPerStage;
  }

  /// Advances the stage timer and the monster's attack timer by [dt]
  /// seconds. The run ends when the hero's HP or the timer reaches zero.
  MonsterAttack tick(double dt) {
    if (_isOver || inShop) return MonsterAttack.none;
    var hits = 0, damage = 0, blocked = 0;
    var revived = false;
    // Attacks that land before the timer runs out still count.
    var attackTime = min(dt, _timeLeft);
    while (!_isOver && _attackTimer <= attackTime) {
      attackTime -= _attackTimer;
      _attackTimer = attackSeconds;
      if (_blocksLeft > 0) {
        _blocksLeft--;
        blocked++;
        continue;
      }
      final dmg = min(monsterDamage, _hp);
      _hp -= dmg;
      _damageTaken += dmg;
      damage += dmg;
      hits++;
      if (_hp <= 0) {
        if (_revivesLeft > 0) {
          _revivesLeft--;
          _hp = max(1, (playerMaxHp * balance.secondWindHealFraction).round());
          _healed += _hp;
          revived = true;
        } else {
          _end(RunEnd.defeated);
        }
      }
    }
    if (!_isOver) {
      _attackTimer -= attackTime;
      _timeLeft -= dt;
      if (_timeLeft <= 0) {
        _timeLeft = 0;
        _end(RunEnd.timeUp);
      }
    }
    return MonsterAttack(
      hits: hits,
      damage: damage,
      blocked: blocked,
      revived: revived,
    );
  }

  void _end(RunEnd reason) {
    _isOver = true;
    _endReason = reason;
  }
}
