import 'package:rogue_like/logic/cards.dart';
import 'package:rogue_like/logic/run.dart';

/// Gives the run upgrade [card]. Takes it from the open pick if it is on
/// offer there (which uses up that pick); otherwise grants it for free.
/// Upgrade picks are free and random since 0.27.0, so tests no longer
/// reroll a shop to find a card.
bool buyCard(Run run, CardDef card) {
  final shop = run.shop;
  if (shop != null) {
    final i = shop.offers.indexWhere((o) => o.card == card);
    if (i >= 0) return run.buy(i);
  }
  run.grantCard(card);
  return true;
}
