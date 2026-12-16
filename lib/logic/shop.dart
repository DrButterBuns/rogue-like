import 'dart:math';

import 'balance.dart';
import 'deck.dart';

/// One card offered at a Card Shop (0.31.0; a stat upgrade before).
class ShopOffer {
  ShopOffer(this.card);

  final PlayCard card;
}

/// Why a pick opened.
enum PickReason {
  /// The start of a World (or of a Road level).
  worldStart,

  /// After a boss: one offer is Rare or better.
  boss,

  /// The restart draft: a run that starts on a checkpoint rebuilds the
  /// picks the bosses behind it would have given.
  draft,

  /// A rest stop's Card Shop (0.31.0).
  rest,
}

/// A Card Shop (0.31.0; a pick of stat upgrades since 0.27.0, a gold shop
/// before): take 1 of [Balance.pickOffers] cards, free. The card joins
/// this run's deck until the World ends. The player can also remove a
/// card from the run deck or skip. Created by [Run] at rest stops, after
/// every boss, at the start of a World and for the restart draft; the run
/// is paused until every pick owed is done.
///
/// Offers come from every collectible card (owned or not) that isn't in
/// the deck yet. Cards in a lane the deck already uses come up
/// [laneWeight] times as often.
class Shop {
  Shop({
    required this.number,
    required this.balance,
    required this._random,
    this.reason = PickReason.boss,
    this.pickNumber = 1,
    this.picksTotal = 1,
    List<PlayCard> pool = DeckCatalog.collectible,
    Iterable<PlayCard> deck = const [],
    this.extraOffers = 0,
  }) : _pool = [
         for (final c in pool)
           if (!deck.contains(c)) c,
       ],
       deckLanes = {
         for (final c in deck)
           if (c.lane != CardLane.none) c.lane,
       } {
    _roll();
  }

  final int number;
  final Balance balance;
  final Random _random;
  final List<PlayCard> _pool;

  /// Why this pick opened.
  final PickReason reason;

  /// Which pick of [picksTotal] this is (a draft has several in a row).
  final int pickNumber;
  final int picksTotal;

  /// Lanes the deck already uses: their cards are favoured.
  final Set<CardLane> deckLanes;

  /// Offers on top of [Balance.pickOffers] (Fortune, Tycoon).
  final int extraOffers;

  /// How many cards are offered.
  int get offerCount => balance.pickOffers + extraOffers;

  /// Rarity odds of an offer.
  static const rarityWeights = {
    DeckRarity.common: 40.0,
    DeckRarity.uncommon: 32.0,
    DeckRarity.rare: 18.0,
    DeckRarity.epic: 7.0,
    DeckRarity.legendary: 3.0,
  };

  /// Rarity odds of the guaranteed boss offer.
  static const bossWeights = {
    DeckRarity.rare: 60.0,
    DeckRarity.epic: 28.0,
    DeckRarity.legendary: 12.0,
  };

  /// Lane cards matching the deck come up this many times as often.
  static const laneWeight = 3.0;

  List<ShopOffer> _offers = const [];

  /// The cards to pick from.
  List<ShopOffer> get offers => _offers;

  /// True if [card] is in a lane the deck already uses.
  bool fitsDeck(PlayCard card) => deckLanes.contains(card.lane);

  /// The offer a model player (and the Auto-pick button) takes: the
  /// rarest card, favouring the deck's lanes; no Tap cards unless the
  /// player taps, and no Greed cards over others.
  int autoPick({bool tapper = false}) {
    var pick = 0;
    var best = double.negativeInfinity;
    for (var i = 0; i < _offers.length; i++) {
      final c = _offers[i].card;
      var v = c.rarity.index + (fitsDeck(c) ? 1.5 : 0.0);
      if (c.lane == CardLane.tap && !tapper) v -= 10;
      if (c.type == DeckType.gold) v -= 2;
      if (v > best) {
        best = v;
        pick = i;
      }
    }
    return pick;
  }

  double _weight(PlayCard c) => fitsDeck(c) ? laneWeight : 1;

  void _roll() {
    final pool = [..._pool];
    final picked = <PlayCard>[];
    while (picked.length < offerCount && pool.isNotEmpty) {
      final weights = reason == PickReason.boss && picked.isEmpty
          ? bossWeights
          : rarityWeights;
      final rarity = CardPack.rollWeighted(weights, _random);
      var ofRarity = [
        for (final c in pool)
          if (c.rarity == rarity) c,
      ];
      if (ofRarity.isEmpty) ofRarity = pool;
      final total = ofRarity.fold(0.0, (sum, c) => sum + _weight(c));
      var r = _random.nextDouble() * total;
      var pick = ofRarity.last;
      for (final c in ofRarity) {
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
