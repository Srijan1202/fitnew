import 'package:fitos/shared/widgets/fit_tween.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Beta 6.9 (M1, M2): numbers count to their value and fills sweep in; under
/// reduced motion both show the end at once.
void main() {
  Widget host(Widget child, {bool reduced = false}) => MediaQuery(
        data: MediaQueryData(disableAnimations: reduced),
        child: Directionality(textDirection: TextDirection.ltr, child: child),
      );

  Widget count(double v, {bool reduced = false}) => host(
        FitCountUp.one(
          value: v,
          show: (x) => '${x.round()}',
          textKey: const ValueKey('n'),
        ),
        reduced: reduced,
      );

  String text(WidgetTester t) =>
      t.widget<Text>(find.byKey(const ValueKey('n'))).data!;

  testWidgets('counts up from 0, ends exactly, fixed-width digits',
      (tester) async {
    await tester.pumpWidget(count(120));
    expect(text(tester), '0');
    await tester.pump(const Duration(milliseconds: 150));
    final mid = int.parse(text(tester));
    expect(mid, inExclusiveRange(0, 120));
    await tester.pumpAndSettle();
    expect(text(tester), '120');
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('n'))).style?.fontFeatures,
      contains(const FontFeature.tabularFigures()),
    );
  });

  testWidgets('a change counts from the old value', (tester) async {
    await tester.pumpWidget(count(100));
    await tester.pumpAndSettle();
    await tester.pumpWidget(count(200));
    await tester.pump(const Duration(milliseconds: 100));
    expect(int.parse(text(tester)), inExclusiveRange(100, 200));
    await tester.pumpAndSettle();
    expect(text(tester), '200');
  });

  testWidgets('a range counts each end', (tester) async {
    await tester.pumpWidget(
      host(
        FitCountUp(
          values: const [1580, 1750],
          format: (v) => '${v[0].round()}–${v[1].round()}',
          textKey: const ValueKey('n'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(text(tester), '1580–1750');
  });

  testWidgets('reduced motion: the end at once', (tester) async {
    await tester.pumpWidget(count(42, reduced: true));
    expect(text(tester), '42');
  });

  testWidgets('a fill sweeps from 0 to its value', (tester) async {
    double? seen;
    Widget fill(double v, {bool reduced = false}) => host(
          FitFill(
            value: v,
            builder: (_, x) {
              seen = x;
              return const SizedBox();
            },
          ),
          reduced: reduced,
        );
    await tester.pumpWidget(fill(0.8));
    expect(seen, 0);
    await tester.pump(const Duration(milliseconds: 150));
    expect(seen, inExclusiveRange(0, 0.8));
    await tester.pumpAndSettle();
    expect(seen, closeTo(0.8, 1e-9));

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(fill(0.5, reduced: true));
    await tester.pump();
    expect(seen, closeTo(0.5, 1e-9));
  });
}
