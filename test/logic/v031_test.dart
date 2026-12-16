import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:rogue_like/logic/armor.dart';
import 'package:rogue_like/logic/balance.dart';
import 'package:rogue_like/logic/deck.dart';
import 'package:rogue_like/logic/run.dart';

/// No damage from the hero, plain monsters that hit for 10 every 3s.
const plain = Balance(
  tapShare: 1,
  bubbleEvery: 0,
  enemyTraits: false,
  autoAttackSeconds: 0,
  surpriseEvery: 0,
  baseMonsterHp: 100000,
  hpGrowthPerStage: 1,
  bossEvery: 0,
  baseTapDamage: 10,
  damageSpread: 0,
  critChance: 0,
  goldGrowthPerStage: 1,
  monsterAttackSeconds: 3,
  baseMonsterDamage: 10,
  monsterDamageGrowthPerStage: 1,
  enrageAfterSeconds: 0,
);

Run runWith(
  List<PlayCard> deck, {
  Balance balance = plain,
  bool autoAdvance = true,
}) => Run(
  balance: balance,
  deck: deck,
  autoAdvance: autoAdvance,
  random: Random(1),
)..readyCard();

void main() {
  group('guard break (0.31.0)', () {
    test('after 2 blocks in a row the next hit lands, the shield waits', () {
      final run = runWith(const [DeckCatalog.aegis]);
      run.playCard(run.hand.indexOf(DeckCatalog.aegis));
      expect(run.shieldLeft, 2);
      run.tick(3.01);
      run.tick(3);
      expect(run.blockStreak, 2);
      expect(run.canBlock, isFalse);
      // Refresh the shield: it still can't stop the third hit.
      run.readyCard();
      run.playCard(run.hand.indexOf(DeckCatalog.aegis));
      final hp = run.hp;
      final a = run.tick(3);
      expect(a.hits, 1);
      expect(run.hp, lessThan(hp));
      expect(run.shieldLeft, 2);
      // The hit reset the streak: the shield blocks again.
      expect(run.canBlock, isTrue);
      expect(run.tick(3).blocked, 1);
      expect(run.shieldLeft, 1);
    });

    test('the cap is a balance knob', () {
      final run = runWith(const [
        DeckCatalog.aegis,
      ], balance: plain.copyWith(maxBlockStreak: 1));
      run.playCard(run.hand.indexOf(DeckCatalog.aegis));
      expect(run.tick(3.01).blocked, 1);
      expect(run.tick(3).hits, 1);
      expect(run.tick(3).blocked, 1);
    });
  });

  group('Next stage button only where it matters (0.31.0)', () {
    test('a normal kill moves on by itself after a moment', () {
      final run = runWith(
        const [],
        balance: plain.copyWith(baseMonsterHp: 10),
        autoAdvance: false,
      );
      expect(run.tap().killed, isTrue);
      expect(run.awaitingNext, isFalse);
      expect(run.autoNextPending, isTrue);
      expect(run.tap(), TapResult.ignored);
      run.tick(plain.autoNextSeconds / 2);
      expect(run.stage, 1);
      run.tick(plain.autoNextSeconds);
      expect(run.autoNextPending, isFalse);
      expect(run.takeAutoAdvanced(), isTrue);
      expect(run.takeAutoAdvanced(), isFalse);
      expect(run.stage, 2);
    });

    test('the button shows before a boss, after a boss and before a rest', () {
      final b = plain.copyWith(
        baseMonsterHp: 10,
        bossEvery: 5,
        bossHpMultiplier: 1,
        surpriseEvery: 10,
        surpriseOffset: 2,
      );
      final run = Run(balance: b, autoAdvance: false, random: Random(1));
      expect(run.needsNextButton(1), isTrue); // rest stop at 2 next
      expect(run.needsNextButton(3), isFalse);
      expect(run.needsNextButton(4), isTrue); // boss at 5 next
      expect(run.needsNextButton(5), isTrue); // boss cleared, pick next
      expect(run.needsNextButton(6), isFalse);
    });
  });

  group('Shards and prices (0.31.0)', () {
    test('runs pay about half as much dust per Shard', () {
      expect(Balance.dustPerShard, 20);
      expect(Balance.standard.worldPayStep, 0.75);
    });

    test('the best chest and pack cost a few runs of Shards', () {
      expect(ChestCatalog.royal.cost, 600);
      expect(ChestCatalog.golden.cost, 180);
      expect(CardPack.royal.cost, 500);
      expect(CardPack.big.cost, 160);
    });
  });
}
