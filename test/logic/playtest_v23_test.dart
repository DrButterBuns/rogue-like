import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:rogue_like/logic/balance.dart';
import 'package:rogue_like/logic/cards.dart';
import 'package:rogue_like/logic/challenges.dart';
import 'package:rogue_like/logic/deck.dart';
import 'package:rogue_like/logic/meta.dart';
import 'package:rogue_like/logic/run.dart';

/// Tap damage 10, no crits, plain monsters with lots of HP, no shops.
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
  baseGold: 10,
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
  int? finalStage,
}) => Run(
  balance: balance,
  deck: deck,
  autoAdvance: autoAdvance,
  finalStage: finalStage,
  random: Random(1),
)..readyCard();

int slotOf(Run run, PlayCard card) => run.hand.indexOf(card);

void main() {
  group('freeze cards can not lock a monster (0.23.0)', () {
    test('each freeze on the same monster lasts half as long', () {
      final run = runWith(const [DeckCatalog.frostNova, DeckCatalog.blizzard]);
      run.playCard(slotOf(run, DeckCatalog.frostNova));
      expect(run.frozenSeconds, closeTo(2, 1e-9));
      run.tick(2.01);
      run.readyCard();
      run.playCard(slotOf(run, DeckCatalog.blizzard));
      expect(run.frozenSeconds, closeTo(0.75, 1e-9));
    });

    test('a new monster can be frozen fully again', () {
      final run = runWith(const [
        DeckCatalog.frostNova,
        DeckCatalog.blizzard,
      ], balance: plain.copyWith(baseMonsterHp: 10));
      run.playCard(slotOf(run, DeckCatalog.frostNova));
      run.tap();
      expect(run.stage, 2);
      run.readyCard();
      run.playCard(slotOf(run, DeckCatalog.blizzard));
      expect(run.frozenSeconds, closeTo(1.5, 1e-9));
    });

    test('shields do not stack', () {
      final run = runWith(const [DeckCatalog.bulwark, DeckCatalog.sanctuary]);
      final a = run.hand[0]!, b = run.hand[1]!;
      run.playCard(0);
      run.readyCard();
      run.playCard(run.hand.indexOf(b));
      expect(run.shieldLeft, max(a.blocks, b.blocks));
    });
  });

  group('Next stage (0.23.0)', () {
    test('the run waits on a cleared stage until nextStage', () {
      // 0.31.0: the button only shows before a boss or a rest stop.
      final run = runWith(
        const [],
        balance: plain.copyWith(
          baseMonsterHp: 10,
          surpriseEvery: 2,
          surpriseOffset: 0,
        ),
        autoAdvance: false,
      );
      expect(run.tap().killed, isTrue);
      expect(run.awaitingNext, isTrue);
      expect(run.nextIsRestStop, isTrue);
      expect(run.stage, 1);
      expect(run.tap(), TapResult.ignored);
      expect(run.tick(30).happened, isFalse);
      expect(run.hp, run.playerMaxHp);
      expect(run.nextStage(), isFalse);
      expect(run.stage, 3);
      expect(run.tap().damage, greaterThan(0));
    });

    test('the boss pick opens only when Next is pressed', () {
      final run = runWith(
        const [],
        balance: plain.copyWith(
          baseMonsterHp: 10,
          bossEvery: 1,
          bossHpMultiplier: 1,
        ),
        autoAdvance: false,
      );
      run.tap();
      expect(run.inShop, isFalse);
      expect(run.nextOpensShop, isTrue);
      expect(run.nextStage(), isTrue);
      expect(run.inShop, isTrue);
    });

    test('a challenge is still won on its last kill', () {
      final run = runWith(
        const [],
        balance: plain.copyWith(baseMonsterHp: 10),
        autoAdvance: false,
        finalStage: 1,
      );
      run.tap();
      expect(run.won, isTrue);
      expect(run.isOver, isTrue);
    });
  });

  group('gold (0.23.0)', () {
    test('extra gold from kills is capped at +100%', () {
      final run = runWith(const []);
      for (var i = 0; i < 40; i++) {
        run.grantCard(CardCatalog.luckyCoin);
      }
      expect(run.goldBonus, Balance.maxGoldBonus);
      expect(run.goldForKill(1), plain.goldForStage(1) * 2);
    });

    test('crit gold pays at most 5 per monster', () {
      final run = runWith(const [
        DeckCatalog.midasTouch,
      ], balance: plain.copyWith(critChance: 1));
      run.playCard(slotOf(run, DeckCatalog.midasTouch));
      final gold = run.dust;
      for (var i = 0; i < 30; i++) {
        run.tap();
      }
      expect(run.dust - gold, Balance.maxCritGoldPerMonster);
    });
  });

  group('Shard cards (0.23.0)', () {
    test('Shard Harvest and Soul Lantern pay Shards at the end', () {
      final run = runWith(const [
        DeckCatalog.shardHarvest,
        DeckCatalog.soulLantern,
      ]);
      run.playCard(slotOf(run, DeckCatalog.shardHarvest));
      run.readyCard();
      run.playCard(slotOf(run, DeckCatalog.soulLantern));
      expect(run.cardShards, 3);
      expect(run.bonusShards, 3);
    });

    test('they pay nothing on the Road', () {
      final run = runWith(const [
        DeckCatalog.soulLantern,
      ], finalStage: ChallengeDef.levels);
      run.playCard(slotOf(run, DeckCatalog.soulLantern));
      expect(run.cardShards, 0);
    });

    test('Shard Dust adds to the banked Shards', () {
      final run = runWith(const [], balance: plain.copyWith(baseMonsterHp: 10))
        ..grantCard(CardCatalog.shardDust);
      for (var i = 0; i < 30; i++) {
        run.tap();
      }
      expect(run.dustShards, greaterThan(0));
      expect(run.cardShards, (run.dustShards * 1.18).floor());
    });
  });

  test('Road replays pay no Shards (0.23.0)', () {
    final meta = MetaProgress();
    final c = ChallengeCatalog.all.first;
    ChallengeOutcome play() => meta.finishChallenge(
      challenge: c,
      won: true,
      hpShare: 1,
      fightSeconds: 60,
      stageReached: ChallengeDef.levels,
      bossesKilled: 3,
      bonusShards: 8,
      random: Random(1),
    );
    final first = play();
    expect(first.prizeShards, c.firstClearShards + c.threeStarShards);
    final before = meta.shards;
    final again = play();
    expect(again.runShards, 0);
    expect(meta.shards, before);
  });
}
