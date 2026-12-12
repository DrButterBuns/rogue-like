import 'dart:async';
import 'dart:math' show max;

import 'package:material_ui/material_ui.dart';

import '../game/companion_view.dart';
import '../game/tapper_game.dart';
import '../logic/armor.dart';
import '../logic/cards.dart';
import '../logic/challenges.dart';
import '../logic/companions.dart';
import '../logic/meta.dart';
import '../logic/shop.dart';
import '../logic/skills.dart';
import '../logic/surprise.dart';

part 'challenge_overlays.dart';

/// Shown when the app opens.
class StartOverlay extends StatelessWidget {
  const StartOverlay({super.key, required this.game});

  final TapperGame game;

  @override
  Widget build(BuildContext context) {
    return _Panel(
      children: [
        const Text(
          'Roguelike Tapper',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 34, fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 12),
        const Text(
          'Tap the monster as fast as you can.\n'
          'It hits back. When your HP runs out, the run ends.\n'
          'Stage 5: rest stop. Stage 10: boss. Then shop.\n'
          'Build a deck of 6 cards (choose well).\n'
          'Every run earns Shards for armor, companions and skills.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 16, height: 1.4),
        ),
        const SizedBox(height: 16),
        ValueListenableBuilder(
          valueListenable: game.metaChanged,
          builder: (context, _, _) => _ShardCount(game.meta.shards),
        ),
        if (game.meta.upgradeRefund > 0) ...[
          const SizedBox(height: 8),
          _RefundNote(game.meta.upgradeRefund),
        ],
        const SizedBox(height: 20),
        FilledButton(
          onPressed: game.startRun,
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 16),
          ),
          child: const Text('Start run', style: TextStyle(fontSize: 20)),
        ),
        const SizedBox(height: 12),
        _ChallengeRoadButton(game: game),
        const SizedBox(height: 12),
        _ArmoryButton(game: game),
        const SizedBox(height: 12),
        _CompanionsButton(game: game),
        const SizedBox(height: 12),
        _SkillTreeButton(game: game),
      ],
    );
  }
}

/// Shown when the hero dies.
class RunOverOverlay extends StatelessWidget {
  const RunOverOverlay({super.key, required this.game});

  final TapperGame game;

  @override
  Widget build(BuildContext context) {
    final run = game.run!;
    final newBest = game.lastRunWasBest;
    return _Panel(
      children: [
        const Text(
          'Run over',
          style: TextStyle(fontSize: 36, fontWeight: FontWeight.w900),
        ),
        const Text(
          'You were defeated',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: Color(0xFFFF8A80),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'You reached stage ${run.stage}',
          style: const TextStyle(fontSize: 20),
        ),
        if (newBest && run.stage > 1)
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: Text(
              'New best!',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: Color(0xFFFFD54F),
              ),
            ),
          ),
        const SizedBox(height: 12),
        Text(
          '+${game.lastRunShards} Shards',
          style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w900,
            color: _shardColor,
          ),
        ),
        const SizedBox(height: 12),
        _Stat('Monsters killed', '${run.kills}'),
        _Stat('Bosses killed', '${run.bossesKilled}'),
        _Stat('Taps', '${run.taps}'),
        for (final c in game.lastRunFound)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              '${c.name} joined you!',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: companionColor(c.role),
              ),
            ),
          ),
        _Stat('Damage dealt', '${run.totalDamage}'),
        if (run.companion != null)
          _Stat('Companion damage', '${run.companionDamage}'),
        _Stat('Damage taken', '${run.damageTaken}'),
        _Stat('Gold earned', '${run.goldEarned}'),
        _Stat('Auto attack damage', '${run.autoDamage}'),
        _Stat('Deck cards', '${run.cards.length}'),
        _Stat('Basic cards', '${run.basicCards.length}'),
        if (run.bonusShards > 0) _Stat('Shard Cache', '+${run.bonusShards}'),
        _Stat('Best stage', '${game.bestStage}'),
        _Stat('Shards', '${game.meta.shards}'),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: game.startRun,
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 16),
          ),
          child: const Text('Try again', style: TextStyle(fontSize: 20)),
        ),
        const SizedBox(height: 12),
        _ChallengeRoadButton(game: game),
        const SizedBox(height: 12),
        _ArmoryButton(game: game),
        const SizedBox(height: 12),
        _CompanionsButton(game: game),
        const SizedBox(height: 12),
        _SkillTreeButton(game: game),
      ],
    );
  }
}

