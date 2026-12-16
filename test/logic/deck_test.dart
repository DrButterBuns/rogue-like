import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:rogue_like/logic/balance.dart';
import 'package:rogue_like/logic/cards.dart';
import 'package:rogue_like/logic/challenges.dart';
import 'package:rogue_like/logic/deck.dart';
import 'package:rogue_like/logic/heroes.dart';
import 'package:rogue_like/logic/meta.dart';
import 'package:rogue_like/logic/run.dart';

/// Tap damage 10, no crits or spread, plain monsters with lots of HP that
/// hit for 10 every 3 seconds, no auto attack.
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

Run runWith(List<PlayCard> deck, {Balance balance = plain, int seed = 1}) =>
    Run(balance: balance, deck: deck, random: Random(seed))..readyCard();

void main() {
  group('catalog', () {
    test('lots of cards: every type, every rarity, unique ids', () {
      expect(DeckCatalog.collectible.length, greaterThanOrEqualTo(60));
      final ids = {for (final c in DeckCatalog.all) c.id};
      expect(ids, hasLength(DeckCatalog.all.length));
      for (final t in DeckType.values) {
        expect(
          DeckCatalog.ofType(t).length,
          greaterThanOrEqualTo(9),
          reason: '$t',
        );
      }
      for (final r in DeckRarity.values) {
        if (r == DeckRarity.hero) continue;
        expect(DeckCatalog.ofRarity(r), isNotEmpty, reason: '$r');
      }
      for (final c in DeckCatalog.all) {
        expect(c.text, isNotEmpty);
      }
      expect(DeckCatalog.heroCards, hasLength(HeroCatalog.all.length));
    });

    test('the starter deck is 8 different commons', () {
      expect(DeckCatalog.starterDeck, hasLength(DeckRules.deckSize));
      expect(DeckCatalog.starterDeck.toSet(), hasLength(DeckRules.deckSize));
      expect(
        DeckCatalog.starterDeck.every((c) => c.rarity == DeckRarity.common),
        isTrue,
      );
    });

    test('every card type has shop upgrades that boost it', () {
      for (final t in DeckType.values) {
        expect(
          CardCatalog.basics.where((c) => c.boostType == t).length,
          greaterThanOrEqualTo(2),
          reason: '$t',
        );
      }
    });
  });

  group('hand and draw', () {
    test('3 cards in hand; a played card goes to the bottom', () {
      final deck = DeckCatalog.starterDeck;
      final run = runWith(deck);
      expect(run.hand, hasLength(DeckRules.handSize));
      expect(run.drawPile, hasLength(deck.length - DeckRules.handSize));
      final played = run.hand[1]!;
      final next = run.nextCard!;
      expect(run.playCard(1), isNotNull);
      expect(run.hand[1], next);
      expect(run.drawPile.last, played);
      expect(run.cardsPlayed, 1);
      expect({...run.hand.nonNulls, ...run.drawPile}, deck.toSet());
    });

    test('cards cost nothing: one can be played every 3 seconds', () {
      final run = Run(
        balance: plain,
        deck: const [DeckCatalog.heavyBlow, DeckCatalog.twinDaggers],
        random: Random(1),
      );
      // Ready from the first second of the run.
      expect(run.cardReady, isTrue);
      expect(run.canPlay(0), isTrue);
      run.playCard(0);
      expect(run.cardReady, isFalse);
      expect(run.cardWait, DeckRules.playCooldown);
      expect(run.canPlay(0), isFalse);
      expect(run.playCard(0), isNull);
      // Taps don't speed it up.
      for (var i = 0; i < 20; i++) {
        run.tap();
      }
      expect(run.canPlay(0), isFalse);
      run.tick(2.9);
      expect(run.canPlay(0), isFalse);
      expect(run.cardReadyProgress, closeTo(2.9 / 3, 1e-9));
      run.tick(0.2);
      expect(run.canPlay(0), isTrue);
    });

    test('Focus Crystal powers every card type', () {
      final run = Run(balance: plain, deck: const [DeckCatalog.spark])
        ..grantCard(CardCatalog.focusCrystal);
      for (final t in DeckType.values) {
        expect(run.powerOf(t), closeTo(0.30, 1e-9), reason: '$t');
      }
    });
  });

  group('effects', () {
    test('attack cards hit for a multiple of tap damage', () {
      final run = runWith(const [DeckCatalog.heavyBlow]);
      expect(run.playCard(0)!.damage, 30);
    });

    test('upgrades raise the power of their card type', () {
      final run = runWith(const [DeckCatalog.heavyBlow])
        ..grantCard(CardCatalog.whetstone);
      expect(run.powerOf(DeckType.attack), closeTo(0.45, 1e-9));
      // Whetstone also adds 24% tap damage.
      expect(run.playCard(0)!.damage, closeTo(10 * 1.24 * 3 * 1.45, 2));
    });

    test('opening, execute and boss bonuses', () {
      final run = runWith(const [DeckCatalog.openingStrike]);
      expect(run.playCard(0)!.damage, 45);
      run.readyCard();
      expect(run.playCard(0)!.damage, 20);
    });

    test('buffs last a while, then end', () {
      final run = runWith(const [DeckCatalog.battleCry]);
      run.playCard(0);
      expect(run.tapDamage, closeTo(12.5, 1e-9));
      expect(run.buffs, hasLength(1));
      run.tick(4.1);
      expect(run.buffs, isEmpty);
      expect(run.tapDamage, closeTo(10, 1e-9));
    });

    test('buff power makes buffs last longer', () {
      final run = runWith(const [DeckCatalog.battleCry])
        ..grantCard(CardCatalog.hourglass);
      run.playCard(0);
      expect(run.buffs.single.seconds, closeTo(4 * 1.45, 1e-9));
    });

    test('Burn stacks tick on the monster, fade, and stop when it dies', () {
      final run = runWith(const [DeckCatalog.ember]);
      run.playCard(0);
      expect(run.burn, closeTo(3, 1e-9));
      final hp = run.monsterHp;
      run.tick(2.0);
      final hits = run.takeCardHits();
      expect(hits, hasLength(4));
      expect(hits.every((h) => h.isBurn), isTrue);
      expect(run.monsterHp, lessThan(hp));
      // It fades: 20% a second.
      expect(run.burn, lessThan(3 * 0.8 * 0.8 + 0.01));
      run.tick(20);
      expect(run.burn, 0);

      // A kill clears the burn.
      final weak = runWith(const [
        DeckCatalog.ember,
      ], balance: plain.copyWith(baseMonsterHp: 30));
      weak.playCard(0);
      for (var i = 0; i < 3; i++) {
        weak.tap();
      }
      expect(weak.stage, 2);
      expect(weak.burn, 0);
    });

    test('summons fight on their own for a while', () {
      final run = runWith(const [DeckCatalog.wolfPup]);
      run.playCard(0);
      run.tick(3.05);
      final hits = run.takeCardHits();
      expect(hits, hasLength(3));
      expect(hits.first.damage, 6);
      run.tick(10);
      expect(run.summons, isEmpty);
    });

    test('freeze stops monster attacks', () {
      final run = runWith(const [DeckCatalog.frostNova]);
      run.playCard(0);
      expect(run.isFrozen, isTrue);
      final hp = run.hp;
      run.tick(4.9);
      expect(run.hp, hp);
      // The freeze ends.
      run.tick(0.2);
      expect(run.isFrozen, isFalse);
    });

    test('shields block hits; Parry strikes back', () {
      final run = runWith(const [DeckCatalog.parry]);
      run.playCard(0);
      expect(run.shieldLeft, 1);
      final hp = run.hp;
      final monster = run.monsterHp;
      final a = run.tick(3.01);
      expect(a.blocked, 1);
      expect(a.counterDamage, 20);
      expect(run.hp, hp);
      expect(run.monsterHp, monster - 20);
      run.tick(3.0);
      expect(run.hp, hp - 10);
    });

    test('Immortal: no damage while it lasts', () {
      final run = runWith(const [DeckCatalog.immortal]);
      run.tick(1.0);
      run.playCard(0);
      final hp = run.hp;
      // The monster's attack at 3s lands while Immortal lasts.
      run.tick(1.0);
      final a = run.tick(1.01);
      expect(run.hp, hp);
      expect(a, isNot(MonsterAttack.none));
    });

    test('heals scale with guard power', () {
      final run = runWith(const [DeckCatalog.bandage]);
      run.tick(3.01);
      run.tick(3.0);
      expect(run.hp, 80);
      expect(run.playCard(0)!.healed, 6);
    });

    test('Greed cards bank Shards; Bounty Mark pays 50% more for a kill', () {
      final run = runWith(const [DeckCatalog.coinToss]);
      expect(run.playCard(0)!.goldGained, 10);
      expect(run.dust, 10);

      final bounty = runWith(const [
        DeckCatalog.bountyMark,
      ], balance: plain.copyWith(baseMonsterHp: 10));
      bounty.playCard(0);
      expect(bounty.tap().gold, 15);
      expect(bounty.bounty, 0);
    });

    test('Whistle calls the companion, or a spirit bites', () {
      final run = runWith(const [DeckCatalog.whistle]);
      expect(run.playCard(0)!.damage, 20);
    });
  });

  group('collection and deck', () {
    test('a new save owns the starter cards with the starter deck', () {
      final meta = MetaProgress();
      expect(meta.deck, DeckCatalog.starterDeck);
      expect(meta.deckReady, isTrue);
      expect(meta.collection, hasLength(18));
      expect(meta.deckForRun, hasLength(DeckRules.deckSize));
    });

    test('8 different owned cards, no more', () {
      final meta = MetaProgress();
      expect(meta.addToDeck(DeckCatalog.frostBite), isFalse); // full
      expect(meta.removeFromDeck(DeckCatalog.quickJab), isTrue);
      expect(meta.deckReady, isFalse);
      expect(meta.addToDeck(DeckCatalog.meteor), isFalse); // not owned
      expect(meta.addToDeck(DeckCatalog.heavyBlow), isFalse); // already in
      expect(meta.addToDeck(DeckCatalog.frostBite), isTrue);
      expect(meta.deckReady, isTrue);
    });

    test('collection and deck are saved', () {
      final meta = MetaProgress()
        ..addCard(DeckCatalog.meteor)
        ..removeFromDeck(DeckCatalog.battleCry)
        ..addToDeck(DeckCatalog.meteor);
      final loaded = MetaProgress.fromJson(meta.toJson());
      expect(loaded.collection, meta.collection);
      expect(loaded.deck, meta.deck);
    });

    test('old saves get the starter cards plus the five ability cards', () {
      final old = MetaProgress.fromJson({'shards': 10, 'runs': 5});
      expect(old.deck, DeckCatalog.starterDeck);
      for (final c in DeckCatalog.legacyAbilities) {
        expect(old.ownsCard(c), isTrue);
      }
      // A brand new save doesn't.
      expect(MetaProgress.fromJson({}).ownsCard(DeckCatalog.meteor), isFalse);
    });

    test('packs cost Shards; copies turn into Shards', () {
      final meta = MetaProgress(shards: 10000);
      final random = Random(5);
      var newCards = 0, copies = 0;
      for (var i = 0; i < 40; i++) {
        final before = meta.shards;
        final o = meta.openPack(CardPack.big, random)!;
        expect(o.drops, hasLength(CardPack.big.cards));
        expect(meta.shards, before - CardPack.big.cost + o.salvage);
        newCards += o.drops.where((d) => d.isNew).length;
        copies += o.drops.where((d) => !d.isNew).length;
      }
      expect(newCards, greaterThan(20));
      expect(copies, greaterThan(0));
      expect(MetaProgress().openPack(CardPack.basic, random), isNull);
    });

    test('pack odds never give a hero card', () {
      final random = Random(9);
      for (var i = 0; i < 200; i++) {
        for (final c in CardPack.royal.roll(random)) {
          expect(c.isHeroCard, isFalse);
        }
      }
    });

    test('bosses sometimes drop a card not owned yet', () {
      final meta = MetaProgress();
      var found = 0;
      for (var seed = 0; seed < 40; seed++) {
        final run = Run(
          balance: plain.copyWith(baseMonsterHp: 1, bossEvery: 1),
          findableCards: meta.lockedCards,
          random: Random(seed),
        );
        for (var i = 0; i < 10; i++) {
          run.leaveShop(); // every boss opens a pick
          run.tap();
        }
        for (final c in run.cardsFound) {
          expect(meta.ownsCard(c), isFalse);
        }
        found += run.cardsFound.length;
      }
      // 25% a boss, 400 bosses.
      expect(found, inInclusiveRange(60, 140));
    });

    test('a first challenge clear gives a new card', () {
      final meta = MetaProgress();
      final before = meta.collection.length;
      final out = meta.finishChallenge(
        challenge: ChallengeCatalog.all.first,
        won: true,
        hpShare: 1,
        fightSeconds: 60,
        stageReached: 30,
        bossesKilled: 3,
        random: Random(1),
      );
      expect(out.card, isNotNull);
      expect(meta.collection, hasLength(before + 1));
      final again = meta.finishChallenge(
        challenge: ChallengeCatalog.all.first,
        won: true,
        hpShare: 1,
        fightSeconds: 60,
        stageReached: 30,
        bossesKilled: 3,
        random: Random(1),
      );
      expect(again.card, isNull);
    });
  });
}
