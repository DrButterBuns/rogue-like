import 'dart:math';

import 'balance.dart';
import 'cards.dart';
import 'deck.dart';
import 'surprise.dart';

/// One upgrade for sale in the shop. Every upgrade costs the same at a
/// time ([Run.upgradePrice]), rising with each one bought.
class ShopOffer {
  ShopOffer(this.card);

  final CardDef card;
  bool sold = false;
}

/// A shop visit. Created by [Run] at rest stops (and after bosses in No Rest challenges); the run
/// is paused until the player leaves. Buying and rerolling go through
/// [Run] because they spend the run's gold.
///
/// Since 0.22.0 the shop sells upgrades only: flat stats plus a boost to
/// one deck card type. Upgrades that boost a type in the deck are offered
/// more often ([deckTypes]).
class Shop {
  Shop({
    required this.number,
    required this.balance,
    required this._random,
    List<CardDef> upgrades = CardCatalog.basics,
    this.deckTypes = const {},
    this.priceDiscount = 0,
    this.freeRerolls = 0,
    this.extraOffers = 0,
    this.restStop,
  }) : _upgrades = List.unmodifiable(upgrades) {
    _roll();
  }

  /// The rest stop this shop is at, with what it gave, or null after a
  /// boss.
  final RestStop? restStop;

  /// 1 for the first shop of the run, 2 for the second, ...
  final int number;
  final Balance balance;
  final Random _random;
  final List<CardDef> _upgrades;

  /// Deck card types in the hero's deck: upgrades for them are favoured.
  final Set<DeckType> deckTypes;

  /// 0.15 means upgrades cost 15% less (Haggler).
  final double priceDiscount;

  /// Rerolls that cost nothing, before the paid ones (Friendly Face).
  final int freeRerolls;

  /// Upgrades for sale on top of [Balance.basicOfferCount] (Fortune,
  /// Tycoon, Well Traveled).
  final int extraOffers;

  /// How many upgrades are for sale.
  int get offerCount => balance.basicOfferCount + extraOffers;

  List<ShopOffer> _offers = const [];

  /// Upgrades for sale.
  List<ShopOffer> get offers => _offers;

  /// True if [card] boosts a type in the deck.
  bool fitsDeck(CardDef card) =>
      card.boostType == null || deckTypes.contains(card.boostType);

  /// Price of the next upgrade when [owned] upgrades are owned.
  int upgradePrice(int owned) =>
      max(1, (balance.basicPrice(owned) * (1 - priceDiscount)).round());

  int _rerolls = 0;
  int get rerolls => _rerolls;

  /// What the next reroll costs. Goes up each time within one shop.
  int get rerollCost => _rerolls < freeRerolls
      ? 0
      : balance.rerollBaseCost +
            balance.rerollCostStep * (_rerolls - freeRerolls);

  /// Replace the offers with new random ones (the caller pays).
  void reroll() {
    _rerolls++;
    _roll();
  }

  /// Weight of [card] in the roll: upgrades that fit the deck come up
  /// three times as often.
  double _weight(CardDef card) => deckTypes.isEmpty || fitsDeck(card) ? 3 : 1;

  void _roll() {
    final pool = [..._upgrades];
    final picked = <CardDef>[];
    while (picked.length < offerCount && pool.isNotEmpty) {
      final total = pool.fold(0.0, (sum, c) => sum + _weight(c));
      var r = _random.nextDouble() * total;
      var pick = pool.last;
      for (final c in pool) {
        r -= _weight(c);
        if (r < 0) {
          pick = c;
          break;
        }
      }
      picked.add(pick);
      pool.remove(pick);
    }
    _offers = [for (final c in picked) ShopOffer(c)];
  }
}
