import 'package:material_ui/material_ui.dart';

import '../game/tapper_game.dart';
import '../logic/cards.dart';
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
          'Kill it before the timer runs out.\n'
          'Every 5th stage is a boss.\n'
          'Every 3 stages, spend your gold on cards.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 16, height: 1.4),
        ),
        const SizedBox(height: 28),
        FilledButton(
          onPressed: game.startRun,
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 16),
          ),
          child: const Text('Start run', style: TextStyle(fontSize: 20)),
        ),
      ],
    );
  }
}

/// Shown when the timer beats the player.
class RunOverOverlay extends StatelessWidget {
  const RunOverOverlay({super.key, required this.game});

  final TapperGame game;

  @override
  Widget build(BuildContext context) {
    final run = game.run!;
    final newBest = run.stage >= game.bestStage;
    return _Panel(
      children: [
        const Text(
          'Run over',
          style: TextStyle(fontSize: 36, fontWeight: FontWeight.w900),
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
        const SizedBox(height: 20),
        _Stat('Monsters killed', '${run.kills}'),
        _Stat('Taps', '${run.taps}'),
        _Stat('Damage dealt', '${run.totalDamage}'),
        _Stat('Gold earned', '${run.goldEarned}'),
        _Stat('Cards bought', '${run.cards.length}'),
        _Stat('Best stage', '${game.bestStage}'),
        const SizedBox(height: 28),
        FilledButton(
          onPressed: game.startRun,
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 16),
          ),
          child: const Text('Try again', style: TextStyle(fontSize: 20)),
        ),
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
                        for (final c in run.cards)
                          Chip(
                            label: Text(c.name),
                            visualDensity: VisualDensity.compact,
                            side: BorderSide(color: _rarityColor(c.rarity)),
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
          Text(label, style: const TextStyle(fontSize: 16)),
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
    );
  }
}
