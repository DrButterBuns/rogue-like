import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:rogue_like/logic/balance.dart';
import 'package:rogue_like/logic/run.dart';

/// Balance with no randomness: every tap deals exactly 10.
const fixed = Balance(
  tapShare: 1,
  spotlightEvery: 0,
  autoAttackSeconds: 0,
  surpriseEvery: 0,
  baseMonsterHp: 30,
  hpGrowthPerStage: 2,
  bossEvery: 0,
  baseTapDamage: 10,
  damageSpread: 0,
  critChance: 0,
);

void main() {
  test('a new run starts on stage 1 with a full monster and full HP', () {
    final run = Run(balance: fixed);
    expect(run.stage, 1);
    expect(run.monsterHp, 30);
    expect(run.monsterMaxHp, 30);
    expect(run.hp, run.playerMaxHp);
    expect(run.isOver, isFalse);
  });

  test('tapping damages the monster', () {
    final run = Run(balance: fixed);
    final r = run.tap();
    expect(r.damage, 10);
    expect(r.killed, isFalse);
    expect(run.monsterHp, 20);
    expect(run.taps, 1);
  });

  test(
    'killing the monster moves to a harder stage and resets the attack timer',
    () {
      final run = Run(balance: fixed);
      run.tick(3);
      run.tap();
      run.tap();
      final r = run.tap();
      expect(r.killed, isTrue);
      expect(run.stage, 2);
      expect(run.kills, 1);
      expect(run.monsterHp, 60);
      expect(run.attackTimer, run.attackSeconds);
      expect(run.stagesCleared, 1);
    },
  );

  test('overkill damage does not carry into the next monster', () {
    final run = Run(
      balance: const Balance(
        tapShare: 1,
        spotlightEvery: 0,
        autoAttackSeconds: 0,
        surpriseEvery: 0,
        baseMonsterHp: 15,
        hpGrowthPerStage: 1,
        bossEvery: 0,
        baseTapDamage: 10,
        damageSpread: 0,
        critChance: 0,
      ),
    );
    run.tap();
    run.tap(); // 15 hp: 10 + 5 dealt
    expect(run.stage, 2);
    expect(run.monsterHp, 15);
    expect(run.totalDamage, 15);
  });

  test('there is no stage timer: only HP ends the run', () {
    final run = Run(balance: fixed);
    run.tick(30);
    expect(run.isOver, isFalse);
    run.tick(1000);
    expect(run.isOver, isTrue);
    expect(run.hp, 0);
  });

  test('taps after the run is over do nothing', () {
    final run = Run(balance: fixed);
    run.tick(1000);
    final r = run.tap();
    expect(r.damage, 0);
    expect(run.monsterHp, 30);
    expect(run.taps, 0);
  });

  test('random damage stays within the spread, crits double it', () {
    final run = Run(
      balance: const Balance(tapShare: 1, spotlightEvery: 0),
      random: Random(42),
    );
    var crits = 0;
    for (var i = 0; i < 2000; i++) {
      final roll = run.rollDamage();
      if (roll.isCrit) {
        crits++;
        expect(roll.damage, inInclusiveRange(8, 12));
      } else {
        expect(roll.damage, inInclusiveRange(4, 6));
      }
    }
    // About 10% crits.
    expect(crits, inInclusiveRange(140, 260));
  });

  test('a run with the standard balance eventually gets too hard', () {
    // Simulate a fast tapper: 8 taps per second.
    final run = Run(random: Random(1));
    var seconds = 0.0;
    while (!run.isOver && seconds < 3600) {
      run.leaveShop(); // skip every shop: no cards
      run.tap();
      run.tick(1 / 8);
      seconds += 1 / 8;
    }
    expect(run.isOver, isTrue);
    expect(run.stage, greaterThan(5));
  });
}
