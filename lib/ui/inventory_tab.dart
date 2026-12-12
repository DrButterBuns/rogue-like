part of 'overlays.dart';

const _potionColor = Color(0xFF80DEEA);

/// The Inventory tab (0.16.0): everything the player owns in one place.
/// What is worn in each slot, stackable items like the Energy Potion, and
/// every piece of armor, filtered by slot, with Wear and Take off.
class InventoryTab extends StatefulWidget {
  const InventoryTab({super.key, required this.game});

  final TapperGame game;

  @override
  State<InventoryTab> createState() => _InventoryTabState();
}

class _InventoryTabState extends State<InventoryTab> {
  /// Only armor for this slot is listed (null = all).
  ArmorSlot? _slot;

  void _pick(ArmorSlot? slot) => setState(() => _slot = slot);

  @override
  Widget build(BuildContext context) {
    final game = widget.game;
    return _TabPage(
      child: ValueListenableBuilder(
        valueListenable: game.metaChanged,
        builder: (context, _, _) {
          final meta = game.meta;
          final slot = _slot;
          // Worn first, then the rarest.
          final armor =
              [
                for (final a in meta.armor)
                  if (slot == null || a.slot == slot) a,
              ]..sort((a, b) {
                final worn =
                    (meta.isEquipped(b) ? 1 : 0) - (meta.isEquipped(a) ? 1 : 0);
                return worn != 0 ? worn : b.rarity.index - a.rarity.index;
              });
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const _TabIntro(
                'Everything you own. Tap a slot to see what fits it, then '
                'pick what to wear. Worn armor helps on every run.',
              ),
              _heading('Equipped'),
              GridView.count(
                crossAxisCount: 3,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 0.95,
                children: [
                  for (final s in ArmorSlot.values)
                    _SlotCard(
                      slot: s,
                      armor: meta.equippedIn(s),
                      selected: slot == s,
                      onTap: () => _pick(slot == s ? null : s),
                    ),
                ],
              ),
              const SizedBox(height: 20),
              _heading('Items'),
              for (final item in ItemCatalog.all)
                _ItemTile(item: item, count: meta.itemCount(item)),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: _heading('Armor')),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text(
                      '${meta.armor.length} / ${ArmorCatalog.all.length} '
                      'found',
                      style: TextStyle(fontSize: 13, color: Colors.grey[400]),
                    ),
                  ),
                ],
              ),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    _filter('All', slot == null, () => _pick(null)),
                    for (final s in ArmorSlot.values)
                      _filter(s.label, slot == s, () => _pick(s)),
                  ],
                ),
              ),
              if (armor.isEmpty)
                _EmptyArmor(
                  text: meta.armor.isEmpty
                      ? 'No armor yet. Open a chest in the Armory to find '
                            'some.'
                      : 'No ${slot?.label.toLowerCase() ?? 'armor'} '
                            'yet. Chests in the Armory can hold one.',
                  onShop: () => game.openTab(HomeTab.armory),
                )
              else
                for (final a in armor)
                  _ArmorTile(
                    armor: a,
                    worn: meta.isEquipped(a),
                    onToggle: () => game.toggleArmor(a),
                  ),
            ],
          );
        },
      ),
    );
  }

  Widget _heading(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text(
      text,
      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
    ),
  );

  Widget _filter(String label, bool on, VoidCallback onTap) => Padding(
    padding: const EdgeInsets.only(right: 6),
    child: ChoiceChip(
      label: Text(label),
      selected: on,
      showCheckmark: false,
      onSelected: (_) => onTap(),
    ),
  );
}

/// One armor slot in the Equipped grid: what is worn there, or Empty.
class _SlotCard extends StatelessWidget {
  const _SlotCard({
    required this.slot,
    required this.armor,
    required this.selected,
    required this.onTap,
  });

  final ArmorSlot slot;
  final ArmorDef? armor;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final a = armor;
    final color = a == null ? Colors.grey[600]! : armorColor(a.rarity);
    return Semantics(
      button: true,
      selected: selected,
      label: '${slot.label}: ${a?.name ?? 'empty'}',
      excludeSemantics: true,
      child: Material(
        color: selected ? const Color(0xFF455A64) : const Color(0xFF37474F),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected ? Colors.white70 : color,
                width: selected ? 3 : 2,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(_slotIcon(slot), color: color, size: 26),
                const SizedBox(height: 4),
                Text(
                  slot.label,
                  style: TextStyle(fontSize: 11, color: Colors.grey[400]),
                ),
                // Shrinks (and ellipsizes) a long two-line name instead of
                // overflowing the card.
                Flexible(
                  child: Text(
                    a?.name ?? 'Empty',
                    maxLines: 2,
                    textAlign: TextAlign.center,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.15,
                      fontWeight: FontWeight.w800,
                      color: a == null ? Colors.grey[500] : color,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A stackable item with its count, and why it can't be used yet.
class _ItemTile extends StatelessWidget {
  const _ItemTile({required this.item, required this.count});

  final ItemDef item;
  final int count;

  @override
  Widget build(BuildContext context) {
    final owned = count > 0;
    final color = owned ? _potionColor : Colors.grey[500]!;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF37474F),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: owned ? _potionColor : const Color(0xFF546E7A),
          width: 2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Badge(
                isLabelVisible: owned,
                label: Text('$count'),
                backgroundColor: _potionColor,
                textColor: Colors.black,
                child: Icon(Icons.local_drink, color: color, size: 30),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      owned ? 'You have $count' : 'None yet',
                      style: TextStyle(fontSize: 12, color: color),
                    ),
                    Text(
                      item.description,
                      style: const TextStyle(fontSize: 13),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 72,
                height: 40,
                child: FilledButton(
                  // Using items comes with the energy system.
                  onPressed: null,
                  style: FilledButton.styleFrom(padding: EdgeInsets.zero),
                  child: const Text('Use'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            [?item.lockedReason, item.whereFound].join(' '),
            style: TextStyle(fontSize: 12, color: Colors.grey[400]),
          ),
        ],
      ),
    );
  }
}

class _EmptyArmor extends StatelessWidget {
  const _EmptyArmor({required this.text, required this.onShop});

  final String text;
  final VoidCallback onShop;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF263238),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey[400]),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: onShop,
            icon: const Icon(Icons.shield_outlined),
            label: const Text('Go to the Armory'),
          ),
        ],
      ),
    );
  }
}
