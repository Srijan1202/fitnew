import 'package:fitos/core/theme/motion.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Beta 6.9: one set of timings, zero when the phone asks for no animations.
void main() {
  Future<Duration> durationUnder(
    WidgetTester tester, {
    required bool off,
  }) async {
    late Duration d;
    await tester.pumpWidget(
      MediaQuery(
        data: MediaQueryData(disableAnimations: off),
        child: Builder(
          builder: (context) {
            d = FitMotion.of(context, FitMotion.emphasis);
            return const SizedBox();
          },
        ),
      ),
    );
    return d;
  }

  testWidgets('a duration as given normally', (tester) async {
    expect(await durationUnder(tester, off: false), FitMotion.emphasis);
  });

  testWidgets('zero when the phone removes animations', (tester) async {
    expect(await durationUnder(tester, off: true), Duration.zero);
  });

  test('subtle: short timings and a small shift', () {
    expect(FitMotion.quick < FitMotion.standard, isTrue);
    expect(FitMotion.standard < FitMotion.emphasis, isTrue);
    expect(FitMotion.emphasis.inMilliseconds, lessThanOrEqualTo(400));
    expect(FitMotion.shift, lessThanOrEqualTo(8));
  });
}
