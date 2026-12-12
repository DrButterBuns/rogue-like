import 'package:flutter_test/flutter_test.dart';
import 'package:rogue_like/logic/cards.dart';
import 'package:rogue_like/logic/run.dart';

/// Rerolls the open shop until [card] is on offer (deck or basic), then
/// buys it. Returns what the buy returned.
bool buyCard(Run run, CardDef card) {
  final shop = run.shop!;
  List offersOf() => card.isBasic ? shop.basicOffers : shop.offers;
  var guard = 0;
  while (!offersOf().any((o) => o.card == card && !o.sold)) {
    if (!run.reroll()) fail('ran out of gold rerolling for ${card.id}');
    if (++guard > 500) fail('never offered ${card.id}');
  }
  final i = offersOf().indexWhere((o) => o.card == card && !o.sold);
  return card.isBasic ? run.buyBasic(i) : run.buy(i);
}
