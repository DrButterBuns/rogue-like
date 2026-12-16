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
  bubbleEvery: 0,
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
    test('every kill banks dust; 20 dust is 1 Shard (0.31.0)', () {
      final run = Run(balance: simple);
      final r = run.tap();
      expect(r.killed, isTrue);
      expect(r.gold, 20);
      expect(run.dust, 20);
      expect(run.dustEarned, 20);
      expect(run.dustShards, 1);
      expect(run.bonusShards, 1);
    });

    test('hits that do not kill drop no dust', () {
      final run = Run(
        balance: const Balance(
          tapShare: 1,
          bubbleEvery: 0,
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

  group('Card Shops (0.32.0)', () {
    test('a fresh run opens with the World-start pick of cards', () {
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

    test('offers never repeat a card already in the deck', () {
      for (var seed = 0; seed < 50; seed++) {
        final run = Run(
          balance: simple,
          deck: DeckCatalog.starterDeck,
          random: Random(seed),
          draft: true,
        );
        for (final o in run.shop!.offers) {
          expect(DeckCatalog.starterDeck, isNot(contains(o.card)));
        }
      }
    });

    test('taking a pick is free, adds the card to the run deck and starts '
        'the fight', () {
      final run = Run(
        balance: simple,
        deck: DeckCatalog.starterDeck,
        random: Random(1),
        draft: true,
      );
      final card = run.shop!.offers[1].card;
      expect(run.buy(1), isTrue);
      expect(run.runCards, [card]);
      expect(run.deck, contains(card));
      expect(run.deck, hasLength(DeckCatalog.starterDeck.length + 1));
      expect(run.upgrades, isEmpty);
      expect(run.inShop, isFalse);
      expect(run.dust, 0);
      expect(run.buy(0), isFalse);
    });

    test('remove takes a card out instead; skip takes nothing', () {
      final run = Run(
        balance: simple,
        deck: DeckCatalog.starterDeck,
        random: Random(1),
        firstStage: 3,
        draft: true,
      );
      final gone = DeckCatalog.starterDeck.first;
      expect(run.removeAtShop(gone), isTrue);
      expect(run.deck, isNot(contains(gone)));
      expect(run.removedCards, [gone]);
      expect(run.inShop, isTrue);
      expect(run.skipPick(), isTrue);
      expect(run.inShop, isFalse);
      expect(run.deck, hasLength(DeckCatalog.starterDeck.length - 1));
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
      expect(run.runCards, hasLength(2));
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
      expect(run.runCards, isEmpty);
    });

    test('every boss opens one pick, one offer Rare or better', () {
      for (var seed = 0; seed < 30; seed++) {
        final run = Run(balance: simple, random: Random(seed));
        run.tap(); // stage 1
        expect(run.inShop, isFalse);
        run.tap(); // stage 2: boss
        expect(run.inShop, isTrue);
        expect(run.shop!.reason, PickReason.boss);
        expect(run.shop!.picksTotal, 1);
        expect(
          run.shop!.offers.first.card.rarity.index,
          greaterThanOrEqualTo(DeckRarity.rare.index),
        );
      }
    });

    test('rest stops open a Card Shop when the balance says so', () {
      final run = Run(
        balance: simple.copyWith(
          surpriseEvery: 20,
          surpriseOffset: 2,
          bossEvery: 20,
          worldLength: 100,
          restShop: true,
        ),
        random: Random(1),
      );
      run.tap(); // stage 1; stage 2 is the rest stop
      expect(run.inShop, isTrue);
      expect(run.shop!.reason, PickReason.rest);
      expect(run.stage, 3);
      expect(Balance.standard.restShop, isTrue);
    });

    test('a new World clears the run cards and opens its start pick', () {
      final run = Run(
        balance: simple,
        deck: DeckCatalog.starterDeck,
        random: Random(1),
      );
      run.tap();
      run.tap();
      run.buy(0);
      run.tap();
      expect(run.runCards, hasLength(1));
      // Stage 4: the World boss, an Elite with 20% more HP.
      expect(run.isElite, isTrue);
      while (run.stage == 4) {
        run.tap();
      }
      expect(run.worldsCleared, 1);
      expect(run.runCards, isEmpty);
      expect(run.deck.toSet(), DeckCatalog.starterDeck.toSet());
      expect(run.shop!.reason, PickReason.worldStart);
      expect(run.stage, 5);
    });

    test('Elite: the World boss has more HP', () {
      const b = Balance(
        tapShare: 1,
        bubbleEvery: 0,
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
    test('cards in lanes the deck uses come up more often', () {
      var fire = 0, frost = 0;
      for (var seed = 0; seed < 200; seed++) {
        final run = Run(
          balance: simple,
          deck: const [DeckCatalog.spark, DeckCatalog.ember],
          random: Random(seed),
          draft: true,
        );
        expect(run.shop!.deckLanes, {CardLane.fire});
        for (final o in run.shop!.offers) {
          if (o.card.lane == CardLane.fire) fire++;
          if (o.card.lane == CardLane.frost) frost++;
        }
      }
      expect(fire, greaterThan(frost * 1.5));
    });
  });
}
