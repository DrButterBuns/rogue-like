import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:rogue_like/logic/balance.dart';
import 'package:rogue_like/logic/deck.dart';
import 'package:rogue_like/logic/enemies.dart';
import 'package:rogue_like/logic/run.dart';

/// Plain numbers: 10 damage a tap, no crits or spread, no auto attack,
/// 100 HP monsters hitting for 10 every 3 s, no shops or rest stops.
const plain = Balance(
  tapShare: 1,
  bubbleEvery: 0,
  autoAttackSeconds: 0,
  surpriseEvery: 0,
  baseMonsterHp: 100,
  hpGrowthPerStage: 1,
  baseTapDamage: 10,
  damageSpread: 0,
  critChance: 0,
  baseMonsterDamage: 10,
  monsterDamageGrowthPerStage: 1,
  enrageAfterSeconds: 0,
);

Run runWith(EnemyDef enemy, {Balance balance = plain}) =>
    Run(balance: balance, onlyEnemy: enemy, random: Random(1));

void main() {
  group('catalog', () {
    test('6 monsters and 4 bosses with unique ids', () {
      expect(EnemyCatalog.normals, hasLength(6));
      expect(EnemyCatalog.bosses, hasLength(4));
      expect(EnemyCatalog.all.map((e) => e.id).toSet(), hasLength(10));
      expect(EnemyCatalog.bosses.every((b) => b.isBoss), isTrue);
      expect(EnemyCatalog.normals.any((e) => e.isBoss), isFalse);
      expect(EnemyCatalog.byId('twin_slime'), EnemyCatalog.twinSlime);
    });

    test('more kinds unlock as stages go up', () {
      expect(EnemyCatalog.poolFor(1), [EnemyCatalog.pebbleGrub]);
      // 0.27.0: spread over the first 70 stages of World 1.
      expect(EnemyCatalog.poolFor(25), hasLength(3));
      expect(EnemyCatalog.poolFor(70), hasLength(6));
    });

    test('bosses come in order and then repeat', () {
      expect(EnemyCatalog.bossNumber(1), EnemyCatalog.brambleKnight);
      expect(EnemyCatalog.bossNumber(2), EnemyCatalog.stoneColossus);
      expect(EnemyCatalog.bossNumber(3), EnemyCatalog.emberWyrm);
      expect(EnemyCatalog.bossNumber(4), EnemyCatalog.hiveMother);
      expect(EnemyCatalog.bossNumber(5), EnemyCatalog.brambleKnight);
    });

    test('a run mixes kinds, starting with Pebble Grubs', () {
      final run = Run(random: Random(3));
      expect(run.enemy, EnemyCatalog.pebbleGrub);
      final seen = <EnemyDef>{};
      for (var stage = 3; stage < 90; stage++) {
        for (var i = 0; i < 20; i++) {
          seen.add(EnemyCatalog.roll(stage, Random(stage * 100 + i)));
        }
      }
      expect(seen, containsAll(EnemyCatalog.normals));
    });

    test('a boss stage uses the boss of that number', () {
      final run = Run(random: Random(1), firstStage: 20);
      expect(run.enemy, EnemyCatalog.brambleKnight);
      expect(
        Run(random: Random(1), firstStage: 60).enemy,
        EnemyCatalog.emberWyrm,
      );
      // The World boss is an Elite, rotating by World.
      final elite = Run(random: Random(1), firstStage: 100);
      expect(elite.isElite, isTrue);
      expect(elite.enemy, EnemyCatalog.brambleKnight);
      expect(
        Run(random: Random(1), firstStage: 200).enemy,
        EnemyCatalog.stoneColossus,
      );
    });

    test('enemyTraits off: the plain monster everywhere', () {
      final run = Run(
        balance: const Balance(tapShare: 1, bubbleEvery: 0, enemyTraits: false),
        firstStage: 20,
      );
      expect(run.enemy, EnemyCatalog.pebbleGrub);
      run.tick(30);
      expect(run.special, isNull);
    });
  });

  group('monster tricks', () {
    test('Shell Beetle: first hits are cut, then the shell cracks', () {
      final run = runWith(EnemyCatalog.shellBeetle);
      expect(run.monsterMaxHp, 95);
      for (var i = 0; i < EnemyTuning.armorHits; i++) {
        expect(run.tap().damage, 4);
      }
      expect(run.armorLeft, 0);
      expect(
        run.takeEnemyEvents().map((e) => e.kind),
        contains(EnemyEventKind.armorBroken),
      );
      expect(run.tap().damage, 10);
    });

    test('Needle Wasp: attacks sooner for less', () {
      final run = runWith(EnemyCatalog.needleWasp);
      expect(run.attackSeconds, closeTo(1.8, 1e-9));
      expect(run.monsterDamage, 6);
      run.tick(1.81);
      expect(run.hp, run.playerMaxHp - 6);
    });

    test('Moss Mender heals itself over time', () {
      final run = runWith(EnemyCatalog.mossMender);
      for (var i = 0; i < 5; i++) {
        run.tap();
      }
      final hp = run.monsterHp;
      run.tick(EnemyTuning.regenSeconds + 0.01);
      expect(run.monsterHp, hp + (run.monsterMaxHp * 0.05).round());
      expect(
        run.takeEnemyEvents().map((e) => e.kind),
        contains(EnemyEventKind.healed),
      );
    });

    test('Twin Slime splits once, and only the second death counts', () {
      final run = runWith(EnemyCatalog.twinSlime);
      final max = run.monsterMaxHp;
      expect(max, 70);
      for (var i = 0; i < 7; i++) {
        expect(run.tap().killed, isFalse);
      }
      expect(run.hasSplit, isTrue);
      expect(run.monsterHp, (max * EnemyTuning.splitShare).round());
      expect(run.kills, 0);
      var taps = 0;
      while (!run.tap().killed) {
        taps++;
      }
      expect(taps, 4);
      expect(run.kills, 1);
      expect(run.stage, 2);
    });

    test('Pocket Rat steals gold and gives it back when it dies', () {
      final run = runWith(EnemyCatalog.pocketRat);
      // Gold from a first kill to steal from.
      while (!run.tap().killed) {}
      final gold = run.dust;
      run.tick(3.01);
      expect(run.dust, gold - EnemyTuning.stealGold);
      expect(run.stolenGold, EnemyTuning.stealGold);
      run.takeEnemyEvents();
      final r = _killNow(run);
      expect(run.dust, gold + r.gold);
      expect(
        run.takeEnemyEvents().map((e) => e.kind),
        contains(EnemyEventKind.refund),
      );
    });
  });

  group('boss specials', () {
    test('first special after a few seconds; normal attacks wait', () {
      final run = runWith(EnemyCatalog.stoneColossus);
      run.tick(EnemyTuning.firstSpecialSeconds - 0.1);
      expect(run.special, isNull);
      final hpBefore = run.hp;
      run.tick(0.2);
      expect(run.special?.move, BossMove.groundSlam);
      final timer = run.attackTimer;
      run.tick(1);
      expect(run.attackTimer, timer);
      expect(run.hp, hpBefore);
    });

    test('Thorn Bloom: cards during the warning are safe, then they hurt', () {
      final run = Run(
        balance: plain,
        onlyEnemy: EnemyCatalog.brambleKnight,
        deck: [DeckCatalog.focus, DeckCatalog.battleCry],
        random: Random(1),
      );
      run.tick(EnemyTuning.firstSpecialSeconds + 0.01);
      expect(run.special!.warning, isTrue);
      run.readyCard();
      run.playCard(1);
      expect(run.hp, run.playerMaxHp);
      run.tick(EnemyTuning.thornWarnSeconds);
      expect(run.special!.active, isTrue);
      // Taps on the monster are safe now (0.30.0).
      run.tap();
      expect(run.hp, run.playerMaxHp);
      run.readyCard();
      run.playCard(1);
      final thorn = (run.monsterDamage * EnemyTuning.thornShare).round();
      expect(run.hp, run.playerMaxHp - thorn);
      // Holding cards: nothing happens until the thorns fade.
      run.tick(EnemyTuning.thornSeconds);
      expect(run.special, isNull);
      expect(run.hp, run.playerMaxHp - thorn);
    });

    test('Ground Slam: enough taps stagger it', () {
      final run = runWith(EnemyCatalog.stoneColossus);
      run.tick(EnemyTuning.firstSpecialSeconds + 0.01);
      for (var i = 0; i < EnemyTuning.slamTaps; i++) {
        run.tap();
      }
      expect(run.special, isNull);
      expect(
        run.takeEnemyEvents().map((e) => e.kind),
        contains(EnemyEventKind.countered),
      );
      expect(run.hp, run.playerMaxHp);
    });

    test('Ground Slam: too few taps and it lands hard', () {
      final run = runWith(EnemyCatalog.stoneColossus);
      run.tick(EnemyTuning.firstSpecialSeconds + 0.01);
      run.tap();
      run.tick(EnemyTuning.slamSeconds);
      expect(run.special, isNull);
      final slam = (run.monsterDamage * EnemyTuning.slamMultiplier).round();
      expect(run.hp, run.playerMaxHp - slam);
    });

    test('Ember Breath: the weak spot is a big crit and stops the breath', () {
      final run = runWith(EnemyCatalog.emberWyrm);
      expect(run.tapWeakSpot(), same(TapResult.ignored));
      run.tick(EnemyTuning.firstSpecialSeconds + 0.01);
      expect(run.weakSpotOpen, isTrue);
      final r = run.tapWeakSpot();
      expect(r.isCrit, isTrue);
      expect(r.damage, (10 * 2 * EnemyTuning.weakSpotMultiplier).round());
      expect(run.special, isNull);
      run.tick(EnemyTuning.breathSeconds);
      expect(run.hp, run.playerMaxHp);
    });

    test('Ember Breath: missing the weak spot burns', () {
      final run = runWith(EnemyCatalog.emberWyrm);
      run.tick(EnemyTuning.firstSpecialSeconds + 0.01);
      run.tick(EnemyTuning.breathSeconds);
      final burn = (run.monsterDamage * EnemyTuning.breathMultiplier).round();
      expect(run.hp, run.playerMaxHp - burn);
    });

    test('Ember Breath: enough damage from any source breaks it', () {
      final run = runWith(EnemyCatalog.emberWyrm);
      run.tick(EnemyTuning.firstSpecialSeconds + 0.01);
      expect(run.weakSpotOpen, isTrue);
      // Taps on the body count as damage too (tapShare 1 here).
      for (var i = 0; i < EnemyTuning.breathPower; i++) {
        run.tap();
      }
      expect(run.special, isNull);
      run.tick(EnemyTuning.breathSeconds);
      expect(run.hp, run.playerMaxHp);
    });

    test('Brood Shield soaks damage and heals the boss if it holds', () {
      final run = runWith(EnemyCatalog.hiveMother);
      run.tap();
      run.tap();
      expect(run.monsterHp, 80);
      run.tick(EnemyTuning.firstSpecialSeconds + 0.01);
      final s = run.special!;
      expect(s.shieldMax, 80);
      run.tap();
      expect(s.shieldHp, 70);
      expect(run.monsterHp, 80);
      run.tick(EnemyTuning.shieldSeconds);
      expect(run.special, isNull);
      expect(run.monsterHp, 95);
    });

    test('Brood Shield: breaking it in time stops the heal', () {
      final run = runWith(EnemyCatalog.hiveMother);
      run.tap();
      run.tick(EnemyTuning.firstSpecialSeconds + 0.01);
      for (var i = 0; i < EnemyTuning.shieldTaps; i++) {
        run.tap();
      }
      expect(run.special, isNull);
      expect(run.monsterHp, 90);
      expect(
        run.takeEnemyEvents().map((e) => e.text),
        contains('Shield broken!'),
      );
    });

    test('specials come again after the cooldown', () {
      final run = runWith(EnemyCatalog.brambleKnight);
      run.tick(EnemyTuning.firstSpecialSeconds + 0.01);
      run.tick(EnemyTuning.thornWarnSeconds + EnemyTuning.thornSeconds);
      expect(run.special, isNull);
      run.tick(EnemyTuning.specialCooldown + 0.01);
      expect(run.special, isNotNull);
    });
  });
}

/// Taps until the monster dies. Returns the killing tap.
TapResult _killNow(Run run) {
  while (true) {
    final r = run.tap();
    if (r.killed) return r;
  }
}
