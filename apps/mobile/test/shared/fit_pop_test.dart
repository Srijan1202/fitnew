import 'package:fitos/shared/widgets/fit_confetti.dart';
import 'package:fitos/shared/widgets/fit_pop.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Beta 6.9 (M6, M7): a reward pops once per new token; confetti plays once
/// per thing, for 1.2 s, and never under reduced motion.
void main() {
  setUp(FitConfetti.reset);

  Widget host(Widget child, {bool reduced = false}) => MediaQuery(
        data: MediaQueryData(disableAnimations: reduced),
        child: MaterialApp(home: Scaffold(body: Center(child: child))),
      );

  double scaleNow(WidgetTester t) => t
      .widget<Transform>(
        find
            .descendant(
              of: find.byType(FitPop),
              matching: find.byType(Transform),
            )
            .first,
      )
      .transform
      .getMaxScaleOnAxis();

  testWidgets('pops when the token becomes new, not on the first build',
      (tester) async {
    final popped = <Object>[];
    Widget pop(Object? token) => host(
          FitPop(
            token: token,
            onPop: popped.add,
            burst: Icons.favorite,
            child: const SizedBox(width: 20, height: 20),
          ),
        );
    await tester.pumpWidget(pop('set:1'));
    expect(popped, isEmpty);
    expect(scaleNow(tester), 1);

    await tester.pumpWidget(pop('star:1'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(popped, ['star:1']);
    expect(scaleNow(tester), greaterThan(1));
    await tester.pumpAndSettle();
    expect(scaleNow(tester), 1);

    await tester.pumpWidget(pop(null));
    await tester.pumpWidget(pop(null));
    expect(popped, ['star:1']);
  });

  testWidgets('reduced motion: the callback runs, nothing moves',
      (tester) async {
    final popped = <Object>[];
    Widget pop(Object? token) => host(
          FitPop(
            token: token,
            onPop: popped.add,
            child: const SizedBox(width: 20, height: 20),
          ),
          reduced: true,
        );
    await tester.pumpWidget(pop(null));
    await tester.pumpWidget(pop('set:1'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(popped, ['set:1']);
    expect(scaleNow(tester), 1);
  });

  testWidgets('confetti: once per thing, gone after 1.2 s', (tester) async {
    late BuildContext ctx;
    await tester.pumpWidget(
      host(
        Builder(
          builder: (c) {
            ctx = c;
            return const SizedBox();
          },
        ),
      ),
    );
    expect(FitConfetti.burst(ctx, id: 'pr:1'), isTrue);
    await tester.pump();
    expect(find.byKey(const ValueKey('fit.confetti')), findsOneWidget);
    expect(FitConfetti.burst(ctx, id: 'pr:1'), isFalse);
    await tester.pump(FitConfetti.length + const Duration(milliseconds: 50));
    await tester.pump();
    expect(find.byKey(const ValueKey('fit.confetti')), findsNothing);
  });

  testWidgets('confetti: none under reduced motion', (tester) async {
    late BuildContext ctx;
    await tester.pumpWidget(
      host(
        Builder(
          builder: (c) {
            ctx = c;
            return const SizedBox();
          },
        ),
        reduced: true,
      ),
    );
    expect(FitConfetti.burst(ctx, id: 'pr:2'), isFalse);
  });
}
