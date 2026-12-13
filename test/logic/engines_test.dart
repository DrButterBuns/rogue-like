import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:rogue_like/logic/balance.dart';
import 'package:rogue_like/logic/companions.dart';
import 'package:rogue_like/logic/deck.dart';
import 'package:rogue_like/logic/engines.dart';
import 'package:rogue_like/logic/meta.dart';
import 'package:rogue_like/logic/run.dart';
import 'package:rogue_like/logic/skills.dart';

/// Power 100, no randomness, monsters that never attack or die, no shops,
/// no spotlights and no auto attacks unless a test turns them on.
const quiet = Balance(
  baseTapDamage: 100,
  baseMonsterHp: 1000000,
  hpGrowthPerStage: 1,
  bossEvery: 0,
  surpriseEvery: 0,
  damageSpread: 0,
  critChance: 0,
  monsterAttackSeconds: 1000,
  spotlightEvery: 0,
  autoAttackSeconds: 0,
  enrageAfterSeconds: 0,
);

MetaBonuses withEngine(EngineBonus e) =>
    MetaBonuses(skills: SkillBonuses(engine: e));

Run run({
  Balance balance = quiet,
  EngineBonus engine = EngineBonus.none,
  Iterable<ActiveCompanion> companions = const [],
  Iterable<PlayCard> deck = const [],
}) => Run(
  balance: balance,
  meta: withEngine(engine),
  companions: companions,
  deck: deck,
  random: Random(1),
);

