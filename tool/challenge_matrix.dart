// For one model player's save on each day, how often each challenge is won
// (out of 10 tries) and the median endless stage. Used to tune the road.
// Run: dart run tool/challenge_matrix.dart [days] [minutesPerDay]
// ignore_for_file: avoid_print
import 'dart:math';

import 'package:rogue_like/logic/challenges.dart';
import 'package:rogue_like/logic/meta.dart';
import 'package:rogue_like/logic/pacing_sim.dart';
import 'package:rogue_like/logic/run.dart';

void main(List<String> args) {
  final days = args.isNotEmpty ? int.parse(args[0]) : 30;
  final minutes = args.length > 1 ? double.parse(args[1]) : 45.0;
  final career = SimCareer(seed: 7, player: SimPlayer(minutesPerDay: minutes));
  final random = Random(3);
  print('day  endless  wins out of 10 per challenge 1..20');
  for (var d = 1; d <= days; d++) {
    career.playDay();
    if (!(d <= 7 || d % 3 == 0)) continue;
    final meta = MetaProgress.fromJson(career.meta.toJson());
    final stages = [
      for (var i = 0; i < 9; i++)
        simulateRun(
          Run(
            meta: meta.bonuses,
            hero: meta.hero,
            deck: meta.deckForRun,
            companions: meta.partyForRun,
            draft: true,
            random: random,
          ),
        ).stage,
    ]..sort();
    final wins = [
      for (final c in ChallengeCatalog.all)
        [
          for (var i = 0; i < 10; i++)
            simulateRun(
              Run(
                balance: c.balance,
                meta: meta.bonuses,
                hero: meta.hero,
                deck: meta.deckForRun,
                companions: c.partyFor(meta.partyForRun),
                finalStage: ChallengeDef.levels,
                draft: true,
                random: random,
              ),
            ).won,
        ].where((w) => w).length,
    ];
    print(
      '${'$d'.padLeft(3)}  ${'${stages[4]}'.padLeft(5)}    ${wins.map((w) => '$w'.padLeft(2)).join(' ')}',
    );
  }
}
