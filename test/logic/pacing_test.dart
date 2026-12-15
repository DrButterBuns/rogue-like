import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:rogue_like/logic/balance.dart';
import 'package:rogue_like/logic/challenges.dart';
import 'package:rogue_like/logic/meta.dart';
import 'package:rogue_like/logic/pacing_sim.dart';
import 'package:rogue_like/logic/run.dart';
import 'package:rogue_like/logic/skills.dart';

/// Pacing checks with the model player (lib/logic/pacing_sim.dart): a fast
/// first day, then slower, meaningful progress over weeks. Fixed seeds, so
/// the numbers are the same every time. tool/pacing_report.dart prints the
/// full picture.
void main() {
  // Three model players at 45 minutes a day, played once for all tests.
  final careers = <SimCareer>[];
  final atDay = <int, List<MetaProgress>>{};
  setUpAll(() {
    for (final seed in [1, 2, 3]) {
      final c = SimCareer(seed: seed);
      for (var d = 1; d <= 50; d++) {
        c.playDay();
        if (const [1, 3, 7, 14].contains(d)) {
          atDay
              .putIfAbsent(d, () => [])
              .add(MetaProgress.fromJson(c.meta.toJson()));
        }
      }
      careers.add(c);
    }
  });

  int median(Iterable<int> xs) {
    final v = [...xs]..sort();
    return v[v.length ~/ 2];
  }

  int medianDay(int Function(SimCareer) f) => median(careers.map(f));

  test('the first runs buy something right away (the hook)', () {
    // 0.29.0: a Skill Point for the first node within a few runs.
    final meta = MetaProgress();
    var runs = 0;
    while (meta.skillPoints < SkillCatalog.sharpEdge.cost) {
      final r = simulateRun(Run(random: Random(runs), draft: true));
      meta.addStagesCleared(r.kills);
      meta.finishRun(stageReached: r.stage, runShards: r.runShards);
      runs++;
    }
    expect(runs, lessThanOrEqualTo(3));
  });

  test('day 1 is fast: skills and a few challenges', () {
    // 0.29.0: companions hatch from rare Beast Eggs, so none is promised
    // on day 1.
    for (final m in atDay[1]!) {
      expect(m.skills.length, greaterThanOrEqualTo(5));
      expect(m.challengesBeaten, inInclusiveRange(1, 5));
      // 0.27.0: a few checkpoints on day 1, not a whole World... usually.
      expect(m.checkpoint, inInclusiveRange(40, 100));
    }
  });

  test('a 20-minute first day still hooks: skills, challenges', () {
    // A typical mobile player plays about 22 minutes a day (GameAnalytics
    // benchmarks; vault: 06 Business/Scaling & Monetization Research).
    // 0.27.0: every one of them saves a few checkpoints on day 1 (the
    // first road level is close to a coin flip for one player).
    for (final seed in [1, 2, 3, 4, 5, 6]) {
      final c = SimCareer(
        seed: seed,
        player: const SimPlayer(minutesPerDay: 20),
      )..playDay();
      expect(c.meta.skills.length, greaterThanOrEqualTo(5));
      expect(c.meta.checkpoint, greaterThanOrEqualTo(40));
      expect(c.meta.challengesBeaten, greaterThanOrEqualTo(1));
    }
  });

  test('a 20-minute player clears about a World a week (0.27.0)', () {
    // tool/world_report.dart prints the full picture (16 players, 35
    // days: World 1 on day 7, World 2 day 16, World 3 day 21).
    final cleared = <int, List<int>>{100: [], 200: []};
    for (var seed = 1; seed <= 8; seed++) {
      final c = SimCareer(seed: seed, player: SimPlayer.casual20);
      for (var d = 1; d <= 21; d++) {
        c.playDay();
      }
      for (final s in cleared.keys) {
        cleared[s]!.add(c.stageDay[s] ?? 99);
      }
    }
    final w1 = median(cleared[100]!);
    final w2 = median(cleared[200]!);
    expect(w1, inInclusiveRange(4, 11));
    expect(w2, greaterThan(w1));
    expect(w2, lessThanOrEqualTo(21));
  });

  test('then it slows: weeks to finish the road and the skill tree', () {
    // 0.27.0: the active 45-minute player outgrows the meta fast (the
    // Worlds are paced for the 20-minute player); tighten in a tuning pass.
    final c20 = medianDay((c) => c.challengeDay[20] ?? 999);
    expect(c20, inInclusiveRange(10, 45));
    final c10 = medianDay((c) => c.challengeDay[10] ?? 999);
    expect(c10, inInclusiveRange(5, 25));
    expect(c20, greaterThan(c10));
    final tree = medianDay(
      (c) => c.skillDay[SkillCatalog.knight.length] ?? 999,
    );
    expect(tree, inInclusiveRange(7, 50));
    // Not everything in a week.
    for (final m in atDay[7]!) {
      expect(m.challengesBeaten, lessThan(13));
      expect(m.skills.length, lessThan(SkillCatalog.knight.length));
    }
  });

  test('challenges get harder along the road', () {
    // A mid-game save wins later challenges less often (two ahead, to
    // allow for each challenge's twists).
    final meta = atDay[14]!.first;
    final random = Random(4);
    int wins(ChallengeDef c) {
      var w = 0;
      for (var i = 0; i < 12; i++) {
        final r = simulateRun(
          Run(
            balance: c.balance,
            meta: meta.bonuses,
            hero: meta.hero,
            deck: meta.deckForRun,
            companions: c.partyFor(meta.partyForRun),
            finalStage: ChallengeDef.levels,
            random: random,
          ),
        );
        if (r.won) w++;
      }
      return w;
    }

    final all = ChallengeCatalog.all;
    final w = [for (final c in all) wins(c)];
    expect(w.first, 12);
    expect(w.last, lessThan(3));
    for (var i = 3; i < all.length; i++) {
      expect(w[i], lessThanOrEqualTo(w[i - 3] + 2), reason: 'challenge $i');
    }
  });

  test('no run stalls forever, even fully upgraded', () {
    // A late save still dies: within minutes from its checkpoint, and
    // within hours even from stage 1 (0.27.0: a strong player's run can
    // cross whole Worlds, so the old 30-minute cap no longer fits).
    final meta = careers.first.meta;
    for (final start in [meta.startStage, 1]) {
      final r = simulateRun(
        Run(
          meta: meta.bonuses,
          hero: meta.hero,
          deck: meta.deckForRun,
          companions: meta.partyForRun,
          firstStage: start,
          draft: true,
        ),
        player: const SimPlayer(maxFightSeconds: 6 * 3600),
      );
      expect(r.timedOut, isFalse, reason: 'from stage $start');
      if (start > 1) expect(r.fightSeconds, lessThan(1800));
    }
  });

  test('a run does not snowball: monsters outgrow the shop', () {
    // A fresh player's Power grows far slower than monster HP, so every
    // run ends, and gold per kill is flat. (0.30.0: Power, was tap damage,
    // which was 12% of Power.)
    const b = Balance.standard;
    for (var seed = 0; seed < 5; seed++) {
      final curve = powerCurve(Run(random: Random(seed)));
      for (final (stage, power) in curve) {
        if (stage < 30) continue;
        final hpGrowth =
            b.monsterHpForStage(stage) / b.monsterHpForStage(1).toDouble();
        expect(power, lessThan(hpGrowth / 2), reason: 'stage $stage');
      }
    }
    // Shard dust per kill grows slowly inside a World.
    expect(b.goldForStage(31), lessThan(b.goldForStage(1) * 1.5));
  });

  test('enraged monsters hit harder the longer they live', () {
    const b = Balance.standard;
    expect(b.enrageFor(10), 1);
    expect(b.enrageFor(b.enrageAfterSeconds), 1);
    expect(b.enrageFor(b.enrageAfterSeconds + 10), closeTo(1.4, 1e-9));
    const off = Balance(tapShare: 1, bubbleEvery: 0, enrageAfterSeconds: 0);
    expect(off.enrageFor(500), 1);
    final run = Run(
      balance: const Balance(
        tapShare: 1,
        bubbleEvery: 0,
        autoAttackSeconds: 0,
        playerBaseHp: 100000,
      ),
    );
    final calm = run.monsterDamage;
    run.tick(1);
    expect(run.isEnraged, isFalse);
    for (var i = 0; i < 55; i++) {
      run.tick(1);
    }
    expect(run.isEnraged, isTrue);
    expect(run.monsterDamage, greaterThan(calm));
  });
}