void main() {
  group('Power and taps', () {
    test('a tap deals a small share of Power', () {
      final r = run();
      expect(r.power, 100);
      expect(r.tapDamage, closeTo(100 * quiet.tapShare, 1e-9));
      expect(r.tap().damage, (100 * quiet.tapShare).round());
    });

    test('tap bonuses raise taps but never below a tenth', () {
      expect(
        run(engine: const EngineBonus(tapBonus: 1)).tapDamage,
        closeTo(200 * quiet.tapShare, 1e-9),
      );
      expect(
        run(engine: const EngineBonus(tapBonus: -5)).tapDamage,
        closeTo(10 * quiet.tapShare, 1e-9),
      );
    });
  });

  group('Blades', () {
    const b = Balance(
      baseTapDamage: 100,
      baseMonsterHp: 1000000,
      hpGrowthPerStage: 1,
      bossEvery: 0,
      surpriseEvery: 0,
      damageSpread: 0,
      critChance: 0,
      monsterAttackSeconds: 1000,
      spotlightEvery: 0,
      autoAttackSeconds: 2,
    );

    test('Momentum: each auto attack speeds up the next ones', () {
      final r = run(balance: b, engine: const EngineBonus(momentum: 0.05));
      final first = r.autoAttackSeconds;
      for (var i = 0; i < 200; i++) {
        r.tick(0.05);
      }
      expect(r.momentumStacks, greaterThan(3));
      expect(r.momentumSpeed, closeTo(0.05 * r.momentumStacks, 1e-9));
      expect(r.autoAttackSeconds, lessThan(first));
    });

    test('Momentum stops at its cap', () {
      final r = run(balance: b, engine: const EngineBonus(momentum: 0.05));
      for (var i = 0; i < 2000; i++) {
        r.tick(0.05);
      }
      expect(r.momentumStacks, lessThanOrEqualTo(EngineRules.momentumStacks));
      expect(r.momentumSpeed, closeTo(0.05 * EngineRules.momentumStacks, 1e-9));
    });
  });

  group('Pack', () {
    final everyone = [
      for (final c in CompanionCatalog.all) ActiveCompanion(c, 1),
    ];

    test('one companion fights unless the build adds slots', () {
      expect(run(companions: everyone).party, hasLength(1));
      expect(
        run(
          companions: everyone,
          engine: const EngineBonus(companionSlots: 1),
        ).party,
        hasLength(2),
      );
      expect(
        run(
          companions: everyone,
          engine: const EngineBonus(companionSlots: 9),
        ).party,
        hasLength(EngineRules.maxCompanions),
      );
    });

    test('every attacker in the party bites', () {
      final pups = run(
        companions: [
          ActiveCompanion(CompanionCatalog.emberFox, 1),
          ActiveCompanion(CompanionCatalog.thunderPup, 1),
        ],
        engine: const EngineBonus(companionSlots: 1),
      );
      final hp = pups.monsterHp;
      pups.tick(2.05);
      expect(pups.monsterHp, lessThan(hp));
      expect(pups.party.every((m) => m.damage > 0), isTrue);
    });

    test('party picks are saved and capped by slots', () {
      final meta = MetaProgress(
        bestStage: 99,
        companionLevels: {for (final c in CompanionCatalog.all) c.id: 1},
        skills: [SkillCatalog.beastLure],
      );
      expect(meta.companionSlots, 2);
      meta.selectCompanion(null);
      meta.toggleCompanion(CompanionCatalog.emberFox);
      meta.toggleCompanion(CompanionCatalog.thunderPup);
      meta.toggleCompanion(CompanionCatalog.shadowOwl);
      expect(meta.party, [
        CompanionCatalog.emberFox,
        CompanionCatalog.shadowOwl,
      ]);
      final loaded = MetaProgress.fromJson(meta.toJson());
      expect(loaded.party, meta.party);
      expect(loaded.partyForRun, hasLength(2));
    });
  });

  group('Hoard', () {
    test('Coin Barrage hits every 2s, harder with gold carried', () {
      final r = run(engine: const EngineBonus(coinBarrage: 0.5));
      expect(r.hasBarrage, isTrue);
      expect(r.barrageHit, closeTo(50, 1e-9));
      r.tick(EngineRules.barrageSeconds + 0.01);
      final hits = r.takeCoinThrows();
      expect(hits, hasLength(1));
      expect(hits.single.damage, 50);
      expect(r.barrageDamage, 50);
    });

    test('gold multiplier grows with gold and stops at the cap', () {
      expect(EngineRules.barrageGoldMultiplier(0), 1);
      expect(EngineRules.barrageGoldMultiplier(EngineRules.barrageGoldStep), 2);
      expect(
        EngineRules.barrageGoldMultiplier(100000),
        1 + EngineRules.barrageGoldCap / EngineRules.barrageGoldStep,
      );
    });

    test('no Hoard, no coins', () {
      final r = run();
      r.tick(10);
      expect(r.hasBarrage, isFalse);
      expect(r.takeCoinThrows(), isEmpty);
    });
  });

  group('Deck', () {
    test('card speed shortens the card timer, down to a floor', () {
      expect(run().cardCooldown, DeckRules.playCooldown);
      expect(
        run(engine: const EngineBonus(cardSpeed: 0.5)).cardCooldown,
        closeTo(DeckRules.playCooldown / 1.5, 1e-9),
      );
      expect(
        run(engine: const EngineBonus(cardSpeed: 50)).cardCooldown,
        greaterThanOrEqualTo(EngineRules.minCardSeconds),
      );
    });

    test('card echo is capped', () {
      expect(
        run(engine: const EngineBonus(cardEcho: 3)).cardEcho,
        EngineRules.maxCardEcho,
      );
    });

    test('auto-play plays a ready card by itself', () {
      final r = run(deck: DeckCatalog.starterDeck);
      r.autoPlayCards = true;
      r.tick(DeckRules.playCooldown + 0.1);
      expect(r.takeAutoPlays(), isNotEmpty);
      expect(r.cardsPlayed, greaterThan(0));
    });

    test('with auto-play off, cards wait for the player', () {
      final r = run(deck: DeckCatalog.starterDeck);
      r.tick(DeckRules.playCooldown * 3);
      expect(r.takeAutoPlays(), isEmpty);
      expect(r.cardReady, isTrue);
    });
  });

  group('Rage', () {
    test('every hit taken adds Power, up to the cap', () {
      const b = Balance(
        baseTapDamage: 100,
        baseMonsterHp: 1000000,
        hpGrowthPerStage: 1,
        bossEvery: 0,
        surpriseEvery: 0,
        damageSpread: 0,
        critChance: 0,
        monsterAttackSeconds: 1,
        monsterDamageScale: 0,
        spotlightEvery: 0,
        autoAttackSeconds: 0,
        enrageAfterSeconds: 0,
        playerBaseHp: 100000,
      );
      final r = run(balance: b, engine: const EngineBonus(rage: 0.05));
      r.tick(3.05);
      expect(r.rageStacks, 3);
      expect(r.power, closeTo(115, 1e-6));
      r.tick(30);
      expect(r.rageStacks, greaterThanOrEqualTo(EngineRules.rageStacks));
      expect(r.power, closeTo(100 * (1 + 0.05 * EngineRules.rageStacks), 1e-6));
    });
  });

  group('Spotlights', () {
    test('a goblin pays gold', () {
      final r = run()..showSpotlight(SpotlightKind.goblin);
      final gold = r.dust;
      final res = r.tapSpotlight()!;
      expect(res.gold, r.goblinGold);
      expect(r.dust, gold + r.goblinGold);
      expect(r.spotlight, isNull);
      expect(r.spotlightsTapped, 1);
    });

    test('an orb crits for 4x Power', () {
      final r = run()..showSpotlight(SpotlightKind.orb);
      final res = r.tapSpotlight()!;
      expect(res.damage, greaterThan(400));
    });

    test('an untapped spotlight fades', () {
      final r = run()..showSpotlight(SpotlightKind.goblin);
      r.tick(quiet.spotlightSeconds + 0.1);
      expect(r.spotlight, isNull);
      expect(r.spotlightsMissed, 1);
      expect(r.tapSpotlight(), isNull);
    });

    test('spotlights come on their own every so often', () {
      final r = Run(
        balance: const Balance(
          baseMonsterHp: 1000000,
          hpGrowthPerStage: 1,
          monsterAttackSeconds: 1000,
          bossEvery: 0,
          surpriseEvery: 0,
          autoAttackSeconds: 0,
          spotlightEvery: 10,
        ),
        random: Random(2),
      );
      var seen = 0;
      for (var i = 0; i < 1200; i++) {
        r.tick(0.05);
        if (r.spotlight != null) {
          seen++;
          r.tapSpotlight();
        }
      }
      expect(seen, inInclusiveRange(3, 10));
    });
  });

  test('EngineBonus adds up and lists only what it has', () {
    const a = EngineBonus(momentum: 0.02, coinBarrage: 0.1);
    const b = EngineBonus(momentum: 0.01, companionSlots: 1);
    final s = a + b;
    expect(s.momentum, closeTo(0.03, 1e-9));
    expect(s.coinBarrage, closeTo(0.1, 1e-9));
    expect(s.companionSlots, 1);
    expect(EngineBonus.none.lines, isEmpty);
    expect(s.lines, hasLength(3));
  });
}
