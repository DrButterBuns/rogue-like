part of 'overlays.dart';

/// The Deck tab (0.22.0): the deck taken into runs, card packs, and the
/// whole collection. Tap a card to put it in the deck or take it out.
class DeckTab extends StatefulWidget {
  const DeckTab({super.key, required this.game});

  final TapperGame game;

  @override
  State<DeckTab> createState() => _DeckTabState();
}

class _DeckTabState extends State<DeckTab> {
  PackOpening? _opening;

  /// Collection filter (null = every type).
  DeckType? _filter;

  /// A message after a tap that did nothing (deck full).
  String? _note;

  void _open(CardPack pack) {
    final opening = widget.game.openPack(pack);
    if (opening != null) setState(() => _opening = opening);
  }

  void _toggle(PlayCard card) {
    final game = widget.game;
    final ok = game.toggleDeckCard(card);
    setState(() {
      _note = ok
          ? null
          : 'Your deck is full. Tap a card in it to take it out first.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final game = widget.game;
    return _TabPage(
      child: ValueListenableBuilder(
        valueListenable: game.metaChanged,
        builder: (context, _, _) {
          final meta = game.meta;
          final deck = meta.deck;
          final heroCard = meta.hero.signature;
          final shown = [
            for (final c in DeckCatalog.collectible)
              if (_filter == null || c.type == _filter) c,
          ];
          final owned = meta.collection.length;
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const _TabIntro(
                'Pick ${DeckRules.deckSize} different cards. In a run you '
                'hold ${DeckRules.handSize}: tapping fills the charge bar, '
                'and a card plays when the bar covers its cost. Played '
                'cards go to the bottom of the deck.',
              ),
              Row(
                children: [
                  Expanded(
                    child: OutlinedText(
                      'Your deck ${deck.length} / ${DeckRules.deckSize}',
                      size: 20,
                    ),
                  ),
                  if (!meta.deckReady)
                    const Text(
                      'Add cards to play',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFFFFE766),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              _CardGrid(
                children: [
                  for (final c in deck)
                    DeckCardTile(
                      card: c,
                      inDeck: true,
                      onTap: () => _toggle(c),
                    ),
                  for (var i = deck.length; i < DeckRules.deckSize; i++)
                    const _EmptySlot(),
                  DeckCardTile(card: heroCard),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                '${heroCard.name} is ${meta.hero.name}\'s own card. It is '
                'always in the deck and starts in your hand.',
                style: TextStyle(fontSize: 13, color: Palette.textSoft),
              ),
              if (_note case final note?)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    note,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFFFFE766),
                    ),
                  ),
                ),
              const SizedBox(height: 16),
              const _CardPowerHelp(),
              const SizedBox(height: 16),
              const OutlinedText('Card packs', size: 20),
              const SizedBox(height: 6),
              for (final p in CardPack.all)
                _PackTile(
                  pack: p,
                  canAfford: meta.canBuyPack(p),
                  onOpen: () => _open(p),
                ),
              if (_opening case final o?) _PackOpeningCard(o),
              const SizedBox(height: 12),
              OutlinedText(
                'Collection $owned / ${DeckCatalog.collectible.length}',
                size: 20,
              ),
              const SizedBox(height: 4),
              Text(
                'Bosses sometimes drop a card you don\'t have yet.',
                style: TextStyle(fontSize: 13, color: Palette.textSoft),
              ),
              const SizedBox(height: 8),
              _TypeFilter(
                selected: _filter,
                onSelect: (t) => setState(() => _filter = t),
              ),
              const SizedBox(height: 10),
              _CardGrid(
                children: [
                  for (final c in shown)
                    meta.ownsCard(c)
                        ? DeckCardTile(
                            card: c,
                            inDeck: meta.inDeck(c),
                            onTap: () => _toggle(c),
                          )
                        : DeckCardTile(card: c, locked: true),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Three cards to a row.
class _CardGrid extends StatelessWidget {
  const _CardGrid({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        const gap = 8.0;
        final w = (box.maxWidth - gap * 2) / 3;
        return Wrap(
          spacing: gap,
          runSpacing: gap + 4,
          children: [for (final c in children) SizedBox(width: w, child: c)],
        );
      },
    );
  }
}

class _EmptySlot extends StatelessWidget {
  const _EmptySlot();

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: DeckCardTile.aspect,
      child: DecoratedBox(
        decoration: insetDecoration(radius: 12),
        child: const Center(
          child: Icon(Icons.add_rounded, color: Palette.textMuted, size: 30),
        ),
      ),
    );
  }
}

/// A deck card, drawn like the cards in a run's hand.
class DeckCardTile extends StatelessWidget {
  const DeckCardTile({
    super.key,
    required this.card,
    this.inDeck = false,
    this.locked = false,
    this.onTap,
  });

  /// Width / height.
  static const aspect = 0.7;

  final PlayCard card;
  final bool inDeck;

  /// Not owned yet: shown as a silhouette with its rarity.
  final bool locked;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final color = locked ? const Color(0xFF5C6BA8) : Color(card.type.color);
    final rarity = Color(card.rarity.color);
    final face = AspectRatio(
      aspectRatio: aspect,
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color.lerp(color, Colors.white, 0.3)!, color],
          ),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Palette.ink, width: 2.5),
          boxShadow: const [
            BoxShadow(color: Palette.ink, offset: Offset(0, 3)),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(5, 5, 6, 0),
              child: Row(
                children: [
                  Container(
                    width: 24,
                    height: 24,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: const Color(0xFF2F3E8F),
                      shape: BoxShape.circle,
                      border: Border.all(color: Palette.ink, width: 2),
                    ),
                    child: Text(
                      locked ? '?' : '${card.cost}',
                      style: displayStyle(13, outline: 1, drop: 0),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    locked
                        ? card.rarity.label.toUpperCase()
                        : card.isHeroCard
                        ? 'HERO'
                        : card.type.label.toUpperCase(),
                    style: const TextStyle(
                      fontFamily: Fonts.display,
                      fontSize: 10,
                      color: Colors.white,
                      letterSpacing: 0.5,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                locked ? '???' : card.name,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: displayStyle(14, outline: 1.2, drop: 1.5),
              ),
            ),
            Expanded(
              child: Container(
                margin: const EdgeInsets.fromLTRB(5, 5, 5, 4),
                padding: const EdgeInsets.all(4),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: locked ? 0.25 : 0.9),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: locked
                    ? const Icon(
                        Icons.lock_rounded,
                        color: Palette.ink,
                        size: 22,
                      )
                    : Text(
                        card.text,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 11,
                          height: 1.15,
                          fontWeight: FontWeight.w700,
                          color: Palette.ink,
                        ),
                      ),
              ),
            ),
            Container(height: 6, color: rarity),
          ],
        ),
      ),
    );
    return GestureDetector(
      onTap: onTap,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Opacity(opacity: locked ? 0.6 : 1, child: face),
          if (inDeck)
            Positioned(
              right: -5,
              top: -5,
              child: Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: Palette.leaf,
                  shape: BoxShape.circle,
                  border: Border.all(color: Palette.ink, width: 2),
                ),
                child: const Icon(
                  Icons.check_rounded,
                  size: 15,
                  color: Colors.white,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// What run upgrades do for each card type.
class _CardPowerHelp extends StatelessWidget {
  const _CardPowerHelp();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: insetDecoration(radius: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Shop upgrades in a run power up card types:',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          for (final t in DeckType.values)
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Row(
                children: [
                  Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      color: Color(t.color),
                      borderRadius: BorderRadius.circular(3),
                      border: Border.all(color: Palette.ink, width: 1.5),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '${t.label}: ',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Flexible(
                    child: Text(
                      'more ${t.powerMeans}',
                      style: TextStyle(fontSize: 13, color: Palette.textSoft),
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

class _TypeFilter extends StatelessWidget {
  const _TypeFilter({required this.selected, required this.onSelect});

  final DeckType? selected;
  final ValueChanged<DeckType?> onSelect;

  @override
  Widget build(BuildContext context) {
    Widget chip(String label, Color color, DeckType? t) {
      final on = selected == t;
      return GestureDetector(
        onTap: () => onSelect(t),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: on ? color : Palette.panel,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: on ? Palette.ink : color.withValues(alpha: 0.7),
              width: 2,
            ),
          ),
          child: Text(
            label,
            style: displayStyle(13, outline: on ? 1 : 0, drop: 0),
          ),
        ),
      );
    }

    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        chip('All', Palette.sky, null),
        for (final t in DeckType.values) chip(t.label, Color(t.color), t),
      ],
    );
  }
}

class _PackTile extends StatelessWidget {
  const _PackTile({
    required this.pack,
    required this.canAfford,
    required this.onOpen,
  });

  final CardPack pack;
  final bool canAfford;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final best = pack.weights.keys.last;
    final color = Color(best.color);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF2A4BC4),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color, width: 2),
      ),
      child: Row(
        children: [
          Icon(Icons.style_rounded, color: color, size: 30),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  pack.name,
                  style: const TextStyle(
                    fontSize: 19,
                    fontFamily: Fonts.display,
                  ),
                ),
                Text(
                  '${pack.cards} cards · up to ${best.label}',
                  style: TextStyle(fontSize: 13, color: color),
                ),
                Text(
                  [
                    for (final r in pack.weights.keys)
                      '${r.label} ${(pack.chanceOf(r) * 100).round()}%',
                  ].join(' · '),
                  style: TextStyle(fontSize: 12, color: Palette.textSoft),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 92,
            height: 48,
            child: FilledButton(
              onPressed: canAfford ? onOpen : null,
              style: FilledButton.styleFrom(padding: EdgeInsets.zero),
              child: Text(
                'Open ${pack.cost}',
                style: const TextStyle(fontSize: 15),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PackOpeningCard extends StatelessWidget {
  const _PackOpeningCard(this.opening);

  final PackOpening opening;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: cardDecoration(radius: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OutlinedText(
            '${opening.pack.name} opened!',
            size: 18,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          _CardGrid(
            children: [
              for (final d in opening.drops)
                Column(
                  children: [
                    DeckCardTile(card: d.card, inDeck: d.inDeck),
                    const SizedBox(height: 4),
                    Text(
                      d.isNew
                          ? (d.inDeck ? 'New! In your deck' : 'New!')
                          : 'Copy: +${d.salvage} Shards',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: d.isNew
                            ? const Color(0xFFFFE766)
                            : Palette.textSoft,
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }
}
