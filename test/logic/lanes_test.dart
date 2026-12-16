import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:rogue_like/logic/balance.dart';
import 'package:rogue_like/logic/deck.dart';
import 'package:rogue_like/logic/run.dart';

/// Power 100, no randomness, a monster that never dies on its own, no
/// shops, bubbles or auto attacks unless a test turns them on.
const quiet = Balance(
  baseTapDamage: 100,
  baseMonsterHp: 1000000,
  hpGrowthPerStage: 1,
  bossEvery: 0,
  surpriseEvery: 0,
  damageSpread: 0,
  critChance: 0,
  monsterAttackSeconds: 1000,
  bubbleEvery: 0,
  autoAttackSeconds: 0,
  enrageAfterSeconds: 0,
  enemyTraits: false,
);

Run run(List<PlayCard> deck, {Balance balance = quiet}) =>
    Run(balance: balance, deck: deck, random: Random(1));

int slotOf(Run r, PlayCard c) => r.hand.indexOf(c);

/// Plays [c] from the hand right now (timer ignored).
CardPlay play(Run r, PlayCard c) {
  r.readyCard();
  return r.playCard(slotOf(r, c))!;
}

void main() {
  group('rarity is rules, not stats (0.32.0)', () {
    test('per play, a Legendary hits no harder than a strong common', () {
      // Raw damage per play stays in one band; rarer cards bend rules.
      for (final c in DeckCatalog.collectible) {
        expect(c.damage * c.hits, lessThanOrEqualTo(3.0), reason: c.name);
      }
    });

    test('every Legendary breaks a rule', () {
      for (final c in DeckCatalog.ofRarity(DeckRarity.legendary)) {
        final rule =
            c.hold != null ||
            c.pact ||
            c.buff?.invulnerable == true ||
            c.buff?.bonus?.goldBonus != null;
        expect(rule, isTrue, reason: c.name);
      }
    });

    test('ids are unique', () {
      final ids = DeckCatalog.all.map((c) => c.id).toSet();
      expect(ids, hasLength(DeckCatalog.all.length));
    });
  });

  group('Fire', () {
    test('Ember is Quick and adds Burn; Fan the Flames doubles it', () {
      final r = run([DeckCatalog.ember, DeckCatalog.poisonCloud]);
      play(r, DeckCatalog.ember);
      expect(r.cardReady, isTrue);
      expect(r.burn, closeTo(3, 1e-9));
      play(r, DeckCatalog.poisonCloud);
      expect(r.burn, closeTo(7, 1e-9));
    });

    test('Burn ticks for 0.2x Power per stack a second', () {
      final r = run([DeckCatalog.ember]);
      play(r, DeckCatalog.ember);
      final hp = r.monsterHp;
      r.tick(0.5);
      // 3 stacks x 0.2 x 100 x 0.5s = 30.
      expect(hp - r.monsterHp, 30);
    });

    test('Ember Crown: held, Burn never fades; played, it cashes in', () {
      final r = run([DeckCatalog.inferno, DeckCatalog.ember]);
      play(r, DeckCatalog.ember);
      r.tick(5);
      expect(r.burn, closeTo(3, 1e-9));
      final before = r.monsterHp;
      final res = play(r, DeckCatalog.inferno);
      // 1.2 x 3 stacks x 100.
      expect(res.damage, 360);
      expect(r.burn, 0);
      expect(before - r.monsterHp, 360);
    });

    test('Meteor hits harder per Burn', () {
      final r = run([DeckCatalog.meteor, DeckCatalog.ember]);
      play(r, DeckCatalog.ember);
      expect(play(r, DeckCatalog.meteor).damage, (2 + 0.4 * 3) * 100);
    });

    test('Wildfire: the Burn moves to the next monster', () {
      final r = run(const [
        DeckCatalog.fireball,
      ], balance: quiet.copyWith(baseMonsterHp: 200));
      play(r, DeckCatalog.fireball);
      final left = r.burn;
      expect(left, greaterThan(0));
      // Finish it with Burn ticks.
      while (r.stage == 1) {
        r.tick(0.5);
      }
      expect(r.burn, greaterThan(0));
      expect(r.wildfire, isFalse);
    });
  });

  group('Frost', () {
    test('5 Chill freezes the monster and resets', () {
      final r = run([DeckCatalog.frostBite, DeckCatalog.flurry]);
      play(r, DeckCatalog.frostBite);
      expect(r.chill, 2);
      final slow = r.attackSeconds;
      expect(slow, greaterThan(run(const []).attackSeconds));
      play(r, DeckCatalog.flurry); // +1 a hit: 3, 4, then freeze at 5
      expect(r.isFrozen, isTrue);
      expect(r.chill, 1);
    });

    test('Shatter: +1x per Chill, then clears it', () {
      final r = run([DeckCatalog.shatter, DeckCatalog.frostBite]);
      play(r, DeckCatalog.frostBite);
      expect(play(r, DeckCatalog.shatter).damage, 400);
      expect(r.chill, 0);
    });

    test('Chill fades one stack every 3s; Permafrost stops it', () {
      final r = run([DeckCatalog.frostBite, DeckCatalog.timeWarp]);
      play(r, DeckCatalog.frostBite);
      r.tick(3.01);
      expect(r.chill, 1);
      play(r, DeckCatalog.timeWarp);
      expect(r.chill, 3);
      r.tick(9);
      expect(r.chill, 3);
    });

    test('Ice Age freezes and makes Chill count double', () {
      final r = run([DeckCatalog.blizzard, DeckCatalog.frostBite]);
      play(r, DeckCatalog.blizzard);
      expect(r.frozenSeconds, closeTo(3, 1e-9));
      r.tick(3.1);
      play(r, DeckCatalog.frostBite);
      expect(r.chill, 4);
    });
  });

  group('Toss', () {
    test('swiping a card away draws the next one, once per card played', () {
      final r = run([
        DeckCatalog.heavyBlow,
        DeckCatalog.twinDaggers,
        DeckCatalog.spark,
        DeckCatalog.ember,
        DeckCatalog.bandage,
      ]);
      final next = r.nextCard;
      final gone = r.hand[0];
      expect(r.toss(0), isTrue);
      expect(r.hand[0], next);
      expect(r.drawPile.last, gone);
      expect(r.canToss, isFalse);
      expect(r.toss(1), isFalse);
      r.readyCard();
      r.playCard(1);
      expect(r.canToss, isTrue);
    });

    test('with no card played, a toss comes back after a card timer', () {
      final r = run([
        DeckCatalog.heavyBlow,
        DeckCatalog.twinDaggers,
        DeckCatalog.spark,
        DeckCatalog.ember,
        DeckCatalog.bandage,
      ]);
      r.toss(0);
      r.tick(DeckRules.playCooldown + 0.01);
      expect(r.canToss, isTrue);
    });

    test('Toss effects happen; Juggler doubles them and lifts the limit', () {
      final r = run([
        DeckCatalog.frenzy,
        DeckCatalog.frostBite,
        DeckCatalog.heavyBlow,
        DeckCatalog.twinDaggers,
        DeckCatalog.spark,
      ]);
      play(r, DeckCatalog.frenzy);
      r.toss(slotOf(r, DeckCatalog.frostBite));
      expect(r.chill, 4);
      expect(r.canToss, isTrue);
    });

    test('Spare Parts tossed primes the next card', () {
      final r = run([
        DeckCatalog.spareParts,
        DeckCatalog.heavyBlow,
        DeckCatalog.twinDaggers,
        DeckCatalog.spark,
        DeckCatalog.ember,
      ]);
      r.toss(slotOf(r, DeckCatalog.spareParts));
      expect(r.prime, closeTo(0.5, 1e-9));
      final blow = slotOf(r, DeckCatalog.heavyBlow);
      if (blow >= 0) expect(play(r, DeckCatalog.heavyBlow).damage, 450);
    });
  });

  group('While in hand', () {
    test('Bottomless Bag holds a 5th card; played, the hand is 4 again', () {
      final deck = [
        DeckCatalog.bottomlessBag,
        DeckCatalog.heavyBlow,
        DeckCatalog.twinDaggers,
        DeckCatalog.spark,
        DeckCatalog.ember,
        DeckCatalog.bandage,
        DeckCatalog.focus,
        DeckCatalog.haste,
        DeckCatalog.wolfPup,
        DeckCatalog.skeleton,
        DeckCatalog.parry,
        DeckCatalog.coinToss,
      ];
      final r = run(deck);
      // Deal order is random: make sure the bag is in hand.
      while (slotOf(r, DeckCatalog.bottomlessBag) < 0) {
        r.readyCard();
        r.playCard(0);
      }
      expect(r.hand, hasLength(5));
      expect(r.handSlots, 5);
      play(r, DeckCatalog.bottomlessBag);
      expect(r.hand, hasLength(4));
      expect(r.freeCards, 3);
      r.playCard(0);
      expect(r.cardReady, isTrue);
      expect(r.freeCards, 2);
      expect(r.deck, hasLength(deck.length));
    });

    test('The Hourglass held makes the card timer 2s', () {
      final r = run([DeckCatalog.ascension, DeckCatalog.heavyBlow]);
      expect(r.cardCooldown, 2);
      play(r, DeckCatalog.heavyBlow);
      expect(r.cardWait, 2);
    });

    test('Titan Strike held makes Attacks 50% stronger', () {
      final r = run([DeckCatalog.titanStrike, DeckCatalog.heavyBlow]);
      expect(play(r, DeckCatalog.heavyBlow).damage, 450);
    });

    test('auto-play keeps While-in-hand cards', () {
      final r = run([DeckCatalog.ascension, DeckCatalog.heavyBlow]);
      expect(r.cardScore(slotOf(r, DeckCatalog.ascension)), lessThan(0));
      expect(r.autoPickCard(), slotOf(r, DeckCatalog.heavyBlow));
    });
  });

  group('Tap', () {
    test('taps do nothing without Tap cards', () {
      final r = run([DeckCatalog.heavyBlow]);
      // The game only sends taps to the run when they deal damage.
      expect(r.tapsDeal, isFalse);
      expect(r.tapDamage, 0);
    });

    test('Knuckle Up turns taps on for a while', () {
      final r = run([DeckCatalog.knuckleUp]);
      play(r, DeckCatalog.knuckleUp);
      expect(r.tapsDeal, isTrue);
      expect(r.tap().damage, 12);
      r.tick(8.1);
      expect(r.tapsDeal, isFalse);
    });

    test('Thousand Fists: held, small taps; played, 40 big taps', () {
      final r = run([
        DeckCatalog.thousandFists,
        DeckCatalog.heavyBlow,
        DeckCatalog.twinDaggers,
        DeckCatalog.spark,
        DeckCatalog.bandage,
      ]);
      while (slotOf(r, DeckCatalog.thousandFists) < 0) {
        r.toss(0);
        r.readyCard();
        r.playCard(0);
      }
      expect(r.tap().damage, 10);
      play(r, DeckCatalog.thousandFists);
      expect(r.tapCharges, 40);
      expect(r.tap().damage, 50);
      expect(r.tapCharges, 39);
    });

    test('Rhythm: every 15 taps the card timer drops 1s', () {
      final r = run([DeckCatalog.rhythm, DeckCatalog.heavyBlow]);
      play(r, DeckCatalog.rhythm);
      expect(r.cardWait, DeckRules.playCooldown);
      for (var i = 0; i < 15; i++) {
        r.tap();
      }
      expect(r.cardWait, DeckRules.playCooldown - 1);
    });
  });

  group('engines', () {
    test('Echo Chamber: the next 3 cards play a copy at 50%', () {
      final r = run([DeckCatalog.echoChamber, DeckCatalog.heavyBlow]);
      play(r, DeckCatalog.echoChamber);
      expect(play(r, DeckCatalog.heavyBlow).damage, 450);
      expect(r.echoesLeft, 2);
    });

    test('Overclock: 1.5s timer, then 3s without cards', () {
      final r = run([DeckCatalog.overclock, DeckCatalog.heavyBlow]);
      play(r, DeckCatalog.overclock);
      expect(r.cardCooldown, 1.5);
      r.tick(8.1);
      expect(r.cardWait, greaterThanOrEqualTo(2.9));
    });

    test('Ancient Treant: summons stay all fight, autos stop', () {
      final r = run(const [
        DeckCatalog.ancientTreant,
      ], balance: quiet.copyWith(autoAttackSeconds: 1));
      play(r, DeckCatalog.ancientTreant);
      expect(r.pactActive, isTrue);
      r.takeAutoAttacks();
      r.tick(10);
      expect(r.summons, hasLength(1));
      expect(r.takeAutoAttacks(), isEmpty);
    });

    test('Pack Howl makes summons act now', () {
      final r = run([DeckCatalog.wolfPup, DeckCatalog.beastCall]);
      play(r, DeckCatalog.wolfPup);
      final hp = r.monsterHp;
      play(r, DeckCatalog.beastCall);
      // Two wolf bites (0.6x) and a spirit bite (2x): no companion.
      expect(hp - r.monsterHp, 60 + 60 + 200);
    });
  });
}
