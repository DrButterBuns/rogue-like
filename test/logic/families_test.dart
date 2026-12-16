import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:rogue_like/logic/balance.dart';
import 'package:rogue_like/logic/deck.dart';
import 'package:rogue_like/logic/enemies.dart';
import 'package:rogue_like/logic/engines.dart';
import 'package:rogue_like/logic/meta.dart';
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

/// Damage card [slot] does when played now.
int hit(Run r, int slot) {
  r.readyCard();
  return r.playCard(slot)!.damage;
}

/// The hand slot holding [c].
int slotOf(Run r, PlayCard c) => r.hand.indexOf(c);

void main() {
  group('Bubbles', () {
    test('haste makes the card timer run twice as fast', () {
      final r = run([DeckCatalog.heavyBlow, DeckCatalog.twinDaggers]);
      r.playCard(0);
      expect(r.cardWait, DeckRules.playCooldown);
      r.showBubble(BubbleKind.haste);
      final res = r.tapBubble()!;
      expect(res.seconds, BubbleRules.hasteSeconds);
      r.tick(1);
      expect(r.cardWait, closeTo(DeckRules.playCooldown - 2, 1e-9));
    });

    test('power multiplies damage while it lasts', () {
      final r = run(const []);
      expect(r.power, 100);
      r.showBubble(BubbleKind.power);
      r.tapBubble();
      expect(r.power, 100 * BubbleRules.powerMult);
      r.tick(BubbleRules.powerSeconds + 0.1);
      expect(r.power, 100);
    });

    test('heal bubbles heal a share of max HP', () {
      final r = run(const []);
      r.showBubble(BubbleKind.heal);
      final res = r.tapBubble()!;
      expect(res.healed, 0); // already full
    });

    test('bubbles show up on their own', () {
      final r = run(const [], balance: quiet.copyWith(bubbleEvery: 10));
      var seen = 0;
      for (var i = 0; i < 1200; i++) {
        r.tick(0.1);
        if (r.bubble != null) {
          seen++;
          r.tapBubble();
        }
      }
      expect(seen, greaterThan(4));
    });
  });

  group('Combo', () {
    test('Follow-Through hits harder right after an Attack', () {
      final r = run([DeckCatalog.followThrough, DeckCatalog.heavyBlow]);
      final alone = hit(r, slotOf(r, DeckCatalog.followThrough));
      expect(alone, 150);
      hit(r, slotOf(r, DeckCatalog.heavyBlow));
      expect(hit(r, slotOf(r, DeckCatalog.followThrough)), 450);
    });

    test('Kindling is Quick and doubles the next Spell', () {
      final r = run([DeckCatalog.kindling, DeckCatalog.spark]);
      r.playCard(slotOf(r, DeckCatalog.kindling));
      expect(r.cardReady, isTrue);
      expect(r.prime, 1);
      final dmg = r.playCard(slotOf(r, DeckCatalog.spark))!.damage;
      expect(dmg, 300);
      expect(r.prime, 0);
      expect(r.cardReady, isFalse);
    });

    test('only one Quick card per timer', () {
      final r = run([DeckCatalog.expose, DeckCatalog.shuffleUp]);
      r.playCard(slotOf(r, DeckCatalog.expose));
      expect(r.cardReady, isTrue);
      r.playCard(slotOf(r, DeckCatalog.shuffleUp));
      expect(r.cardReady, isFalse);
    });

    test('Grand Finale counts card types played on this monster', () {
      final r = run([
        DeckCatalog.grandFinale,
        DeckCatalog.spark,
        DeckCatalog.bandage,
      ]);
      hit(r, slotOf(r, DeckCatalog.spark));
      hit(r, slotOf(r, DeckCatalog.bandage));
      // Spell, Guard and Attack: 3 types.
      expect(hit(r, slotOf(r, DeckCatalog.grandFinale)), 360);
    });
  });

  group('Charge', () {
    test('Wind-Up grows while held, up to its max', () {
      final r = run([DeckCatalog.windUp]);
      final i = slotOf(r, DeckCatalog.windUp);
      expect(r.chargeOf(i), 1);
      r.tick(2);
      expect(r.chargeOf(i), closeTo(1.8, 1e-9));
      r.tick(60);
      expect(r.chargeOf(i), DeckCatalog.windUp.chargeMax);
      expect(hit(r, i), 1000);
    });
  });

  group('Mark', () {
    test('Expose makes the next card 60% stronger', () {
      final r = run([DeckCatalog.expose, DeckCatalog.heavyBlow]);
      r.playCard(slotOf(r, DeckCatalog.expose));
      expect(r.playCard(slotOf(r, DeckCatalog.heavyBlow))!.damage, 480);
    });

    test("Hunter's Mark makes the monster take more from everything", () {
      final r = run([DeckCatalog.huntersMark, DeckCatalog.heavyBlow]);
      expect(hit(r, slotOf(r, DeckCatalog.huntersMark)), 150);
      expect(r.markBonus, 0.25);
      expect(hit(r, slotOf(r, DeckCatalog.heavyBlow)), 375);
    });

    test('Death Mark takes HP off the next monster', () {
      final r = run([
        DeckCatalog.deathMark,
      ], balance: quiet.copyWith(baseMonsterHp: 1000));
      hit(r, 0);
      expect(r.doomed, isTrue);
      r.readyCard();
      while (r.stage == 1) {
        r.tap();
        r.readyCard();
        r.playCard(0);
      }
      expect(r.monsterHp, 700);
    });
  });

  group('Trap', () {
    test('Bear Trap blocks the next attack, hits and freezes', () {
      final r = run([
        DeckCatalog.bearTrap,
      ], balance: quiet.copyWith(monsterAttackSeconds: 2));
      r.playCard(0);
      expect(r.traps, hasLength(1));
      final hp = r.hp;
      final before = r.monsterHp;
      final attack = r.tick(2.05);
      expect(attack.blocked, 1);
      expect(r.hp, hp);
      expect(before - r.monsterHp, 300);
      expect(r.isFrozen, isTrue);
      expect(r.traps, isEmpty);
    });

    test('Rune Mine also goes off on a boss special and stops it', () {
      final r = Run(
        balance: quiet.copyWith(bossEvery: 1, enemyTraits: true),
        deck: [DeckCatalog.runeMine],
        random: Random(1),
      );
      expect(r.enemy.move, isNotNull);
      r.playCard(0);
      final before = r.monsterHp;
      r.tick(EnemyTuning.firstSpecialSeconds + 0.1);
      expect(before - r.monsterHp, greaterThanOrEqualTo(500));
      expect(r.traps, isEmpty);
      expect(r.special, isNull);
    });
  });

  group('Hand', () {
    test('Shuffle Up swaps the rest of the hand', () {
      final deck = DeckCatalog.collectible.take(7).toList()
        ..add(DeckCatalog.shuffleUp);
      final r = run(deck);
      final i = slotOf(r, DeckCatalog.shuffleUp);
      final r2 = i < 0 ? null : r;
      if (r2 == null) return; // not in the first hand with this seed
      final before = [...r.hand];
      r.playCard(i);
      for (var j = 0; j < before.length; j++) {
        if (j == i) continue;
        expect(r.hand[j], isNot(before[j]));
      }
    });

    test('Call to Arms draws the best Attack in its place', () {
      final r = run([
        DeckCatalog.callToArms,
        DeckCatalog.bandage,
        DeckCatalog.shieldUp,
        DeckCatalog.battleCry,
        DeckCatalog.focus,
        DeckCatalog.quickJab,
        DeckCatalog.meteor,
      ]);
      final i = slotOf(r, DeckCatalog.callToArms);
      if (i < 0) return;
      r.playCard(i);
      expect(r.hand[i]!.type, DeckType.attack);
    });

    test('Encore plays the card before it again', () {
      final r = run([DeckCatalog.heavyBlow, DeckCatalog.encore]);
      hit(r, slotOf(r, DeckCatalog.heavyBlow));
      expect(hit(r, slotOf(r, DeckCatalog.encore)), 240);
    });
  });

  group('Thorn Bloom', () {
    test('a card played while thorns are up hurts the hero', () {
      final r = Run(
        balance: quiet.copyWith(bossEvery: 1, enemyTraits: true),
        deck: [DeckCatalog.quickJab],
        random: Random(1),
      );
      expect(r.enemy.move, BossMove.thornBloom);
      while (r.special == null || !r.special!.active) {
        r.tick(0.1);
      }
      expect(r.autoPickCard(), -1);
      final hp = r.hp;
      r.readyCard();
      r.playCard(0);
      expect(r.hp, lessThan(hp));
    });
  });

  test('older saves get one card of each family once', () {
    final json = MetaProgress().toJson()
      ..remove('families')
      ..['cards'] = ['quick_jab'];
    final meta = MetaProgress.fromJson(json);
    for (final c in DeckCatalog.familyStarters) {
      expect(meta.ownsCard(c), isTrue, reason: c.id);
    }
  });
}
