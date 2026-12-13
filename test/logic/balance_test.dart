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

  test('every tenth stage is a boss with more HP that hits harder', () {
    expect(b.isBossStage(10), isTrue);
    expect(b.isBossStage(20), isTrue);
    expect(b.isBossStage(5), isFalse);
    expect(b.monsterHpForStage(10), greaterThan(b.monsterHpForStage(11)));
    expect(
      b.monsterDamageForStage(10),
      greaterThan(b.monsterDamageForStage(11)),
    );
  });

  test('stages ending in 5 are surprise rounds', () {
    expect(
      [
        for (var s = 1; s <= 40; s++)
          if (b.isSurpriseStage(s)) s,
      ],
      [5, 15, 25, 35],
    );
  });

  test('shops open only after surprise rounds and bosses', () {
    expect(
      [
        for (var s = 1; s <= 30; s++)
          if (b.shopAfterStage(s)) s,
      ],
      [5, 10, 15, 20, 25, 30],
    );
    for (var s = 1; s <= 60; s++) {
      expect(
        b.shopAfterStage(s),
        b.isSurpriseStage(s) || b.isBossStage(s),
        reason: 'stage $s',
      );
    }
  });

  test('upgrade prices rise with every upgrade owned', () {
    expect(b.basicPrice(0), 12);
    expect(b.basicPrice(1), 14);
    expect(b.basicPrice(4), greaterThan(b.basicPrice(3)));
    expect(b.basicPrice(10), greaterThan(45));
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
