import 'package:flutter_test/flutter_test.dart';
import 'package:rogue_like/logic/balance.dart';

void main() {
  const b = Balance.standard;

  test('stage 1 monster has the base HP', () {
    expect(b.monsterHpForStage(1), 50);
  });

  test('normal monster HP grows every stage', () {
    for (var s = 1; s < 30; s++) {
      if (b.isBossStage(s) || b.isBossStage(s + 1)) continue;
      expect(b.monsterHpForStage(s + 1), greaterThan(b.monsterHpForStage(s)));
    }
  });

  test('every fifth stage is a boss with more HP that hits harder', () {
    expect(b.isBossStage(5), isTrue);
    expect(b.isBossStage(10), isTrue);
    expect(b.isBossStage(4), isFalse);
    expect(b.monsterHpForStage(5), greaterThan(b.monsterHpForStage(6)));
    expect(b.monsterDamageForStage(5), greaterThan(b.monsterDamageForStage(6)));
  });

  test('a boss can be turned off', () {
    const noBoss = Balance(bossEvery: 0);
    expect(noBoss.isBossStage(5), isFalse);
  });
}