/// The between-stages shop: buy cards with gold, reroll, then fight on.
class ShopOverlay extends StatefulWidget {
  const ShopOverlay({super.key, required this.game});

  final TapperGame game;

  @override
  State<ShopOverlay> createState() => _ShopOverlayState();
}

class _ShopOverlayState extends State<ShopOverlay> {
  static const _gold = Color(0xFFFFCA28);

  @override
  Widget build(BuildContext context) {
    final run = widget.game.run!;
    final shop = run.shop;
    if (shop == null) return const SizedBox.shrink();
    return ColoredBox(
      color: const Color(0xE6000000),
      child: SafeArea(
        // Pinned to the top so buying (which adds "Your cards" at the
        // bottom) never moves the buttons under the player's thumb.
        child: Align(
          alignment: Alignment.topCenter,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Shop',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 34, fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Cards last until this run ends.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 14, color: Colors.grey[400]),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '${run.gold} gold',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w900,
                      color: _gold,
                    ),
                  ),
                  Text(
                    'HP ${run.hp} / ${run.playerMaxHp}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFFEF5350),
                    ),
                  ),
                  Text(
                    'You rest and heal ${(run.balance.shopHealFraction * 100).round()}% of max HP.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: Colors.grey[400]),
                  ),
                  Text(
                    'Savings +${run.lastSavings} gold (1 per 10 gold '
                    'carried in, max '
                    '${run.balance.savingsCap * run.savingsMultiplier}).',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 13, color: _gold),
                  ),
                  if (shop.restStop case final rest?)
                    _RestStopBanner(
                      rest: rest,
                      word: widget.game.challenge == null ? 'Stage' : 'Level',
                    ),
                  const SizedBox(height: 16),
                  _SectionTitle(
                    'Deck cards',
                    'Special abilities. Hold up to ${run.cardSlots}, one of each.',
                  ),
                  for (final (i, offer) in shop.offers.indexed)
                    _OfferTile(
                      offer: offer,
                      canAfford: offer.price <= run.gold,
                      slotsFull: run.slotsFull,
                      onBuy: () => setState(() => run.buy(i)),
                    ),
                  const SizedBox(height: 8),
                  _SectionTitle(
                    'Basic cards',
                    'Small boosts, no limit. Each one you own makes the next '
                        'cost more.',
                  ),
                  for (final (i, offer) in shop.basicOffers.indexed)
                    _OfferTile(
                      offer: offer,
                      price: run.basicPrice,
                      canAfford: run.basicPrice <= run.gold,
                      slotsFull: false,
                      onBuy: () => setState(() => run.buyBasic(i)),
                    ),
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: shop.rerollCost <= run.gold
                        ? () => setState(run.reroll)
                        : null,
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    child: Text(
                      shop.rerollCost == 0
                          ? 'Reroll cards (free)'
                          : 'Reroll cards (${shop.rerollCost} gold)',
                      style: const TextStyle(fontSize: 16),
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: widget.game.leaveShop,
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                    child: Text(
                      'Fight ${widget.game.challenge == null ? 'stage' : 'level'} '
                      '${run.stage}${run.isBoss ? ' (boss)' : ''}',
                      style: const TextStyle(fontSize: 20),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Your deck ${run.cards.length} / ${run.cardSlots}'
                    '${run.slotsFull ? ' (full: sell one to buy)' : ''}',
                    style: TextStyle(fontSize: 14, color: Colors.grey[400]),
                  ),
                  const SizedBox(height: 6),
                  for (final (i, card) in run.cards.indexed)
                    _OwnedCardRow(
                      card: card,
                      sellValue: run.sellValue(i),
                      onSell: () => setState(() => run.sell(i)),
                    ),
                  if (run.basicCards.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      'Basic cards (${run.basicCards.length})',
                      style: TextStyle(fontSize: 14, color: Colors.grey[400]),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      [
                        for (final g in groupCards(run.basicCards))
                          g.count > 1
                              ? '${g.card.name} x${g.count}'
                              : g.card.name,
                      ].join(', '),
                      style: const TextStyle(fontSize: 14),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

const _shardColor = Color(0xFFB388FF);

class _ShardCount extends StatelessWidget {
  const _ShardCount(this.shards);

  final int shards;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.diamond, color: _shardColor, size: 22),
        const SizedBox(width: 6),
        Text(
          '$shards Shards',
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: _shardColor,
          ),
        ),
      ],
    );
  }
}

