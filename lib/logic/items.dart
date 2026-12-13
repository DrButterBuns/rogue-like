/// Items kept in the inventory that are not armor: things you collect and
/// use later (0.16.0). The first one is the Energy Potion.
///
/// Plain Dart. [MetaProgress] keeps how many of each the player owns.
library;

import 'armor.dart';

/// One kind of stackable item.
class ItemDef {
  const ItemDef({
    required this.id,
    required this.name,
    required this.description,
    required this.rarity,
    required this.whereFound,
    this.lockedReason,
  });

  /// Its key in the save. Never rename.
  final String id;
  final String name;
  final String description;

  /// Only used for its color in the inventory.
  final ArmorRarity rarity;

  /// Where to find more, shown in the inventory.
  final String whereFound;

  /// Why it can't be used yet, or null if it can. The Energy Potion waits
  /// for the energy system (vault: 02 Systems/Energy), which Jared wants
  /// off while he playtests.
  final String? lockedReason;

  bool get usable => lockedReason == null;

  @override
  String toString() => 'ItemDef($id)';
}

class ItemCatalog {
  /// Refills energy for free. Rare: a small chance in Golden and Royal
  /// chests, and a prize on the Challenge Road.
  static const energyPotion = ItemDef(
    id: 'energy_potion',
    name: 'Energy Potion',
    description: 'Refills your energy for free.',
    rarity: ArmorRarity.epic,
    whereFound: 'Golden and Royal chests, and some Road prizes.',
    lockedReason: 'Energy isn\'t in the game yet. Kept for later.',
  );

  static const all = <ItemDef>[energyPotion];

  static ItemDef? byId(String id) {
    for (final i in all) {
      if (i.id == id) return i;
    }
    return null;
  }
}
