/// A balance simulator: a model player who plays runs, challenges and
/// whole days of the game, so the pacing numbers can be checked without a
/// phone (`dart run tool/pacing_report.dart`, and test/logic/pacing_test.dart).
///
/// It plays through the real rules ([Run], [MetaProgress]); nothing here is
/// a copy of a formula. The app never imports this file.
///
/// The model player is a fair, average one:
/// - taps [SimPlayer.tapsPerSecond] times a second, and reacts to boss
///   specials (stops tapping during Thorn Bloom, taps Ember Breath's weak
///   spot after about a second);
/// - plays a deck card as soon as the charge meter holds its cost, leftmost
///   first, but keeps Guard cards for when it is hurt (under 70% HP)
///   unless the whole hand is Guard cards;
/// - in the shop, buys upgrades for its deck's card types first, then any
///   others, while gold lasts; never rerolls;
/// - builds its deck from the rarest cards it owns, and buys a Card Pack
///   when nothing else is worth saving for (or a Big Pack once rich);
/// - between runs, saves for the cheapest next skill node or companion
///   level; when neither is open, buys an armor shop piece rarer than
///   what it wears, and when there is none of those, the best chest it
///   can afford;
/// - plays [SimPlayer.minutesPerDay] minutes a day, alternating endless
///   runs and attempts at the next Challenge Road challenge.
library;

import 'dart:math';

import 'armor.dart';
import 'deck.dart';
import 'challenges.dart';
import 'companions.dart';
import 'enemies.dart';
import 'meta.dart';
import 'run.dart';
import 'heroes.dart';
import 'skills.dart';

/// How the model player plays.
class SimPlayer {
  const SimPlayer({
    this.tapsPerSecond = 4,
    this.minutesPerDay = 45,
    this.secondsPerShop = 8,
    this.secondsPerRun = 20,
    this.maxFightSeconds = 1800,
  });

  final double tapsPerSecond;

  /// Time played each day (fights, shops and menus).
  final double minutesPerDay;

  /// Time spent in each shop visit.
  final double secondsPerShop;

  /// Menus, result screen and buying between runs.
  final double secondsPerRun;

  /// A run that lasts longer than this stops (it would be a balance bug).
  final double maxFightSeconds;
}

/// What one simulated run did.
class SimRun {
  const SimRun({
    required this.stage,
    required this.bosses,
    required this.fightSeconds,
    required this.shops,
    required this.won,
    required this.hpShare,
    required this.goldEarned,
    required this.tapDamageAtEnd,
    required this.bonusShards,
    required this.timedOut,
    required this.found,
    this.cardsFound = const [],
  });

  /// Stage the run ended on.
  final int stage;
  final int bosses;
  final double fightSeconds;
  final int shops;
  final bool won;
  final double hpShare;
  final int goldEarned;

  /// Average tap damage when the run ended (for snowball checks).
  final double tapDamageAtEnd;
  final int bonusShards;
  final bool timedOut;
  final List<CompanionDef> found;
  final List<PlayCard> cardsFound;
}

/// Plays one run with the model player's shop habits.
SimRun simulateRun(
  Run run, {
  SimPlayer player = const SimPlayer(),
  double dt = 0.05,
}) {
  final tapEvery = 1 / player.tapsPerSecond;
  var tapClock = 0.0;
  var shops = 0;
  while (!run.isOver && run.fightSeconds < player.maxFightSeconds) {
    if (run.inShop) {
      shops++;
      _shop(run);
      run.leaveShop();
      continue;
    }
    tapClock += dt;
    while (tapClock >= tapEvery && !run.isOver && !run.inShop) {
      tapClock -= tapEvery;
      final special = run.special;
      // Boss specials: the model player reacts like an average player
      // who has learned them (0.15.0). It stops tapping while thorns are
      // up, and taps the weak spot about a second after it shows.
      if (special != null &&
          special.move == BossMove.thornBloom &&
          special.active) {
        continue;
      }
      if (special != null &&
          special.move == BossMove.emberBreath &&
          special.progress >= 0.4) {
        run.tapWeakSpot();
        continue;
      }
      run.tap();
    }
    if (!run.isOver && !run.inShop) _playCards(run);
    if (!run.isOver && !run.inShop) run.tick(dt);
  }
  return SimRun(
    stage: run.stage,
    bosses: run.bossesKilled,
    fightSeconds: run.fightSeconds,
    shops: shops,
    won: run.won,
    hpShare: run.hp / run.playerMaxHp,
    goldEarned: run.goldEarned,
    tapDamageAtEnd: run.tapDamage,
    bonusShards: run.bonusShards,
    timedOut: !run.isOver,
    found: run.companionsFound,
    cardsFound: run.cardsFound,
  );
}

