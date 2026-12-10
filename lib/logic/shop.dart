import 'dart:math';

import 'balance.dart';
import 'cards.dart';

/// One card for sale in the shop.
class ShopOffer {
  ShopOffer(this.card, this.price);

  final CardDef card;
  final int price;
  bool sold = false;
}

/// A shop visit. Created by [Run] every few stages; the run is paused until
/// the player leaves. Buying and rerolling go through [Run] because they
/// spend the run's gold.
class Shop {
  Shop({
    required this.number,
    required this.balance,
    required this._random,
    required Iterable<CardDef> owned,
    List<CardDef> catalog = CardCatalog.all,
  }) : _catalog = List.unmodifiable(catalog) {
    _roll(owned);
  }

  /// 1 for the first shop of the run, 2 for the second, ...
  final int number;
  final Balance balance;
  final Random _random;
  final List<CardDef> _catalog;

  List<ShopOffer> _offers = const [];
  List<ShopOffer> get offers => _offers;

  int _rerolls = 0;
  int get rerolls => _rerolls;

  /// What the next reroll costs. Goes up each time within one shop.
  int get rerollCost =>
      balance.rerollBaseCost + balance.rerollCostStep * _rerolls;

  /// Price of [card] at this shop.
  int priceOf(CardDef card) => balance.cardPrice(card.rarity.basePrice, number);

  /// Chance weights for each rarity at this shop. Rarer cards get more
  /// likely the deeper the run goes.
  Map<Rarity, double> get rarityWeights {
    final depth = (number - 1).toDouble();
    final rare = min(30.0, 10 + 4 * depth);
    final uncommon = min(40.0, 30 + 3 * depth);
    return {
      Rarity.common: 100 - rare - uncommon,
      Rarity.uncommon: uncommon,
      Rarity.rare: rare,
    };
  }

  /// Replace the offers with new random ones (the caller pays).
  void reroll(Iterable<CardDef> owned) {
    _rerolls++;
    _roll(owned);
  }

  void _roll(Iterable<CardDef> owned) {
    final ownedIds = owned.map((c) => c.id).toSet();
    final pool = _catalog
        .where((c) => !(c.unique && ownedIds.contains(c.id)))
        .toList();
    final picked = <CardDef>[];
    // Every shop has at least one common, so there is always something
    // cheap to buy (vault target: 1-2 cards per shop).
    final commons = pool.where((c) => c.rarity == Rarity.common).toList();
    if (commons.isNotEmpty && balance.shopOfferCount > 0) {
      final card = commons[_random.nextInt(commons.length)];
      picked.add(card);
      pool.remove(card);
    }
    while (picked.length < balance.shopOfferCount && pool.isNotEmpty) {
      final card = _pick(pool);
      picked.add(card);
      pool.remove(card);
    }
    picked.shuffle(_random);
    _offers = [for (final c in picked) ShopOffer(c, priceOf(c))];
  }

  CardDef _pick(List<CardDef> pool) {
    final weights = rarityWeights;
    // Only rarities that still have cards in the pool can be picked.
    final available = {for (final c in pool) c.rarity};
    final total = available.fold(0.0, (sum, r) => sum + weights[r]!);
    var roll = _random.nextDouble() * total;
    var rarity = available.last;
    for (final r in Rarity.values) {
      if (!available.contains(r)) continue;
      roll -= weights[r]!;
      if (roll < 0) {
        rarity = r;
        break;
      }
    }
    final ofRarity = pool.where((c) => c.rarity == rarity).toList();
    return ofRarity[_random.nextInt(ofRarity.length)];
  }
}
