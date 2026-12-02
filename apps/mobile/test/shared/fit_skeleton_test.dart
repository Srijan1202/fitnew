import 'package:fitos/shared/widgets/fit_skeleton.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Beta 6.9 (M8): loading shapes with a sweep that stops after 8 s, and no
/// sweep under reduced motion.
void main() {
  Widget host({bool reduced = false}) => MediaQuery(
        data: MediaQueryData(disableAnimations: reduced),
        child: const MaterialApp(
          home: Scaffold(body: FitSkeletonList(key: ValueKey('s'))),
        ),
      );

  testWidgets('sweeps, then stops after 8 s', (tester) async {
    await tester.pumpWidget(host());
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(ShaderMask), findsOneWidget);
    expect(find.byType(FitBone), findsWidgets);
    await tester.pumpAndSettle();
    expect(find.byType(ShaderMask), findsNothing);
    expect(find.byType(FitBone), findsWidgets);
  });

  testWidgets('reduced motion: shapes only', (tester) async {
    await tester.pumpWidget(host(reduced: true));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(ShaderMask), findsNothing);
    expect(find.byType(FitBone), findsWidgets);
  });
}
