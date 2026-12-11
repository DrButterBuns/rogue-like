import 'dart:math';

import 'balance.dart';
import 'cards.dart';
import 'companions.dart';
import 'meta.dart';
import 'shop.dart';
import 'skills.dart';

/// What happened when the player tapped the monster.
class TapResult {
  const TapResult({
    required this.damage,
    required this.isCrit,
    required this.killed,
    this.isEcho = false,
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

  /// Gold earned from the kill (0 if nothing died).
  final int gold;

  /// True if the kill opened the shop (the run is paused until it closes).
  final bool shopOpened;

  /// A companion freed by this boss kill (unlock it for good), or null.
  final CompanionDef? companionFound;

  static const ignored = TapResult(damage: 0, isCrit: false, killed: false);
}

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

  /// True if a revive (Phoenix Feather) saved the hero during this tick.
  final bool revived;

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
    _gold = meta.startingGold;
    _revivesLeft = meta.revives;
    _hp = playerMaxHp;
    _startStage(1);
  }

  final Balance balance;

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

  /// The hero's HP right now.
  int get hp => _hp;

  /// The hero's max HP, with Thick Hide and card bonuses.
  int get playerMaxHp => max(
    1,
    (balance.playerBaseHp * (1 + meta.maxHpBonus) + _stats.bonusMaxHp).round(),
  );

  /// Seconds until the monster attacks next.
  double get attackTimer => _attackTimer;

  /// Seconds between the current monster's attacks, slowed by cards and
  /// armor.
  double get attackSeconds =>
      balance.attackSecondsForStage(_stage) *
      (1 + _stats.attackSlow + meta.attackSlow);

  /// Blocks left this stage (Buckler).
  int get blocksLeft => _blocksLeft;

  /// Revives left this run (Phoenix Feather).
  int get revivesLeft => _revivesLeft;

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
        (lastStandActive ? meta.skills.lastStandReduction : 0),
  );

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
    balance.critChance +
        _stats.critChanceBonus +
        meta.critChanceBonus +
        companionStats.critChance,
  );
  double get critMultiplier =>
      balance.critMultiplier +
      _stats.critMultiplierBonus +
      companionStats.critMultiplier;

  /// Average tap damage before spread and crits, with card and armor
  /// bonuses (they add together).
  double get tapDamage {
    var dmg =
        balance.baseTapDamage * (1 + _stats.damageBonus + meta.damageBonus);
    if (isBoss) dmg *= 1 + _stats.bossDamageBonus;
    if (executeActive) dmg *= 1 + meta.skills.executeBonus;
    return dmg;
  }

  /// True while Executioner adds damage (skill tree, monster low on HP).
  bool get executeActive =>
      meta.skills.executeBonus > 0 &&
      _monsterHp < _monsterMaxHp * SkillBonuses.executeBelow;

  /// Damage carried into the next monster by Overkill this run.
  int get overkillDamage => _overkillDamage;
  int _overkillDamage = 0;

  /// The highest stage the player cleared (0 if they never killed a monster).
  int get stagesCleared => _stage - 1;

  void _startStage(int stage) {
    _stage = stage;
    _monsterMaxHp = balance.monsterHpForStage(stage);
    _monsterHp = _monsterMaxHp;
    _attackTimer = attackSeconds;
    _blocksLeft = blocksPerStage;
  }

  /// Blocks at the start of every stage (Buckler, Iron Guard).
  int get blocksPerStage => _stats.blocksPerStage + meta.skills.blocksPerStage;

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
    final overflow = roll.damage - dealt;
    final kill = _killMonster();
    if (meta.skills.overkill && overflow > 0) {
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
      gold: kill.gold,
      shopOpened: kill.shopOpened,
      companionFound: kill.found,
    );
  }

  /// The monster just died: pay gold, maybe free a companion, move on to
  /// the next stage and maybe open the shop.
  ({int gold, bool shopOpened, CompanionDef? found}) _killMonster() {
    _kills++;
    CompanionDef? found;
    if (isBoss) {
      _bossesKilled++;
      if (_findable.isNotEmpty && _random.nextDouble() < companionFindChance) {
        found = _findable.removeAt(_random.nextInt(_findable.length));
        _found.add(found);
      }
    }
    final cleared = _stage;
    final gold = goldForKill(cleared);
    _gold += gold;
    _goldEarned += gold;
    final healOnKill = _stats.healOnKill + meta.skills.healOnKill;
    if (healOnKill > 0) {
      _heal((playerMaxHp * healOnKill).round());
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
        priceDiscount: meta.skills.cardDiscount,
        freeRerolls: meta.skills.freeRerolls,
        extraOffers: meta.skills.extraShopOffers,
      );
      _heal((playerMaxHp * balance.shopHealFraction).round());
    }
    return (gold: gold, shopOpened: shopOpened, found: found);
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
            (1 + _stats.goldBonus + meta.goldBonus + companionStats.goldBonus))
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

  final List<CompanionAction> _companionActions = [];

  /// What the companion did since the last call (attacks and heals), for
  /// the screen. Clears the list.
  List<CompanionAction> takeCompanionActions() {
    final out = [..._companionActions];
    _companionActions.clear();
    return out;
  }

  void _tickCompanion(double dt) {
    if (!companionStats.acts) return;
    var time = dt;
    while (!inShop && _companionTimer <= time) {
      time -= _companionTimer;
      _companionTimer = companionStats.actionSeconds;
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
    if (!inShop) _companionTimer -= time;
  }

  /// Closes the shop and starts the next fight. The monster's attack timer
  /// starts over (with any slow cards just bought).
  void leaveShop() {
    if (_shop == null) return;
    _shop = null;
    _attackTimer = attackSeconds;
    _blocksLeft = blocksPerStage;
  }

  /// Advances the monster's attack timer by [dt] seconds. The run ends when
  /// the hero's HP reaches zero.
  ///
  /// The companion acts first (see [takeCompanionActions]). If its attack
  /// opens the shop, the monster's turn is skipped.
  MonsterAttack tick(double dt) {
    if (_isOver || inShop) return MonsterAttack.none;
    _tickCompanion(dt);
    if (inShop) return MonsterAttack.none;
    var hits = 0, damage = 0, blocked = 0;
    var revived = false;
    var attackTime = dt;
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
          _isOver = true;
        }
      }
    }
    if (!_isOver) _attackTimer -= attackTime;
    return MonsterAttack(
      hits: hits,
      damage: damage,
      blocked: blocked,
      revived: revived,
    );
  }
}
