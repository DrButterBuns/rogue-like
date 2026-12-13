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
              const _TabIntro('Tap a slot, then pick what to wear.'),
              _heading('Your build'),
              _BuildStats(meta: meta),
              const SizedBox(height: 20),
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
                      style: TextStyle(fontSize: 13, color: Palette.textSoft),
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
      style: const TextStyle(fontSize: 20, fontFamily: Fonts.display),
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
    final color = a == null ? Palette.textMuted : armorColor(a.rarity);
    return Semantics(
      button: true,
      selected: selected,
      label: '${slot.label}: ${a?.name ?? 'empty'}',
      excludeSemantics: true,
      child: Material(
        color: selected ? const Color(0xFF455A64) : const Color(0xFF2A4BC4),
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
                  style: TextStyle(fontSize: 11, color: Palette.textSoft),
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
                      fontFamily: Fonts.display,
                      color: a == null ? Palette.textMuted : color,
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
    final color = owned ? _potionColor : Palette.textMuted;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF2A4BC4),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: owned ? _potionColor : const Color(0xFF1B2560),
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
                        fontFamily: Fonts.display,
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
            style: TextStyle(fontSize: 12, color: Palette.textSoft),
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
        color: const Color(0xFF1E3A9E),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(color: Palette.textSoft),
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

/// What a new run starts with, from worn armor, the skill tree and the
/// chosen companion (0.23.0). Built from a fresh [Run], so it always
/// matches the real rules and caps.
class _BuildStats extends StatelessWidget {
  const _BuildStats({required this.meta});

  final MetaProgress meta;

  static String _pct(double v) => '${(v * 100).round()}%';

  static String _num(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

  @override
  Widget build(BuildContext context) {
    final b = meta.bonuses;
    final run = Run(meta: b, companions: meta.partyForRun);
    final shardBonus = meta.skillBonuses.shardBonus;
    final rows = <(IconData, String, String)>[
      (Icons.flash_on, 'Power', _num(run.power)),
      (Icons.touch_app, 'Tap damage', _num(run.tapDamage)),
      (
        Icons.bolt,
        'Crits',
        '${_pct(run.critChance)} for x${_num(run.critMultiplier)}',
      ),
      (
        Icons.sports_martial_arts,
        'Auto attack',
        '${_num(run.power * run.autoAttackPower)} every '
            '${run.autoAttackSeconds.toStringAsFixed(1)}s',
      ),
      (Icons.favorite, 'Max HP', '${run.playerMaxHp}'),
      if (run.damageReduction > 0)
        (Icons.shield, 'Damage taken', '-${_pct(run.damageReduction)}'),
      if (run.attackSlow > 0)
        (
          Icons.hourglass_bottom,
          'Monsters attack',
          '${_pct(run.attackSlow)} slower',
        ),
      if (b.healOnKill > 0)
        (Icons.healing, 'Heal per kill', '${_pct(b.healOnKill)} HP'),
      if (run.blocksPerStage > 0)
        (Icons.back_hand, 'Blocks', '${run.blocksPerStage} per stage'),
      if (run.revivesLeft > 0)
        (Icons.local_fire_department, 'Revives', '${run.revivesLeft}'),
      if (run.goldBonus != 0)
        (Icons.monetization_on, 'Gold from kills', '+${_pct(run.goldBonus)}'),
      if (run.gold > 0) (Icons.savings, 'Starting gold', '${run.gold}'),
      if (shardBonus > 0)
        (Icons.diamond, 'Shards per run', '+${_pct(shardBonus)}'),
      if (run.engine.momentum > 0)
        (
          Icons.fast_forward,
          'Momentum',
          '+${_pct(run.engine.momentum)} speed per auto hit',
        ),
      for (final m in run.party)
        (
          Icons.pets,
          'Companion',
          '${m.companion.def.name} L${m.companion.level}',
        ),
      (Icons.groups, 'Companion slots', '${run.companionSlots}'),
      if (run.hasBarrage)
        (
          Icons.paid,
          'Coin Barrage',
          '${_pct(run.engine.coinBarrage)} Power x gold, every 2s',
        ),
      (
        Icons.style,
        'Card timer',
        '${run.cardCooldown.toStringAsFixed(1)}s'
            '${run.cardEcho > 0 ? ', ${_pct(run.cardEcho)} echo' : ''}',
      ),
      (
        Icons.campaign,
        'Rally',
        '${(1 / run.rallyPerTap).round()} taps, '
            '${run.rallySeconds.toStringAsFixed(0)}s',
      ),
      if (run.engine.rage > 0)
        (Icons.whatshot, 'Rage', '+${_pct(run.engine.rage)} per hit taken'),
    ];
    return Container(
      key: const Key('buildStats'),
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      decoration: BoxDecoration(
        color: const Color(0xFF2A4BC4),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF1B2560), width: 2),
      ),
      child: Column(
        children: [
          for (final (icon, label, value) in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  Icon(icon, size: 18, color: Palette.textSoft),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(label, style: const TextStyle(fontSize: 15)),
                  ),
                  Text(
                    value,
                    style: const TextStyle(
                      fontSize: 15,
                      fontFamily: Fonts.display,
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