/// Plays deck cards the way the model player does.
void _playCards(Run run) {
  final hand = run.hand;
  final hurt = run.hp < run.playerMaxHp * 0.7;
  final allGuard = hand.nonNulls.every((c) => c.type == DeckType.guard);
  // Cards cost nothing (0.24.0): when the timer allows, play the rarest
  // card in hand (Guard only when hurt).
  var best = -1;
  for (var i = 0; i < hand.length; i++) {
    final c = hand[i];
    if (c == null || !run.canPlay(i)) continue;
    if (c.type == DeckType.guard && !hurt && !allGuard) continue;
    if (best < 0 || c.rarity.index > hand[best]!.rarity.index) best = i;
  }
  if (best >= 0) run.playCard(best);
}

void _shop(Run run) {
  final shop = run.shop!;
  final order = [for (var i = 0; i < shop.offers.length; i++) i]
    ..sort((a, b) {
      final fa = shop.fitsDeck(shop.offers[a].card) ? 0 : 1;
      final fb = shop.fitsDeck(shop.offers[b].card) ? 0 : 1;
      return fa.compareTo(fb);
    });
  for (final i in order) {
    run.buy(i);
  }
}

/// A model player's whole save, played day by day.
class SimCareer {
  SimCareer({this.player = const SimPlayer(), int seed = 1})
    : random = Random(seed),
      meta = MetaProgress();

  final SimPlayer player;
  final Random random;
  final MetaProgress meta;

  /// Minutes played so far.
  double minutes = 0;
  int days = 0;
  int endlessRuns = 0;
  int challengeAttempts = 0;
  int shardsEarned = 0;
  int shardsSpent = 0;

  /// Longest run fight so far, in seconds.
  double longestFight = 0;
  bool anyTimedOut = false;
  String timedOutAt = '';

  /// Day each challenge was first beaten (challenge number -> day).
  final Map<int, int> challengeDay = {};

  /// Day each best stage was first reached (stage -> day).
  final Map<int, int> stageDay = {};

  /// Day each skill node count was reached (count -> day).
  final Map<int, int> skillDay = {};

  /// Failed attempts at the current challenge in a row.
  int _challengeFails = 0;
  int _farmRuns = 0;

  /// Plays one day.
  void playDay() {
    days++;
    final end = minutes + player.minutesPerDay;
    var nextIsChallenge = false;
    while (minutes < end) {
      final next = _nextChallenge();
      if (nextIsChallenge && next != null && _challengeFails < 3) {
        _playChallenge(next);
      } else {
        _playEndless();
      }
      nextIsChallenge = !nextIsChallenge;
      // After a few failed tries the player farms a while, then tries
      // the road again.
      if (_challengeFails >= 3 && ++_farmRuns >= 6) {
        _challengeFails = 0;
        _farmRuns = 0;
      }
      _spend();
    }
    // A new day: the player tries the road again.
    _challengeFails = 0;
  }

  ChallengeDef? _nextChallenge() {
    for (final c in ChallengeCatalog.all) {
      if (meta.challengeStars(c) == 0) {
        return meta.challengeUnlocked(c) ? c : null;
      }
    }
    return null;
  }

