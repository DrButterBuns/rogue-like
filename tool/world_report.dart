// Prints how a model player moves through the 100-stage Worlds (0.27.0):
// best stage by day and the median day each World is cleared.
// Run: dart run tool/world_report.dart [days] [players] [minutesPerDay] [taps]
// ignore_for_file: avoid_print
import 'package:rogue_like/logic/pacing_sim.dart';

void main(List<String> args) {
  final days = args.isNotEmpty ? int.parse(args[0]) : 28;
  final players = args.length > 1 ? int.parse(args[1]) : 5;
  final minutes = args.length > 2 ? double.parse(args[2]) : 20.0;
  final taps = args.length > 3 ? double.parse(args[3]) : 1.0;
  final careers = <SimCareer>[];
  final perPlayer = <List<int>>[];
  final best = <int, List<int>>{};
  final shards = <int, List<int>>{};
  for (var p = 0; p < players; p++) {
    final c = SimCareer(
      seed: p + 1,
      player: SimPlayer(tapsPerSecond: taps, minutesPerDay: minutes),
    );
    final mine = <int>[];
    perPlayer.add(mine);
    for (var d = 1; d <= days; d++) {
      c.playDay();
      mine.add(c.meta.bestStage);
      best.putIfAbsent(d, () => []).add(c.meta.bestStage);
      shards.putIfAbsent(d, () => []).add(c.shardsEarned);
    }
    careers.add(c);
  }
  int median(List<int> v) => (v..sort())[v.length ~/ 2];
  print('\n$minutes min a day, $taps taps a second, $players players');
  print('Best stage by day, each player:');
  for (final p in perPlayer) {
    print('  ${p.join(' ')}');
  }
  print('Median best stage (cleared) by day:');
  print(
    '  ${[for (final d in best.keys) 'd$d:${median(best[d]!)}'].join(' ')}',
  );
  print(
    'Median Shards earned by day 7/14/21/28: '
    '${[
      for (final d in [7, 14, 21, 28])
        if (shards[d] != null) median(shards[d]!),
    ].join(' / ')}',
  );
  String day(int stage) {
    final v = [for (final c in careers) c.stageDay[stage] ?? 9999]..sort();
    final m = v[v.length ~/ 2];
    return m == 9999 ? '-' : '$m';
  }

  print(
    'Median day each World is cleared: '
    '${[
      for (final w in [1, 2, 3, 4, 5]) 'W$w:${day(w * 100)}',
    ].join('  ')}',
  );
  print(
    'Median day a checkpoint is first reached: '
    '${[
      for (final s in [20, 40, 60, 80, 100, 140, 200, 300]) 's$s:${day(s)}',
    ].join('  ')}',
  );
}
