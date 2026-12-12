// Prints how a model player progresses day by day, and on which day
// milestones are reached (median over several players).
// Run: dart run tool/pacing_report.dart [days] [players] [minutesPerDay]
// ignore_for_file: avoid_print
import 'package:rogue_like/logic/pacing_sim.dart';

void main(List<String> args) {
  final days = args.isNotEmpty ? int.parse(args[0]) : 30;
  final players = args.length > 1 ? int.parse(args[1]) : 5;
  final minutes = args.length > 2 ? double.parse(args[2]) : 45.0;
  final careers = <SimCareer>[];
  final snapshots = <int, List<String>>{};
  for (var p = 0; p < players; p++) {
    final career = SimCareer(
      seed: p + 1,
      player: SimPlayer(minutesPerDay: minutes),
    );
    for (var d = 1; d <= days; d++) {
      career.playDay();
      if (p == 0 && (d <= 3 || d == 5 || d % 7 == 0 || d == days)) {
        snapshots.putIfAbsent(d, () => []).add(career.summary());
      }
    }
    careers.add(career);
  }
  print('Player 1, $minutes min a day:');
  for (final l in snapshots.values) {
    print('  ${l.first}');
  }
  String median(Iterable<int?> xs) {
    final v = xs.map((x) => x ?? 9999).toList()..sort();
    final m = v[v.length ~/ 2];
    return m == 9999 ? '-' : '$m';
  }

  print('\nMedian day a best stage is first reached:');
  print(
    '  ${[
      for (final s in [5, 10, 15, 20, 25, 30, 35, 40, 45, 50]) 's$s:${median(careers.map((c) => c.stageDay[s]))}',
    ].join('  ')}',
  );
  print('Median day each challenge is first beaten:');
  print(
    '  ${[for (var n = 1; n <= 20; n++) 'c$n:${median(careers.map((c) => c.challengeDay[n]))}'].join('  ')}',
  );
  print('Median day skill nodes owned reach:');
  print(
    '  ${[
      for (final k in [1, 6, 12, 18, 24, 30, 36]) '$k:${median(careers.map((c) => c.skillDay[k]))}',
    ].join('  ')}',
  );
  print(
    'Longest fight ${careers.map((c) => c.longestFight).reduce((a, b) => a > b ? a : b).round()}s, '
    'any timed out: ${careers.any((c) => c.anyTimedOut)}',
  );
}
