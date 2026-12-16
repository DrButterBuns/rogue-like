// Prints the Shards an endless run pays (0.31.0): per stage cleared, by
// day, for the model player, and how long the best chest and pack take.
// Run: dart run tool/shard_report.dart [days] [players] [minutesPerDay]
// ignore_for_file: avoid_print
import 'package:rogue_like/logic/pacing_sim.dart';

void main(List<String> args) {
  final days = args.isNotEmpty ? int.parse(args[0]) : 14;
  final players = args.length > 1 ? int.parse(args[1]) : 8;
  final minutes = args.length > 2 ? double.parse(args[2]) : 20.0;
  final byDay = <int, List<double>>{};
  final per20 = <int, List<int>>{};
  final daily = <int, List<int>>{};
  for (var p = 0; p < players; p++) {
    final c = SimCareer(
      seed: p + 1,
      player: SimPlayer(minutesPerDay: minutes),
    );
    var before = 0;
    for (var d = 1; d <= days; d++) {
      c.playDay();
      daily.putIfAbsent(d, () => []).add(c.shardsEarned - before);
      before = c.shardsEarned;
    }
    for (final r in c.endlessLog) {
      final cleared = r.to - r.from;
      if (cleared <= 0) continue;
      byDay
          .putIfAbsent(r.day, () => [])
          .add((r.runShards + r.bossShards) / cleared);
      if (cleared >= 18 && cleared <= 22) {
        per20.putIfAbsent(r.day, () => []).add(r.runShards + r.bossShards);
      }
    }
  }
  T median<T extends num>(List<T> v) => (v..sort())[v.length ~/ 2];
  print('\n$minutes min a day, $players players');
  print('Median Shards per stage cleared, by day:');
  print(
    '  ${[for (final d in byDay.keys) 'd$d:${median(byDay[d]!).toStringAsFixed(1)}'].join(' ')}',
  );
  print('Median Shards from a ~20-stage run, by day:');
  print(
    '  ${[for (final d in per20.keys) 'd$d:${median(per20[d]!)}'].join(' ')}',
  );
  print('Median Shards earned per day (all modes):');
  print(
    '  ${[for (final d in daily.keys) 'd$d:${median(daily[d]!)}'].join(' ')}',
  );
}
