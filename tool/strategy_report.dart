// Compares build strategies (0.20.0): the same model player, with the same
// saved progress, plays runs that chase one kind of card (gold, crit, raw
// damage, defense, auto attack, ...). If one strategy reaches much further
// than the others, it is too strong. Prints the median stage reached and
// the Shards each strategy earns per run.
// Run: dart run tool/strategy_report.dart [day] [runs] [tapsPerSecond]
// ignore_for_file: avoid_print
import 'dart:math';

import 'package:rogue_like/logic/cards.dart';
import 'package:rogue_like/logic/meta.dart';
import 'package:rogue_like/logic/pacing_sim.dart';
import 'package:rogue_like/logic/run.dart';

typedef Want = bool Function(CardDef c);

final strategies = <String, Want>{
  'none (base)': (c) => false,
  'gold': (c) =>
      c.goldBonus > 0 ||
      c.savingsBoost > 0 ||
      c.doubleGoldEvery > 0 ||
      c.bossGoldBonus > 0 ||
      c.critGold > 0 ||
      c.restGold > 0 ||
      c.damagePerTenGold > 0,
  'shards': (c) => c.paysShards,
  'crit': (c) =>
      c.critChanceBonus > 0 ||
      c.critMultiplierBonus > 0 ||
      c.critHeal > 0 ||
      c.echoAlwaysCrits,
  'damage': (c) =>
      c.damageBonus > 0 ||
      c.momentumPerKill > 0 ||
      c.damagePerBoss > 0 ||
      c.executeBonus > 0 ||
      c.firstHitBonus > 0 ||
      c.burstEvery > 0 ||
      c.echoEvery > 0 ||
      c.damagePerCardKind > 0,
  'defense': (c) =>
      c.damageReduction > 0 ||
      c.bonusMaxHp > 0 ||
      c.healOnKill > 0 ||
      c.attackSlow > 0 ||
      c.blocksPerStage > 0 ||
      c.thorns > 0 ||
      c.revives > 0 ||
      c.maxHpScale > 0,
  'auto attack': (c) =>
      c.autoAttackSpeed > 0 || c.autoAttackHits > 0 || c.autoDamageBonus > 0,
};

SimRun play(Run run, Want want, SimPlayer player, {bool hoard = false}) {
  return simulateRun(
    run,
    player: player,
    shopPolicy: (r) => hoard ? hoardShop(r, want) : shop(r, want),
  );
}

/// A greedy player: buys gold cards first, rerolls for them, and keeps
/// enough gold to max out savings (and Hoarder's Blade) before buying
/// anything else.
void hoardShop(Run run, Want want) {
  final s = run.shop!;
  final keep = run.balance.savingsCap * 10;
  bool offered() => s.offers.any((o) => !o.sold && want(o.card));
  var rolls = 0;
  while (!offered() &&
      !run.slotsFull &&
      rolls < 2 &&
      s.rerollCost + 60 <= run.gold) {
    run.reroll();
    rolls++;
  }
  int rank(int i) => s.offers[i].price + (want(s.offers[i].card) ? 1000 : 0);
  while (!run.slotsFull) {
    final offers = [
      for (var i = 0; i < s.offers.length; i++)
        if (!s.offers[i].sold &&
            s.offers[i].price <= run.gold &&
            (want(s.offers[i].card) || run.gold - s.offers[i].price >= keep))
          i,
    ]..sort((a, b) => rank(b).compareTo(rank(a)));
    if (offers.isEmpty || !run.buy(offers.first)) break;
  }
  for (var i = 0; i < s.basicOffers.length; i++) {
    final c = s.basicOffers[i].card;
    if (want(c) || run.gold - run.basicPrice >= keep) run.buyBasic(i);
  }
}

/// Chase [want] cards: buy them first (rerolling once if none is offered),
/// then fill free slots with anything, then basics, wanted ones first.
void shop(Run run, Want want) {
  final s = run.shop!;
  bool offered() => s.offers.any((o) => !o.sold && want(o.card));
  if (!offered() && !run.slotsFull && s.rerollCost + 40 <= run.gold) {
    run.reroll();
  }
  int rank(int i) => s.offers[i].price + (want(s.offers[i].card) ? 1000 : 0);
  while (!run.slotsFull) {
    final offers = [
      for (var i = 0; i < s.offers.length; i++)
        if (!s.offers[i].sold && s.offers[i].price <= run.gold) i,
    ]..sort((a, b) => rank(b).compareTo(rank(a)));
    if (offers.isEmpty || !run.buy(offers.first)) break;
  }
  final basics = [for (var i = 0; i < s.basicOffers.length; i++) i]
    ..sort(
      (a, b) =>
          (want(s.basicOffers[b].card) ? 1 : 0) -
          (want(s.basicOffers[a].card) ? 1 : 0),
    );
  for (final i in basics) {
    run.buyBasic(i);
  }
}

void main(List<String> args) {
  final day = args.isNotEmpty ? int.parse(args[0]) : 5;
  final runs = args.length > 1 ? int.parse(args[1]) : 60;
  final taps = args.length > 2 ? double.parse(args[2]) : 4.0;
  final player = SimPlayer(tapsPerSecond: taps, minutesPerDay: 20);
  final metas = <MetaProgress>[];
  for (final seed in [1, 2, 3]) {
    final c = SimCareer(seed: seed, player: player);
    for (var d = 1; d <= day; d++) {
      c.playDay();
    }
    metas.add(MetaProgress.fromJson(c.meta.toJson()));
  }
  print('Day $day saves, $runs runs each, $taps taps/s');
  final entries = [
    for (final e in strategies.entries) (e.key, e.value, false),
    ('gold hoarder', strategies['gold']!, true),
  ];
  for (final (name, want, hoard) in entries) {
    final random = Random(7);
    final stages = <int>[];
    var shards = 0, gold = 0;
    for (final m in metas) {
      for (var i = 0; i < runs; i++) {
        final r = play(
          Run(meta: m.bonuses, companion: m.companionForRun, random: random),
          want,
          player,
          hoard: hoard,
        );
        stages.add(r.stage);
        gold += r.goldEarned;
        shards += m.shardsForRunPreview(
          stageReached: r.stage,
          bossesKilled: r.bosses,
          bonusShards: r.bonusShards,
        );
      }
    }
    stages.sort();
    final n = stages.length;
    print(
      '  ${name.padRight(12)} median stage ${stages[n ~/ 2]}  '
      'p25 ${stages[n ~/ 4]}  p75 ${stages[n * 3 ~/ 4]}  '
      'gold/run ${gold ~/ n}  shards/run ${shards ~/ n}',
    );
  }
}
