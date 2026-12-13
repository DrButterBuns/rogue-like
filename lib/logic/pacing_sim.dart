/// A balance simulator: a model player who plays runs, challenges and
/// whole days of the game, so the pacing numbers can be checked without a
/// phone (`dart run tool/pacing_report.dart`, and test/logic/pacing_test.dart).
///
/// It plays through the real rules ([Run], [MetaProgress]); nothing here is
/// a copy of a formula. The app never imports this file.
///
/// The model player is a fair, average one:
/// - taps [SimPlayer.tapsPerSecond] times a second (0.25.0: 0 for an idle
///   player who lets the build fight, 1 casual, 4 active), taps spotlight
///   events after about a second if it taps at all, and reacts to boss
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
import 'engines.dart';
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
    this.autoPlayCards = false,
    this.focus,
  });

  /// Never taps; cards play themselves.
  static const idle = SimPlayer(tapsPerSecond: 0, autoPlayCards: true);

  /// Taps now and then (once a second), plays cards by hand.
  static const casual = SimPlayer(tapsPerSecond: 1);

  /// The player the Worlds are paced for (0.27.0): casual, 20 minutes a
  /// day.
  static const casual20 = SimPlayer(tapsPerSecond: 1, minutesPerDay: 20);

  /// Taps hard (4 a second), plays cards by hand.
  static const active = SimPlayer(tapsPerSecond: 4);

  /// A copy with another daily play time.
  SimPlayer withMinutes(double m) => SimPlayer(
    tapsPerSecond: tapsPerSecond,
    minutesPerDay: m,
    secondsPerShop: secondsPerShop,
    secondsPerRun: secondsPerRun,
    maxFightSeconds: maxFightSeconds,
    autoPlayCards: autoPlayCards,
    focus: focus,
  );

  /// A copy that builds toward [engine].
  SimPlayer focused(Engine? engine) => SimPlayer(
    tapsPerSecond: tapsPerSecond,
    minutesPerDay: minutesPerDay,
    secondsPerShop: secondsPerShop,
    secondsPerRun: secondsPerRun,
    maxFightSeconds: maxFightSeconds,
    autoPlayCards: autoPlayCards,
    focus: engine,
  );

  final double tapsPerSecond;

  /// True: cards play themselves (the auto-play setting).
  final bool autoPlayCards;

  /// The engine the player builds toward (hero and skill branches), or
  /// null for the old habit: Knight, cheapest node first.
  final Engine? focus;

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
    this.split = const [],
    this.bossStages = const [],
    this.runShards = 0,
  });

  /// Boss stages beaten (Endless checkpoints).
  final List<int> bossStages;

  /// Shards the run pays before the skill tree bonus.
  final int runShards;

  /// Where the run's damage came from ([Run.damageSplit]).
  final List<({String label, double share})> split;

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
  final tapEvery = player.tapsPerSecond <= 0
      ? double.infinity
      : 1 / player.tapsPerSecond;
  var tapClock = 0.0;
  var shops = 0;
  run.autoPlayCards = player.autoPlayCards;
  while (!run.isOver && run.fightSeconds < player.maxFightSeconds) {
    if (run.inShop) {
      shops++;
      _shop(run);
      continue;
    }
    // A tapping player taps a spotlight event about a second after it
    // shows.
    final spot = run.spotlight;
    if (player.tapsPerSecond > 0 &&
        spot != null &&
        spot.seconds - spot.timeLeft >= 1) {
      run.tapSpotlight();
      if (run.isOver || run.inShop) continue;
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
    if (!run.isOver && !run.inShop && !player.autoPlayCards) _playCards(run);
    if (!run.isOver && !run.inShop) run.tick(dt);
  }
  return SimRun(
    stage: run.stage,
    bosses: run.bossesKilled,
    fightSeconds: run.fightSeconds,
    shops: shops,
    won: run.won,
    hpShare: run.hp / run.playerMaxHp,
    goldEarned: run.dustEarned,
    bossStages: run.bossStagesBeaten,
    runShards: run.bonusShards,
    tapDamageAtEnd: run.power,
    split: run.damageSplit,
    bonusShards: run.bonusShards,
    timedOut: !run.isOver,
    found: run.companionsFound,
    cardsFound: run.cardsFound,
  );
}

/// Plays deck cards the way the model player does: when the timer
/// allows, the rarest card in hand (Guard only when hurt), the same pick
/// as auto-play ([Run.autoPickCard]).
void _playCards(Run run) {
  final best = run.autoPickCard();
  if (best >= 0) run.playCard(best);
}