class _ArmoryButton extends StatelessWidget {
  const _ArmoryButton({required this.game});

  final TapperGame game;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: game.openArmory,
      icon: const Icon(Icons.shield, color: _shardColor),
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
      ),
      label: const Text('Armory', style: TextStyle(fontSize: 18)),
    );
  }
}

class _CompanionsButton extends StatelessWidget {
  const _CompanionsButton({required this.game});

  final TapperGame game;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: game.metaChanged,
      builder: (context, _, _) {
        final active = game.meta.activeCompanion;
        return OutlinedButton.icon(
          onPressed: game.openCompanions,
          icon: Icon(
            Icons.pets,
            color: active == null
                ? Colors.grey[400]
                : companionColor(active.role),
          ),
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
          ),
          label: const Text('Companions', style: TextStyle(fontSize: 18)),
        );
      },
    );
  }
}

class _SkillTreeButton extends StatelessWidget {
  const _SkillTreeButton({required this.game});

  final TapperGame game;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: game.openSkillTree,
      icon: const Icon(Icons.account_tree, color: _shardColor),
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
      ),
      label: const Text('Skill Tree', style: TextStyle(fontSize: 18)),
    );
  }
}

Color _branchColor(SkillBranch b) => switch (b) {
  SkillBranch.striker => const Color(0xFFFF7043),
  SkillBranch.survivor => const Color(0xFF81C784),
  SkillBranch.merchant => const Color(0xFFFFCA28),
  SkillBranch.beastmaster => const Color(0xFF4FC3F7),
  SkillBranch.tactician => const Color(0xFFBA68C8),
  SkillBranch.wanderer => const Color(0xFFA1887F),
};

IconData _branchIcon(SkillBranch b) => switch (b) {
  SkillBranch.striker => Icons.flash_on,
  SkillBranch.survivor => Icons.favorite,
  SkillBranch.merchant => Icons.monetization_on,
  SkillBranch.beastmaster => Icons.pets,
  SkillBranch.tactician => Icons.gps_fixed,
  SkillBranch.wanderer => Icons.explore,
};

/// Between runs: buy skill tree nodes with Shards, or respec for free.
class SkillTreeOverlay extends StatelessWidget {
  const SkillTreeOverlay({super.key, required this.game});

