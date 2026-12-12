import 'package:flutter_test/flutter_test.dart';
import 'package:rogue_like/logic/cards.dart';
import 'package:rogue_like/logic/run.dart';

/// Rerolls the open shop until upgrade [card] is on offer, then buys it.
/// Returns what the buy returned. Cards the shop doesn't sell (the old
/// deck cards in legacy_cards.dart) are given for free instead.
bool buyCard(Run run, CardDef card) {
  if (!CardCatalog.basics.contains(card)) {
    run.grantCard(card);
    return true;
  }
  final shop = run.shop!;
  var guard = 0;
  while (!shop.offers.any((o) => o.card == card && !o.sold)) {
    if (!run.reroll()) fail('ran out of gold rerolling for ${card.id}');
    if (++guard > 500) fail('never offered ${card.id}');
  }
  final i = shop.offers.indexWhere((o) => o.card == card && !o.sold);
  return run.buy(i);
}
