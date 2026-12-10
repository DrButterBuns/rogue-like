import 'dart:math';

import 'balance.dart';

/// What happened when the player tapped the monster.
class TapResult {
  const TapResult({
    required this.damage,
    required this.isCrit,
    required this.killed,
  });

  /// Damage dealt (0 if the tap was ignored because the run is over).
  final int damage;
  final bool isCrit;

  /// True if this tap killed the monster and the run moved to the next stage.
  final bool killed;

  static const ignored = TapResult(damage: 0, isCrit: false, killed: false);
}

/// One run of the game: stages in a row until the timer beats the player.
///
/// Plain Dart so the rules can be tested without a phone. The Flame game
/// calls [tap] when the monster is tapped and [tick] every frame.
class Run {
  Run({this.balance = Balance.standard, Random? random})
    : _random = random ?? Random() {
    _startStage(1);
  }

  final Balance balance;
  final Random _random;

  int _stage = 1;
  int _monsterMaxHp = 0;
  int _monsterHp = 0;
  double _timeLeft = 0;
  int _kills = 0;
  int _taps = 0;
  int _totalDamage = 0;
  bool _isOver = false;

  int get stage => _stage;
  int get monsterMaxHp => _monsterMaxHp;
  int get monsterHp => _monsterHp;
  double get timeLeft => _timeLeft;
  double get stageTime => balance.timeForStage(_stage);
  int get kills => _kills;
  int get taps => _taps;
  int get totalDamage => _totalDamage;
  bool get isOver => _isOver;
  bool get isBoss => balance.isBossStage(_stage);

  /// The highest stage the player cleared (0 if they never killed a monster).
  int get stagesCleared => _stage - 1;

  void _startStage(int stage) {
    _stage = stage;
    _monsterMaxHp = balance.monsterHpForStage(stage);
    _monsterHp = _monsterMaxHp;
    _timeLeft = balance.timeForStage(stage);
  }

  /// Rolls the damage for one tap.
  ({int damage, bool isCrit}) rollDamage() {
    final spread = balance.damageSpread;
    final roll = 1 - spread + _random.nextDouble() * 2 * spread;
    final isCrit = _random.nextDouble() < balance.critChance;
    var damage = balance.baseTapDamage * roll;
    if (isCrit) damage *= balance.critMultiplier;
    return (damage: max(1, damage.round()), isCrit: isCrit);
  }

  /// The player tapped the monster.
  TapResult tap() {
    if (_isOver) return TapResult.ignored;
    final roll = rollDamage();
    _taps++;
    final dealt = min(roll.damage, _monsterHp);
    _totalDamage += dealt;
    _monsterHp -= dealt;
    if (_monsterHp > 0) {
      return TapResult(damage: roll.damage, isCrit: roll.isCrit, killed: false);
    }
    _kills++;
    _startStage(_stage + 1);
    return TapResult(damage: roll.damage, isCrit: roll.isCrit, killed: true);
  }

  /// Advances the stage timer by [dt] seconds. Ends the run at zero.
  void tick(double dt) {
    if (_isOver) return;
    _timeLeft -= dt;
    if (_timeLeft <= 0) {
      _timeLeft = 0;
      _isOver = true;
    }
  }
}