  final TapperGame game;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: const Color(0xF2000000),
      child: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 40),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: ValueListenableBuilder(
                valueListenable: game.metaChanged,
                builder: (context, _, _) {
                  final meta = game.meta;
                  final spent = meta.skillShardsSpent;
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Skill Tree',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 34,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Permanent skills, bought in order down each branch. '
                        'Deeper skills need a better best stage. '
                        'Respec any time for a full refund.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 14, color: Colors.grey[400]),
                      ),
                      const SizedBox(height: 12),
                      Center(child: _ShardCount(meta.shards)),
                      const SizedBox(height: 16),
                      for (final b in SkillBranch.values)
                        _BranchCard(
                          branch: b,
                          meta: meta,
                          onBuy: game.buySkill,
                        ),
                      const SizedBox(height: 4),
                      OutlinedButton(
                        onPressed: spent > 0 ? game.respecSkills : null,
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        child: Text(
                          spent > 0
                              ? 'Respec (get $spent Shards back)'
                              : 'Respec',
                          style: const TextStyle(fontSize: 16),
                        ),
                      ),
                      const SizedBox(height: 12),
                      FilledButton(
                        onPressed: game.startRun,
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                        ),
                        child: const Text(
                          'Start run',
                          style: TextStyle(fontSize: 20),
                        ),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton(
                        onPressed: game.closeSkillTree,
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        child: const Text(
                          'Back',
                          style: TextStyle(fontSize: 16),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BranchCard extends StatelessWidget {
  const _BranchCard({
    required this.branch,
    required this.meta,
    required this.onBuy,
  });

  final SkillBranch branch;
  final MetaProgress meta;
  final bool Function(SkillNode) onBuy;

  @override
  Widget build(BuildContext context) {
    final color = _branchColor(branch);
    final nodes = SkillCatalog.branch(branch);
    final owned = nodes.where(meta.ownsSkill).length;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
      decoration: BoxDecoration(
        color: const Color(0xFF37474F),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.7), width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(_branchIcon(branch), color: color),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  branch.label,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              Text(
                '${branch.theme} · $owned / ${nodes.length}',
                style: TextStyle(fontSize: 12, color: color),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (final (i, n) in nodes.indexed)
            _SkillNodeRow(
              node: n,
              state: meta.skillState(n),
              color: color,
              isLast: i == nodes.length - 1,
              onBuy: () => onBuy(n),
            ),
        ],
      ),
    );
  }
}

class _SkillNodeRow extends StatelessWidget {
  const _SkillNodeRow({
    required this.node,
    required this.state,
    required this.color,
    required this.isLast,
    required this.onBuy,
  });

  final SkillNode node;
  final SkillState state;
  final Color color;
  final bool isLast;
  final VoidCallback onBuy;

  @override
  Widget build(BuildContext context) {
    final owned = state == SkillState.owned;
    final dim =
        state == SkillState.needsPrevious || state == SkillState.needsStage;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // The branch line: a dot per node, joined top to bottom.
          SizedBox(
            width: 22,
            child: Column(
              children: [
                Container(
                  width: node.isCapstone ? 18 : 14,
                  height: node.isCapstone ? 18 : 14,
                  margin: const EdgeInsets.only(top: 4),
                  decoration: BoxDecoration(
                    shape: node.isCapstone
                        ? BoxShape.rectangle
                        : BoxShape.circle,
                    borderRadius: node.isCapstone
                        ? BorderRadius.circular(4)
                        : null,
                    color: owned ? color : const Color(0xFF263238),
                    border: Border.all(
                      color: dim ? const Color(0xFF607D8B) : color,
                      width: 2,
                    ),
                  ),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      color: owned ? color : const Color(0xFF607D8B),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Opacity(
                opacity: dim ? 0.55 : 1,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      node.isCapstone ? '${node.name} ★' : node.name,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: owned ? color : null,
                      ),
                    ),
                    Text(
                      node.description,
                      style: const TextStyle(fontSize: 14),
                    ),
                    if (state == SkillState.needsStage)
                      Text(
                        'Reach stage ${node.stageNeeded} to unlock',
                        style: TextStyle(fontSize: 12, color: Colors.grey[400]),
                      ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Align(
              alignment: Alignment.topCenter,
              child: SizedBox(
                width: 84,
                height: 40,
                child: owned
                    ? Center(
                        child: Text(
                          'Owned',
                          style: TextStyle(
                            color: color,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      )
                    : FilledButton(
                        onPressed: state == SkillState.available ? onBuy : null,
                        style: FilledButton.styleFrom(padding: EdgeInsets.zero),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.diamond, size: 14),
                            const SizedBox(width: 4),
                            Text(
                              '${node.cost}',
                              style: const TextStyle(fontSize: 15),
                            ),
                          ],
                        ),
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Between runs: unlock, level up and pick a companion.
class CompanionsOverlay extends StatelessWidget {
  const CompanionsOverlay({super.key, required this.game});

  final TapperGame game;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: const Color(0xF2000000),
      child: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 40),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: ValueListenableBuilder(
                valueListenable: game.metaChanged,
                builder: (context, _, _) => Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Companions',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 34,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Take one on each run. Unlock them with Shards, '
                      'or free one by beating a boss.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 14, color: Colors.grey[400]),
                    ),
                    const SizedBox(height: 12),
                    Center(child: _ShardCount(game.meta.shards)),
                    const SizedBox(height: 16),
                    for (final c in CompanionCatalog.all)
                      _CompanionTile(
                        companion: c,
                        meta: game.meta,
                        onBuy: () => game.buyCompanion(c),
                        onPick: () => game.selectCompanion(
                          game.meta.activeCompanion == c ? null : c,
                        ),
                      ),
                    const SizedBox(height: 8),
                    FilledButton(
                      onPressed: game.startRun,
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                      child: const Text(
                        'Start run',
                        style: TextStyle(fontSize: 20),
                      ),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: game.closeCompanions,
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      child: const Text('Back', style: TextStyle(fontSize: 16)),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CompanionTile extends StatelessWidget {
  const _CompanionTile({
    required this.companion,
    required this.meta,
    required this.onBuy,
    required this.onPick,
  });

  final CompanionDef companion;
  final MetaProgress meta;
  final VoidCallback onBuy;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    final c = companion;
    final owned = meta.ownsCompanion(c);
    final level = meta.companionLevel(c);
    final cost = meta.companionNextCost(c);
    final active = meta.activeCompanion == c;
    final color = companionColor(c.role);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF37474F),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: active
              ? color
              : owned
              ? const Color(0xFF78909C)
              : const Color(0xFF546E7A),
          width: active ? 3 : 2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.pets, color: owned ? color : Colors.grey[600]),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  c.name,
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Text(
                owned ? 'Level $level / ${c.maxLevel}' : 'Locked',
                style: TextStyle(fontSize: 12, color: owned ? color : null),
              ),
            ],
          ),
          Text(
            '${c.role.label} · ${c.flavor}',
            style: TextStyle(fontSize: 12, color: Colors.grey[400]),
          ),
          const SizedBox(height: 4),
          Text(
            c.describe(owned ? level : 1),
            style: const TextStyle(fontSize: 15),
          ),
          if (owned && cost != null)
            Text(
              'Next: ${c.describe(level + 1)}',
              style: TextStyle(fontSize: 13, color: Colors.grey[400]),
            ),
          const SizedBox(height: 10),
          Row(
            children: [
              if (owned) ...[
                Expanded(
                  child: SizedBox(
                    height: 44,
                    child: active
                        ? FilledButton.tonal(
                            onPressed: onPick,
                            child: const Text('Taking along'),
                          )
                        : OutlinedButton(
                            onPressed: onPick,
                            child: const Text('Take along'),
                          ),
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: SizedBox(
                  height: 44,
                  child: FilledButton(
                    onPressed: meta.canBuyCompanion(c) ? onBuy : null,
                    style: FilledButton.styleFrom(padding: EdgeInsets.zero),
                    child: Text(
                      cost == null
                          ? 'Maxed'
                          : owned
                          ? 'Level up $cost'
                          : 'Unlock $cost',
                      style: const TextStyle(fontSize: 15),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Between runs: buy chests with Shards, and pick which armor to wear.
class ArmoryOverlay extends StatefulWidget {
  const ArmoryOverlay({super.key, required this.game});

  final TapperGame game;

  @override
  State<ArmoryOverlay> createState() => _ArmoryOverlayState();
}

class _ArmoryOverlayState extends State<ArmoryOverlay> {
  /// The chest opened last on this screen, shown under the chests.
  ChestOpening? _opening;

  /// Redraws the armor shop countdown (and its stock when it rotates).
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  void _open(ChestDef chest) {
    final opening = widget.game.openChest(chest);
    if (opening != null) setState(() => _opening = opening);
  }

  @override
  Widget build(BuildContext context) {
    final game = widget.game;
    return ColoredBox(
      color: const Color(0xF2000000),
      child: SafeArea(
        // Pinned to the top so opening a chest (which adds its loot below
        // the chests) never moves the buttons under the player's thumb.
        child: Align(
          alignment: Alignment.topCenter,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 40),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: ValueListenableBuilder(
                valueListenable: game.metaChanged,
                builder: (context, _, _) {
                  final meta = game.meta;
                  final opening = _opening;
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Armory',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 34,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Buy chests with Shards to find armor. Armor you '
                        'wear helps on every run. Better chests hold more '
                        'and can hold better gear, but nothing is promised.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 14, color: Colors.grey[400]),
                      ),
                      if (meta.upgradeRefund > 0) ...[
                        const SizedBox(height: 8),
                        _RefundNote(meta.upgradeRefund),
                      ],
                      const SizedBox(height: 12),
                      Center(child: _ShardCount(meta.shards)),
                      const SizedBox(height: 16),
                      for (final c in ChestCatalog.all)
                        _ChestTile(
                          chest: c,
                          canAfford: meta.canBuyChest(c),
                          onOpen: () => _open(c),
                        ),
                      if (opening != null) _OpeningCard(opening),
                      const SizedBox(height: 12),
                      _sectionTitle('Armor shop'),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          'Buy armor outright. New stock in '
                          '${_countdown(ArmorShop.timeLeft(game.clock()))}.',
                          style: TextStyle(
                            fontSize: 13,
                            color: Colors.grey[400],
                          ),
                        ),
                      ),
                      for (final a in game.armorShopOffers)
                        _ArmorOfferTile(
                          armor: a,
                          price: ArmorShop.priceOf(a),
                          owned: meta.ownsArmor(a),
                          canAfford: meta.canBuyArmor(a),
                          onBuy: () => game.buyArmor(a),
                        ),
                      const SizedBox(height: 12),
                      _sectionTitle('Wearing'),
                      for (final slot in ArmorSlot.values)
                        _WornRow(slot: slot, armor: meta.equippedIn(slot)),
                      const SizedBox(height: 12),
                      _sectionTitle('Your armor'),
                      if (meta.armor.isEmpty)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Text(
                            'Nothing yet. Open a chest to find some.',
                            style: TextStyle(color: Colors.grey[400]),
                          ),
                        )
                      else
                        for (final a in meta.armor)
                          _ArmorTile(
                            armor: a,
                            worn: meta.isEquipped(a),
                            onToggle: () => game.toggleArmor(a),
                          ),
                      const SizedBox(height: 8),
                      FilledButton(
                        onPressed: game.startRun,
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                        ),
                        child: const Text(
                          'Start run',
                          style: TextStyle(fontSize: 20),
                        ),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton(
                        onPressed: game.closeArmory,
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        child: const Text(
                          'Back',
                          style: TextStyle(fontSize: 16),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _sectionTitle(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text(
      text,
      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
    ),
  );
}

/// "5h 12m" (or "12m" under an hour).
String _countdown(Duration d) {
  final h = d.inHours;
  final m = d.inMinutes % 60;
  return h > 0 ? '${h}h ${m}m' : '${max(1, m)}m';
}

/// One piece for sale in the armor shop.
class _ArmorOfferTile extends StatelessWidget {
  const _ArmorOfferTile({
    required this.armor,
    required this.price,
    required this.owned,
    required this.canAfford,
    required this.onBuy,
  });

  final ArmorDef armor;
  final int price;
  final bool owned;
  final bool canAfford;
  final VoidCallback onBuy;

  @override
  Widget build(BuildContext context) {
    final color = armorColor(armor.rarity);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: const Color(0xFF37474F),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color, width: 2),
      ),
      child: Row(
        children: [
          Icon(_slotIcon(armor.slot), color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  armor.name,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  '${armor.rarity.label} ${armor.slot.label}',
                  style: TextStyle(fontSize: 12, color: color),
                ),
                Text(armor.description, style: const TextStyle(fontSize: 13)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 92,
            height: 40,
            child: owned
                ? const OutlinedButton(onPressed: null, child: Text('Owned'))
                : FilledButton(
                    onPressed: canAfford ? onBuy : null,
                    style: FilledButton.styleFrom(padding: EdgeInsets.zero),
                    child: Text('Buy $price'),
                  ),
          ),
        ],
      ),
    );
  }
}

Color armorColor(ArmorRarity r) => switch (r) {
  ArmorRarity.common => const Color(0xFFB0BEC5),
  ArmorRarity.uncommon => const Color(0xFF4FC3F7),
  ArmorRarity.rare => const Color(0xFFFFB74D),
  ArmorRarity.epic => const Color(0xFFCE93D8),
  ArmorRarity.legendary => const Color(0xFFFFD54F),
};

IconData _slotIcon(ArmorSlot s) => switch (s) {
  ArmorSlot.helm => Icons.sports_motorsports,
  ArmorSlot.chest => Icons.shield,
  ArmorSlot.gloves => Icons.back_hand,
  ArmorSlot.boots => Icons.hiking,
  ArmorSlot.charm => Icons.auto_awesome,
};

class _RefundNote extends StatelessWidget {
  const _RefundNote(this.shards);

  final int shards;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0x33B388FF),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        'Upgrades are now armor. You got back $shards Shards for the '
        'upgrades you had.',
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 14),
      ),
    );
  }
}

class _ChestTile extends StatelessWidget {
  const _ChestTile({
    required this.chest,
    required this.canAfford,
    required this.onOpen,
  });

  final ChestDef chest;
  final bool canAfford;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final best = armorColor(chest.bestRarity);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF37474F),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: best, width: 2),
      ),
      child: Row(
        children: [
          Icon(Icons.inventory_2, color: best, size: 30),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  chest.name,
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  '${chest.items} ${chest.items == 1 ? 'item' : 'items'}'
                  ' · up to ${chest.bestRarity.label}',
                  style: TextStyle(fontSize: 13, color: best),
                ),
                const SizedBox(height: 4),
                Text(
                  [
                    for (final e in chest.odds.entries)
                      '${e.key.label} ${(e.value * 100).round()}%',
                  ].join(' · '),
                  style: TextStyle(fontSize: 12, color: Colors.grey[400]),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 92,
            height: 48,
            child: FilledButton(
              onPressed: canAfford ? onOpen : null,
              style: FilledButton.styleFrom(padding: EdgeInsets.zero),
              child: Text(
                'Open ${chest.cost}',
                style: const TextStyle(fontSize: 15),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OpeningCard extends StatelessWidget {
  const _OpeningCard(this.opening);

  final ChestOpening opening;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF263238),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF78909C), width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'You opened ${'AEIOU'.contains(opening.chest.name[0]) ? 'an' : 'a'} '
            '${opening.chest.name}',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          for (final d in opening.drops)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Icon(
                    _slotIcon(d.armor.slot),
                    color: armorColor(d.armor.rarity),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          d.armor.name,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: armorColor(d.armor.rarity),
                          ),
                        ),
                        Text(
                          '${d.armor.rarity.label} ${d.armor.slot.label}'
                          ' · ${d.armor.description}',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey[400],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    !d.isNew
                        ? 'Duplicate\n+${d.salvage} Shards'
                        : d.equipped
                        ? 'New!\nWearing'
                        : 'New!',
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: d.isNew ? const Color(0xFF81C784) : _shardColor,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _WornRow extends StatelessWidget {
  const _WornRow({required this.slot, required this.armor});

  final ArmorSlot slot;
  final ArmorDef? armor;

  @override
  Widget build(BuildContext context) {
    final a = armor;
    final color = a == null ? Colors.grey[600]! : armorColor(a.rarity);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(_slotIcon(slot), color: color, size: 20),
          const SizedBox(width: 8),
          SizedBox(
            width: 84,
            child: Text(
              slot.label,
              style: TextStyle(fontSize: 14, color: Colors.grey[400]),
            ),
          ),
          Expanded(
            child: Text(
              a == null ? 'Empty' : '${a.name}: ${a.description}',
              style: TextStyle(fontSize: 14, color: a == null ? color : null),
            ),
          ),
        ],
      ),
    );
  }
}

class _ArmorTile extends StatelessWidget {
  const _ArmorTile({
    required this.armor,
    required this.worn,
    required this.onToggle,
  });

  final ArmorDef armor;
  final bool worn;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final color = armorColor(armor.rarity);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: const Color(0xFF37474F),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: worn ? color : const Color(0xFF546E7A),
          width: worn ? 3 : 2,
        ),
      ),
      child: Row(
        children: [
          Icon(_slotIcon(armor.slot), color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  armor.name,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  '${armor.rarity.label} ${armor.slot.label}',
                  style: TextStyle(fontSize: 12, color: color),
                ),
                Text(armor.description, style: const TextStyle(fontSize: 13)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 92,
            height: 40,
            child: worn
                ? FilledButton.tonal(
                    onPressed: onToggle,
                    style: FilledButton.styleFrom(padding: EdgeInsets.zero),
                    child: const Text('Take off'),
                  )
                : OutlinedButton(
                    onPressed: onToggle,
                    style: OutlinedButton.styleFrom(padding: EdgeInsets.zero),
                    child: const Text('Wear'),
                  ),
          ),
        ],
      ),
    );
  }
}

Color _rarityColor(Rarity r) => switch (r) {
  Rarity.common => const Color(0xFFB0BEC5),
  Rarity.uncommon => const Color(0xFF4FC3F7),
  Rarity.rare => const Color(0xFFFFB74D),
};

/// A card the hero owns, with a button to sell it for gold.
class _OwnedCardRow extends StatelessWidget {
  const _OwnedCardRow({
    required this.card,
    required this.sellValue,
    required this.onSell,
  });

  final CardDef card;
  final int sellValue;
  final VoidCallback onSell;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
      decoration: BoxDecoration(
        color: const Color(0xFF263238),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _rarityColor(card.rarity)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  card.name,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  card.description,
                  style: TextStyle(fontSize: 12, color: Colors.grey[400]),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            height: 40,
            child: OutlinedButton(
              onPressed: onSell,
              child: Text('Sell $sellValue'),
            ),
          ),
        ],
      ),
    );
  }
}

