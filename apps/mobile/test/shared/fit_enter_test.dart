import 'package:fitos/shared/widgets/fit_enter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Beta 6.9 (M5): blocks come in one after another while a screen opens,
/// never again after, and never under reduced motion.
void main() {
  setUp(FitEnter.reset);

  Widget host(List<Widget> children, {bool reduced = false}) => MediaQuery(
        data: MediaQueryData(disableAnimations: reduced),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Column(children: children),
        ),
      );

  Widget block(String id, int order, {String group = 'g'}) => FitEnter(
        group: group,
        order: order,
        child: SizedBox(key: ValueKey(id), height: 10),
      );

  double opacityOf(WidgetTester t, String id) => t
      .widget<Opacity>(
        find.ancestor(
          of: find.byKey(ValueKey(id)),
          matching: find.byType(Opacity),
        ),
      )
      .opacity;

  testWidgets('a later block starts later', (tester) async {
    await tester.pumpWidget(host([block('a', 0), block('b', 3)]));
    await tester.pump(const Duration(milliseconds: 100));
    expect(opacityOf(tester, 'a'), greaterThan(opacityOf(tester, 'b')));
    await tester.pumpAndSettle();
    expect(opacityOf(tester, 'a'), 1);
    expect(opacityOf(tester, 'b'), 1);
  });

  testWidgets('a screen opened before does not animate again', (tester) async {
    await tester.pumpWidget(host([block('a', 0)]));
    await tester.pumpAndSettle();
    await tester.pumpWidget(host(const []));
    // Opened more than the window ago (real time, as the app uses).
    await tester.runAsync(
      () => Future<void>.delayed(
        FitEnter.window + const Duration(milliseconds: 50),
      ),
    );
    await tester.pumpWidget(host([block('a', 0)]));
    expect(
      find.ancestor(
        of: find.byKey(const ValueKey('a')),
        matching: find.byType(Opacity),
      ),
      findsNothing,
    );
  });

  testWidgets('reduced motion: shown at once', (tester) async {
    await tester.pumpWidget(host([block('a', 0)], reduced: true));
    expect(
      find.ancestor(
        of: find.byKey(const ValueKey('a')),
        matching: find.byType(Opacity),
      ),
      findsNothing,
    );
  });
}
