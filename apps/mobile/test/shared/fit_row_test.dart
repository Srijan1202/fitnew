import 'package:fitos/shared/widgets/fit_glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Beta 6.7.1 (UI rules): every row's value ends at the same line, right
/// before the chevron, and a row with no chevron keeps that room.
void main() {
  Widget rows({double scale = 1}) => MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(
            size: const Size(360, 640),
            textScaler: TextScaler.linear(scale),
          ),
          child: Scaffold(
            body: Column(
              children: [
                FitRow(
                  icon: Icons.restaurant,
                  title: 'Mess',
                  value: "Men's Hostel · Special",
                  valueKey: const ValueKey('v1'),
                  onTap: () {},
                ),
                FitRow(
                  icon: Icons.fitness_center,
                  title: 'Bar and plates',
                  value: '20 kg bar · 7 plates',
                  valueKey: const ValueKey('v2'),
                  onTap: () {},
                ),
                const FitRow(
                  icon: Icons.public,
                  title: 'Time zone',
                  value: 'Asia/Kolkata',
                  valueKey: ValueKey('v3'),
                ),
                FitRow(
                  icon: Icons.palette_outlined,
                  title: 'Theme and app icon',
                  value: 'Automatic · Standard with a long name',
                  valueKey: const ValueKey('v4'),
                  onTap: () {},
                ),
              ],
            ),
          ),
        ),
      );

  testWidgets('values and chevrons line up on the right', (tester) async {
    await tester.pumpWidget(rows());
    final ends = [
      for (final k in ['v1', 'v2', 'v3', 'v4'])
        tester.getTopRight(find.byKey(ValueKey(k))).dx,
    ];
    expect(ends.toSet(), hasLength(1), reason: '$ends');
    final chevrons = find.byIcon(Icons.chevron_right);
    expect(chevrons, findsNWidgets(3));
    final xs = [
      for (var i = 0; i < 3; i++) tester.getTopLeft(chevrons.at(i)).dx,
    ];
    expect(xs.toSet(), hasLength(1));
  });

  testWidgets('no overflow at 200 % text', (tester) async {
    await tester.pumpWidget(rows(scale: 2));
    expect(tester.takeException(), isNull);
  });
}