/// The rest stop this shop is at: what its surprises gave.
class _RestStopBanner extends StatelessWidget {
  const _RestStopBanner({required this.rest, this.word = 'Stage'});

  final RestStop rest;

  /// "Stage" in the endless run, "Level" in a challenge.
  final String word;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF4E342E),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFFFD54F), width: 2),
      ),
      child: Column(
        children: [
          Text(
            '$word ${rest.stage}: Rest stop',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w900,
              color: Color(0xFFFFD54F),
            ),
          ),
          Text(
            'No monster here. Catch your breath.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: Colors.grey[300]),
          ),
          for (final surprise in rest.rewards) ...[
            const SizedBox(height: 8),
            Text(
              'Surprise: ${surprise.title}',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: Color(0xFFFFD54F),
              ),
            ),
            Text(
              surprise.detail,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 15),
            ),
          ],
          if (rest.healed > 0 || rest.gold > 0) ...[
            const SizedBox(height: 8),
            Text(
              [
                if (rest.healed > 0) 'Rested: +${rest.healed} HP',
                if (rest.gold > 0) 'Picked up ${rest.gold} gold on the road',
              ].join('. '),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14),
            ),
          ],
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title, this.subtitle);

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
          ),
          Text(
            subtitle,
            style: TextStyle(fontSize: 12, color: Colors.grey[400]),
          ),
        ],
      ),
    );
  }
}

