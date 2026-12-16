import 'package:rogue_like/logic/cards.dart';
import 'package:rogue_like/logic/run.dart';

/// Gives the run upgrade [card] for free. Card Shops offer deck cards
/// since 0.32.0, so stat upgrades only come from tests (and armor and
/// skills) now.
bool buyCard(Run run, CardDef card) {
  run.grantCard(card);
  return true;
}
