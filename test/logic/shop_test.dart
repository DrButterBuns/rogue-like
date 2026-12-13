import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:rogue_like/logic/balance.dart';
import 'package:rogue_like/logic/deck.dart';
import 'package:rogue_like/logic/run.dart';
import 'package:rogue_like/logic/shop.dart';

/// No randomness: every tap deals 10 and kills a 10 HP monster that drops
/// 20 dust. Bosses every 2nd stage (same HP), Worlds 4 stages long.
const simple = Balance(
  tapShare: 1,
  spotlightEvery: 0,
  // Plain monsters: these tests count one-tap kills.
  enemyTraits: false,
  autoAttackSeconds: 0,
  surpriseEvery: 0,
  baseMonsterHp: 10,
  hpGrowthPerStage: 1,
  laterHpGrowthPerStage: 1,
  worldHpStep: 1,
  worldStartDrop: 1,
  bossEvery: 2,
  bossHpMultiplier: 1,
  worldLength: 4,
  baseTapDamage: 10,
  damageSpread: 0,
  critChance: 0,
  baseGold: 20,
  goldGrowthPerStage: 1,
  worldPayStep: 0,
  bossGoldMultiplier: 1,
);

void main() {
  group('Shard dust (0.27.0: gold is gone)', () {
    test('every kill banks dust; 10 dust is 1 Shard', () {
      final run = Run(balance: simple);
      final r = run.tap();
      expect(r.killed, isTrue);
      expect(r.gold, 20);
      expect(run.dust, 20);
      expect(run.dustEarned, 20);
      expect(run.dustShards, 2);
      expect(run.bonusShards, 2);
    });

    test('hits that do not kill drop no dust', () {
      final run = Run(
        balance: const Balance(
          tapShare: 1,
          spotlightEvery: 0,
          autoAttackSeconds: 0,
          surpriseEvery: 0,
          baseTapDamage: 1,
          damageSpread: 0,
        ),
      );
      expect(run.tap().gold, 0);
      expect(run.dust, 0);
    });

    test('the Road banks no Shards from kills', () {
      final run = Run(balance: simple, finalStage: 30);
      run.tap();
      expect(run.dust, greaterThan(0));
      expect(run.cardShards, 0);
    });
  });

  group('upgrade picks', () {
    test('a fresh run opens with the World-start pick', () {
      final run = Run(balance: simple, random: Random(1), draft: true);
      expect(run.inShop, isTrue);
      expect(run.shop!.reason, PickReason.worldStart);
      expect(run.shop!.offers, hasLength(simple.pickOffers));
      final ids = run.shop!.offers.map((o) => o.card.id).toSet();
      expect(ids, hasLength(simple.pickOffers));
    });

    test('no pick unless asked (tests and the old flow)', () {
      expect(Run(balance: simple).inShop, isFalse);
    });

    test('taking a pick is free, gives the upgrade and starts the fight', () {
      final run = Run(balance: simple, random: Random(1), draft: true);
      final card = run.shop!.offers[1].card;
      expect(run.buy(1), isTrue);
      expect(run.upgrades, [card]);
      expect(run.inShop, isFalse);
      expect(run.dust, 0);
      expect(run.buy(0), isFalse);
    });

    test('the restart draft has 1 pick per boss behind, plus the start '
        'pick', () {
      // Stage 4 of a 4-stage World with bosses every 2: one boss behind.
      final run = Run(
        balance: simple,
        random: Random(1),
        firstStage: 3,
        draft: true,
      );
      expect(run.shop!.reason, PickReason.draft);
      expect(run.shop!.picksTotal, 2);
      expect(run.shop!.pickNumber, 1);
      run.buy(0);
      expect(run.inShop, isTrue);
      expect(run.shop!.pickNumber, 2);
      run.buy(0);
      expect(run.inShop, isFalse);
      expect(run.upgrades, hasLength(2));
    });

    test('leaving forfeits the picks still owed', () {
      final run = Run(
        balance: simple,
        random: Random(1),
        firstStage: 3,
        draft: true,
      );
      run.leaveShop();
      expect(run.inShop, isFalse);
      expect(run.picksLeft, 0);
      expect(run.upgrades, isEmpty);
    });

    test('every boss opens one pick', () {
      final run = Run(balance: simple, random: Random(1));
      run.tap(); // stage 1
      expect(run.inShop, isFalse);
      run.tap(); // stage 2: boss
      expect(run.inShop, isTrue);
      expect(run.shop!.reason, PickReason.boss);
      expect(run.shop!.picksTotal, 1);
    });

    test('a new World clears the upgrades and opens its start pick', () {
      final run = Run(balance: simple, random: Random(1));
      run.tap();
      run.tap();
      run.buy(0);
      run.tap();
      expect(run.upgrades, hasLength(1));
      // Stage 4: the World boss, an Elite with 20% more HP.
      expect(run.isElite, isTrue);
      while (run.stage == 4) {
        run.tap();
      }
      expect(run.worldsCleared, 1);
      expect(run.upgrades, isEmpty);
      expect(run.shop!.reason, PickReason.worldStart);
      expect(run.stage, 5);
    });

    test('Elite: the World boss has more HP', () {
      const b = Balance(
        tapShare: 1,
        spotlightEvery: 0,
        autoAttackSeconds: 0,
        surpriseEvery: 0,
        baseTapDamage: 1,
        damageSpread: 0,
      );
      final elite = Run(balance: b, firstStage: 100);
      final boss = Run(balance: b, firstStage: 80);
      expect(elite.isElite, isTrue);
      expect(boss.isElite, isFalse);
      expect(
        elite.monsterMaxHp / b.monsterHpForStage(100),
        closeTo(Balance.eliteHpMultiplier, 0.01),
      );
    });
  });

  group('fits the deck', () {
    test('upgrades for card types in the deck come up more often', () {
      var attack = 0, spell = 0;
      for (var seed = 0; seed < 200; seed++) {
        final run = Run(
          balance: simple,
          deck: const [DeckCatalog.quickJab, DeckCatalog.heavyBlow],
          random: Random(seed),
          draft: true,
        );
        expect(run.shop!.deckTypes, {DeckType.attack});
        for (final o in run.shop!.offers) {
          if (o.card.boostType == DeckType.attack) attack++;
          if (o.card.boostType == DeckType.spell) spell++;
        }
      }
      // 3 attack and 3 spell upgrades exist; attack ones weigh 3x.
      expect(attack, greaterThan(spell * 2));
    });
  });
}