/// Takes picks the way the model player does (0.27.0): the first offer
/// that fits the deck, else the first, until no pick is owed.
void _shop(Run run) {
  while (run.inShop) {
    final shop = run.shop!;
    var pick = 0;
    for (var i = 0; i < shop.offers.length; i++) {
      if (shop.fitsDeck(shop.offers[i].card)) {
        pick = i;
        break;
      }
    }
    run.buy(pick);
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

  /// Boss drops collected (checkpoints reached).
  int bossRewards = 0;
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

  /// Damage split of the last endless run.
  List<({String label, double share})> lastSplit = const [];

  void _playEndless() {
    endlessRuns++;
    final r = simulateRun(
      Run(
        meta: meta.bonuses,
        hero: meta.hero,
        deck: meta.deckForRun,
        firstStage: meta.startStage,
        draft: true,
        findableCards: meta.lockedCards,
        companions: meta.partyForRun,
        autoPlayCards: meta.autoPlayCards,
        findableCompanions: meta.lockedCompanions,
        random: random,
      ),
      player: player,
    );
    _account(r);
    lastSplit = r.split;
    for (var s = meta.bestStage + 1; s < r.stage; s++) {
      stageDay.putIfAbsent(s, () => days);
    }
    for (final b in r.bossStages) {
      final before = meta.shards;
      final reward = meta.reachCheckpoint(b, random);
      if (reward != null) {
        shardsEarned += meta.shards - before;
        bossRewards++;
      }
    }
    _buildDeck();
    shardsEarned += meta.finishRun(
      stageReached: r.stage,
      runShards: r.runShards,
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
        companions: c.partyFor(meta.partyForRun),
        autoPlayCards: meta.autoPlayCards,
        findableCompanions: meta.lockedCompanions,
        finalStage: ChallengeDef.levels,
        draft: true,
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
    // A focused player plays its engine's hero once unlocked.
    final want = heroFor(player.focus);
    if (meta.hero != want && meta.heroUnlocked(want)) meta.selectHero(want);
    while (true) {
      final options = <(int, void Function())>[];
      // Skill tree: the next node of each branch of the hero's tree. A
      // focused player saves for its engine's branches first.
      int? focusCost;
      for (final b in meta.hero.branches) {
        for (final n in SkillCatalog.branch(b)) {
          if (meta.ownsSkill(n)) continue;
          final state = meta.skillState(n);
          if (state == SkillState.available ||
              state == SkillState.tooExpensive) {
            options.add((n.cost, () => meta.buySkill(n)));
            if (engineBranches[player.focus]?.contains(b) ?? false) {
              focusCost = min(focusCost ?? n.cost, n.cost);
            }
          }
          break;
        }
      }
      // Companions: unlock the Ember Fox, fill free party slots with the
      // cheapest companions, and level the ones in the party.
      final party = meta.party;
      if (party.isNotEmpty &&
          meta.ownsCompanion(CompanionCatalog.emberFox) &&
          party.first != CompanionCatalog.emberFox) {
        meta.selectCompanion(CompanionCatalog.emberFox);
        continue;
      }
      if (party.isEmpty || !meta.ownsCompanion(CompanionCatalog.emberFox)) {
        final fox = CompanionCatalog.emberFox;
        options.add((fox.unlockCost, () => meta.buyCompanion(fox)));
      } else {
        if (party.length < meta.companionSlots) {
          final owned = [
            for (final c in _companionOrder)
              if (meta.ownsCompanion(c) && !meta.inParty(c)) c,
          ];
          if (owned.isNotEmpty) {
            meta.toggleCompanion(owned.first);
            continue;
          }
          final locked = [
            for (final c in _companionOrder)
              if (!meta.ownsCompanion(c)) c,
          ];
          if (locked.isNotEmpty) {
            final c = locked.first;
            options.add((c.unlockCost, () => meta.buyCompanion(c)));
          }
        }
        for (final c in party) {
          final cost = meta.companionNextCost(c);
          if (cost != null) {
            options.add((cost, () => meta.buyCompanion(c)));
          }
        }
      }
      // Focused: nothing much cheaper than the engine's next node.
      if (focusCost case final f?) {
        options.removeWhere((o) => o.$1 > f ~/ 3 && o.$1 != f);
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

  /// Companions in the order the model player wants them: attackers
  /// first.
  static final _companionOrder = [
    CompanionCatalog.emberFox,
    CompanionCatalog.thunderPup,
    CompanionCatalog.shadowOwl,
    CompanionCatalog.goldMagpie,
    CompanionCatalog.mossSprite,
  ];

  /// The skill branches of each engine (for focused players).
  static const engineBranches = {
    Engine.blades: [SkillBranch.tactician, SkillBranch.windrunner],
    Engine.pack: [SkillBranch.beastmaster, SkillBranch.pack, SkillBranch.wilds],
    Engine.hoard: [SkillBranch.merchant],
    Engine.deck: [
      SkillBranch.wanderer,
      SkillBranch.spirit,
      SkillBranch.juggernaut,
    ],
  };

  /// The hero a player focused on [e] plays once unlocked.
  static HeroDef heroFor(Engine? e) => switch (e) {
    Engine.blades => HeroCatalog.ranger,
    Engine.pack => HeroCatalog.beastcaller,
    null || Engine.hoard || Engine.deck => HeroCatalog.knight,
  };

  /// Share of the skill tree owned (0..1).
  double get skillShare => meta.skills.length / SkillCatalog.knight.length;

  /// Share of the armor owned (0..1).
  double get armorShare => meta.armor.length / ArmorCatalog.all.length;

  int get challengesBeaten => meta.challengesBeaten;

  /// One line for the report.
  String summary() {
    final c = meta.activeCompanion;
    return 'day $days: ${meta.hero.name} best stage ${meta.bestStage}, '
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
