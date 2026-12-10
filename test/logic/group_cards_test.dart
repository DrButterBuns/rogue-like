import 'package:flutter_test/flutter_test.dart';
import 'package:rogue_like/logic/cards.dart';

void main() {
  test('duplicates are merged with a count, in first-bought order', () {
    final grouped = groupCards([
      CardCatalog.whetstone,
      CardCatalog.keenEye,
      CardCatalog.whetstone,
      CardCatalog.hourglass,
      CardCatalog.whetstone,
    ]);
    expect(
      [for (final g in grouped) '${g.card.name} x${g.count}'],
      ['Whetstone x3', 'Keen Eye x1', 'Hourglass x1'],
    );
  });

  test('no cards, no groups', () {
    expect(groupCards(const []), isEmpty);
  });
}
