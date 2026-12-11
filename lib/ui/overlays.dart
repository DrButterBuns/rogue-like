import 'package:material_ui/material_ui.dart';

import '../game/companion_view.dart';
import '../game/tapper_game.dart';
import '../logic/cards.dart';
import '../logic/companions.dart';
import '../logic/meta.dart';
import '../logic/shop.dart';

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
          'Every 5th stage is a boss.\n'
          'Every 3 stages, spend your gold on cards.\n'
          'Every run earns Shards for upgrades and companions.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 16, height: 1.4),
        ),
        const SizedBox(height: 16),
        ValueListenableBuilder(
          valueListenable: game.metaChanged,
          builder: (context, _, _) => _ShardCount(game.meta.shards),
        ),
        const SizedBox(height: 20),
        FilledButton(
          onPressed: game.startRun,
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 16),
          ),
          child: const Text('Start run', style: TextStyle(fontSize: 20)),
        ),
        const SizedBox(height: 12),
        _UpgradesButton(game: game),
        const SizedBox(height: 12),
        _CompanionsButton(game: game),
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
        _Stat('Cards bought', '${run.cards.length}'),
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
        _UpgradesButton(game: game),
        const SizedBox(height: 12),
        _CompanionsButton(game: game),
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
                  const SizedBox(height: 16),
                  for (final (i, offer) in shop.offers.indexed)
                    _OfferTile(
                      offer: offer,
                      canAfford: offer.price <= run.gold,
                      onBuy: () => setState(() => run.buy(i)),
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
                      'Reroll cards (${shop.rerollCost} gold)',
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
                      'Fight stage ${run.stage}${run.isBoss ? ' (boss)' : ''}',
                      style: const TextStyle(fontSize: 20),
                    ),
                  ),
                  if (run.cards.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    Text(
                      'Your cards',
                      style: TextStyle(fontSize: 14, color: Colors.grey[400]),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final (:card, :count) in groupCards(run.cards))
                          Chip(
                            label: Text(
                              count > 1 ? '${card.name} x$count' : card.name,
                            ),
                            visualDensity: VisualDensity.compact,
                            side: BorderSide(color: _rarityColor(card.rarity)),
                          ),
                      ],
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

class _UpgradesButton extends StatelessWidget {
  const _UpgradesButton({required this.game});

  final TapperGame game;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: game.openUpgrades,
      icon: const Icon(Icons.diamond, color: _shardColor),
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
      ),
      label: const Text('Upgrades', style: TextStyle(fontSize: 18)),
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

/// Between runs: spend Shards on permanent upgrades.
class UpgradesOverlay extends StatelessWidget {
  const UpgradesOverlay({super.key, required this.game});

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
                      'Upgrades',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 34,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Permanent. They apply to every run.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 14, color: Colors.grey[400]),
                    ),
                    const SizedBox(height: 12),
                    Center(child: _ShardCount(game.meta.shards)),
                    const SizedBox(height: 16),
                    for (final u in UpgradeCatalog.all)
                      _UpgradeTile(
                        upgrade: u,
                        meta: game.meta,
                        onBuy: () => game.buyUpgrade(u),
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
                      onPressed: game.closeUpgrades,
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

class _UpgradeTile extends StatelessWidget {
  const _UpgradeTile({
    required this.upgrade,
    required this.meta,
    required this.onBuy,
  });

  final UpgradeDef upgrade;
  final MetaProgress meta;
  final VoidCallback onBuy;

  @override
  Widget build(BuildContext context) {
    final level = meta.levelOf(upgrade);
    final cost = meta.nextCost(upgrade);
    final maxed = cost == null;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF37474F),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: level > 0 ? _shardColor : const Color(0xFF546E7A),
          width: 2,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  upgrade.name,
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  'Level $level / ${upgrade.maxLevel}',
                  style: const TextStyle(fontSize: 12, color: _shardColor),
                ),
                const SizedBox(height: 4),
                Text(
                  level == 0 ? 'Not owned yet' : upgrade.describe(level),
                  style: const TextStyle(fontSize: 15),
                ),
                if (!maxed)
                  Text(
                    'Next: ${upgrade.describe(level + 1)}',
                    style: TextStyle(fontSize: 13, color: Colors.grey[400]),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 92,
            height: 48,
            child: FilledButton(
              onPressed: meta.canBuy(upgrade) ? onBuy : null,
              style: FilledButton.styleFrom(padding: EdgeInsets.zero),
              child: Text(
                maxed ? 'Maxed' : 'Buy $cost',
                style: const TextStyle(fontSize: 15),
              ),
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

class _OfferTile extends StatelessWidget {
  const _OfferTile({
    required this.offer,
    required this.canAfford,
    required this.onBuy,
  });

  final ShopOffer offer;
  final bool canAfford;
  final VoidCallback onBuy;

  @override
  Widget build(BuildContext context) {
    final card = offer.card;
    final color = _rarityColor(card.rarity);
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
                    '${card.rarity.label} ${card.type.label}',
                    style: TextStyle(fontSize: 12, color: color),
                  ),
                  const SizedBox(height: 4),
                  Text(card.description, style: const TextStyle(fontSize: 15)),
                ],
              ),
            ),
            const SizedBox(width: 12),
            SizedBox(
              width: 92,
              height: 48,
              child: FilledButton(
                onPressed: !offer.sold && canAfford ? onBuy : null,
                style: FilledButton.styleFrom(padding: EdgeInsets.zero),
                child: Text(
                  offer.sold ? 'Bought' : 'Buy ${offer.price}',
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
