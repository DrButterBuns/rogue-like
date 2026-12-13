import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Presses the Next stage button if it is showing (0.23.0: the run waits
/// on a cleared stage). Waits out its tap guard first. True if pressed.
Future<bool> pressNextStage(WidgetTester tester) async {
  final next = find.byKey(const Key('nextStage'));
  if (next.evaluate().isEmpty) return false;
  await tester.pump(const Duration(milliseconds: 800));
  await tester.tap(next, warnIfMissed: false);
  await tester.pump();
  return true;
}

/// Lets a pop-up's tap guard run out before tapping its buttons.
Future<void> waitTapGuard(WidgetTester tester) =>
    tester.pump(const Duration(milliseconds: 800));