class _OfferTile extends StatelessWidget {
  const _OfferTile({
    required this.offer,
    this.price,
    required this.canAfford,
    required this.slotsFull,
    required this.onBuy,
  });

  final ShopOffer offer;

  /// Overrides [ShopOffer.price] (basic cards, whose price is live).
  final int? price;
  final bool canAfford;
  final bool slotsFull;
  final VoidCallback onBuy;

  @override
  Widget build(BuildContext context) {
    final card = offer.card;
    final cost = price ?? offer.price;
    final color = card.isBasic
        ? const Color(0xFF90A4AE)
        : _rarityColor(card.rarity);
    return Opacity(
      opacity: offer.sold ? 0.45 : 1,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFF37474F),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color, width: 2),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    card.name,
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    card.label,
                    style: TextStyle(fontSize: 12, color: color),
                  ),
                  const SizedBox(height: 4),
                  Text(card.description, style: const TextStyle(fontSize: 15)),
                  if (card.comboHint case final hint?)
                    Text(
                      hint,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF80DEEA),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            SizedBox(
              width: 92,
              height: 48,
              child: FilledButton(
                onPressed: !offer.sold && canAfford && !slotsFull
                    ? onBuy
                    : null,
                style: FilledButton.styleFrom(padding: EdgeInsets.zero),
                child: Text(
                  offer.sold
                      ? 'Bought'
                      : slotsFull
                      ? 'Full $cost'
                      : 'Buy $cost',
                  style: const TextStyle(fontSize: 15),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 16),
            ),
          ),
          Text(
            value,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: const Color(0xCC000000),
      child: Center(
        // Scrolls on short screens instead of overflowing.
        child: SingleChildScrollView(
          child: Container(
            margin: const EdgeInsets.all(24),
            padding: const EdgeInsets.all(28),
            constraints: const BoxConstraints(maxWidth: 360),
            decoration: BoxDecoration(
              color: const Color(0xFF37474F),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(mainAxisSize: MainAxisSize.min, children: children),
          ),
        ),
      ),
    );
  }
}
