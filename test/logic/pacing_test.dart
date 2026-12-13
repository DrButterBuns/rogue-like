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
    final meta = MetaProgress();
    final cheapest = min(
      SkillCatalog.sharpEdge.cost,
      meta.lockedCompanions.map((c) => c.unlockCost).reduce(min),
    );
    var runs = 0;
    while (meta.shards < cheapest) {
      final r = simulateRun(Run(random: Random(runs)));
      meta.finishRun(stageReached: r.stage, bossesKilled: r.bosses);
      runs++;
    }
    expect(runs, lessThanOrEqualTo(3));
  });

  test('day 1 is fast: a companion, skills and a few challenges', () {
    for (final m in atDay[1]!) {
      expect(m.activeCompanion, isNotNull);
      expect(m.skills.length, greaterThanOrEqualTo(5));
      expect(m.challengesBeaten, inInclusiveRange(2, 5));
      expect(m.bestStage, inInclusiveRange(14, 22));
    }
  });

  test('a 20-minute first day still hooks: companion, skills, challenges', () {
    // A typical mobile player plays about 22 minutes a day (GameAnalytics
    // benchmarks; vault: 06 Business/Scaling & Monetization Research).
    // Whether the first road level falls on day 1 is close to a coin flip
    // for one player, so check most players rather than three fixed seeds
    // 0.26.0 (no boss shops): 3 of these 6 make it, down from 4; over 30
    // seeds day-1 road wins fell from 1.1 to 0.7 on average.
    var hooked = 0;
    for (final seed in [1, 2, 3, 4, 5, 6]) {
      final c = SimCareer(
        seed: seed,
        player: const SimPlayer(minutesPerDay: 20),
      )..playDay();
      expect(c.meta.activeCompanion, isNotNull);
      expect(c.meta.skills.length, greaterThanOrEqualTo(2));
      if (c.meta.skills.length >= 3 && c.meta.challengesBeaten >= 2) hooked++;
    }
    expect(hooked, greaterThanOrEqualTo(3));
  });

  test('then it slows: weeks to finish the road and the skill tree', () {
    final c20 = medianDay((c) => c.challengeDay[20] ?? 999);
    // 0.19.0: paced for a typical 20-minute play day (about 7 to 8 weeks
    // for the road), so a 45-minute player finishes in about 3 to 4 weeks.
    expect(c20, inInclusiveRange(21, 40));
    final c10 = medianDay((c) => c.challengeDay[10] ?? 999);
    expect(c10, inInclusiveRange(5, 14));
    // The second half of the road takes longer than the first.
    expect(c20 - c10, greaterThan(c10));
    final tree = medianDay(
      (c) => c.skillDay[SkillCatalog.knight.length] ?? 999,
    );
    expect(tree, inInclusiveRange(21, 50));
    // Not everything in a week.
    for (final m in atDay[7]!) {
      expect(m.challengesBeaten, lessThan(13));
      expect(m.skills.length, lessThan(SkillCatalog.knight.length * 0.75));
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
    for (final c in careers) {
      expect(c.anyTimedOut, isFalse, reason: c.timedOutAt);
    }
    // A late save still dies within a reasonable time.
    final meta = careers.first.meta;
    final r = simulateRun(
      Run(
        meta: meta.bonuses,
        hero: meta.hero,
        deck: meta.deckForRun,
        companions: meta.partyForRun,
      ),
    );
    expect(r.timedOut, isFalse);
  });

  test('a run does not snowball: monsters outgrow the shop', () {
    // A fresh player's tap damage from cards grows far slower than monster
    // HP, so every run ends, and gold per kill is flat.
    const b = Balance.standard;
    for (var seed = 0; seed < 5; seed++) {
      final curve = powerCurve(Run(random: Random(seed)));
      for (final (stage, power) in curve) {
        if (stage < 15) continue;
        final hpGrowth =
            b.monsterHpForStage(stage) / b.monsterHpForStage(1).toDouble();
        expect(power, lessThan(hpGrowth / 3), reason: 'stage $stage');
      }
    }
    expect(b.goldForStage(31), b.goldForStage(1));
  });

  test('enraged monsters hit harder the longer they live', () {
    const b = Balance.standard;
    expect(b.enrageFor(10), 1);
    expect(b.enrageFor(b.enrageAfterSeconds), 1);
    expect(b.enrageFor(b.enrageAfterSeconds + 10), closeTo(1.4, 1e-9));
    const off = Balance(tapShare: 1, spotlightEvery: 0, enrageAfterSeconds: 0);
    expect(off.enrageFor(500), 1);
    final run = Run(
      balance: const Balance(
        tapShare: 1,
        spotlightEvery: 0,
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
