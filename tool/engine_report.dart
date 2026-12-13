// Compares idle, casual and active players building toward each engine
// (0.25.0): median day each best stage and challenge is first reached,
// and where the damage came from in the last endless run.
// Run: dart run tool/engine_report.dart [days] [players] [minutesPerDay]
// ignore_for_file: avoid_print
import 'package:rogue_like/logic/engines.dart';
import 'package:rogue_like/logic/pacing_sim.dart';

void main(List<String> args) {
  final days = args.isNotEmpty ? int.parse(args[0]) : 30;
  final players = args.length > 1 ? int.parse(args[1]) : 3;
  final minutes = args.length > 2 ? double.parse(args[2]) : 20.0;
  const styles = {
    'idle': SimPlayer.idle,
    'casual': SimPlayer.casual,
    'active': SimPlayer.active,
  };
  final focuses = [null, ...Engine.values];
  String median(Iterable<int?> xs) {
    final v = xs.map((x) => x ?? 9999).toList()..sort();
    final m = v[v.length ~/ 2];
    return m == 9999 ? '-' : '$m';
  }

  for (final focus in focuses) {
    print('\n== ${focus?.label ?? 'Knight, cheapest first'} ==');
    for (final style in styles.entries) {
      final careers = <SimCareer>[];
      for (var p = 0; p < players; p++) {
        final c = SimCareer(
          seed: p + 1,
          player: style.value.withMinutes(minutes).focused(focus),
        );
        for (var d = 1; d <= days; d++) {
          c.playDay();
        }
        careers.add(c);
      }
      final stages = [
        for (final s in [10, 20, 30, 40])
          's$s:${median(careers.map((c) => c.stageDay[s]))}',
      ].join(' ');
      final road = [
        for (final n in [3, 5, 10, 15])
          'c$n:${median(careers.map((c) => c.challengeDay[n]))}',
      ].join(' ');
      final last = careers.first.lastSplit;
      final split = last
          .map((p) => '${p.label} ${(p.share * 100).round()}%')
          .join(', ');
      print(
        '${style.key.padRight(7)} best ${median(careers.map((c) => c.meta.bestStage))} '
        '| $stages | $road | $split',
      );
    }
  }
}
