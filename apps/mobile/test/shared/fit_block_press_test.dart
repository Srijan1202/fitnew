import 'package:fitos/core/theme/tokens.dart';
import 'package:fitos/shared/widgets/fit_glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Beta 6.9 (M9): a block you can tap presses in while touched; one you
/// can't tap never moves.
void main() {
  setUp(() => FitPalette.current = FitPalette.fitosDark);
  tearDown(() => FitPalette.current = FitPalette.cobalt);

  Widget host({VoidCallback? onTap}) => MaterialApp(
        home: Scaffold(
          body: Center(
            child: FitBlock(
              key: const ValueKey('b'),
              onTap: onTap,
              padding: const EdgeInsets.all(20),
              child: const Text('Block'),
            ),
          ),
        ),
      );

  double scale(WidgetTester t) => t
      .widget<AnimatedScale>(
        find.descendant(
          of: find.byKey(const ValueKey('b')),
          matching: find.byType(AnimatedScale),
        ),
      )
      .scale;

  testWidgets('presses in while touched, back on release', (tester) async {
    var taps = 0;
    await tester.pumpWidget(host(onTap: () => taps++));
    final g = await tester.startGesture(tester.getCenter(find.text('Block')));
    await tester.pump(const Duration(milliseconds: 200));
    expect(scale(tester), lessThan(1));
    await g.up();
    await tester.pumpAndSettle();
    expect(scale(tester), 1);
    expect(taps, 1);
  });

  testWidgets('a block you cannot tap has no press', (tester) async {
    await tester.pumpWidget(host());
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('b')),
        matching: find.byType(AnimatedScale),
      ),
      findsNothing,
    );
  });
}