  void _account(SimRun r) {
    minutes +=
        (r.fightSeconds +
            r.shops * player.secondsPerShop +
            player.secondsPerRun) /
        60;
    longestFight = max(longestFight, r.fightSeconds);
    if (r.timedOut && !anyTimedOut) {
      timedOutAt = 'day $days stage ${r.stage} hp ${r.hpShare}';
    }
    anyTimedOut = anyTimedOut || r.timedOut;
    for (final c in r.found) {
      meta.unlockCompanion(c);
    }
    for (final c in r.cardsFound) {
      meta.addCard(c);
    }
    _buildDeck();
  }

  void _playEndless() {
    endlessRuns++;
    final r = simulateRun(
      Run(
        meta: meta.bonuses,
        hero: meta.hero,
        deck: meta.deckForRun,
        findableCards: meta.lockedCards,
        companion: meta.companionForRun,
        findableCompanions: meta.lockedCompanions,
        random: random,
      ),
      player: player,
    );
    _account(r);
    for (var s = meta.bestStage + 1; s <= r.stage; s++) {
      stageDay.putIfAbsent(s, () => days);
    }
    shardsEarned += meta.finishRun(
      stageReached: r.stage,
      bossesKilled: r.bosses,
      bonusShards: r.bonusShards,
    );
  }

  void _playChallenge(ChallengeDef c) {
    challengeAttempts++;
    final r = simulateRun(
      Run(
        balance: c.balance,
        meta: meta.bonuses,
        hero: meta.hero,
        deck: meta.deckForRun,
        companion: c.allowsCompanion ? meta.companionForRun : null,
        findableCompanions: meta.lockedCompanions,
        finalStage: ChallengeDef.levels,
        random: random,
      ),
      player: player,
    );
    _account(r);
    final out = meta.finishChallenge(
      challenge: c,
      won: r.won,
      hpShare: r.hpShare,
      fightSeconds: r.fightSeconds,
      stageReached: r.stage,
      bossesKilled: r.bosses,
      bonusShards: r.bonusShards,
      random: random,
    );
    shardsEarned += out.totalShards;
    _challengeFails = r.won ? 0 : _challengeFails + 1;
    if (r.won) challengeDay.putIfAbsent(c.number, () => days);
  }

  /// The armor shop's stock for the current part of the day (4 windows).
  List<ArmorDef> get _armorStock {
    final window =
        (days - 1) * 4 +
        ((minutes % player.minutesPerDay) * 4 ~/ max(1, player.minutesPerDay));
    return ArmorShop.offersFor(window + 1000);
  }

  /// Spends Shards on the cheapest useful thing until nothing is
  /// affordable.
  bool _packBought = false;

  void _spend() {
    _packBought = false;
    while (true) {
      final options = <(int, void Function())>[];
      // Skill tree: the next node of each branch.
      // The model player sticks with the Knight (the biggest tree).
      for (final b in HeroCatalog.knight.branches) {
        for (final n in SkillCatalog.branch(b)) {
          if (meta.ownsSkill(n)) continue;
          final state = meta.skillState(n);
          if (state == SkillState.available ||
              state == SkillState.tooExpensive) {
            options.add((n.cost, () => meta.buySkill(n)));
          }
          break;
        }
      }
      // Companion: unlock the Ember Fox, then level the one in use.
      final active = meta.activeCompanion;
      if (active == null) {
        final fox = CompanionCatalog.emberFox;
        options.add((fox.unlockCost, () => meta.buyCompanion(fox)));
      } else {
        final cost = meta.companionNextCost(active);
        if (cost != null) {
          options.add((cost, () => meta.buyCompanion(active)));
        }
      }
      // Armor shop: a piece rarer than what is worn in its slot, once the
      // skill tree and companion have nothing to save for.
      if (options.isEmpty) {
        for (final a in _armorStock) {
          final worn = meta.equippedIn(a.slot);
          if (meta.ownsArmor(a)) continue;
          if (worn != null && worn.rarity.index >= a.rarity.index) continue;
          options.add((ArmorShop.priceOf(a), () => meta.buyArmor(a)));
        }
      }
      // Chests: only once nothing else is left to buy, the best one
      // affordable.
      if (options.isEmpty && meta.armor.length < ArmorCatalog.all.length) {
        for (final c in ChestCatalog.all.reversed) {
          if (c.cost <= meta.shards) {
            options.add((c.cost, () => meta.openChest(c, random)));
            break;
          }
        }
      }
      // Card packs: bought with Shards well over what the cheapest skill
      // or companion level needs (one pack per spending trip).
      final target = options.isEmpty ? 0 : options.map((o) => o.$1).reduce(min);
      if (!_packBought && meta.lockedCards.isNotEmpty) {
        final pack = meta.shards - target >= CardPack.big.cost * 3
            ? CardPack.big
            : CardPack.basic;
        if (meta.shards - target >= pack.cost * 2) {
          options.add((0, () => meta.openPack(pack, random)));
          _packBought = true;
        }
      }
      final affordable = [
        for (final o in options)
          if (o.$1 <= meta.shards) o,
      ]..sort((a, b) => a.$1.compareTo(b.$1));
      if (affordable.isEmpty) return;
      final before = meta.shards;
      affordable.first.$2();
      if (meta.shards >= before) return; // Nothing was bought.
      _buildDeck();
      shardsSpent += before - meta.shards;
      skillDay.putIfAbsent(meta.skills.length, () => days);
    }
  }

