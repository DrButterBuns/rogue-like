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

/// One run of the game: stages in a row until the timer beats the player.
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
    _cards.add(offer.card);
    _stats = CardStats.of(_cards);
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
  }

  /// Advances the stage timer by [dt] seconds. Ends the run at zero.
  void tick(double dt) {
    if (_isOver || inShop) return;
    _timeLeft -= dt;
    if (_timeLeft <= 0) {
      _timeLeft = 0;
      _isOver = true;
    }
  }
}
