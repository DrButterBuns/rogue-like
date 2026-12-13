// Fits the Challenge Road's stage offsets to ChallengeCatalog.targetDays:
// for each challenge, the highest offset a model player beats at least 30%
// of the time on its target day (median of 3 players). Prints the list to
// paste into ChallengeCatalog.offsets. Run it again after a change, since
// road prizes feed back into the players' progress.
// Run: dart run tool/fit_road.dart
// ignore_for_file: avoid_print
import 'dart:math';

import 'package:rogue_like/logic/challenges.dart';
import 'package:rogue_like/logic/meta.dart';
import 'package:rogue_like/logic/pacing_sim.dart';
import 'package:rogue_like/logic/run.dart';

void main() {
  const targets = ChallengeCatalog.targetDays;
  final snaps = <int, List<MetaProgress>>{};
  for (final seed in [1, 2, 3]) {
    final c = SimCareer(seed: seed);
    for (var d = 1; d <= targets.last; d++) {
      c.playDay();
      if (targets.contains(d)) {
        snaps
            .putIfAbsent(d, () => [])
            .add(MetaProgress.fromJson(c.meta.toJson()));
      }
    }
  }
  final random = Random(5);
  final offsets = <int>[];
  for (final ch in ChallengeCatalog.all) {
    final day = targets[ch.number - 1];
    final fits = <int>[];
    for (final m in snaps[day]!) {
      var best = 0;
      for (var off = 0; off <= 40; off++) {
        final def = ChallengeDef(
          number: ch.number,
          name: ch.name,
          stageOffset: off,
          firstClearChests: const [],
          firstClearShards: 0,
          threeStarShards: 0,
          modifiers: ch.modifiers,
        );
        var wins = 0;
        for (var i = 0; i < 20; i++) {
          final r = simulateRun(
            Run(
              balance: def.balance,
              meta: m.bonuses,
              hero: m.hero,
              deck: m.deckForRun,
              companions: def.partyFor(m.partyForRun),
              finalStage: ChallengeDef.levels,
              draft: true,
              random: random,
            ),
          );
          if (r.won) wins++;
        }
        if (wins < 6) break;
        best = off;
      }
      fits.add(best);
    }
    fits.sort();
    final fit = ch.number == 1 ? 0 : fits[1];
    offsets.add(fit);
    print(
      'c${ch.number} day $day ${ch.modifiers.map((m) => m.name).join('+')}: '
      'now ${ch.stageOffset}, fits $fits',
    );
  }
  print('static const offsets = [${offsets.join(', ')}];');
}