  /// The model player's deck: its rarest cards (catalog order breaks
  /// ties).
  void _buildDeck() {
    final best = [...meta.collection]
      ..sort((a, b) => b.rarity.index.compareTo(a.rarity.index));
    for (final c in meta.deck) {
      meta.removeFromDeck(c);
    }
    for (final c in best.take(DeckRules.deckSize)) {
      meta.addToDeck(c);
    }
  }

  /// Share of the skill tree owned (0..1).
  double get skillShare => meta.skills.length / SkillCatalog.knight.length;

  /// Share of the armor owned (0..1).
  double get armorShare => meta.armor.length / ArmorCatalog.all.length;

  int get challengesBeaten => meta.challengesBeaten;

  /// One line for the report.
  String summary() {
    final c = meta.activeCompanion;
    return 'day $days: best stage ${meta.bestStage}, '
        'road ${meta.challengesBeaten}/20 (${meta.totalStars}*), '
        'skills ${meta.skills.length}/${SkillCatalog.knight.length}, cards ${meta.collection.length}, '
        'armor ${meta.armor.length}/${ArmorCatalog.all.length}, '
        'companion ${c == null ? '-' : '${c.name} L${meta.companionLevel(c)}'}, '
        'shards earned $shardsEarned, runs $endlessRuns+$challengeAttempts';
  }
}

/// Tap damage multiplier a fresh player (no meta) reaches in the shop over
/// a run, for snowball checks: each entry is (stage, tap damage / base).
List<(int, double)> powerCurve(
  Run run, {
  SimPlayer player = const SimPlayer(),
}) {
  final out = <(int, double)>[];
  var lastStage = 0;
  final tapEvery = 1 / player.tapsPerSecond;
  var tapClock = 0.0;
  const dt = 0.05;
  while (!run.isOver && run.fightSeconds < player.maxFightSeconds) {
    if (run.inShop) {
      _shop(run);
      run.leaveShop();
      continue;
    }
    if (run.stage != lastStage) {
      lastStage = run.stage;
      out.add((run.stage, run.tapDamage / run.balance.baseTapDamage));
    }
    tapClock += dt;
    while (tapClock >= tapEvery && !run.isOver && !run.inShop) {
      tapClock -= tapEvery;
      final special = run.special;
      // Boss specials: the model player reacts like an average player
      // who has learned them (0.15.0). It stops tapping while thorns are
      // up, and taps the weak spot about a second after it shows.
      if (special != null &&
          special.move == BossMove.thornBloom &&
          special.active) {
        continue;
      }
      if (special != null &&
          special.move == BossMove.emberBreath &&
          special.progress >= 0.4) {
        run.tapWeakSpot();
        continue;
      }
      run.tap();
    }
    if (!run.isOver && !run.inShop) run.tick(dt);
  }
  return out;
}
