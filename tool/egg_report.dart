// Prints how Beast Eggs and Skill Points pace out for model players
// (0.29.0): the day of the 1st, 5th and 8th egg, companions owned, Knight
// skill nodes and Hero Level by day, and the day each World is cleared.
// Run: dart run tool/egg_report.dart [days] [players] [minutesPerDay] [taps]
// ignore_for_file: avoid_print
import 'package:rogue_like/logic/companions.dart';
import 'package:rogue_like/logic/pacing_sim.dart';

void main(List<String> args) {
  final days = args.isNotEmpty ? int.parse(args[0]) : 56;
  final players = args.length > 1 ? int.parse(args[1]) : 15;
  final minutes = args.length > 2 ? double.parse(args[2]) : 20.0;
  final taps = args.length > 3 ? double.parse(args[3]) : 1.0;
  const checkDays = [7, 14, 28, 56];
  final careers = <SimCareer>[];
  final nodes = <int, List<int>>{};
  final levels = <int, List<int>>{};
  final owned = <int, List<int>>{};
  for (var p = 0; p < players; p++) {
    final c = SimCareer(
      seed: p + 1,
      player: SimPlayer(tapsPerSecond: taps, minutesPerDay: minutes),
    );
    for (var d = 1; d <= days; d++) {
      c.playDay();
      if (checkDays.contains(d)) {
        nodes.putIfAbsent(d, () => []).add(c.meta.skills.length);
        levels.putIfAbsent(d, () => []).add(c.meta.heroLevel);
        owned
            .putIfAbsent(d, () => [])
            .add(CompanionCatalog.all.where(c.meta.ownsCompanion).length);
      }
    }
    careers.add(c);
  }
  int median(List<int> v) => (v..sort())[v.length ~/ 2];
  String med(int Function(SimCareer) f) {
    final m = median([for (final c in careers) f(c)]);
    return m >= 9999 ? '-' : '$m';
  }

  String byDay(Map<int, List<int>> m) => [
    for (final d in checkDays)
      if (m[d] != null) median(m[d]!),
  ].join(' / ');

  print(
    '\n$minutes min a day, $taps taps a second, $players players, '
    '$days days',
  );
  print(
    'World 1-5 cleared, median day: '
    '${[
      for (final w in [1, 2, 3, 4, 5]) med((c) => c.stageDay[w * 100] ?? 9999),
    ].join(' / ')}',
  );
  print(
    'Egg 1 / 3 / 5 / 8, median day: '
    '${[
      for (final n in [1, 3, 5, 8]) med((c) => c.eggDays.length >= n ? c.eggDays[n - 1] : 9999),
    ].join(' / ')}',
  );
  print(
    'Eggs by the end, each player: '
    '${[for (final c in careers) c.eggDays.length].join(' ')}',
  );
  print('Companions owned on day ${checkDays.join('/')}: ${byDay(owned)}');
  print('Knight nodes on day ${checkDays.join('/')}: ${byDay(nodes)}');
  print('Hero Level on day ${checkDays.join('/')}: ${byDay(levels)}');
  final legendary = [
    for (final c in careers)
      CompanionCatalog.ofRarity(CompanionRarity.legendary)
          .where(c.meta.ownsCompanion)
          .length,
  ];
  print('Legendaries owned at the end, each player: ${legendary.join(' ')}');
}
