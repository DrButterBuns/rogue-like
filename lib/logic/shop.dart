import 'dart:math';

import 'balance.dart';
import 'cards.dart';
import 'deck.dart';

/// One upgrade offered at a pick.
class ShopOffer {
  ShopOffer(this.card);

  final CardDef card;
}

/// Why a pick opened.
enum PickReason {
  /// The start of a World (or of a Road level).
  worldStart,

  /// After a boss.
  boss,

  /// The restart draft: a run that starts on a checkpoint rebuilds the
  /// upgrades the bosses behind it would have given.
  draft,
}

/// A pick (0.27.0, replaced the gold shop): take 1 of
/// [Balance.pickOffers] upgrades, free. Created by [Run] at the start of a
/// World, after every boss, and for the restart draft; the run is paused
/// until every pick owed is taken.
///
/// Upgrades are flat stats plus a boost to one deck card type. Upgrades
/// that boost a type in the deck are offered more often ([deckTypes]).
class Shop {
  Shop({
    required this.number,
    required this.balance,
    required this._random,
    this.reason = PickReason.boss,
    this.pickNumber = 1,
    this.picksTotal = 1,
    List<CardDef> upgrades = CardCatalog.basics,
    this.deckTypes = const {},
    this.extraOffers = 0,
  }) : _upgrades = List.unmodifiable(upgrades) {
    _roll();
  }

  final int number;
  final Balance balance;
  final Random _random;
  final List<CardDef> _upgrades;

  /// Why this pick opened.
  final PickReason reason;

  /// Which pick of [picksTotal] this is (a draft has several in a row).
  final int pickNumber;
  final int picksTotal;

  /// Deck card types in the hero's deck: upgrades for them are favoured.
  final Set<DeckType> deckTypes;

  /// Offers on top of [Balance.pickOffers] (Fortune, Tycoon).
  final int extraOffers;

  /// How many upgrades are offered.
  int get offerCount => balance.pickOffers + extraOffers;

  List<ShopOffer> _offers = const [];

  /// The upgrades to pick from.
  List<ShopOffer> get offers => _offers;

  /// True if [card] boosts a card type in the deck (or no type at all).
  bool fitsDeck(CardDef card) =>
      card.boostType == null || deckTypes.contains(card.boostType);

  /// Weight of [card] in the roll: upgrades that fit the deck come up
  /// 3 times as often.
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
