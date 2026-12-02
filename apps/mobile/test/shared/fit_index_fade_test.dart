import 'package:fitos/core/theme/motion.dart';
import 'package:fitos/shared/widgets/fit_glass.dart';
import 'package:fitos/shared/widgets/fit_index_fade.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Beta 6.9 (M3, M4): a part fades in from its side; tabs only fade; nothing
/// moves under reduced motion; pages keep the platform's own timing.
void main() {
  Widget host(int index, {bool reduced = false, double shift = 8}) =>
      MediaQuery(
        data: MediaQueryData(disableAnimations: reduced),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: FitIndexFade(
            index: index,
            shift: shift,
            child: FitModeStack(
              index: index,
              children: const [Text('A'), Text('B')],
            ),
          ),
        ),
      );

  Opacity opacity(WidgetTester t) => t.widget<Opacity>(
        find
            .descendant(
              of: find.byType(FitIndexFade).first,
              matching: find.byType(Opacity),
            )
            .first,
      );

  Transform shiftOf(WidgetTester t) => t.widget<Transform>(
        find
            .descendant(
              of: find.byType(FitIndexFade).first,
              matching: find.byType(Transform),
            )
            .first,
      );

  testWidgets('the later part fades in from the right, then rests',
      (tester) async {
    await tester.pumpWidget(host(0));
    expect(opacity(tester).opacity, 1);
    await tester.pumpWidget(host(1));
    await tester.pump(const Duration(milliseconds: 50));
    expect(opacity(tester).opacity, lessThan(1));
    expect(shiftOf(tester).transform.getTranslation().x, greaterThan(0));
    await tester.pumpAndSettle();
    expect(opacity(tester).opacity, 1);
    expect(shiftOf(tester).transform.getTranslation().x, 0);
    expect(find.text('B'), findsOneWidget);
  });

  testWidgets('going back comes from the left', (tester) async {
    await tester.pumpWidget(host(1));
    await tester.pumpWidget(host(0));
    await tester.pump(const Duration(milliseconds: 50));
    expect(shiftOf(tester).transform.getTranslation().x, lessThan(0));
    await tester.pumpAndSettle();
  });

  testWidgets('a plain fade with no shift (the bottom tabs)', (tester) async {
    await tester.pumpWidget(host(0, shift: 0));
    await tester.pumpWidget(host(1, shift: 0));
    await tester.pump(const Duration(milliseconds: 50));
    expect(shiftOf(tester).transform.getTranslation().x, 0);
    await tester.pumpAndSettle();
  });

  testWidgets('reduced motion: the new part simply shows', (tester) async {
    await tester.pumpWidget(host(0, reduced: true));
    await tester.pumpWidget(host(1, reduced: true));
    await tester.pump();
    expect(opacity(tester).opacity, 1);
  });

  test('pages keep the platform builder\'s timing and outgoing motion', () {
    const inner = FadeForwardsPageTransitionsBuilder();
    const fit = FitPageTransitions(inner);
    expect(fit.transitionDuration, inner.transitionDuration);
    expect(fit.delegatedTransition, isNotNull);
    expect(FitMotion.standard, const Duration(milliseconds: 250));
  });
}
