import 'package:flutter_test/flutter_test.dart';
import 'package:rogue_like/logic/balance.dart';

void main() {
  const b = Balance.standard;

  test('stage 1 monster has the base HP', () {
    expect(b.monsterHpForStage(1), 45);
  });

  test('normal monster HP grows every stage', () {
    for (var s = 1; s < 30; s++) {
      if (b.isBossStage(s) || b.isBossStage(s + 1)) continue;
      expect(b.monsterHpForStage(s + 1), greaterThan(b.monsterHpForStage(s)));
    }
  });

  test('every 20th stage is a boss with more HP that hits harder', () {
    expect(b.isBossStage(20), isTrue);
    expect(b.isBossStage(40), isTrue);
    expect(b.isBossStage(10), isFalse);
    expect(b.monsterHpForStage(20), greaterThan(b.monsterHpForStage(21)));
    expect(
      b.monsterDamageForStage(20),
      greaterThan(b.monsterDamageForStage(21)),
    );
  });

  test('rest stops sit halfway between bosses', () {
    expect(
      [
        for (var s = 1; s <= 100; s++)
          if (b.isSurpriseStage(s)) s,
      ],
      [10, 30, 50, 70, 90],
    );
  });

  group('Worlds (0.27.0)', () {
    test('a World is 100 stages and ends on a World boss', () {
      expect(b.worldOf(1), 0);
      expect(b.worldOf(100), 0);
      expect(b.worldOf(101), 1);
      expect(b.worldStart(64), 1);
      expect(b.worldStart(150), 101);
      expect(b.isWorldBoss(100), isTrue);
      expect(b.isWorldBoss(200), isTrue);
      expect(b.isWorldBoss(80), isFalse);
    });

    test('bosses beaten before a stage count the checkpoint draft', () {
      expect(b.bossesBefore(1), 0);
      expect(b.bossesBefore(21), 1);
      expect(b.bossesBefore(61), 3);
      // A new World resets the upgrades, so only its own bosses count.
      expect(b.bossesBefore(101), 0);
      expect(b.bossesBefore(141), 2);
    });

    test('a new World starts easier than the last boss but harder than '
        'the World before', () {
      expect(b.monsterHpForStage(101), lessThan(b.monsterHpForStage(99)));
      expect(b.monsterHpForStage(101), greaterThan(b.monsterHpForStage(1)));
      expect(b.monsterHpForStage(201), greaterThan(b.monsterHpForStage(101)));
      for (var s = 101; s < 199; s++) {
        if (b.isBossStage(s) || b.isBossStage(s + 1)) continue;
        expect(
          b.monsterHpForStage(s + 1),
          greaterThan(b.monsterHpForStage(s)),
          reason: 'stage $s',
        );
      }
    });

    test('kills pay more Shard dust in later Worlds', () {
      expect(b.goldForStage(101), greaterThan(b.goldForStage(1)));
      expect(b.goldForStage(201), greaterThan(b.goldForStage(101)));
    });

    test('the Road keeps the old 30-level curve', () {
      const r = Balance.road;
      expect(r.isBossStage(10), isTrue);
      expect(r.isSurpriseStage(5), isTrue);
      expect(r.isWorldBoss(30), isFalse);
    });
  });

  test('a boss can be turned off', () {
    const noBoss = Balance(
      tapShare: 1,
      spotlightEvery: 0,
      autoAttackSeconds: 0,
      surpriseEvery: 0,
      bossEvery: 0,
    );
    expect(noBoss.isBossStage(5), isFalse);
  });
}
