// Checks the Challenge Road's 3rd-star par time: for each challenge, the
// fight time of winning runs by model players on its target day, and a week
// later. Prints the median and the share that beat ChallengeDef.parSeconds.
// Run: dart run tool/road_stars.dart
// ignore_for_file: avoid_print
import 'dart:math';

import 'package:rogue_like/logic/challenges.dart';
import 'package:rogue_like/logic/meta.dart';
import 'package:rogue_like/logic/pacing_sim.dart';
import 'package:rogue_like/logic/run.dart';

void main() {
  const targets = ChallengeCatalog.targetDays;
  final days = {
    for (final d in targets) ...[d, d + 7],
  };
  final snaps = <int, List<MetaProgress>>{};
  for (final seed in [1, 2, 3]) {
    final c = SimCareer(seed: seed);
    for (var d = 1; d <= days.reduce(max); d++) {
      c.playDay();
      if (days.contains(d)) {
        snaps
            .putIfAbsent(d, () => [])
            .add(MetaProgress.fromJson(c.meta.toJson()));
      }
    }
  }
  final random = Random(9);
  const par = ChallengeDef.parSeconds;
  for (final ch in ChallengeCatalog.all) {
    final parts = <String>[];
    for (final late in [0, 7]) {
      final day = targets[ch.number - 1] + late;
      final times = <double>[];
      var hp = 0;
      var tries = 0;
      for (final m in snaps[day]!) {
        for (var i = 0; i < 20; i++) {
          tries++;
          final r = simulateRun(
            Run(
              balance: ch.balance,
              meta: m.bonuses,
              hero: m.hero,
              deck: m.deckForRun,
              companions: ch.partyFor(m.partyForRun),
              finalStage: ChallengeDef.levels,
              draft: true,
              random: random,
            ),
          );
          if (!r.won) continue;
          times.add(r.fightSeconds);
          if (r.hpShare >= ChallengeDef.hpStarShare) hp++;
        }
      }
      times.sort();
      final med = times.isEmpty ? 0 : times[times.length ~/ 2].round();
      final underPar = times.where((t) => t <= par).length;
      parts.add(
        'day $day: won ${times.length}/$tries, median ${med}s, '
        'under par $underPar, half HP $hp',
      );
    }
    print('c${ch.number}  ${parts.join('  |  ')}');
  }
}
